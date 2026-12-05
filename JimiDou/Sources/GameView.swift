import UIKit

final class GameView: UIView, LanMatchManagerListener, CatAiActions, CardBattleListener {
    private enum Screen { case title, lanLobby, cardLobby, playing, stageClear, victory, defeat }
    private enum Mode { case arcade1P, training, lanHost, lanGuest, cardAi, cardLanHost, cardLanGuest }

    private var isCardMode: Bool {
        return mode == .cardAi || mode == .cardLanHost || mode == .cardLanGuest
    }

    private static let posixLocale = Locale(identifier: "en_US_POSIX")
    private static let stageNames = [
        "1/9 · 便利店门口",
        "2/9 · 公园湖畔小道",
        "3/9 · 老街灯笼巷口",
        "4/9 · 夕阳小区广场",
        "5/9 · 夜市巷口遭遇",
        "6/9 · 午夜林荫突袭",
        "7/9 · 菜场深巷霸主",
        "8/9 · 晚霞天台决战",
        "9/9 BOSS · 犹他红岩山路"
    ]
    private static let stageEnemies: [CatFighter.Breed] = [
        .tabbyCat, .blackCat, .calicoCat, .cowCat, .maodieOrange,
        .blackCat, .calicoCat, .maodieOrange, .cougarBoss
    ]

    private var running = false
    private var displayLink: CADisplayLink?
    private var lastFrameTs: CFTimeInterval = 0
    private var fpsCounter = 0
    private var fpsAccum: Float = 0
    private var currentFps = 60

    private let audio = LaoWuAudioEngine()
    private lazy var lan = LanMatchManager(listener: self)
    private let renderer = CatRenderer()
    private let hud = HudRenderer()
    private let aiController = CatAiController()

    private let packetLock = NSLock()
    private var incomingPackets: [String] = []

    private var screen: Screen = .title
    private var mode: Mode = .arcade1P
    private var stageIndex = 0
    private var selectedBreedIdx = 0
    private var previewCat: CatFighter
    private var dummyMode: CatAiController.DummyMode = .stand

    private var p1: CatFighter!
    private var enemy: CatFighter!

    private var waves: [CatRenderer.SonicWave] = []
    private var shocks: [CatRenderer.Shockwave] = []
    private var slashes: [CatRenderer.SlashEffect] = []
    private var sparks: [CatRenderer.HitSpark] = []
    private var cracks: [CatRenderer.GroundCrack] = []
    private var bubbles: [CatRenderer.FloatingBubble] = []
    private var trucks: [CatRenderer.DayunTruck] = []

    private var p1SummonCd: Float = 0, enemySummonCd: Float = 0
    private var p1HealCd: Float = 0, enemyHealCd: Float = 0
    private var p1HealHot: Float = 0, enemyHealHot: Float = 0

    private var shakeTimer: Float = 0, shakeIntensity: Float = 0
    private var hitStopTimer: Float = 0
    private var slowMoTimer: Float = 0
    private var ultCutinTimer: Float = 0
    private var ultFinishBannerTimer: Float = 0
    private var ultCutinCaster: CatFighter?
    private var zoomPunch: Float = 0
    private var superDim: Float = 0
    private var impactFlashTimer: Float = 0
    private var impactFlashColor: UInt32 = 0xFFFFFFFF
    private var speedlineTimer: Float = 0
    private var cardUltBarrageTimer: Float = 0
    private var cardUltBarrageStep: Int = 0
    private var cardUltByLocal: Bool = true
    private var matchInputLockTimer: Float = 0
    private var cardPileOverlayOpen: Bool = false
    private var lanSyncTimer: Float = 0

    private var p1Combo = 0
    private var p1ComboDmg: Float = 0
    private var p1ComboTimer: Float = 0
    private var lanP1Wins = 0
    private var lanP2Wins = 0
    private var resultHeadline = ""
    private var resultSubline = ""
    private var lanStatusText = "同一 Wi-Fi 或手机热点下即可零延迟联机对打"
    private var remoteMoveX: Float = 0, remoteMoveY: Float = 0

    // UI Hitboxes
    private var btnArcade = CGRect.zero
    private var btnLan = CGRect.zero
    private var btnCardBattle = CGRect.zero
    private var btnTraining = CGRect.zero
    private var btnCardAi = CGRect.zero
    private var btnCardLan = CGRect.zero
    private let cardEngine = CardBattleEngine()
    private let cardHud = CardHudRenderer()
    private var lanCardMode = false
    private var btnMute = CGRect.zero
    private var btnBack = CGRect.zero
    private var btnActionPrimary = CGRect.zero
    private var btnActionSecondary = CGRect.zero
    private var btnPrevChar = CGRect.zero
    private var btnNextChar = CGRect.zero
    private var btnPrevCharLobby = CGRect.zero
    private var btnNextCharLobby = CGRect.zero
    private var btnDummyMode = CGRect.zero
    private var btnFullEnergy = CGRect.zero
    private var btnLanHost = CGRect.zero
    private var btnLanAutoJoin = CGRect.zero
    private var btnLanIpJoin = CGRect.zero

    // Virtual Joystick
    private var joyBaseX: CGFloat = 0, joyBaseY: CGFloat = 0, joyRadius: CGFloat = 100
    private var joyKnobX: CGFloat = 0, joyKnobY: CGFloat = 0
    private var joyTouchId: ObjectIdentifier?
    private var moveInputX: Float = 0, moveInputY: Float = 0
    private var lastSentMoveX: Float = 0, lastSentMoveY: Float = 0

    // Right-hand 2-ring arcade buttons
    private var btnRoll = CGRect.zero
    private var btnClaw = CGRect.zero
    private var btnJump = CGRect.zero
    private var btnLaoWu = CGRect.zero
    private var btnSlam = CGRect.zero
    private var btnHiss = CGRect.zero
    private var btnChew = CGRect.zero
    private var btnUlt = CGRect.zero
    private var btnSummon = CGRect.zero

    private var activePointers: [ObjectIdentifier: String] = [:]
    private var lastLayoutSize = CGSize.zero

    override init(frame: CGRect) {
        self.previewCat = CatFighter(breed: CatFighter.Breed.allCases[0], startLeft: true)
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = UIColor(argb: 0xFF111319)
        _ = lan
        cardEngine.listener = self
        setupMatch(stage: 0, gameMode: .arcade1P)
        screen = .title
    }

    func onCardAnim(byLocal: Bool, card: CardDef, isCrit: Bool, dmgToTarget: Int, shieldGain: Int, healGain: Int, subTriggered: Bool, counterDmg: Int, comboName: String?) {
        let w = bounds.width, h = bounds.height
        let u = Float(h) * 0.160
        let actor: CatFighter = byLocal ? p1 : enemy
        let target: CatFighter = byLocal ? enemy : p1
        let tag = card.animTag
        let dir: Float = byLocal ? 1 : -1
        let footT = CatRenderer.laneToScreenY(target.y, h: h)
        let footA = CatRenderer.laneToScreenY(actor.y, h: h)
        let tx = CGFloat(target.x) * w
        let ty = footT - CGFloat(u) * 0.9
        let ax = CGFloat(actor.x) * w
        let ay = footA - CGFloat(u) * 0.9

        if tag == "MELEE" {
            actor.x = target.x - dir * 0.13
            actor.triggerMelee()
            audio.playHitLight()
            slashes.append(CatRenderer.SlashEffect(x: tx, y: ty, angleDeg: -25, scale: 1.45, color: isCrit ? HudRenderer.colAmber : HudRenderer.colParchment, facingRight: actor.facingRight))
            slashes.append(CatRenderer.SlashEffect(x: tx, y: ty + CGFloat(u) * 0.1, angleDeg: 22, scale: 1.30, color: HudRenderer.colAmber, facingRight: actor.facingRight))
            slashes.append(CatRenderer.SlashEffect(x: tx, y: ty - CGFloat(u) * 0.15, angleDeg: -55, scale: 1.15, color: HudRenderer.colCyan, facingRight: actor.facingRight))
            shocks.append(CatRenderer.Shockwave(x: tx, y: ty, maxRadius: CGFloat(u) * 1.4, color: isCrit ? HudRenderer.colAmber : HudRenderer.colParchment))
            hitStopTimer = 0.065; zoomPunch = 0.045; speedlineTimer = 0.18
        } else if tag == "AIR" {
            actor.x = (actor.x + target.x) * 0.5
            actor.z = 0.18; actor.vz = 1.15; actor.vx = dir * 0.55
            actor.triggerMelee()
            audio.playDash()
            slashes.append(CatRenderer.SlashEffect(x: tx, y: ty, angleDeg: -38, scale: 1.55, color: HudRenderer.colCyan, facingRight: actor.facingRight))
            slashes.append(CatRenderer.SlashEffect(x: tx, y: ty, angleDeg: 35, scale: 1.25, color: HudRenderer.colAmber, facingRight: actor.facingRight))
            shocks.append(CatRenderer.Shockwave(x: tx, y: ty, maxRadius: CGFloat(u) * 1.8, color: HudRenderer.colCyan))
            zoomPunch = 0.045; speedlineTimer = 0.22
        } else if tag == "SLAM" {
            actor.x = target.x - dir * 0.14
            actor.triggerSlam()
            audio.playSlamVoice(pitchMult: actor.pitchMult)
            audio.playGroundSlamImpact(power: 1.0)
            shocks.append(CatRenderer.Shockwave(x: tx, y: footT, maxRadius: CGFloat(u) * 3.1, color: HudRenderer.colAmber))
            shocks.append(CatRenderer.Shockwave(x: tx, y: footT, maxRadius: CGFloat(u) * 2.1, color: HudRenderer.colVermilion))
            cracks.append(CatRenderer.GroundCrack(x: tx, y: footT, length: CGFloat(u) * 2.2))
            hitStopTimer = 0.095; zoomPunch = 0.070
            impactFlashTimer = 0.10; impactFlashColor = 0xFFFFB030
            shakeTimer = 0.32; shakeIntensity = u * 0.16
        } else if tag == "SHOUT" {
            actor.state = .laowuShout; actor.stateTimer = 0.48
            audio.playLaoWu(pitchMult: actor.pitchMult, power: 0.78)
            let wave = CatRenderer.SonicWave(
                x: ax + CGFloat(dir * u * 0.65), laneY: actor.y, y: footA - CGFloat(u) * 0.82,
                vx: CGFloat(dir) * w * 0.95, power: 0.85, fromP1: byLocal,
                color: byLocal ? HudRenderer.colAmber : HudRenderer.colVermilion, label: "老——吴——！！", isBig: true
            )
            wave.radius *= CGFloat(actor.sonicScaleMult) * 1.2
            waves.append(wave)
            shocks.append(CatRenderer.Shockwave(x: ax, y: footA - CGFloat(u) * 0.7, maxRadius: CGFloat(u) * 2.2, color: HudRenderer.colAmber))
            speedlineTimer = 0.22
            shakeTimer = 0.20; shakeIntensity = u * 0.11
        } else if tag == "CHARGE" || tag == "GAZE" {
            actor.startChargeLaoWu()
            audio.playLaoWu(pitchMult: actor.pitchMult, power: 0.40)
            shocks.append(CatRenderer.Shockwave(x: ax, y: footA, maxRadius: CGFloat(u) * 1.8, color: HudRenderer.colAmber))
        } else if tag == "HISS" {
            actor.state = .hissGuard; actor.stateTimer = 0.42
            audio.playHissVoice(pitchMult: actor.pitchMult)
            shocks.append(CatRenderer.Shockwave(x: ax, y: footA, maxRadius: CGFloat(u) * 2.2, color: HudRenderer.colCyan))
        } else if tag == "SUB" || tag == "ROLL" {
            actor.triggerRoll(dirX: dir, dirY: 0)
            audio.playDash()
            shocks.append(CatRenderer.Shockwave(x: ax, y: footA, maxRadius: CGFloat(u) * 1.9, color: HudRenderer.colCyan))
        } else if tag == "HEAL" {
            audio.playChewVoice(pitchMult: actor.pitchMult)
            spawnSparks(x: ax, y: footA - CGFloat(u) * 0.6, count: 20, color: HudRenderer.colEmerald, u: u)
            shocks.append(CatRenderer.Shockwave(x: ax, y: footA, maxRadius: CGFloat(u) * 2.1, color: HudRenderer.colEmerald))
        } else if tag == "ULT" {
            actor.x = target.x - dir * 0.12
            actor.triggerUltimate()
            audio.playUltimateVoice(pitchMult: actor.pitchMult)
            ultCutinTimer = 0.82; ultCutinCaster = actor
            superDim = 0.95; zoomPunch = 0.12; hitStopTimer = 0.16; slowMoTimer = 0.45
            speedlineTimer = 0.55; impactFlashTimer = 0.22; impactFlashColor = 0xFFFFD84D
            cardUltBarrageTimer = 0.75; cardUltBarrageStep = 0; cardUltByLocal = byLocal
            shocks.append(CatRenderer.Shockwave(x: tx, y: footT, maxRadius: CGFloat(u) * 3.8, color: HudRenderer.colAmber))
            shocks.append(CatRenderer.Shockwave(x: tx, y: footT, maxRadius: CGFloat(u) * 2.8, color: HudRenderer.colCyan))
            cracks.append(CatRenderer.GroundCrack(x: tx, y: footT, length: CGFloat(u) * 2.6))
            slashes.append(CatRenderer.SlashEffect(x: tx, y: ty, angleDeg: -40, scale: 1.85, color: HudRenderer.colAmber, facingRight: actor.facingRight))
            slashes.append(CatRenderer.SlashEffect(x: tx, y: ty, angleDeg: 35, scale: 1.75, color: HudRenderer.colCyan, facingRight: actor.facingRight))
            shakeTimer = 0.45; shakeIntensity = u * 0.22
        }

        if let cName = comboName {
            impactFlashTimer = max(impactFlashTimer, 0.14)
            impactFlashColor = 0xFFFFD84D
            speedlineTimer = max(speedlineTimer, 0.28)
            shocks.append(CatRenderer.Shockwave(x: tx, y: ty, maxRadius: CGFloat(u) * 2.7, color: HudRenderer.colAmber))
            bubbles.append(CatRenderer.FloatingBubble(x: tx, y: ty - CGFloat(u) * 0.95, text: cName, bg: 0xE83B1F09, fg: HudRenderer.colAmber, scale: 1.15))
        }
        if dmgToTarget > 0 {
            target.takeHit(dmg: 0, knockVx: byLocal ? 0.12 : -0.12, knockVz: 0.05, heavy: isCrit || dmgToTarget >= 24)
            spawnSparks(x: tx, y: ty, count: isCrit ? 22 : 12, color: isCrit ? HudRenderer.colAmber : HudRenderer.colVermilion, u: u)
            let txt = "\(isCrit ? "暴击 -" : "-")\(dmgToTarget)"
            bubbles.append(CatRenderer.FloatingBubble(x: tx, y: ty - CGFloat(u) * 0.2, text: txt, bg: 0xCC2A1014, fg: isCrit ? HudRenderer.colAmber : HudRenderer.colParchment, scale: isCrit ? 1.15 : 1.0))
        }
        if shieldGain > 0 {
            bubbles.append(CatRenderer.FloatingBubble(x: ax, y: ay - CGFloat(u) * 0.3, text: "护盾 +\(shieldGain)", bg: 0xCC102530, fg: HudRenderer.colCyan, scale: 0.9))
        }
        if healGain > 0 {
            bubbles.append(CatRenderer.FloatingBubble(x: ax, y: ay - CGFloat(u) * 0.5, text: "回复 +\(healGain)", bg: 0xCC10301C, fg: HudRenderer.colEmerald, scale: 0.9))
        }
        if subTriggered {
            spawnSparks(x: tx, y: ty, count: 14, color: HudRenderer.colCyan, u: u)
            bubbles.append(CatRenderer.FloatingBubble(x: tx, y: ty - CGFloat(u) * 0.55, text: "完美替身! 反伤\(counterDmg)", bg: 0xCC162836, fg: HudRenderer.colCyan, scale: 1.0))
        }
    }

