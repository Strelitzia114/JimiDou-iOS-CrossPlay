import Foundation
import AVFoundation

final class LaoWuAudioEngine {
    private static let sampleRate: Int = 22050
    private let queue = DispatchQueue(label: "studio.laowu.audio", qos: .userInitiated)
    private let lock = NSLock()

    private var muted = false
    private var released = false
    private var inBattle = false

    private var voLaoWuShort: Data?
    private var voLaoWuLong: Data?
    private var voSlam: Data?
    private var voHiss: Data?
    private var voUlt: Data?
    private var voChew: Data?

    private var sfxHitLight: Data?
    private var sfxHitHeavy: Data?
    private var sfxSlamImpact: Data?
    private var sfxDash: Data?
    private var sfxParry: Data?
    private var sfxTruckHorn: Data?
    private var sfxRetreat: Data?

    private var activePlayers: [AVAudioPlayer] = []
    private var bgmPlayer: AVAudioPlayer?

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)

        voLaoWuShort = loadVoiceData(named: "vo_laowu_short")
        voLaoWuLong = loadVoiceData(named: "vo_laowu_long")
        voSlam = loadVoiceData(named: "vo_slam")
        voHiss = loadVoiceData(named: "vo_hiss")
        voUlt = loadVoiceData(named: "vo_ult")
        voChew = loadVoiceData(named: "vo_chew")

        queue.async { [weak self] in
            guard let self = self, !self.isReleased else { return }
            self.sfxHitLight = self.makeWavData(pcm: self.synthHitLight())
            self.sfxHitHeavy = self.makeWavData(pcm: self.synthHitHeavy())
            self.sfxSlamImpact = self.makeWavData(pcm: self.synthGroundSlam())
            self.sfxDash = self.makeWavData(pcm: self.synthDash())
            self.sfxParry = self.makeWavData(pcm: self.synthParry())
            self.sfxTruckHorn = self.makeWavData(pcm: self.synthTruckHorn())
            self.sfxRetreat = self.makeWavData(pcm: self.synthRetreat())
            self.initBgmTrack()
        }
    }

    private var isReleased: Bool {
        lock.lock()
        defer { lock.unlock() }
        return released
    }

    private func loadVoiceData(named name: String) -> Data? {
        for ext in ["m4a", "wav", "mp3", "ogg"] {
            if let url = Bundle.main.url(forResource: name, withExtension: ext),
               let data = try? Data(contentsOf: url) {
                return data
            }
        }
        return nil
    }

    private func makeWavData(pcm: [Int16]) -> Data {
        let pcmDataLen = pcm.count * 2
        let totalDataLen = pcmDataLen + 36
        let byteRate = Self.sampleRate * 2
        var data = Data(capacity: 44 + pcmDataLen)

        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // RIFF
        data.append(UInt8(totalDataLen & 0xFF))
        data.append(UInt8((totalDataLen >> 8) & 0xFF))
        data.append(UInt8((totalDataLen >> 16) & 0xFF))
        data.append(UInt8((totalDataLen >> 24) & 0xFF))
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // WAVE
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // fmt 
        data.append(contentsOf: [16, 0, 0, 0, 1, 0, 1, 0])
        data.append(UInt8(Self.sampleRate & 0xFF))
        data.append(UInt8((Self.sampleRate >> 8) & 0xFF))
        data.append(UInt8((Self.sampleRate >> 16) & 0xFF))
        data.append(UInt8((Self.sampleRate >> 24) & 0xFF))
        data.append(UInt8(byteRate & 0xFF))
        data.append(UInt8((byteRate >> 8) & 0xFF))
        data.append(UInt8((byteRate >> 16) & 0xFF))
        data.append(UInt8((byteRate >> 24) & 0xFF))
        data.append(contentsOf: [2, 0, 16, 0])
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // data
        data.append(UInt8(pcmDataLen & 0xFF))
        data.append(UInt8((pcmDataLen >> 8) & 0xFF))
        data.append(UInt8((pcmDataLen >> 16) & 0xFF))
        data.append(UInt8((pcmDataLen >> 24) & 0xFF))

        pcm.withUnsafeBytes { raw in
            data.append(raw.bindMemory(to: UInt8.self))
        }
        return data
    }

    private func initBgmTrack() {
        let sr = Double(Self.sampleRate)
        let n = Int(sr * 3.75)
        var pcm = [Int16](repeating: 0, count: n)
        var seed: UInt64 = 42
        var bassPhase = 0.0
        var leadPhase = 0.0
        let bassNotes: [Double] = [110, 110, 130, 146, 110, 110, 164, 146]
        let leadNotes: [Double] = [440, 0, 523, 587, 659, 0, 587, 523, 440, 0, 392, 440, 523, 587, 523, 392]
        let beatLen = Float(n) / 8.0
        let stepLen = Float(n) / 16.0

        for i in 0..<n {
            let fi = Float(i)
            let beatPos = (fi.truncatingRemainder(dividingBy: beatLen)) / beatLen
            let beatIdx = min(7, Int(fi / beatLen))
            let stepIdx = min(15, Int(fi / stepLen))
            let stepPos = (fi.truncatingRemainder(dividingBy: stepLen)) / stepLen

            let kickFreq = 135.0 * exp(-beatPos * 9.0) + 42.0
            let kick = sin(2.0 * .pi * Double(kickFreq) * (Double(beatPos) * (Double(beatLen) / sr)))
                * exp(-Double(beatPos) * 7.5) * 0.42

            let hatEnv = exp(-Double(stepPos) * 18.0)
            let rnd = nextRandFloat(&seed) * 2.0 - 1.0
            let hat = Double(rnd) * hatEnv * (stepIdx % 2 == 1 ? 0.14 : 0.05)

            let bFreq = bassNotes[beatIdx]
            bassPhase += 2.0 * .pi * bFreq / sr
            let bass = tanh(sin(bassPhase) * 2.0) * exp(-Double(stepPos) * 2.5) * 0.22

            let lFreq = leadNotes[stepIdx]
            var lead = 0.0
            if lFreq > 0 {
                leadPhase += 2.0 * .pi * lFreq / sr
                lead = (sin(leadPhase) + 0.3 * sin(leadPhase * 2.0)) * exp(-Double(stepPos) * 4.5) * 0.12
            }

            let mix = kick + hat + bass + lead
            pcm[i] = Int16(max(-32767, min(32767, tanh(mix) * 9500.0)))
        }

        let wav = makeWavData(pcm: pcm)
        lock.lock()
        defer { lock.unlock() }
        if released { return }
        if let player = try? AVAudioPlayer(data: wav) {
            player.numberOfLoops = -1
            player.volume = 0.55
            player.prepareToPlay()
            bgmPlayer = player
            if inBattle && !muted {
                player.play()
            }
        }
    }

    func setBattleBgmActive(_ active: Bool) {
        lock.lock()
        inBattle = active
        let p = bgmPlayer
        let m = muted
        let rel = released
        lock.unlock()
        guard !rel, let player = p else { return }
        if active && !m {
            if !player.isPlaying { player.play() }
        } else {
            if player.isPlaying { player.pause() }
        }
    }

    func onPause() {
        lock.lock()
        let p = bgmPlayer
        let rel = released
        lock.unlock()
        if !rel, let p = p, p.isPlaying { p.pause() }
    }

    func onResume() {
        lock.lock()
        let p = bgmPlayer
        let b = inBattle
        let m = muted
        let rel = released
        lock.unlock()
        if !rel, b, !m, let p = p, !p.isPlaying { p.play() }
    }

    var isMuted: Bool {
        lock.lock()
        defer { lock.unlock() }
        return muted
    }

    func toggleMute() {
        lock.lock()
        muted.toggle()
        let nowMuted = muted
        let p = bgmPlayer
        let b = inBattle
        let rel = released
        lock.unlock()
        guard !rel, let player = p else { return }
        if nowMuted {
            if player.isPlaying { player.pause() }
        } else if b {
            player.play()
        }
    }

    private func playSound(_ data: Data?, rate: Float, vol: Float) {
        lock.lock()
        let m = muted
        let rel = released
        lock.unlock()
        guard !m, !rel, let data = data else { return }
        let clampedRate = max(0.65, min(1.45, rate))
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.activePlayers.removeAll { !$0.isPlaying }
            if self.activePlayers.count >= 14 {
                self.activePlayers.removeFirst()
            }
            if let player = try? AVAudioPlayer(data: data) {
                player.enableRate = true
                player.rate = clampedRate
                player.volume = vol
                player.play()
                self.activePlayers.append(player)
            }
        }
    }

    func playLaoWu(pitchMult: Float, power: Float) {
        if power >= 0.52 { playSound(voLaoWuLong, rate: pitchMult, vol: 1.0) }
        else { playSound(voLaoWuShort, rate: pitchMult, vol: 0.96) }
    }

    func playSlamVoice(pitchMult: Float) { playSound(voSlam, rate: pitchMult, vol: 1.0) }
    func playHissVoice(pitchMult: Float) { playSound(voHiss, rate: pitchMult, vol: 0.95) }
    func playUltimateVoice(pitchMult: Float) { playSound(voUlt, rate: pitchMult, vol: 1.0) }
    func playChewVoice(pitchMult: Float) { playSound(voChew, rate: pitchMult, vol: 0.90) }

    func playHitLight() { playSound(sfxHitLight, rate: 0.95 + Float.random(in: 0...0.1), vol: 0.85) }
    func playHitHeavy() { playSound(sfxHitHeavy, rate: 1.0, vol: 0.95) }
    func playGroundSlamImpact(power: Float) { playSound(sfxSlamImpact, rate: 0.92 + 0.12 * power, vol: 1.0) }
    func playDash() { playSound(sfxDash, rate: 1.0, vol: 0.78) }
    func playParry() { playSound(sfxParry, rate: 1.0, vol: 0.96) }
    func playTruckHorn() { playSound(sfxTruckHorn, rate: 1.0, vol: 1.0) }
    func playRetreat() { playSound(sfxRetreat, rate: 1.0, vol: 0.90) }

    func release() {
        lock.lock()
        released = true
        let p = bgmPlayer
        bgmPlayer = nil
        lock.unlock()
        p?.stop()
        DispatchQueue.main.async { [weak self] in
            self?.activePlayers.forEach { $0.stop() }
            self?.activePlayers.removeAll()
        }
    }

    // MARK: - Procedural SFX Synthesis
    private func nextRandFloat(_ seed: inout UInt64) -> Float {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Float((seed >> 33) & 0xFFFFFF) / Float(0x1000000)
    }

    private func synthHitLight() -> [Int16] {
        let sr = Double(Self.sampleRate)
        let n = Int(sr * 0.11)
        var buf = [Int16](repeating: 0, count: n)
        var seed: UInt64 = 1
        var phase = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            let freq = 320.0 * exp(-t * 10.0) + 90.0
            phase += 2.0 * .pi * freq / sr
            let snap = exp(-t * 36.0)
            let body = exp(-t * 14.0)
            let rnd = Double(nextRandFloat(&seed)) * 2.0 - 1.0
            let sig = sin(phase) * body * 0.75 + rnd * snap * 0.85
            buf[i] = Int16(max(-32767, min(32767, tanh(sig * 1.5) * 28000.0)))
        }
        return buf
    }

    private func synthHitHeavy() -> [Int16] {
        let sr = Double(Self.sampleRate)
        let n = Int(sr * 0.24)
        var buf = [Int16](repeating: 0, count: n)
        var seed: UInt64 = 2
        var p1 = 0.0, p2 = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            let f1 = 190.0 * exp(-t * 7.5) + 46.0
            p1 += 2.0 * .pi * f1 / sr
            p2 += 2.0 * .pi * 520.0 / sr
            let subEnv = exp(-t * 7.5)
            let crackEnv = exp(-t * 26.0)
            let rnd = Double(nextRandFloat(&seed)) * 2.0 - 1.0
            let sig = sin(p1) * subEnv * 1.15 + sin(p2) * crackEnv * 0.35 + rnd * crackEnv * 0.9
            buf[i] = Int16(max(-32767, min(32767, tanh(sig * 1.65) * 31000.0)))
        }
        return buf
    }

    private func synthGroundSlam() -> [Int16] {
        let sr = Double(Self.sampleRate)
        let n = Int(sr * 0.38)
        var buf = [Int16](repeating: 0, count: n)
        var seed: UInt64 = 3
        var phase = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            let freq = 155.0 * exp(-t * 5.0) + 34.0
            phase += 2.0 * .pi * freq / sr
            let thump = exp(-t * 6.5)
            let crunch = exp(-t * 18.0)
            let rnd = Double(nextRandFloat(&seed)) * 2.0 - 1.0
            let sig = sin(phase) * thump * 1.25 + rnd * crunch * 0.85
            buf[i] = Int16(max(-32767, min(32767, tanh(sig * 1.75) * 31500.0)))
        }
        return buf
    }

    private func synthDash() -> [Int16] {
        let sr = Double(Self.sampleRate)
        let n = Int(sr * 0.14)
        var buf = [Int16](repeating: 0, count: n)
        var seed: UInt64 = 4
        var prev: Float = 0
        for i in 0..<n {
            let t = Float(i) / Float(n)
            let env = sin(t * .pi) * 0.7
            let white = nextRandFloat(&seed) * 2.0 - 1.0
            let filt = white * 0.35 + prev * 0.65
            prev = filt
            buf[i] = Int16(max(-32767, min(32767, filt * env * 22000.0)))
        }
        return buf
    }

    private func synthParry() -> [Int16] {
        let sr = Double(Self.sampleRate)
        let n = Int(sr * 0.35)
        var buf = [Int16](repeating: 0, count: n)
        var p1 = 0.0, p2 = 0.0, p3 = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            p1 += 2.0 * .pi * 1046.5 / sr
            p2 += 2.0 * .pi * 1568.0 / sr
            p3 += 2.0 * .pi * 2093.0 / sr
            let env = exp(-t * 7.0)
            let sig = 0.55 * sin(p1) + 0.35 * sin(p2) + 0.25 * sin(p3)
            buf[i] = Int16(max(-32767, min(32767, tanh(sig * 1.4) * env * 29000.0)))
        }
        return buf
    }

    private func synthTruckHorn() -> [Int16] {
        let sr = Double(Self.sampleRate)
        let n = Int(sr * 0.72)
        var buf = [Int16](repeating: 0, count: n)
        var p1 = 0.0, p2 = 0.0, p3 = 0.0, sub = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            let env: Double
            if t < 0.04 { env = t / 0.04 }
            else if t < 0.30 { env = 1.0 }
            else if t < 0.35 { env = 0.15 }
            else if t < 0.40 { env = (t - 0.35) / 0.05 }
            else if t < 0.85 { env = 1.0 }
            else { env = (1.0 - t) / 0.15 }

            p1 += 2.0 * .pi * 311.13 / sr
            p2 += 2.0 * .pi * 392.00 / sr
            p3 += 2.0 * .pi * 622.25 / sr
            sub += 2.0 * .pi * 78.0 / sr
            let horn = sin(p1) + 0.55 * sin(p1 * 2) + 0.3 * sin(p1 * 3)
                + sin(p2) + 0.50 * sin(p2 * 2) + 0.25 * sin(p3) + 0.45 * sin(sub)
            buf[i] = Int16(max(-32767, min(32767, tanh(horn * 0.65) * env * 30000.0)))
        }
        return buf
    }

    private func synthRetreat() -> [Int16] {
        let sr = Double(Self.sampleRate)
        let n = Int(sr * 0.50)
        var buf = [Int16](repeating: 0, count: n)
        var phase = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            let freq = 740.0 - 520.0 * t
            phase += 2.0 * .pi * freq / sr
            let env = t < 0.05 ? t / 0.05 : (1.0 - t)
            buf[i] = Int16(max(-32767, min(32767, sin(phase) * env * 20000.0)))
        }
        return buf
    }
}
