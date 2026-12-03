import Foundation
import Darwin

protocol LanMatchManagerListener: AnyObject {
    func onStatusChanged(_ status: String)
    func onConnected(isHost: Bool, peerIp: String)
    func onPacketReceived(_ line: String)
    func onDisconnected(_ reason: String)
}

final class LanMatchManager {
    static let tcpPort: UInt16 = 24680
    static let udpPort: UInt16 = 24681
    private static let beaconPrefix = "LAOWU_ROOM:"

    private weak var listener: LanMatchManagerListener?
    private let stateLock = NSLock()
    private let sendLock = NSLock()
    private let sendSem = DispatchSemaphore(value: 0)
    private var sendQueue: [String] = []

    private var active = false
    private var connected = false
    private(set) var isHost = false

    private var serverFd: Int32 = -1
    private var clientFd: Int32 = -1
    private var udpFd: Int32 = -1

    init(listener: LanMatchManagerListener) {
        self.listener = listener
        signal(SIGPIPE, SIG_IGN)
    }

    var isConnected: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return connected
    }

    private var isActive: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return active
    }

    static func getLocalIpv4() -> String {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else {
            return "127.0.0.1"
        }
        defer { freeifaddrs(ifaddr) }

        var fallback = "127.0.0.1"
        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let cur = ptr {
            let flags = Int32(cur.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            if isUp && !isLoopback, let addr = cur.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                var hostBuf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &hostBuf, socklen_t(hostBuf.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: hostBuf)
                    let name = String(cString: cur.pointee.ifa_name).lowercased()
                    let isWifiOrAp = name.hasPrefix("en") || name.hasPrefix("ap") || name.hasPrefix("bridge")
                    let isPrivate = ip.hasPrefix("192.168.") || ip.hasPrefix("10.") || ip.hasPrefix("172.")
                    if isPrivate {
                        if isWifiOrAp { return ip }
                        fallback = ip
                    }
                }
            }
            ptr = cur.pointee.ifa_next
        }
        return fallback
    }

    private static func getAllBroadcastAddresses() -> [String] {
        var set = Set<String>(["255.255.255.255"])
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr {
            defer { freeifaddrs(ifaddr) }
            var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
            while let cur = ptr {
                let flags = Int32(cur.pointee.ifa_flags)
                let isUp = (flags & IFF_UP) != 0
                let isLoopback = (flags & IFF_LOOPBACK) != 0
                let hasBcast = (flags & IFF_BROADCAST) != 0
                if isUp && !isLoopback && hasBcast,
                   let bcast = cur.pointee.ifa_dstaddr, bcast.pointee.sa_family == UInt8(AF_INET) {
                    var hostBuf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(bcast, socklen_t(bcast.pointee.sa_len), &hostBuf, socklen_t(hostBuf.count), nil, 0, NI_NUMERICHOST) == 0 {
                        set.insert(String(cString: hostBuf))
                    }
                }
                ptr = cur.pointee.ifa_next
            }
        }
        return Array(set)
    }

    func startHosting() {
        stop()
        stateLock.lock()
        active = true
        isHost = true
        stateLock.unlock()

        let myIp = Self.getLocalIpv4()
        listener?.onStatusChanged("房间已创建 · IP: \(myIp) · 等待好友加入...")

        // 1. UDP Beacon thread
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let fd = Darwin.socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
            guard fd >= 0 else { return }
            var yes: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &yes, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

            self.stateLock.lock()
            self.udpFd = fd
            self.stateLock.unlock()

            let payload = Array("\(Self.beaconPrefix)\(myIp):\(Self.tcpPort)".utf8)
            let targets = Self.getAllBroadcastAddresses()

            while self.isActive && !self.isConnected {
                for target in targets {
                    var addr = sockaddr_in()
                    addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                    addr.sin_family = sa_family_t(AF_INET)
                    addr.sin_port = Self.tcpPort == 0 ? 0 : Self.udpPort.bigEndian
                    if inet_pton(AF_INET, target, &addr.sin_addr) == 1 {
                        _ = payload.withUnsafeBytes { buf in
                            withUnsafePointer(to: &addr) {
                                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                                    Darwin.sendto(fd, buf.baseAddress, buf.count, 0, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                                }
                            }
                        }
                    }
                }
                Thread.sleep(forTimeInterval: 0.5)
            }
            self.closeFd(&self.udpFd, match: fd)
        }

        // 2. TCP Accept thread
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let sfd = Darwin.socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
            guard sfd >= 0 else {
                if self.isActive { self.listener?.onDisconnected("开房失败（Socket创建失败）") }
                return
            }
            var yes: Int32 = 1
            setsockopt(sfd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(sfd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = Self.tcpPort.bigEndian
            addr.sin_addr.s_addr = INADDR_ANY.bigEndian

            let bindRes = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.bind(sfd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            if bindRes != 0 || Darwin.listen(sfd, 4) != 0 {
                Darwin.close(sfd)
                if self.isActive { self.listener?.onDisconnected("开房失败或端口被占用") }
                return
            }

            self.stateLock.lock()
            self.serverFd = sfd
            self.stateLock.unlock()

            var peerAddr = sockaddr_in()
            var peerLen = socklen_t(MemoryLayout<sockaddr_in>.size)
            let pfd = withUnsafeMutablePointer(to: &peerAddr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.accept(sfd, $0, &peerLen)
                }
            }
            self.closeFd(&self.serverFd, match: sfd)

            guard pfd >= 0 else {
                if self.isActive { self.listener?.onDisconnected("开房失败或已取消") }
                return
            }
            if !self.isActive {
                Darwin.close(pfd)
                return
            }
            var ipBuf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            inet_ntop(AF_INET, &peerAddr.sin_addr, &ipBuf, socklen_t(INET_ADDRSTRLEN))
            self.setupPeerSocket(fd: pfd, hostRole: true, peerIp: String(cString: ipBuf))
        }
    }

    func startAutoJoin() {
        stop()
        stateLock.lock()
        active = true
        isHost = false
        stateLock.unlock()

        let myIp = Self.getLocalIpv4()
        listener?.onStatusChanged("正在自动搜房（UDP广播 + 局域网扫描）...")

        // Strategy A: UDP broadcast listener
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let fd = Darwin.socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
            guard fd >= 0 else { return }
            var yes: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &yes, socklen_t(MemoryLayout<Int32>.size))
            var tv = timeval(tv_sec: 8, tv_usec: 0)
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = Self.udpPort.bigEndian
            addr.sin_addr.s_addr = INADDR_ANY.bigEndian

            let bindRes = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            guard bindRes == 0 else {
                Darwin.close(fd)
                return
            }

            self.stateLock.lock()
            self.udpFd = fd
            self.stateLock.unlock()

            var buf = [UInt8](repeating: 0, count: 256)
            var srcAddr = sockaddr_in()
            var srcLen = socklen_t(MemoryLayout<sockaddr_in>.size)

            while self.isActive && !self.isConnected {
                let n = withUnsafeMutablePointer(to: &srcAddr) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                        Darwin.recvfrom(fd, &buf, buf.count, 0, sa, &srcLen)
                    }
                }
                if n <= 0 { break }
                if let msg = String(bytes: buf[0..<n], encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                   msg.hasPrefix(Self.beaconPrefix), !self.isConnected {
                    var ipBuf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                    inet_ntop(AF_INET, &srcAddr.sin_addr, &ipBuf, socklen_t(INET_ADDRSTRLEN))
                    var hostIp = String(cString: ipBuf)
                    let parts = msg.dropFirst(Self.beaconPrefix.count).split(separator: ":")
                    if let first = parts.first, first.contains(".") {
                        hostIp = String(first)
                    }
                    self.closeFd(&self.udpFd, match: fd)
                    self.connectToIpInternal(hostIp)
                    return
                }
            }
            self.closeFd(&self.udpFd, match: fd)
        }

        // Strategy B: Parallel 16-worker /24 TCP subnet probe
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            guard let lastDot = myIp.lastIndex(of: "."), !myIp.hasPrefix("127.") else { return }
            let prefix = String(myIp[...lastDot])
            let myLastOctet = Int(myIp[myIp.index(after: lastDot)...]) ?? -1

            var candidates: [String] = []
            candidates.reserveCapacity(254)
            if myLastOctet != 1 { candidates.append(prefix + "1") }
            for i in 2...254 where i != myLastOctet {
                candidates.append(prefix + "\(i)")
            }

            let workers = 16
            let group = DispatchGroup()
            for w in 0..<workers {
                group.enter()
                DispatchQueue.global(qos: .utility).async {
                    defer { group.leave() }
                    var idx = w
                    while idx < candidates.count {
                        if !self.isActive || self.isConnected { return }
                        let ip = candidates[idx]
                        idx += workers
                        if let fd = self.tryConnectNonBlocking(ip: ip, port: Self.tcpPort, timeoutMs: 180) {
                            if self.isActive && !self.isConnected {
                                self.setupPeerSocket(fd: fd, hostRole: false, peerIp: ip)
                                return
                            } else {
                                Darwin.close(fd)
                                return
                            }
                        }
                    }
                }
            }
            _ = group.wait(timeout: .now() + 4.5)
            if self.isActive && !self.isConnected {
                self.listener?.onStatusChanged("未搜到房间，请确认房主已点「创建房间」或改用「输入IP加入」")
            }
        }
    }

    func connectToIp(_ ip: String) {
        stop()
        stateLock.lock()
        active = true
        isHost = false
        stateLock.unlock()

        let trimmed = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        listener?.onStatusChanged("正在连接 \(trimmed) ...")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.connectToIpInternal(trimmed)
        }
    }

    private func connectToIpInternal(_ ip: String) {
        if let fd = tryConnectNonBlocking(ip: ip, port: Self.tcpPort, timeoutMs: 4000) {
            if !isActive || isConnected {
                Darwin.close(fd)
                return
            }
            setupPeerSocket(fd: fd, hostRole: false, peerIp: ip)
        } else if isActive && !isConnected {
            listener?.onStatusChanged("连接失败，请确认双方在同一 Wi-Fi 或热点")
        }
    }

    private func tryConnectNonBlocking(ip: String, port: UInt16, timeoutMs: Int32) -> Int32? {
        let fd = Darwin.socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
        guard fd >= 0 else { return nil }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

        let flags = fcntl(fd, F_GETFL, 0)
        _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        guard inet_pton(AF_INET, ip, &addr.sin_addr) == 1 else {
            Darwin.close(fd)
            return nil
        }

        let res = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        if res == 0 {
            _ = fcntl(fd, F_SETFL, flags & ~O_NONBLOCK)
            return fd
        }
        if errno != EINPROGRESS {
            Darwin.close(fd)
            return nil
        }

        var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
        let pollRes = Darwin.poll(&pfd, 1, timeoutMs)
        if pollRes > 0 && (pfd.revents & Int16(POLLOUT)) != 0 {
            var soErr: Int32 = 0
            var len = socklen_t(MemoryLayout<Int32>.size)
            getsockopt(fd, SOL_SOCKET, SO_ERROR, &soErr, &len)
            if soErr == 0 {
                _ = fcntl(fd, F_SETFL, flags & ~O_NONBLOCK)
                return fd
            }
        }
        Darwin.close(fd)
        return nil
    }

    private func setupPeerSocket(fd: Int32, hostRole: Bool, peerIp: String) {
        stateLock.lock()
        if connected {
            stateLock.unlock()
            Darwin.close(fd)
            return
        }
        connected = true
        clientFd = fd
        stateLock.unlock()

        var yes: Int32 = 1
        setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &yes, socklen_t(MemoryLayout<Int32>.size))
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

        sendLock.lock()
        sendQueue.removeAll()
        sendLock.unlock()
        closeAnyUdp()

        listener?.onConnected(isHost: hostRole, peerIp: peerIp)

        // Writer thread
        DispatchQueue.global(qos: .userInteractive).async { [weak self] in
            guard let self = self else { return }
            while self.isActive && self.isConnected {
                self.sendSem.wait()
                if !self.isActive || !self.isConnected { break }
                self.sendLock.lock()
                let msg = self.sendQueue.isEmpty ? nil : self.sendQueue.removeFirst()
                self.sendLock.unlock()
                guard let line = msg else { continue }
                let data = Array((line + "\n").utf8)
                var sent = 0
                while sent < data.count {
                    let n = data.withUnsafeBytes { ptr in
                        Darwin.send(fd, ptr.baseAddress!.advanced(by: sent), data.count - sent, 0)
                    }
                    if n <= 0 { return }
                    sent += n
                }
            }
        }

        // Reader loop on current thread
        var buffer = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while isActive {
            let n = Darwin.recv(fd, &chunk, chunk.count, 0)
            if n <= 0 { break }
            buffer.append(contentsOf: chunk[0..<n])
            while let nlIndex = buffer.firstIndex(of: 0x0A) {
                let lineData = buffer.subdata(in: buffer.startIndex..<nlIndex)
                buffer.removeSubrange(buffer.startIndex...nlIndex)
                if var line = String(data: lineData, encoding: .utf8) {
                    if line.hasSuffix("\r") { line.removeLast() }
                    listener?.onPacketReceived(line)
                }
            }
        }

        stateLock.lock()
        let wasConnected = connected
        connected = false
        stateLock.unlock()
        sendSem.signal()
        if wasConnected && isActive {
            listener?.onDisconnected("好友已断开连接")
        }
    }

    func send(_ line: String) {
        guard isConnected else { return }
        sendLock.lock()
        if sendQueue.count >= 64 {
            sendQueue.removeFirst()
        }
        sendQueue.append(line)
        sendLock.unlock()
        sendSem.signal()
    }

    func stop() {
        stateLock.lock()
        active = false
        connected = false
        let sfd = serverFd; serverFd = -1
        let cfd = clientFd; clientFd = -1
        let ufd = udpFd; udpFd = -1
        stateLock.unlock()

        sendLock.lock()
        sendQueue.removeAll()
        sendLock.unlock()
        sendSem.signal()

        if ufd >= 0 { Darwin.shutdown(ufd, SHUT_RDWR); Darwin.close(ufd) }
        if sfd >= 0 { Darwin.shutdown(sfd, SHUT_RDWR); Darwin.close(sfd) }
        if cfd >= 0 { Darwin.shutdown(cfd, SHUT_RDWR); Darwin.close(cfd) }
    }

    func shutdown() {
        stop()
    }

    private func closeAnyUdp() {
        stateLock.lock()
        let ufd = udpFd
        udpFd = -1
        stateLock.unlock()
        if ufd >= 0 { Darwin.shutdown(ufd, SHUT_RDWR); Darwin.close(ufd) }
    }

    private func closeFd(_ slot: inout Int32, match: Int32) {
        stateLock.lock()
        if slot == match {
            slot = -1
            stateLock.unlock()
            Darwin.close(match)
        } else {
            stateLock.unlock()
        }
    }
}