    func onCardToast(_ msg: String) { audio.playDash() }
    func onSendLanCardPacket(_ packet: String) { if lan.isConnected { lan.send(packet) } }
    func onCardMatchOver(localWon: Bool) {
        if localWon {
            screen = .victory
            resultHeadline = "\(p1.name) · 卡牌决斗胜出！"
            resultSubline = "凭借精妙出牌击溃了对手 \(enemy.name)"
            audio.playUltimateVoice(pitchMult: p1.pitchMult)
        } else {
            screen = .defeat
            resultHeadline = "惜败于 \(enemy.name)"
            resultSubline = "调整出牌节奏，下次一定翻盘！"
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func getSelectedBreed() -> CatFighter.Breed {
        let all = CatFighter.Breed.allCases
        return all[max(0, min(all.count - 1, selectedBreedIdx))]
    }

    private func cycleBreed(_ delta: Int) {
        let all = CatFighter.Breed.allCases
        selectedBreedIdx = (selectedBreedIdx + delta + all.count) % all.count
        let b = all[selectedBreedIdx]
        previewCat = CatFighter(breed: b, startLeft: true)
        if screen == .title {
            p1 = CatFighter(breed: b, startLeft: true)
        }
        audio.playLaoWu(pitchMult: previewCat.pitchMult, power: 0.3)
    }

    private func setupMatch(stage: Int, gameMode: Mode) {
        self.stageIndex = stage
        self.mode = gameMode
        let p1Breed: CatFighter.Breed = (gameMode == .lanGuest) ? .cowCat : getSelectedBreed()
        self.p1 = CatFighter(breed: p1Breed, startLeft: true)
        let enemyBreed: CatFighter.Breed
        if gameMode == .lanHost {
            enemyBreed = .maodieOrange
        } else if gameMode == .lanGuest {
            enemyBreed = getSelectedBreed()
        } else if gameMode == .cardAi {
            let all = CatFighter.Breed.allCases
            enemyBreed = all[(selectedBreedIdx + 1 + Int.random(in: 0..<(all.count - 1))) % all.count]
        } else {
            enemyBreed = Self.stageEnemies[max(0, min(Self.stageEnemies.count - 1, stage))]
        }
        self.enemy = CatFighter(breed: enemyBreed, startLeft: false)
        clearEffectsAndTimers()
        if isCardMode {
            self.p1.x = 0.28; self.p1.y = 0.42
            self.enemy.x = 0.72; self.enemy.y = 0.42
            cardEngine.startMatch(localBreed: self.p1.breed, oppBreed: self.enemy.breed, isLan: gameMode != .cardAi, localStartsFirst: gameMode != .cardLanGuest)
        }
    }

    private func setupLanRoster(p1Breed: CatFighter.Breed, enemyBreed: CatFighter.Breed) {
        self.p1 = CatFighter(breed: p1Breed, startLeft: true)
        self.enemy = CatFighter(breed: enemyBreed, startLeft: false)
        clearEffectsAndTimers()
    }

    private func clearEffectsAndTimers() {
        waves.removeAll(); shocks.removeAll(); slashes.removeAll(); sparks.removeAll()
        cracks.removeAll(); bubbles.removeAll(); trucks.removeAll()
        p1SummonCd = 0; enemySummonCd = 0; p1HealCd = 0; enemyHealCd = 0; p1HealHot = 0; enemyHealHot = 0
        activePointers.removeAll()
        joyTouchId = nil; moveInputX = 0; moveInputY = 0
        remoteMoveX = 0; remoteMoveY = 0
        joyKnobX = joyBaseX; joyKnobY = joyBaseY
        aiController.reset()
        p1Combo = 0; p1ComboDmg = 0; p1ComboTimer = 0
        shakeTimer = 0; hitStopTimer = 0; slowMoTimer = 0
        ultCutinTimer = 0; ultFinishBannerTimer = 0; ultCutinCaster = nil
        zoomPunch = 0; superDim = 0
        impactFlashTimer = 0; speedlineTimer = 0
        cardUltBarrageTimer = 0; cardUltBarrageStep = 0
        cardPileOverlayOpen = false
        matchInputLockTimer = 0.30
        incomingPackets.removeAll()
    }

    func onHostResume() {
        running = true
        lastFrameTs = 0
        audio.onResume()
        if displayLink == nil {
            let link = CADisplayLink(target: self, selector: #selector(onFrame(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
    }

    func onHostPause() {
        running = false
        audio.onPause()
        displayLink?.invalidate()
        displayLink = nil
    }

    func onHostDestroy() {
        onHostPause()
        lan.shutdown()
        audio.release()
        renderer.release()
    }

    @objc private func onFrame(_ link: CADisplayLink) {
        let now = link.timestamp
        let dt: Float = (lastFrameTs == 0) ? 0.016 : Float(min(0.045, now - lastFrameTs))
        lastFrameTs = now

        fpsCounter += 1
        fpsAccum += dt
        if fpsAccum >= 0.5 {
            currentFps = Int(round(Float(fpsCounter) / fpsAccum))
            fpsCounter = 0
            fpsAccum = 0
        }

        if running {
            updateGame(dt: dt)
        }
        setNeedsDisplay()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastLayoutSize && bounds.width > 0 && bounds.height > 0 {
            lastLayoutSize = bounds.size
            updateLayoutRects(w: bounds.width, h: bounds.height)
        }
    }

    private func updateLayoutRects(w: CGFloat, h: CGFloat) {
        let ref = min(h, w * 0.54)
        let pad = h * 0.042
        let topH = h * 0.085
        btnBack = CGRect(x: pad, y: pad, width: h * 0.145, height: topH)
        btnMute = CGRect(x: w - pad - h * 0.135, y: pad, width: h * 0.135, height: topH)

        let trainW = h * 0.22
        btnDummyMode = CGRect(x: w * 0.5 - trainW - pad * 0.4, y: pad + h * 0.055, width: trainW, height: topH * 0.85)
        btnFullEnergy = CGRect(x: w * 0.5 + pad * 0.4, y: pad + h * 0.055, width: trainW, height: topH * 0.85)

        let dockW = w * 0.205
        let dockH = h * 0.138
        let dockGap = w * 0.018
        let dockY = h * 0.775
        let startX = w * 0.5 - (dockW * 4 + dockGap * 3) * 0.5
        btnArcade = CGRect(x: startX, y: dockY, width: dockW, height: dockH)
        btnLan = CGRect(x: startX + dockW + dockGap, y: dockY, width: dockW, height: dockH)
        btnCardBattle = CGRect(x: startX + (dockW + dockGap) * 2, y: dockY, width: dockW, height: dockH)
        btnTraining = CGRect(x: startX + (dockW + dockGap) * 3, y: dockY, width: dockW, height: dockH)

        let cardLobbyW = w * 0.28
        btnCardAi = CGRect(x: w * 0.5 - cardLobbyW - dockGap, y: h * 0.56, width: cardLobbyW, height: dockH * 1.15)
        btnCardLan = CGRect(x: w * 0.5 + dockGap, y: h * 0.56, width: cardLobbyW, height: dockH * 1.15)

        let lanDockW = w * 0.23
        let lanGap = w * 0.022
        let lanStartX = w * 0.5 - (lanDockW * 3 + lanGap * 2) * 0.5

        let pillW = min(w * 0.44, h * 0.85)
        let arrowW = h * 0.09
        let arrowH = h * 0.095
        btnPrevChar = CGRect(x: w * 0.5 - pillW * 0.5 - arrowW - pad * 0.35, y: h * 0.57, width: arrowW, height: arrowH)
        btnNextChar = CGRect(x: w * 0.5 + pillW * 0.5 + pad * 0.35, y: h * 0.57, width: arrowW, height: arrowH)

        let lY = h * 0.58
        btnLanHost = CGRect(x: lanStartX, y: lY, width: lanDockW, height: dockH)
        btnLanAutoJoin = CGRect(x: lanStartX + lanDockW + lanGap, y: lY, width: lanDockW, height: dockH)
        btnLanIpJoin = CGRect(x: lanStartX + (lanDockW + lanGap) * 2, y: lY, width: lanDockW, height: dockH)

        btnPrevCharLobby = CGRect(x: w * 0.16, y: h * 0.44, width: arrowW, height: arrowH * 0.85)
        btnNextCharLobby = CGRect(x: w * 0.84 - arrowW, y: h * 0.44, width: arrowW, height: arrowH * 0.85)

        btnActionPrimary = CGRect(x: w * 0.5 - dockW - pad * 0.5, y: h * 0.64, width: dockW, height: dockH)
        btnActionSecondary = CGRect(x: w * 0.5 + pad * 0.5, y: h * 0.64, width: dockW, height: dockH)

        joyRadius = ref * 0.145
        joyBaseX = pad + joyRadius * 1.15
        joyBaseY = h - pad - joyRadius * 1.05
        if joyTouchId == nil {
            joyKnobX = joyBaseX
            joyKnobY = joyBaseY
        }

        let rMain = ref * 0.102
        let cx0 = w - pad - rMain
        let cy0 = h - pad * 0.85 - rMain
        btnClaw = CGRect(x: cx0 - rMain, y: cy0 - rMain, width: rMain * 2, height: rMain * 2)

        let dist1 = ref * 0.255
        let r1 = ref * 0.066
        btnLaoWu = circleAtAngle(cx0: cx0, cy0: cy0, dist: dist1, angleDeg: 180, r: r1)
        btnSlam  = circleAtAngle(cx0: cx0, cy0: cy0, dist: dist1, angleDeg: 135, r: r1)
        btnUlt   = circleAtAngle(cx0: cx0, cy0: cy0, dist: dist1, angleDeg: 90, r: r1)

        let dist2 = ref * 0.435
        let r2 = ref * 0.056
        btnChew   = circleAtAngle(cx0: cx0, cy0: cy0, dist: dist2, angleDeg: 179, r: r2)
        btnSummon = circleAtAngle(cx0: cx0, cy0: cy0, dist: dist2, angleDeg: 162, r: r2)
        btnHiss   = circleAtAngle(cx0: cx0, cy0: cy0, dist: dist2, angleDeg: 140, r: r2)
        btnRoll   = circleAtAngle(cx0: cx0, cy0: cy0, dist: dist2, angleDeg: 118, r: r2)
        btnJump   = circleAtAngle(cx0: cx0, cy0: cy0, dist: dist2, angleDeg: 96, r: r2)
    }

    private func circleAtAngle(cx0: CGFloat, cy0: CGFloat, dist: CGFloat, angleDeg: CGFloat, r: CGFloat) -> CGRect {
        let rad = angleDeg * .pi / 180.0
        let cx = cx0 + cos(rad) * dist
        let cy = cy0 - sin(rad) * dist
        return CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
    }

    private func vibrate(heavy: Bool) {
        let gen = UIImpactFeedbackGenerator(style: heavy ? .heavy : .light)
        gen.impactOccurred()
    }

    private func processIncomingPackets(w: CGFloat, h: CGFloat, u: Float) {
        packetLock.lock()
        let batch = incomingPackets
        incomingPackets.removeAll()
        packetLock.unlock()
        for line in batch {
            handlePacketOnMainThread(line, w: w, h: h, u: u)
        }
    }

    private func updateGame(dt: Float) {
        let w = bounds.width, h = bounds.height
        guard w > 0, h > 0 else { return }
        let u = Float(h) * 0.160

        processIncomingPackets(w: w, h: h, u: u)
        audio.setBattleBgmActive(screen == .playing)

        if shakeTimer > 0 { shakeTimer = max(0, shakeTimer - dt) }
        if impactFlashTimer > 0 { impactFlashTimer = max(0, impactFlashTimer - dt) }
        if speedlineTimer > 0 { speedlineTimer = max(0, speedlineTimer - dt) }
        if matchInputLockTimer > 0 { matchInputLockTimer = max(0, matchInputLockTimer - dt) }
        zoomPunch *= pow(Float(0.004), dt)
        superDim *= pow(Float(0.08), dt)
        if ultFinishBannerTimer > 0 { ultFinishBannerTimer = max(0, ultFinishBannerTimer - dt) }

        if cardUltBarrageTimer > 0 {
            cardUltBarrageTimer = max(0, cardUltBarrageTimer - dt)
            let elapsed = 0.75 - cardUltBarrageTimer
            let step = min(5, Int(elapsed / 0.13) + 1)
            while cardUltBarrageStep < step {
                cardUltBarrageStep += 1
                let targ = cardUltByLocal ? enemy : p1
                let btx = CGFloat(targ.x) * w + CGFloat.random(in: -0.3...0.3) * CGFloat(u)
                let bty = CatRenderer.laneToScreenY(targ.y, h: h) - CGFloat(u) * 0.9 + CGFloat.random(in: -0.25...0.25) * CGFloat(u)
                slashes.append(CatRenderer.SlashEffect(x: btx, y: bty, angleDeg: Float((cardUltBarrageStep * 42) % 180 - 90), scale: 1.85,
                                                       color: cardUltBarrageStep % 2 == 0 ? HudRenderer.colAmber : HudRenderer.colCyan, facingRight: !cardUltByLocal))
                shocks.append(CatRenderer.Shockwave(x: btx, y: bty, maxRadius: CGFloat(u) * CGFloat(2.2 + Float(cardUltBarrageStep) * 0.35),
                                                    color: cardUltBarrageStep % 2 == 0 ? HudRenderer.colAmber : HudRenderer.colCyan))
                spawnSparks(x: btx, y: bty, count: 14, color: HudRenderer.colAmber, u: u)
                audio.playHitHeavy()
                shakeTimer = 0.16; shakeIntensity = u * 0.14
                if cardUltBarrageStep == 5 {
                    cracks.append(CatRenderer.GroundCrack(x: CGFloat(targ.x) * w, y: CatRenderer.laneToScreenY(targ.y, h: h), length: CGFloat(u) * 2.8))
                    impactFlashTimer = 0.20; impactFlashColor = 0xFFFFD84D
                }
            }
        }

        if ultCutinTimer > 0 {
            ultCutinTimer = max(0, ultCutinTimer - dt)
            return
        }
        if hitStopTimer > 0 {
            hitStopTimer = max(0, hitStopTimer - dt)
            return
        }

        var effDt = dt
        if slowMoTimer > 0 {
            slowMoTimer = max(0, slowMoTimer - dt)
            effDt *= 0.30
        }

        if screen != .playing {
            p1.update(dt: effDt, opponentX: enemy.x, opponentY: enemy.y)
            enemy.update(dt: effDt, opponentX: p1.x, opponentY: p1.y)
            updateEffects(dt: effDt, w: w, h: h, u: u, checkWaveHit: false)
            return
        }

        if p1SummonCd > 0 { p1SummonCd = max(0, p1SummonCd - effDt) }
        if enemySummonCd > 0 { enemySummonCd = max(0, enemySummonCd - effDt) }
        if p1HealCd > 0 { p1HealCd = max(0, p1HealCd - effDt) }
        if enemyHealCd > 0 { enemyHealCd = max(0, enemyHealCd - effDt) }
        if p1HealHot > 0 && p1.state != .retreat {
            p1HealHot = max(0, p1HealHot - effDt)
            p1.aura = min(p1.maxAura, p1.aura + effDt * 16 * p1.healMult)
        }
        if enemyHealHot > 0 && enemy.state != .retreat {
            enemyHealHot = max(0, enemyHealHot - effDt)
            enemy.aura = min(enemy.maxAura, enemy.aura + effDt * 16 * enemy.healMult)
        }
        if p1ComboTimer > 0 {
            p1ComboTimer -= effDt
            if p1ComboTimer <= 0 { p1Combo = 0; p1ComboDmg = 0 }
        }

        if isCardMode {
            cardEngine.update(effDt)
            p1.setMoveInput(0, 0)
            enemy.setMoveInput(0, 0)
            if p1.state == .idle {
                p1.x += (0.28 - p1.x) * min(1, effDt * 7)
                p1.y += (0.42 - p1.y) * min(1, effDt * 7)
            }
            if enemy.state == .idle {
                enemy.x += (0.72 - enemy.x) * min(1, effDt * 7)
                enemy.y += (0.42 - enemy.y) * min(1, effDt * 7)
            }
            p1.update(dt: effDt, opponentX: enemy.x, opponentY: enemy.y)
            enemy.update(dt: effDt, opponentX: p1.x, opponentY: p1.y)
            updateEffects(dt: effDt, w: w, h: h, u: u, checkWaveHit: false)
            return
        }

        if mode == .lanGuest {
            lanSyncTimer += effDt
            if lanSyncTimer >= 0.040 || abs(moveInputX - lastSentMoveX) > 0.05 || abs(moveInputY - lastSentMoveY) > 0.05 {
                lanSyncTimer = 0
                lastSentMoveX = moveInputX
                lastSentMoveY = moveInputY
                lan.send(String(format: "MV:%.2f,%.2f", locale: Self.posixLocale, moveInputX, moveInputY))
            }
            p1.update(dt: effDt, opponentX: enemy.x, opponentY: enemy.y)
            enemy.update(dt: effDt, opponentX: p1.x, opponentY: p1.y)
            updateEffects(dt: effDt, w: w, h: h, u: u, checkWaveHit: false)
            return
        }

        p1.setMoveInput(moveInputX, moveInputY)
        p1.update(dt: effDt, opponentX: enemy.x, opponentY: enemy.y)

        if mode == .arcade1P {
            aiController.updateArcadeAi(dt: effDt, stageIndex: stageIndex, w: Float(w), enemy: enemy, p1: p1, waves: waves, enemyHealCd: enemyHealCd, actions: self)
        } else if mode == .lanHost {
            enemy.setMoveInput(remoteMoveX, remoteMoveY)
        } else {
            aiController.updateTrainingDummy(dt: effDt, dummy: enemy, p1: p1, mode: dummyMode, actions: self)
        }
        enemy.update(dt: effDt, opponentX: p1.x, opponentY: p1.y)

        if p1.isGrounded && enemy.isGrounded && p1.state != .roll && enemy.state != .roll && p1.state != .ultimate && enemy.state != .ultimate {
            let dx = enemy.x - p1.x
            let dy = abs(enemy.y - p1.y)
            if abs(dx) < 0.095 && dy < 0.16 {
                let push = (0.095 - abs(dx)) * 0.5
                let sgn: Float = dx >= 0 ? 1 : -1
                p1.x = max(0.08, p1.x - sgn * push)
                enemy.x = min(0.92, enemy.x + sgn * push)
            }
        }

        resolveFighterAttacks(atk: p1, def: enemy, isP1Attacker: true, w: w, h: h, u: u)
        resolveFighterAttacks(atk: enemy, def: p1, isP1Attacker: false, w: w, h: h, u: u)
        updateEffects(dt: effDt, w: w, h: h, u: u, checkWaveHit: true)

        if mode == .lanHost && lan.isConnected {
            lanSyncTimer += effDt
            if lanSyncTimer >= 0.032 {
                lanSyncTimer = 0
                sendLanSnapshot()
            }
        }

        if mode == .arcade1P || mode == .lanHost {
            if enemy.state == .retreat && enemy.stateTimer > 0.65 {
                if mode == .lanHost {
                    lanP1Wins += 1
                    screen = .victory
                    resultHeadline = "房主\(p1.name) · 获胜（\(lanP1Wins) : \(lanP2Wins)）"
                    resultSubline = "好友的\(enemy.name)破防撤退了"
                    lan.send("END:P1:\(lanP1Wins),\(lanP2Wins)")
                } else if stageIndex < Self.stageEnemies.count - 1 {
                    screen = .stageClear
                    resultHeadline = "气势碾压 · 对面破防"
                    resultSubline = "\(enemy.name)连滚带爬撤退，准备迎战下一位霸主"
                } else {
                    screen = .victory
                    resultHeadline = "全宇宙最幽默生物登顶"
                    resultSubline = "你用《老吴掌谱》击退了护崽美洲狮"
                }
            } else if p1.state == .retreat && p1.stateTimer > 0.65 {
                if mode == .lanHost {
                    lanP2Wins += 1
                    screen = .defeat
                    resultHeadline = "好友\(enemy.name) · 获胜（\(lanP1Wins) : \(lanP2Wins)）"
                    resultSubline = "\(p1.name)缩回屋里：“这波底层代码卡了”"
                    lan.send("END:P2:\(lanP1Wins),\(lanP2Wins)")
                } else {
                    screen = .defeat
                    resultHeadline = "气势破防 · 战术撤退"
                    resultSubline = "善用 Y 轴错位躲「老吴」声波，或受击时点「哈气」替身脱身"
                }
            }
        }
    }

    private func sendLanSnapshot() {
        let s1 = String(format: "%.3f,%.3f,%.3f,%d,%d,%.3f,%.1f,%.1f,%.2f,%.1f,%.2f,%.2f,%.2f",
                        locale: Self.posixLocale,
                        p1.x, p1.y, p1.z, p1.facingRight ? 1 : 0, p1.state.rawValue, p1.stateTimer,
                        p1.aura, p1.codeEnergy, p1.chargeRatio, p1.superArmorTimer, p1.rollCooldown, p1.slamCooldown, p1.hissCooldown)
        let s2 = String(format: "%.3f,%.3f,%.3f,%d,%d,%.3f,%.1f,%.1f,%.2f,%.1f,%.2f,%.2f,%.2f",
                        locale: Self.posixLocale,
                        enemy.x, enemy.y, enemy.z, enemy.facingRight ? 1 : 0, enemy.state.rawValue, enemy.stateTimer,
                        enemy.aura, enemy.codeEnergy, enemy.chargeRatio, enemy.superArmorTimer, enemy.rollCooldown, enemy.slamCooldown, enemy.hissCooldown)
        let s3 = String(format: "%.2f,%.2f,%.2f,%.2f,%.2f,%.2f",
                        locale: Self.posixLocale,
                        p1SummonCd, enemySummonCd, p1HealCd, enemyHealCd, p1HealHot, enemyHealHot)
        lan.send("ST:\(s1)|\(s2)|\(s3)")
    }

    private func broadcastEvent(_ ev: String) {
        if mode == .lanHost && lan.isConnected {
            lan.send("EV:\(ev)")
        }
    }

    private func resolveFighterAttacks(atk: CatFighter, def: CatFighter, isP1Attacker: Bool, w: CGFloat, h: CGFloat, u: Float) {
        if def.state == .retreat || def.invulnTimer > 0 { return }

        let distX = abs(atk.x - def.x)
        let distY = abs(atk.y - def.y)
        let distZ = abs(atk.z - def.z)
        let dir: Float = atk.facingRight ? 1 : -1
        let facingTarget = (def.x - atk.x) * dir >= -0.05

        if !atk.hitDealtThisState && (atk.state == .melee1 || atk.state == .melee2 || atk.state == .melee3 || atk.state == .airSlash) {
            if atk.stateTimer >= 0.06 && distX < 0.19 && distY < 0.24 && distZ < 0.36 && facingTarget {
                atk.hitDealtThisState = true
                var heavy = (atk.state == .melee3)
                var dmg: Float = atk.state == .melee1 ? 7 : (atk.state == .melee2 ? 9 : (atk.state == .melee3 ? 15 : 10))
                dmg *= atk.meleeDmgMult
                if atk.critBuffTimer > 0 {
                    atk.critBuffTimer = 0
                    dmg *= 1.5
                    heavy = true
                    spawnBubble(x: def.x * Float(w), y: Float(CatRenderer.laneToScreenY(def.y, h: h)) - u * 1.9,
                                text: "绿影背刺暴击！", bg: HudRenderer.colEmerald, fg: 0xFF0E1720, scale: 1.04)
                }
                applyCombatHit(atk: atk, def: def, isP1Attacker: isP1Attacker, dmg: dmg,
                               knockVx: dir * (heavy ? 0.85 : 0.32), knockVz: heavy ? 0.65 : 0.12,
                               heavy: heavy, isSlash: true, w: w, h: h, u: u)
            }
        }

        if !atk.hitDealtThisState && atk.state == .slamImpact {
            atk.hitDealtThisState = true
            let footY = Float(CatRenderer.laneToScreenY(atk.y, h: h))
            let sx = atk.x * Float(w) + dir * u * 0.45
            let aoeMult = atk.slamAoeMult
            shocks.append(CatRenderer.Shockwave(x: sx, y: footY, maxRadius: u * 2.5 * aoeMult, color: HudRenderer.colAmber))
            cracks.append(CatRenderer.GroundCrack(x: sx, y: footY, width: u * 1.75 * aoeMult))
            audio.playGroundSlamImpact(power: atk.breed == .cougarBoss ? 1.0 : 0.8)
            triggerShake(duration: 0.24, intensity: u * 0.18)
            zoomPunch = 0.045
            vibrate(heavy: true)
            broadcastEvent(String(format: "SLAM_FX:%.3f:%.3f", locale: Self.posixLocale, atk.x, atk.y))

            if distX < 0.28 * aoeMult && distY < 0.44 * aoeMult && def.z < 0.34 {
                let dmg: Float = atk.breed == .cougarBoss ? 24 : 20
                applyCombatHit(atk: atk, def: def, isP1Attacker: isP1Attacker, dmg: dmg,
                               knockVx: dir * 0.92, knockVz: 0.72, heavy: true, isSlash: false, w: w, h: h, u: u)
            }
        }

        if atk.state == .ultimate {
            let expectedTicks = Int(atk.stateTimer / 0.16)
            if expectedTicks > atk.ultHitTicks && atk.ultHitTicks < 5 {
                atk.ultHitTicks = expectedTicks
                if distX < 0.28 && distY < 0.42 {
                    let finisher = (atk.ultHitTicks == 5)
                    applyCombatHit(atk: atk, def: def, isP1Attacker: isP1Attacker, dmg: finisher ? 16 : 7,
                                   knockVx: dir * (finisher ? 1.15 : 0.25), knockVz: finisher ? 0.85 : 0.18,
                                   heavy: finisher, isSlash: true, w: w, h: h, u: u)
                }
            }
        }
    }

    private func applyCombatHit(atk: CatFighter, def: CatFighter, isP1Attacker: Bool,
                                dmg: Float, knockVx: Float, knockVz: Float,
                                heavy: Bool, isSlash: Bool, w: CGFloat, h: CGFloat, u: Float) {
        let hx = def.x * Float(w)
        let footY = Float(CatRenderer.laneToScreenY(def.y, h: h))
        let hy = footY - def.z * u * 2.0 - u * 0.72

        if def.state == .hissGuard {
            if def.justGuardWindow {
                audio.playParry()
                hitStopTimer = 0.11
                triggerShake(duration: 0.22, intensity: u * 0.16)
                zoomPunch = 0.055
                vibrate(heavy: true)
                shocks.append(CatRenderer.Shockwave(x: hx, y: hy, maxRadius: u * 2.1, color: HudRenderer.colCyan))
                spawnSparks(x: hx, y: hy, count: 10, color: HudRenderer.colCyan, u: u)
                def.codeEnergy = min(def.maxCodeEnergy, def.codeEnergy + 9)
                let sgn: Float = knockVx >= 0 ? 1 : -1
                atk.takeHit(dmg: 14, knockVx: -sgn * 0.78, knockVz: 0.48, heavy: true)
                spawnBubble(x: hx, y: hy - u * 0.9, text: "精准弹反", bg: HudRenderer.colCyan, fg: 0xFF0E1720, scale: 1.02)
                broadcastEvent(String(format: "PARRY:%.3f:%.3f", locale: Self.posixLocale, def.x, def.y))
                if atk.aura <= 0 {
                    audio.playRetreat()
                    slowMoTimer = 0.65
                }
                return
            } else {
                def.takeHit(dmg: dmg * 0.30, knockVx: knockVx * 0.4, knockVz: 0, heavy: false)
                audio.playHitLight()
                spawnSparks(x: hx, y: hy, count: 4, color: HudRenderer.colCyan, u: u)
                return
            }
        }

        let finalDmg = def.z > 0.15 ? dmg * 1.15 : dmg
        let hadArmor = def.superArmorTimer > 0
        let bossRageTriggered = def.takeHit(dmg: finalDmg, knockVx: knockVx, knockVz: knockVz, heavy: heavy)
        if hadArmor {
            spawnBubble(x: hx, y: hy - u * 0.9, text: "霸体免疫", bg: 0xFFFFD166, fg: 0xFF111319, scale: 0.88)
        }
        if bossRageTriggered {
            shocks.append(CatRenderer.Shockwave(x: hx, y: footY, maxRadius: u * 2.8, color: HudRenderer.colVermilion))
            triggerShake(duration: 0.32, intensity: u * 0.20)
            spawnBubble(x: hx, y: hy - u * 1.2, text: "护崽狂暴 · 霸体觉醒！", bg: HudRenderer.colVermilion, fg: HudRenderer.colParchment, scale: 1.08)
        }
        atk.codeEnergy = min(atk.maxCodeEnergy, atk.codeEnergy + (heavy ? 4 : 2))

        if isP1Attacker {
            p1Combo += 1
            p1ComboDmg += finalDmg
            p1ComboTimer = 2.0
        }

        if isSlash {
            let ang: Float = atk.state == .melee3 ? -40 : Float.random(in: -20...20)
            slashes.append(CatRenderer.SlashEffect(x: hx, y: hy, angleDeg: ang, scale: heavy ? 1.25 : 0.90,
                                                   color: heavy ? HudRenderer.colAmber : HudRenderer.colParchment, facingRight: atk.facingRight))
        }

        spawnSparks(x: hx, y: hy, count: heavy ? 10 : 5, color: heavy ? HudRenderer.colAmber : HudRenderer.colParchment, u: u)
        if heavy {
            audio.playHitHeavy()
            hitStopTimer = 0.075
            triggerShake(duration: 0.20, intensity: u * 0.16)
            zoomPunch = 0.04
            vibrate(heavy: true)
            broadcastEvent(String(format: "HIT_H:%.3f:%.3f:%.3f:%d", locale: Self.posixLocale, def.x, def.y, def.z, atk.facingRight ? 1 : 0))
        } else {
            audio.playHitLight()
            hitStopTimer = 0.038
            triggerShake(duration: 0.10, intensity: u * 0.08)
            vibrate(heavy: false)
            broadcastEvent(String(format: "HIT_L:%.3f:%.3f:%.3f:%d", locale: Self.posixLocale, def.x, def.y, def.z, atk.facingRight ? 1 : 0))
        }

        if def.aura <= 0 {
            audio.playRetreat()
            hitStopTimer = 0.14
            slowMoTimer = 0.65
            zoomPunch = 0.08
            vibrate(heavy: true)
            if atk.state == .ultimate {
                ultFinishBannerTimer = 1.25
            }
        }
    }

    // MARK: - CatAiActions
    func onFireLaoWu(_ ai: CatFighter) { fireLaoWu(ai, w: bounds.width, h: bounds.height, u: Float(bounds.height) * 0.160) }
    func onSlam(_ ai: CatFighter) { doSlam(ai, w: bounds.width, h: bounds.height, u: Float(bounds.height) * 0.160) }
    func onHiss(_ ai: CatFighter) { doHiss(ai, w: bounds.width, h: bounds.height, u: Float(bounds.height) * 0.160) }
    func onUltimate(_ ai: CatFighter) { fireUltimate(ai, w: bounds.width, h: bounds.height, u: Float(bounds.height) * 0.160) }
    func onHeal(_ ai: CatFighter) { triggerHealSkill(ai, w: bounds.width, h: bounds.height, u: Float(bounds.height) * 0.160) }
    func onDash() { audio.playDash() }

    private func fireLaoWu(_ cat: CatFighter, w: CGFloat, h: CGFloat, u: Float) {
        let power = cat.releaseLaoWu()
        if power < 0 { return }
        spawnLaoWuWaveVisual(cat: cat, power: power, w: w, h: h, u: u)
        broadcastEvent(String(format: "LAOWU:%d:%.2f", locale: Self.posixLocale, cat === p1 ? 1 : 2, power))
    }

    private func spawnLaoWuWaveVisual(cat: CatFighter, power: Float, w: CGFloat, h: CGFloat, u: Float) {
        audio.playLaoWu(pitchMult: cat.pitchMult, power: power)
        let dir: Float = cat.facingRight ? 1 : -1
        let cx = cat.x * Float(w)
        let footY = Float(CatRenderer.laneToScreenY(cat.y, h: h))
        let cy = footY - cat.z * u * 2.0 - u * 0.82
        let label = power > 0.65 ? "老——吴——！！" : "老吴！"
        let col = cat === p1 ? HudRenderer.colAmber : HudRenderer.colVermilion
        let wave = CatRenderer.SonicWave(x: cx + dir * u * 0.72, laneY: cat.y, screenY: cy,
                                         vx: dir * Float(w) * (0.68 + 0.34 * power), power: power,
                                         fromLeft: cat === p1, color: col, label: label, piercing: power > 0.78)
        wave.radius *= cat.sonicScaleMult
        waves.append(wave)
        if power > 0.7 {
            triggerShake(duration: 0.12, intensity: u * 0.09)
            vibrate(heavy: false)
        }
    }

    private func doSlam(_ cat: CatFighter, w: CGFloat, h: CGFloat, u: Float) {
        if cat.triggerSlam() {
            audio.playSlamVoice(pitchMult: cat.pitchMult)
            broadcastEvent("SLAM_VO:\(cat === p1 ? 1 : 2)")
        }
    }

    private func doHiss(_ cat: CatFighter, w: CGFloat, h: CGFloat, u: Float) {
        let res = cat.triggerHiss()
        if res > 0 {
            audio.playHissVoice(pitchMult: cat.pitchMult)
            let footY = Float(CatRenderer.laneToScreenY(cat.y, h: h))
            if res == 2 {
                shocks.append(CatRenderer.Shockwave(x: cat.x * Float(w), y: footY, maxRadius: u * 1.8, color: HudRenderer.colCyan))
                spawnBubble(x: cat.x * Float(w), y: footY - cat.z * u * 2.0 - u * 1.85,
                            text: "替身哈气脱身！", bg: HudRenderer.colCyan, fg: 0xFF0E1720, scale: 1.0)
                vibrate(heavy: false)
            }
            broadcastEvent("HISS_VO:\(cat === p1 ? 1 : 2):\(res)")
        }
    }

    private func fireUltimate(_ cat: CatFighter, w: CGFloat, h: CGFloat, u: Float) {
        guard cat.triggerUltimate() else { return }
        audio.playUltimateVoice(pitchMult: cat.pitchMult)
        ultCutinCaster = cat
        ultCutinTimer = 0.62
        superDim = 1.0; zoomPunch = 0.07
        triggerShake(duration: 0.45, intensity: u * 0.16); vibrate(heavy: true)
        let footY = Float(CatRenderer.laneToScreenY(cat.y, h: h))
        spawnBubble(x: cat.x * Float(w), y: footY - u * 2.05, text: "底层代码觉醒 · 老吴连打", bg: HudRenderer.colAmber, fg: 0xFF111319, scale: 1.15)
        broadcastEvent("ULT:\(cat === p1 ? 1 : 2)")
    }

    private func summonDayunTruck(_ caster: CatFighter, w: CGFloat, h: CGFloat, u: Float) {
        let isP1 = (caster === p1)
        if isP1 {
            if p1SummonCd > 0 { return }
            p1SummonCd = 11.0
        } else {
            if enemySummonCd > 0 { return }
            enemySummonCd = 11.0
        }
        caster.superArmorTimer = 4.0
        spawnTruckVisual(fromLeft: caster.facingRight, laneY: caster.y, targetIsEnemy: isP1, w: w, h: h, u: u)
        broadcastEvent(String(format: "TRUCK:%d:%.3f:%d", locale: Self.posixLocale, caster.facingRight ? 1 : 0, caster.y, isP1 ? 1 : 0))
    }

    private func spawnTruckVisual(fromLeft: Bool, laneY: Float, targetIsEnemy: Bool, w: CGFloat, h: CGFloat, u: Float) {
        audio.playTruckHorn()
        let startX: Float = fromLeft ? -u * 2.2 : Float(w) + u * 2.2
        let vx: Float = (fromLeft ? 1 : -1) * Float(w) * 1.38
        trucks.append(CatRenderer.DayunTruck(startX: startX, laneY: laneY, vx: vx, fromLeft: fromLeft, targetIsEnemy: targetIsEnemy))
        triggerShake(duration: 0.32, intensity: u * 0.14)
        vibrate(heavy: true)
        let footY = Float(CatRenderer.laneToScreenY(laneY, h: h))
        spawnBubble(x: fromLeft ? Float(w) * 0.22 : Float(w) * 0.78, y: footY - u * 2.0,
                    text: "通灵·大运重卡！霸体 4 秒！", bg: HudRenderer.colAmber, fg: 0xFF111319, scale: 1.18)
    }

    private func triggerHealSkill(_ caster: CatFighter, w: CGFloat, h: CGFloat, u: Float) {
        if caster.state == .retreat || caster.state == .hitstun { return }
        let isP1 = (caster === p1)
        if isP1 {
            if p1HealCd > 0 { return }
            p1HealCd = 6.5; p1HealHot = 1.25
        } else {
            if enemyHealCd > 0 { return }
            enemyHealCd = 6.5; enemyHealHot = 1.25
        }
        let instantHeal = 22 * caster.healMult
        caster.aura = min(caster.maxAura, caster.aura + instantHeal)
        caster.codeEnergy = min(caster.maxCodeEnergy, caster.codeEnergy + 4)
        spawnHealVisual(caster: caster, healAmt: Int(round(instantHeal)), w: w, h: h, u: u)
        broadcastEvent("HEAL:\(isP1 ? 1 : 2)")
    }

    private func spawnHealVisual(caster: CatFighter, healAmt: Int, w: CGFloat, h: CGFloat, u: Float) {
        audio.playChewVoice(pitchMult: caster.pitchMult)
        let cx = caster.x * Float(w)
        let footY = Float(CatRenderer.laneToScreenY(caster.y, h: h))
        shocks.append(CatRenderer.Shockwave(x: cx, y: footY, maxRadius: u * 1.9, color: HudRenderer.colEmerald))
        spawnSparks(x: cx, y: footY - u * 0.7, count: 14, color: HudRenderer.colEmerald, u: u)
        spawnBubble(x: cx, y: footY - u * 1.9, text: "哦你个你个 +\(healAmt)", bg: HudRenderer.colEmerald, fg: 0xFF0B1912, scale: 1.02)
        vibrate(heavy: false)
    }

    private func updateEffects(dt: Float, w: CGFloat, h: CGFloat, u: Float, checkWaveHit: Bool) {
        for i in stride(from: waves.count - 1, through: 0, by: -1) {
            let wave = waves[i]
            wave.x += wave.vx * dt
            wave.radius += u * 0.65 * dt
            wave.alpha -= dt * 0.72

            if checkWaveHit && screen == .playing {
                let target = wave.fromLeft ? enemy! : p1!
                let attacker = wave.fromLeft ? p1! : enemy!
                let tx = target.x * Float(w)
                let dy = abs(wave.laneY - target.y)
                let hitRx = u * 0.82 * attacker.sonicScaleMult
                if target.invulnTimer <= 0 && abs(wave.x - tx) < hitRx && dy < 0.24 * attacker.sonicScaleMult && target.z < 0.42 {
                    let dmg = 7 + 13 * wave.power
                    let sgn: Float = wave.vx >= 0 ? 1 : -1
                    applyCombatHit(atk: attacker, def: target, isP1Attacker: wave.fromLeft, dmg: dmg,
                                   knockVx: sgn * (0.35 + 0.45 * wave.power),
                                   knockVz: wave.power > 0.65 ? 0.32 : 0.08,
                                   heavy: wave.power > 0.65, isSlash: false, w: w, h: h, u: u)
                    if !wave.piercing { waves.remove(at: i); continue }
                    else { wave.piercing = false }
                }
            }
            if wave.alpha <= 0 || wave.x < -120 || wave.x > Float(w) + 120 {
                waves.remove(at: i)
            }
        }

        for i in stride(from: trucks.count - 1, through: 0, by: -1) {
            let tr = trucks[i]
            if tr.sealTimer > 0 { tr.sealTimer = max(0, tr.sealTimer - dt) }
            tr.x += tr.vx * dt
            tr.wheelDeg += dt * 780
            if checkWaveHit && screen == .playing && !tr.hitDealt {
                let target = tr.targetIsEnemy ? enemy! : p1!
                let attacker = tr.targetIsEnemy ? p1! : enemy!
                let tx = target.x * Float(w)
                let dy = abs(tr.laneY - target.y)
                if target.invulnTimer <= 0 && abs(tr.x - tx) < u * 1.75 && dy < 0.45 && target.z < 0.65 {
                    tr.hitDealt = true
                    let sgn: Float = tr.vx >= 0 ? 1 : -1
                    applyCombatHit(atk: attacker, def: target, isP1Attacker: tr.targetIsEnemy, dmg: 32,
                                   knockVx: sgn * 1.35, knockVz: 1.05, heavy: true, isSlash: false, w: w, h: h, u: u)
                    let ty = Float(CatRenderer.laneToScreenY(target.y, h: h)) - u * 1.6
                    spawnBubble(x: tx, y: ty, text: "异世界传送启动！！", bg: HudRenderer.colVermilion, fg: HudRenderer.colParchment, scale: 1.15)
                }
            }
            if tr.x < -u * 4.5 || tr.x > Float(w) + u * 4.5 {
                trucks.remove(at: i)
            }
        }

        for i in stride(from: shocks.count - 1, through: 0, by: -1) {
            let s = shocks[i]
            s.radius += (s.maxRadius - s.radius) * min(1, dt * 10)
            s.alpha -= dt * 2.7
            if s.alpha <= 0 { shocks.remove(at: i) }
        }
        for i in stride(from: slashes.count - 1, through: 0, by: -1) {
            slashes[i].life += dt
            if slashes[i].life >= slashes[i].maxLife { slashes.remove(at: i) }
        }
        for i in stride(from: sparks.count - 1, through: 0, by: -1) {
            let sp = sparks[i]
            sp.life += dt; sp.x += sp.vx * dt; sp.y += sp.vy * dt; sp.vy += 900 * dt
            if sp.life >= sp.maxLife { sparks.remove(at: i) }
        }
        for i in stride(from: cracks.count - 1, through: 0, by: -1) {
            cracks[i].alpha -= dt * 0.25
            if cracks[i].alpha <= 0 { cracks.remove(at: i) }
        }
        for i in stride(from: bubbles.count - 1, through: 0, by: -1) {
            let b = bubbles[i]
            b.life += dt; b.y += b.vy * dt; b.vy *= pow(Float(0.18), dt)
            if b.life >= b.maxLife { bubbles.remove(at: i) }
        }
    }

    private func spawnSparks(x: Float, y: Float, count: Int, color: UInt32, u: Float) {
        if sparks.count > 28 { return }
        for _ in 0..<count {
            let ang = Float.random(in: 0..<(Float.pi * 2))
            let spd = u * Float.random(in: 2.5...8.3)
            sparks.append(CatRenderer.HitSpark(x: x, y: y, vx: cos(ang) * spd, vy: sin(ang) * spd - u * 1.2,
                                             size: u * Float.random(in: 0.036...0.068), color: color))
        }
    }

    private func spawnBubble(x: Float, y: Float, text: String, bg: UInt32, fg: UInt32, scale: Float) {
        if bubbles.count >= 3 { bubbles.removeFirst() }
        bubbles.append(CatRenderer.FloatingBubble(x: x, y: y, text: text, bgColor: bg, textColor: fg, scale: scale))
    }

    private func triggerShake(duration: Float, intensity: Float) {
        shakeTimer = max(shakeTimer, duration)
        shakeIntensity = max(shakeIntensity, intensity)
    }

    private func promptJoinIpDialog() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let vc = self.window?.rootViewController else { return }
            let alert = UIAlertController(title: "输入房主局域网 IP",
                                          message: "请让好友先点击「创建房间」，再输入其屏幕显示的 IP 地址：",
                                          preferredStyle: .alert)
            alert.addTextField { tf in
                tf.placeholder = "例如 192.168.1.105"
                tf.keyboardType = .decimalPad
            }
            alert.addAction(UIAlertAction(title: "连接", style: .default) { _ in
                let ip = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if !ip.isEmpty { self.lan.connectToIp(ip) }
            })
            alert.addAction(UIAlertAction(title: "取消", style: .cancel))
            vc.present(alert, animated: true)
        }
    }

    // MARK: - LanMatchManagerListener
    func onStatusChanged(_ status: String) {
        DispatchQueue.main.async { [weak self] in
            self?.lanStatusText = status
        }
    }

    func onConnected(isHost: Bool, peerIp: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.packetLock.lock()
            self.incomingPackets.removeAll()
            self.packetLock.unlock()

            self.lanP1Wins = 0
            self.lanP2Wins = 0
            if self.lanCardMode {
                self.setupMatch(stage: 0, gameMode: isHost ? .cardLanHost : .cardLanGuest)
                self.screen = .playing
                self.lanStatusText = "已连接卡牌对手: \(peerIp)"
                self.audio.playLaoWu(pitchMult: 1.03, power: 0.35)
                self.lan.send("CARD_PICK:\(self.selectedBreedIdx)")
                return
            }
            self.setupMatch(stage: 0, gameMode: isHost ? .lanHost : .lanGuest)
            self.screen = .playing
            self.lanStatusText = "已连接好友: \(peerIp)"
            self.audio.playLaoWu(pitchMult: 1.03, power: 0.35)
            if !isHost {
                self.lan.send("PICK:\(self.selectedBreedIdx)")
            } else {
                self.lan.send("ROSTER:\(self.p1.breed.rawValue),\(self.enemy.breed.rawValue)")
            }
        }
    }

    func onPacketReceived(_ line: String) {
        packetLock.lock()
        incomingPackets.append(line)
        packetLock.unlock()
    }

    func onDisconnected(_ reason: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.lanStatusText = reason
            if self.mode == .lanHost || self.mode == .lanGuest {
                self.screen = .lanLobby
                self.setupMatch(stage: 0, gameMode: .arcade1P)
            }
        }
    }

    private func handlePacketOnMainThread(_ line: String, w: CGFloat, h: CGFloat, u: Float) {
        if mode == .cardLanHost || mode == .cardLanGuest {
            if line.hasPrefix("CARD_PICK:") {
                if let idx = Int(line.dropFirst(10)) {
                    let all = CatFighter.Breed.allCases
                    let oppB = all[max(0, min(all.count - 1, idx))]
                    self.enemy = CatFighter(breed: oppB, startLeft: false)
                    self.p1.x = 0.28; self.p1.y = 0.42
                    self.enemy.x = 0.72; self.enemy.y = 0.42
                    cardEngine.startMatch(localBreed: self.p1.breed, oppBreed: self.enemy.breed, isLan: true, localStartsFirst: mode == .cardLanHost)
                }
            } else if line == "CARD_REMATCH" {
                setupMatch(stage: 0, gameMode: mode)
                screen = .playing
                lan.send("CARD_REMATCH_OK")
            } else if line == "CARD_REMATCH_OK" {
                setupMatch(stage: 0, gameMode: mode)
                screen = .playing
            } else {
                cardEngine.handleLanPacket(line)
            }
            return
        }
        if mode == .lanHost {
            if line.hasPrefix("MV:") {
                let xy = line.dropFirst(3).split(separator: ",")
                if xy.count >= 2, let mx = Float(xy[0]), let my = Float(xy[1]) {
                    remoteMoveX = mx; remoteMoveY = my
                }
            } else if line.hasPrefix("PICK:") {
                if let idx = Int(line.dropFirst(5)) {
                    let all = CatFighter.Breed.allCases
                    let b = all[max(0, min(all.count - 1, idx))]
                    setupLanRoster(p1Breed: p1.breed, enemyBreed: b)
                    lan.send("ROSTER:\(p1.breed.rawValue),\(enemy.breed.rawValue)")
                }
            } else if line == "ACT:JUMP" { enemy.triggerJump() }
            else if line == "ACT:ROLL" { if enemy.triggerRoll(dirX: remoteMoveX, dirY: remoteMoveY) { audio.playDash() } }
            else if line == "ACT:CLAW" { enemy.triggerMelee() }
            else if line == "ACT:LW_DOWN" { enemy.startChargeLaoWu() }
            else if line == "ACT:LW_UP" { fireLaoWu(enemy, w: w, h: h, u: u) }
            else if line == "ACT:SLAM" { doSlam(enemy, w: w, h: h, u: u) }
            else if line == "ACT:HISS" { doHiss(enemy, w: w, h: h, u: u) }
            else if line == "ACT:HEAL" { triggerHealSkill(enemy, w: w, h: h, u: u) }
            else if line == "ACT:ULT" { fireUltimate(enemy, w: w, h: h, u: u) }
            else if line == "ACT:SUMMON" { summonDayunTruck(enemy, w: w, h: h, u: u) }
            else if line == "REMATCH" {
                setupLanRoster(p1Breed: p1.breed, enemyBreed: enemy.breed)
                screen = .playing
                lan.send("REMATCH_OK")
            }
        } else if mode == .lanGuest {
            if line.hasPrefix("ROSTER:") {
                let p = line.dropFirst(7).split(separator: ",")
                if p.count >= 2, let i1 = Int(p[0]), let i2 = Int(p[1]) {
                    let all = CatFighter.Breed.allCases
                    let b1 = all[max(0, min(all.count - 1, i1))]
                    let b2 = all[max(0, min(all.count - 1, i2))]
                    setupLanRoster(p1Breed: b1, enemyBreed: b2)
                }
            } else if line.hasPrefix("ST:") {
                let parts = line.dropFirst(3).split(separator: "|", omittingEmptySubsequences: false)
                if parts.count >= 2 {
                    applySnapshot(p1, csv: String(parts[0]))
                    applySnapshot(enemy, csv: String(parts[1]))
                }
                if parts.count >= 3 {
                    applyGlobalCooldowns(String(parts[2]))
                }
            } else if line.hasPrefix("EV:") {
                handleGuestEvent(String(line.dropFirst(3)), w: w, h: h, u: u)
            } else if line.hasPrefix("END:P1") {
                parseLanScore(line)
                screen = .defeat
                resultHeadline = "房主\(p1.name) · 获胜（\(lanP1Wins) : \(lanP2Wins)）"
                resultSubline = "你的\(enemy.name)破防撤退了"
            } else if line.hasPrefix("END:P2") {
                parseLanScore(line)
                screen = .victory
                resultHeadline = "\(enemy.name) · 获胜（\(lanP1Wins) : \(lanP2Wins)）"
                resultSubline = "你把房主的\(p1.name)打回屋里了"
            } else if line == "REMATCH_OK" {
                setupLanRoster(p1Breed: p1.breed, enemyBreed: enemy.breed)
                screen = .playing
            }
        }
    }

    private func parseLanScore(_ line: String) {
        let p = line.split(separator: ":")
        if p.count >= 3 {
            let sc = p[2].split(separator: ",")
            if sc.count >= 2, let w1 = Int(sc[0]), let w2 = Int(sc[1]) {
                lanP1Wins = w1; lanP2Wins = w2
            }
        }
    }

    private func applySnapshot(_ cat: CatFighter, csv: String) {
        let p = csv.split(separator: ",")
        guard p.count >= 13 else { return }
        if let v = Float(p[0]) { cat.x = v }
        if let v = Float(p[1]) { cat.y = v }
        if let v = Float(p[2]) { cat.z = v }
        cat.facingRight = (p[3] == "1")
        if let ord = Int(p[4]), let st = CatFighter.State(rawValue: ord) { cat.state = st }
        if let v = Float(p[5]) { cat.stateTimer = v }
        if let v = Float(p[6]) { cat.aura = v }
        if let v = Float(p[7]) { cat.codeEnergy = v }
        if let v = Float(p[8]) { cat.chargeRatio = v }
        if let v = Float(p[9]) { cat.superArmorTimer = v }
        if let v = Float(p[10]) { cat.rollCooldown = v }
        if let v = Float(p[11]) { cat.slamCooldown = v }
        if let v = Float(p[12]) { cat.hissCooldown = v }
    }

    private func applyGlobalCooldowns(_ csv: String) {
        let p = csv.split(separator: ",")
        guard p.count >= 6 else { return }
        if let v = Float(p[0]) { p1SummonCd = v }
        if let v = Float(p[1]) { enemySummonCd = v }
        if let v = Float(p[2]) { p1HealCd = v }
        if let v = Float(p[3]) { enemyHealCd = v }
        if let v = Float(p[4]) { p1HealHot = v }
        if let v = Float(p[5]) { enemyHealHot = v }
    }

    private func handleGuestEvent(_ ev: String, w: CGFloat, h: CGFloat, u: Float) {
        let p = ev.split(separator: ":").map(String.init)
        guard let kind = p.first else { return }
        switch kind {
        case "LAOWU" where p.count >= 3:
            if let pow = Float(p[2]) {
                spawnLaoWuWaveVisual(cat: p[1] == "1" ? p1 : enemy, power: pow, w: w, h: h, u: u)
            }
        case "SLAM_VO" where p.count >= 2:
            let c: CatFighter = (p[1] == "1") ? p1 : enemy
            audio.playSlamVoice(pitchMult: c.pitchMult)
            spawnBubble(x: c.x * Float(w), y: Float(CatRenderer.laneToScreenY(c.y, h: h)) - u * 1.85,
                        text: "老吴撼地掌", bg: HudRenderer.colVermilion, fg: HudRenderer.colParchment, scale: 0.94)
        case "SLAM_FX" where p.count >= 3:
            if let xVal = Float(p[1]), let yVal = Float(p[2]) {
                let fx = xVal * Float(w)
                let fy = Float(CatRenderer.laneToScreenY(yVal, h: h))
                shocks.append(CatRenderer.Shockwave(x: fx, y: fy, maxRadius: u * 2.5, color: HudRenderer.colAmber))
                cracks.append(CatRenderer.GroundCrack(x: fx, y: fy, width: u * 1.75))
                audio.playGroundSlamImpact(power: 0.85)
                triggerShake(duration: 0.24, intensity: u * 0.18); zoomPunch = 0.045; vibrate(heavy: true)
            }
        case "HISS_VO" where p.count >= 2:
            let c: CatFighter = (p[1] == "1") ? p1 : enemy
            let isSub = p.count >= 3 && p[2] == "2"
            audio.playHissVoice(pitchMult: c.pitchMult)
            let fy = Float(CatRenderer.laneToScreenY(c.y, h: h))
            if isSub { shocks.append(CatRenderer.Shockwave(x: c.x * Float(w), y: fy, maxRadius: u * 1.8, color: HudRenderer.colCyan)) }
            spawnBubble(x: c.x * Float(w), y: fy - u * 1.85, text: isSub ? "替身哈气脱身！" : "哈——！", bg: HudRenderer.colCyan, fg: 0xFF0E1720, scale: 0.94)
        case "HEAL" where p.count >= 2:
            let c: CatFighter = (p[1] == "1") ? p1 : enemy
            spawnHealVisual(caster: c, healAmt: Int(round(22 * c.healMult)), w: w, h: h, u: u)
        case "PARRY" where p.count >= 3:
            if let xVal = Float(p[1]), let yVal = Float(p[2]) {
                let px = xVal * Float(w)
                let py = Float(CatRenderer.laneToScreenY(yVal, h: h)) - u * 0.72
                audio.playParry(); hitStopTimer = 0.10; triggerShake(duration: 0.22, intensity: u * 0.16); vibrate(heavy: true)
                shocks.append(CatRenderer.Shockwave(x: px, y: py, maxRadius: u * 2.1, color: HudRenderer.colCyan))
                spawnSparks(x: px, y: py, count: 16, color: HudRenderer.colCyan, u: u)
                spawnBubble(x: px, y: py - u * 1.0, text: "精准弹反", bg: HudRenderer.colCyan, fg: 0xFF0E1720, scale: 1.08)
            }
        case "HIT_H", "HIT_L":
            guard p.count >= 5, let xVal = Float(p[1]), let yVal = Float(p[2]), let zVal = Float(p[3]) else { break }
            let heavy = (kind == "HIT_H")
            let hx = xVal * Float(w)
            let hy = Float(CatRenderer.laneToScreenY(yVal, h: h)) - zVal * u * 2.0 - u * 0.72
            slashes.append(CatRenderer.SlashEffect(x: hx, y: hy, angleDeg: 0, scale: heavy ? 1.3 : 0.95,
                                                   color: heavy ? HudRenderer.colAmber : HudRenderer.colParchment, facingRight: p[4] == "1"))
            spawnSparks(x: hx, y: hy, count: heavy ? 16 : 9, color: heavy ? HudRenderer.colAmber : HudRenderer.colParchment, u: u)
            if heavy { audio.playHitHeavy(); hitStopTimer = 0.07; triggerShake(duration: 0.18, intensity: u * 0.15); vibrate(heavy: true) }
            else { audio.playHitLight(); hitStopTimer = 0.035; vibrate(heavy: false) }
        case "TRUCK" where p.count >= 3:
            if let ly = Float(p[2]) {
                spawnTruckVisual(fromLeft: p[1] == "1", laneY: ly, targetIsEnemy: p.count >= 4 && p[3] == "1", w: w, h: h, u: u)
            }
        case "ULT" where p.count >= 2:
            let c: CatFighter = (p[1] == "1") ? p1 : enemy
            audio.playUltimateVoice(pitchMult: c.pitchMult)
            ultCutinCaster = c; ultCutinTimer = 0.62
            superDim = 1.0; triggerShake(duration: 0.4, intensity: u * 0.16)
            spawnBubble(x: c.x * Float(w), y: Float(CatRenderer.laneToScreenY(c.y, h: h)) - u * 2.05,
                        text: "底层代码觉醒 · 老吴连打", bg: HudRenderer.colAmber, fg: 0xFF111319, scale: 1.15)
        default: break
        }
    }

    // MARK: - Touch Handling
    private func hitCircle(_ r: CGRect, pt: CGPoint) -> Bool {
        let dx = pt.x - r.midX
        let dy = pt.y - r.midY
        let rad = max(r.width, r.height) * 0.59
        return dx * dx + dy * dy <= rad * rad
    }

    private func updateJoystick(pt: CGPoint) {
        var dx = pt.x - joyBaseX
        var dy = pt.y - joyBaseY
        let dist = hypot(dx, dy)
        if dist > joyRadius {
            dx = (dx / dist) * joyRadius
            dy = (dy / dist) * joyRadius
        }
        joyKnobX = joyBaseX + dx
        joyKnobY = joyBaseY + dy
        moveInputX = Float(dx / joyRadius)
        moveInputY = Float(dy / joyRadius)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let w = bounds.width, h = bounds.height
        let u = Float(h) * 0.160

        for touch in touches {
            let pid = ObjectIdentifier(touch)
            let pt = touch.location(in: self)

            if btnMute.contains(pt) { audio.toggleMute(); continue }

            if screen == .title {
                if btnPrevChar.contains(pt) { cycleBreed(-1) }
                else if btnNextChar.contains(pt) { cycleBreed(1) }
                else if btnArcade.contains(pt) {
                    setupMatch(stage: 0, gameMode: .arcade1P); screen = .playing
                    audio.playLaoWu(pitchMult: p1.pitchMult, power: 0.35)
                } else if btnLan.contains(pt) {
                    lanCardMode = false
                    hud.lanCardModeTitle = false
                    lan.stop()
                    lanStatusText = "本机 IP · \(LanMatchManager.getLocalIpv4()) · 同 Wi-Fi 或热点即可直连"
                    screen = .lanLobby
                } else if btnCardBattle.contains(pt) {
                    screen = .cardLobby
                } else if btnTraining.contains(pt) {
                    setupMatch(stage: 0, gameMode: .training); screen = .playing
                    audio.playLaoWu(pitchMult: p1.pitchMult, power: 0.35)
                }
                continue
            }

            if screen == .cardLobby {
                if btnBack.contains(pt) { screen = .title }
                else if btnPrevCharLobby.contains(pt) { cycleBreed(-1) }
                else if btnNextCharLobby.contains(pt) { cycleBreed(1) }
                else if btnCardAi.contains(pt) {
                    setupMatch(stage: 0, gameMode: .cardAi); screen = .playing
                    audio.playLaoWu(pitchMult: p1.pitchMult, power: 0.35)
                } else if btnCardLan.contains(pt) {
                    lanCardMode = true
                    hud.lanCardModeTitle = true
                    lan.stop()
                    lanStatusText = "本机 IP · \(LanMatchManager.getLocalIpv4()) · 同 Wi-Fi 或热点即可卡牌对战"
                    screen = .lanLobby
                }
                continue
            }

            if screen == .lanLobby {
                if btnBack.contains(pt) { lan.stop(); screen = .title }
                else if btnPrevCharLobby.contains(pt) { cycleBreed(-1) }
                else if btnNextCharLobby.contains(pt) { cycleBreed(1) }
                else if btnLanHost.contains(pt) { lan.startHosting() }
                else if btnLanAutoJoin.contains(pt) { lan.startAutoJoin() }
                else if btnLanIpJoin.contains(pt) { promptJoinIpDialog() }
                continue
            }

            if screen != .playing {
                if btnActionPrimary.contains(pt) {
                    if mode == .lanHost { setupLanRoster(p1Breed: p1.breed, enemyBreed: enemy.breed); screen = .playing; lan.send("REMATCH_OK") }
                    else if mode == .lanGuest { lan.send("REMATCH") }
                    else if mode == .cardLanHost || mode == .cardLanGuest {
                        setupMatch(stage: 0, gameMode: mode); screen = .playing; lan.send("CARD_REMATCH")
                    }
                    else if screen == .stageClear { setupMatch(stage: stageIndex + 1, gameMode: .arcade1P); screen = .playing }
                    else { setupMatch(stage: screen == .defeat ? stageIndex : 0, gameMode: mode); screen = .playing }
                } else if btnActionSecondary.contains(pt) {
                    lan.stop(); setupMatch(stage: 0, gameMode: .arcade1P); screen = .title
                }
                continue
            }

            if btnBack.contains(pt) {
                lan.stop(); setupMatch(stage: 0, gameMode: .arcade1P); screen = .title
                continue
            }

            if matchInputLockTimer > 0 {
                continue
            }

            if isCardMode {
                if cardEngine.draftActive {
                    for di in 0..<min(3, cardEngine.draftChoices.count) {
                        if cardHud.getDraftCardRect(idx: di, w: w, h: h).contains(pt) {
                            if cardEngine.pickDraftChoice(di) {
                                audio.playParry()
                                spawnSparks(x: w * 0.5, y: h * 0.5, count: 22, color: HudRenderer.colAmber, u: u)
                            }
                            break
                        }
                    }
                    continue
                }
                if cardPileOverlayOpen {
                    cardPileOverlayOpen = false
                    audio.playDash()
                    continue
                }
                if cardHud.getPileRect(w: w, h: h).contains(pt) {
                    cardPileOverlayOpen = true
                    audio.playDash()
                    continue
                }
                if cardHud.getEndTurnRect(w: w, h: h).contains(pt) {
                    cardEngine.endLocalTurn()
                    continue
                }
                let hitIdx = cardHud.hitTestCard(x: pt.x, y: pt.y, w: w, h: h, handSize: cardEngine.local.hand.count, selectedIdx: cardEngine.selectedHandIdx)
                if hitIdx >= 0 {
                    if cardEngine.selectedHandIdx == hitIdx {
                        cardEngine.tryPlayLocalCard(hitIdx)
                    } else {
                        cardEngine.selectedHandIdx = hitIdx
                        audio.playDash()
                    }
                } else {
                    cardEngine.selectedHandIdx = -1
                }
                continue
            }

            if mode == .training {
                if btnDummyMode.contains(pt) {
                    let modes = CatAiController.DummyMode.allCases
                    dummyMode = modes[(dummyMode.rawValue + 1) % modes.count]
                    continue
                }
                if btnFullEnergy.contains(pt) {
                    p1.codeEnergy = p1.maxCodeEnergy
                    p1.rollCooldown = 0; p1.slamCooldown = 0; p1.hissCooldown = 0
                    p1SummonCd = 0; p1HealCd = 0
                    continue
                }
            }

            let isGuest = (mode == .lanGuest)
            let controlled: CatFighter = isGuest ? enemy : p1

            if hitCircle(btnSummon, pt: pt) {
                if isGuest { lan.send("ACT:SUMMON") } else { summonDayunTruck(p1, w: w, h: h, u: u) }
            } else if hitCircle(btnChew, pt: pt) {
                if isGuest { lan.send("ACT:HEAL") } else { triggerHealSkill(p1, w: w, h: h, u: u) }
            } else if pt.x < w * 0.36 && pt.y > h * 0.36 && joyTouchId == nil {
                joyTouchId = pid
                updateJoystick(pt: pt)
            } else if hitCircle(btnRoll, pt: pt) {
                if isGuest { lan.send("ACT:ROLL") }
                else if p1.triggerRoll(dirX: moveInputX, dirY: moveInputY) { audio.playDash(); vibrate(heavy: false) }
            } else if hitCircle(btnJump, pt: pt) {
                if isGuest { lan.send("ACT:JUMP") } else if p1.triggerJump() { vibrate(heavy: false) }
            } else if hitCircle(btnClaw, pt: pt) {
                if isGuest { lan.send("ACT:CLAW") } else { p1.triggerMelee() }
            } else if hitCircle(btnLaoWu, pt: pt) {
                activePointers[pid] = "LAOWU"
                if isGuest { lan.send("ACT:LW_DOWN") } else { p1.startChargeLaoWu() }
            } else if hitCircle(btnSlam, pt: pt) {
                if isGuest { lan.send("ACT:SLAM") } else { doSlam(p1, w: w, h: h, u: u) }
            } else if hitCircle(btnHiss, pt: pt) {
                if isGuest { lan.send("ACT:HISS") } else { doHiss(p1, w: w, h: h, u: u) }
            } else if controlled.codeEnergy >= controlled.maxCodeEnergy && hitCircle(btnUlt, pt: pt) {
                if isGuest { lan.send("ACT:ULT") } else { fireUltimate(p1, w: w, h: h, u: u) }
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if ObjectIdentifier(touch) == joyTouchId {
                updateJoystick(pt: touch.location(in: self))
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouchesFinished(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouchesFinished(touches)
    }

    private func handleTouchesFinished(_ touches: Set<UITouch>) {
        let w = bounds.width, h = bounds.height
        let u = Float(h) * 0.160
        let isGuest = (mode == .lanGuest)
        for touch in touches {
            let pid = ObjectIdentifier(touch)
            if pid == joyTouchId {
                joyTouchId = nil
                moveInputX = 0; moveInputY = 0
                joyKnobX = joyBaseX; joyKnobY = joyBaseY
            }
            if activePointers.removeValue(forKey: pid) == "LAOWU" {
                if isGuest { lan.send("ACT:LW_UP") }
                else { fireLaoWu(p1, w: w, h: h, u: u) }
            }
        }
    }

    // MARK: - Rendering
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let w = bounds.width, h = bounds.height
        guard w > 0, h > 0 else { return }

        let u = h * 0.160
        let sx = shakeTimer > 0 ? CGFloat.random(in: -1...1) * CGFloat(shakeIntensity) : 0
        let sy = shakeTimer > 0 ? CGFloat.random(in: -1...1) * CGFloat(shakeIntensity) : 0

        c.setFillColor(cgColor(0xFF111319))
        c.fill(bounds)

        c.saveGState()
        if zoomPunch > 0.002 {
            let s = CGFloat(1 + zoomPunch)
            c.translateBy(x: w * 0.5, y: h * 0.55)
            c.scaleBy(x: s, y: s)
            c.translateBy(x: -w * 0.5, y: -h * 0.55)
        }
        c.translateBy(x: sx, y: sy)

        renderer.drawStageBackground(c, w: w, h: h, stageIndex: stageIndex, superDim: superDim)
        renderer.drawGroundCracks(c, cracks: cracks)

        let showBadges = (screen == .playing)
        let p1IsMe = (mode != .lanGuest)
        let p1Label = p1IsMe ? "我方" : "对手"
        let enemyLabel = !p1IsMe ? "我方" : (stageIndex == Self.stageEnemies.count - 1 && mode == .arcade1P ? "BOSS" : "敌方")
        if p1.y <= enemy.y {
            renderer.drawCat(c, cat: p1, w: w, h: h, baseU: u, showBadge: showBadges, isFriendly: p1IsMe, badgeLabel: p1Label)
            renderer.drawCat(c, cat: enemy, w: w, h: h, baseU: u, showBadge: showBadges, isFriendly: !p1IsMe, badgeLabel: enemyLabel)
        } else {
            renderer.drawCat(c, cat: enemy, w: w, h: h, baseU: u, showBadge: showBadges, isFriendly: !p1IsMe, badgeLabel: enemyLabel)
            renderer.drawCat(c, cat: p1, w: w, h: h, baseU: u, showBadge: showBadges, isFriendly: p1IsMe, badgeLabel: p1Label)
        }

        renderer.drawDayunTrucks(c, trucks: trucks, w: w, h: h, baseU: u)
        renderer.drawEffects(c, waves: waves, shocks: shocks, slashes: slashes, sparks: sparks, bubbles: bubbles, u: u)
        c.restoreGState()

        if speedlineTimer > 0 {
            let alpha = CGFloat(min(1.0, speedlineTimer / 0.28))
            c.setStrokeColor(cgColor((UInt32(alpha * 145) << 24) | 0x00FFF4D6))
            c.setLineWidth(max(2, h * 0.004))
            let cx = w * 0.5, cy = h * 0.45
            let rIn = min(w, h) * 0.36, rOut = max(w, h) * 0.82
            for i in 0..<24 {
                let a = CGFloat(i) * (.pi * 2.0 / 24.0) + CGFloat(speedlineTimer) * 2.5
                c.beginPath()
                c.move(to: CGPoint(x: cx + cos(a) * rIn, y: cy + sin(a) * rIn))
                c.addLine(to: CGPoint(x: cx + cos(a) * rOut, y: cy + sin(a) * rOut))
                c.strokePath()
            }
        }
        if impactFlashTimer > 0 {
            let a = UInt32(min(1.0, impactFlashTimer / 0.12) * 90)
            c.setFillColor(cgColor((a << 24) | (impactFlashColor & 0x00FFFFFF)))
            c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        }

        if screen == .title {
            hud.drawTitleOverlay(c, w: w, h: h, fps: currentFps, btnArcade: btnArcade, btnLan: btnLan, btnTraining: btnTraining, btnCardBattle: btnCardBattle,
                                 btnPrevChar: btnPrevChar, btnNextChar: btnNextChar, selectedCat: previewCat)
        } else if screen == .lanLobby {
            hud.drawLanLobbyOverlay(c, w: w, h: h, lanStatusText: lanStatusText, btnBack: btnBack, btnLanHost: btnLanHost,
                                    btnLanAutoJoin: btnLanAutoJoin, btnLanIpJoin: btnLanIpJoin,
                                    btnPrevChar: btnPrevCharLobby, btnNextChar: btnNextCharLobby, selectedCat: previewCat)
        } else if screen == .cardLobby {
            hud.drawCardLobbyOverlay(c, w: w, h: h, btnBack: btnBack, btnCardAi: btnCardAi, btnCardLan: btnCardLan,
                                     btnPrevChar: btnPrevCharLobby, btnNextChar: btnNextCharLobby, selectedCat: previewCat)
        } else {
            if isCardMode {
                cardHud.draw(c, w: w, h: h, eng: cardEngine, p1: p1, opp: enemy, btnBack: btnBack, btnMute: btnMute, muted: audio.isMuted())
                if cardEngine.draftActive {
                    cardHud.drawDraftOverlay(c, w: w, h: h, eng: cardEngine)
                } else if cardPileOverlayOpen {
                    cardHud.drawPileOverlay(c, w: w, h: h, eng: cardEngine)
                }
            } else {
                drawCombatHud(c, w: w, h: h)
            }
            if ultCutinTimer > 0, let caster = ultCutinCaster {
                let progress = 1.0 - (ultCutinTimer / 0.82)
                hud.drawUltimateCutin(c, w: w, h: h, progress: progress, caster: caster, renderer: renderer)
            }
            if ultFinishBannerTimer > 0 {
                hud.drawUltFinishBanner(c, w: w, h: h, timer: ultFinishBannerTimer)
            }
            if screen != .playing {
                hud.drawResultOverlay(c, w: w, h: h, isDefeat: screen == .defeat, isStageClear: screen == .stageClear,
                                      headline: resultHeadline, subline: resultSubline, btnPrimary: btnActionPrimary, btnSecondary: btnActionSecondary)
            }
        }

        hud.drawMinimalChip(c, r: btnMute, label: audio.isMuted ? "静音" : "音效",
                            bg: HudRenderer.colSurface, fg: audio.isMuted ? HudRenderer.colVermilion : HudRenderer.colParchment, textSize: h * 0.029)
    }

    private func drawCombatHud(_ c: CGContext, w: CGFloat, h: CGFloat) {
        let pad = h * 0.042
        let barW = w * 0.30
        let barH = h * 0.028
        let isLan = (mode == .lanHost || mode == .lanGuest)

        hud.drawMinimalChip(c, r: btnBack, label: "← 返回", bg: HudRenderer.colSurface, fg: HudRenderer.colParchment, textSize: h * 0.029)
        hud.drawAuraInstrument(c, cat: p1, x: btnBack.maxX + pad * 0.6, y: pad, w: barW, barH: barH, leftAlign: true, isMeBar: mode != .lanGuest, isLan: isLan, h: h)
        hud.drawAuraInstrument(c, cat: enemy, x: btnMute.minX - pad * 0.6 - barW, y: pad, w: barW, barH: barH, leftAlign: false, isMeBar: mode == .lanGuest, isLan: isLan, h: h)

        let topLabel = mode == .training ? "TRAINING · \(currentFps) FPS"
            : (isLan ? "P2P · 比分 \(lanP1Wins):\(lanP2Wins) · \(currentFps) FPS" : "\(Self.stageNames[stageIndex]) · \(currentFps) FPS")
        hud.drawTopLabel(c, label: topLabel, w: w, pad: pad, h: h)

        if mode == .training {
            hud.drawTrainingToolbar(c, h: h, btnDummyMode: btnDummyMode, btnFullEnergy: btnFullEnergy, dummyModeLabel: dummyMode.label)
        }
        if p1Combo >= 2 && mode != .lanGuest {
            hud.drawComboReadout(c, combo: p1Combo, totalDmg: p1ComboDmg, pad: pad, h: h)
        }

        let me: CatFighter = (mode == .lanGuest) ? enemy : p1
        hud.drawVirtualJoystick(c, joyBaseX: joyBaseX, joyBaseY: joyBaseY, joyRadius: joyRadius, joyKnobX: joyKnobX, joyKnobY: joyKnobY, active: joyTouchId != nil)

        let mySumCd = (mode == .lanGuest) ? enemySummonCd : p1SummonCd
        hud.drawCircleKey(c, r: btnClaw, iconId: HudRenderer.iconClaw, label: "爪击", accent: HudRenderer.colAmber, cdRatio: 0, filled: true)
        let charging = (me.state == .laowuCharge)
        hud.drawCircleKey(c, r: btnLaoWu, iconId: HudRenderer.iconLaoWu, label: charging ? "\(Int(me.chargeRatio * 100))%" : "老吴", accent: HudRenderer.colAmber, cdRatio: 0, filled: charging)
        hud.drawCircleKey(c, r: btnSlam, iconId: HudRenderer.iconSlam, label: me.isGrounded ? "撼地" : "空砸", accent: HudRenderer.colVermilion, cdRatio: me.slamCooldown / 1.05, filled: false)
        let ultReady = me.codeEnergy >= me.maxCodeEnergy
        let ultRemain = 1.0 - max(0, min(1, me.codeEnergy / me.maxCodeEnergy))
        hud.drawCircleKey(c, r: btnUlt, iconId: HudRenderer.iconUlt, label: ultReady ? "觉醒" : "\(Int(me.codeEnergy))%", accent: HudRenderer.colAmber, cdRatio: ultReady ? 0 : ultRemain, filled: ultReady)

        let myHealCd = (mode == .lanGuest) ? enemyHealCd : p1HealCd
        let myHealHot = (mode == .lanGuest) ? enemyHealHot : p1HealHot
        hud.drawCircleKey(c, r: btnChew, iconId: HudRenderer.iconHeal, label: myHealHot > 0 ? "回血中" : "回血", accent: HudRenderer.colEmerald, cdRatio: myHealCd / 6.5, filled: myHealHot > 0)
        hud.drawCircleKey(c, r: btnSummon, iconId: HudRenderer.iconTruck, label: "大运", accent: HudRenderer.colAmber, cdRatio: mySumCd / 11.0, filled: false)
        let hissReadySub = (me.state == .hitstun && me.codeEnergy >= 35)
        hud.drawCircleKey(c, r: btnHiss, iconId: HudRenderer.iconHiss, label: hissReadySub ? "替身" : "哈气", accent: HudRenderer.colCyan, cdRatio: me.hissCooldown / 0.85, filled: hissReadySub)
        hud.drawCircleKey(c, r: btnRoll, iconId: HudRenderer.iconRoll, label: "翻滚", accent: HudRenderer.colCyan, cdRatio: me.rollCooldown / me.rollCdMax, filled: false)
        hud.drawCircleKey(c, r: btnJump, iconId: HudRenderer.iconJump, label: "跳跃", accent: HudRenderer.colParchment, cdRatio: 0, filled: false)
    }
}
