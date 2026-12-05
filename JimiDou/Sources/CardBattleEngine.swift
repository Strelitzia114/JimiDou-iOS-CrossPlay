import Foundation

enum FieldEvent: String {
    case none = "🏠 客厅日常：无特殊场地效果"
    case catnipStorm = "🌿 猫薄荷狂欢：全员暴击率 +30%"
    case midnightZoomies = "🌙 深夜跑酷：每回合首张牌 0 费"
    case furFrenzy = "💢 炸毛时刻：所有攻击伤害 +40%"
    case teaserWand = "🪶 逗猫棒诱惑：回合开始多抽 1 牌"
}

final class CardSideState {
    var breed: CatFighter.Breed = .cowCat
    var hp: Float = 220
    var trailHp: Float = 220
    var maxHp: Float = 220
    var hpFlashTimer: Float = 0
    var hpDeltaText: String = ""
    var hpDeltaTimer: Float = 0
    var shield: Float = 0
    var energy: Float = 20
    var mana: Int = 4
    var maxMana: Int = 4
    var weakTurns: Int = 0
    var bleedStacks: Int = 0
    var vulnTurns: Int = 0
    var thornArmor: Int = 0
    var stunned: Bool = false
    var permAtkBonus: Int = 0
    var permShieldBonus: Int = 0
    var desperationUsed: Bool = false
    var firstCardPlayedThisTurn: Bool = false
    var substituteActive: Bool = false
    var attackCombo: Int = 0
    var critDrawUsedThisTurn: Bool = false
    var lastCardIdThisTurn: CardId? = nil
    var drawPile: [CardDef] = []
    var hand: [CardDef] = []
    var discardPile: [CardDef] = []

    func initSide(_ b: CatFighter.Breed) {
        breed = b
        switch b {
        case .cowCat: maxHp = 220; maxMana = 4; shield = 0; energy = 30
        case .tabbyCat: maxHp = 240; maxMana = 4; shield = 0; energy = 20
        case .blackCat: maxHp = 210; maxMana = 5; shield = 0; energy = 25
        case .calicoCat: maxHp = 260; maxMana = 4; shield = 0; energy = 20
        case .maodieOrange: maxHp = 300; maxMana = 4; shield = 10; energy = 20
        case .cougarBoss: maxHp = 280; maxMana = 4; shield = 0; energy = 25
        }
        hp = maxHp
        trailHp = maxHp
        hpFlashTimer = 0
        hpDeltaText = ""
        hpDeltaTimer = 0
        mana = maxMana
        weakTurns = 0
        bleedStacks = 0
        vulnTurns = 0
        thornArmor = 0
        stunned = false
        permAtkBonus = 0
        permShieldBonus = 0
        desperationUsed = false
        firstCardPlayedThisTurn = false
        substituteActive = false
        attackCombo = 0
        critDrawUsedThisTurn = false
        lastCardIdThisTurn = nil
        drawPile = CardDef.buildStarterDeck(b)
        hand.removeAll()
        discardPile.removeAll()
    }

    func updateVisualTimers(_ dt: Float) {
        if hpFlashTimer > 0 { hpFlashTimer = max(0, hpFlashTimer - dt) }
        if hpDeltaTimer > 0 { hpDeltaTimer = max(0, hpDeltaTimer - dt) }
        if trailHp > hp {
            trailHp = max(hp, trailHp - max(12, (trailHp - hp) * 4.5) * dt)
        } else {
            trailHp = hp
        }
    }

    func drawCards(_ count: Int) {
        for _ in 0..<count {
            if hand.count >= 6 { break }
            if drawPile.isEmpty {
                if discardPile.isEmpty { break }
                drawPile = discardPile
                discardPile.removeAll()
                drawPile.shuffle()
            }
            if let c = drawPile.popLast() {
                hand.append(c)
            }
        }
    }
}

protocol CardBattleListener: AnyObject {
    func onCardAnim(byLocal: Bool, card: CardDef, isCrit: Bool, dmgToTarget: Int, shieldGain: Int, healGain: Int, subTriggered: Bool, counterDmg: Int, comboName: String?)
    func onCardToast(_ msg: String)
    func onSendLanCardPacket(_ packet: String)
    func onCardMatchOver(localWon: Bool)
}

final class CardBattleEngine {
    let local = CardSideState()
    let opp = CardSideState()
    weak var listener: CardBattleListener?

    var lanMode: Bool = false
    var isLocalTurn: Bool = true
    var turnNumber: Int = 1
    var selectedHandIdx: Int = -1

    var lastPlayedCard: CardDef? = nil
    var lastPlayedByLocal: Bool = true
    var lastPlayedTimer: Float = 0

    var toastMsg: String = ""
    var toastTimer: Float = 0

    var aiIntentText: String = "⚔️ 蓄势待发"
    var oppBreakThreshold: Int = 0
    var oppTurnDmgTaken: Int = 0

    var fieldEvent: FieldEvent = .none

    var localBubble: String = ""
    var localBubbleTimer: Float = 0
    var oppBubble: String = ""
    var oppBubbleTimer: Float = 0

    var draftActive: Bool = false
    var draftChoices: [DraftChoice] = []

    private var aiThinkTimer: Float = 0
    private var matchEnded: Bool = false

    func startMatch(localBreed: CatFighter.Breed, oppBreed: CatFighter.Breed, isLan: Bool, localStartsFirst: Bool) {
        lanMode = isLan
        matchEnded = false
        turnNumber = 1
        selectedHandIdx = -1
        lastPlayedCard = nil
        lastPlayedTimer = 0
        toastTimer = 0
        fieldEvent = .none
        oppBreakThreshold = 0
        oppTurnDmgTaken = 0
        localBubble = ""
        localBubbleTimer = 0
        oppBubble = ""
        oppBubbleTimer = 0
        draftActive = false
        draftChoices.removeAll()

        local.initSide(localBreed)
        opp.initSide(oppBreed)

        local.drawCards(localBreed == .blackCat ? 6 : 4)
        opp.drawCards(oppBreed == .blackCat ? 6 : 4)

        isLocalTurn = localStartsFirst
        if isLocalTurn {
            local.mana = local.maxMana
        } else {
            opp.mana = opp.maxMana
            aiThinkTimer = 0.85
        }
        computeAiIntent()
    }

    func update(_ dt: Float) {
        if lastPlayedTimer > 0 { lastPlayedTimer = max(0, lastPlayedTimer - dt) }
        if toastTimer > 0 { toastTimer = max(0, toastTimer - dt) }
        if localBubbleTimer > 0 { localBubbleTimer = max(0, localBubbleTimer - dt) }
        if oppBubbleTimer > 0 { oppBubbleTimer = max(0, oppBubbleTimer - dt) }
        local.updateVisualTimers(dt)
        opp.updateVisualTimers(dt)
        if matchEnded { return }

        if !lanMode && !isLocalTurn {
            aiThinkTimer -= dt
            if aiThinkTimer <= 0 {
                stepAiTurn()
            }
        }
    }

    private func showToast(_ msg: String) {
        toastMsg = msg
        toastTimer = 1.4
        listener?.onCardToast(msg)
    }

    private func sayBubble(_ isLocal: Bool, _ msg: String, _ dur: Float) {
        if isLocal {
            localBubble = msg
            localBubbleTimer = dur
        } else {
            oppBubble = msg
            oppBubbleTimer = dur
        }
    }

    func getEffectiveCost(_ actor: CardSideState, _ card: CardDef) -> Int {
        if fieldEvent == .midnightZoomies && !actor.firstCardPlayedThisTurn {
            return 0
        }
        return card.cost
    }

    func canAfford(_ actor: CardSideState, _ card: CardDef) -> Bool {
        if actor.mana < getEffectiveCost(actor, card) { return false }
        if card.id == .catGodUlt && actor.energy < 80 { return false }
        return true
    }

    func pickDraftChoice(_ idx: Int) -> Bool {
        guard draftActive, idx >= 0, idx < draftChoices.count else { return false }
        let ch = draftChoices[idx]
        if let cid = ch.cardId {
            let added = CardDef.of(cid)
            if local.hand.count < 6 {
                local.hand.append(added)
            } else {
                local.drawPile.append(added)
                local.drawPile.shuffle()
            }
            showToast("🎒 获得新牌【\(added.name)】！")
            sayBubble(true, "嘿嘿，新玩具到手！", 2.0)
        } else if ch.buffType == 1 {
            local.permAtkBonus += 4
            showToast("⚡ 磨爪进化：所有攻击永久 +4 伤害！")
            sayBubble(true, "爪子更锋利了喵！", 2.0)
        } else if ch.buffType == 2 {
            local.permShieldBonus += 4
            showToast("🛡️ 厚实猫毛：所有护盾永久 +4！")
            sayBubble(true, "毛茸茸无敌防御！", 2.0)
        } else if ch.buffType == 3 {
            local.hp = min(local.maxHp, local.hp + 35)
            local.trailHp = max(local.trailHp, local.hp)
            local.hpFlashTimer = 0.28
            local.hpDeltaText = "+35"
            local.hpDeltaTimer = 1.15
            local.energy = min(100, local.energy + 25)
            showToast("🐟 小鱼干补给：+35体力 +25能量！")
            sayBubble(true, "真香！状态拉满！", 2.0)
        }
        draftActive = false
        draftChoices.removeAll()
        return true
    }

    func isComboReady(_ card: CardDef) -> Bool {
        guard isLocalTurn, let prev = local.lastCardIdThisTurn else { return false }
        let prevMelee = prev == .clawCombo || prev == .sigCowAmbush || prev == .sigTabbyRush || prev == .bleedClaw || prev == .frenzyPaws
        if prevMelee && (card.id == .screenKick || card.id == .vulnPounce) { return true }
        if (prev == .hissGuard && card.id == .perfectSub) || (prev == .perfectSub && card.id == .hissGuard) || (prev == .thornFur && card.id == .hissGuard) { return true }
        if (prev == .laowuShout || prev == .catnipCharge) && (card.id == .earthSlam || card.id == .sigOrangeWeight) { return true }
        return false
    }

    func getComboGuideHint() -> String {
        if isLocalTurn, let prev = local.lastCardIdThisTurn {
            let prevMelee = prev == .clawCombo || prev == .sigCowAmbush || prev == .sigTabbyRush || prev == .bleedClaw || prev == .frenzyPaws
            if prevMelee { return "⚡ 连携就绪：下张出【纱窗飞踢 / 破甲飞扑】触发 连爪飞踢(+10暴伤)！" }
            if prev == .hissGuard { return "⚡ 连携就绪：下张出【完美替身】触发 铁壁替身(+10盾+12能量)！" }
            if prev == .perfectSub || prev == .thornFur { return "⚡ 连携就绪：下张出【哈气警戒】触发 铁壁替身(+10盾+12能量)！" }
            if prev == .laowuShout || prev == .catnipCharge { return "⚡ 连携就绪：下张出【撼地掌 / 橘座压顶】触发 声波震地(+12暴伤)！" }
        }
        return "连携秘籍：连爪→飞踢(+10伤) ｜ 哈气↔替身(+10盾) ｜ 怒吼/猫条→撼地(+12伤)"
    }

    @discardableResult
    func tryPlayLocalCard(_ handIdx: Int) -> Bool {
        if matchEnded || !isLocalTurn || draftActive { return false }
        if handIdx < 0 || handIdx >= local.hand.count { return false }
        let card = local.hand[handIdx]
        let effCost = getEffectiveCost(local, card)
        if local.mana < effCost {
            showToast("猫粮不足（需要 \(effCost) 点）")
            return false
        }
        if card.id == .catGodUlt && local.energy < 80 {
            showToast("能量不足 80，无法释放奥义！")
            return false
        }
        local.hand.remove(at: handIdx)
        local.discardPile.append(card)
        selectedHandIdx = -1
        executeCard(byLocal: true, actor: local, target: opp, card: card)
        return true
    }

    func endLocalTurn() {
        if matchEnded || !isLocalTurn || draftActive { return }
        selectedHandIdx = -1
        isLocalTurn = false
        if local.weakTurns > 0 { local.weakTurns -= 1 }
        if local.vulnTurns > 0 { local.vulnTurns -= 1 }
        local.attackCombo = 0

        startSideTurn(opp, isLocalSide: false)
        if matchEnded { return }
        if lanMode {
            listener?.onSendLanCardPacket("CARD_ENDTURN")
        } else {
            aiThinkTimer = opp.stunned ? 0.90 : 0.80
        }
    }

    private func startSideTurn(_ s: CardSideState, isLocalSide: Bool) {
        s.mana = s.maxMana
        s.firstCardPlayedThisTurn = false
        if s.breed == .maodieOrange {
            s.shield = s.shield * 0.65 + 8
        } else {
            s.shield = s.shield * 0.35
        }
        s.thornArmor = s.thornArmor / 2

        if s.bleedStacks > 0 {
            let bleedDmg = s.bleedStacks * 2
            s.bleedStacks = s.bleedStacks / 2
            s.hp = max(0, s.hp - Float(bleedDmg))
            s.hpFlashTimer = 0.25
            s.hpDeltaText = "🩸-\(bleedDmg)"
            s.hpDeltaTimer = 1.15
            sayBubble(isLocalSide, isLocalSide ? "嘶...流血掉了\(bleedDmg)血！" : "流血好痛喵！(-\(bleedDmg))", 1.8)
            checkMatchOver()
            if matchEnded { return }
        }

        if s.breed == .cougarBoss && s.hp <= s.maxHp * 0.60 {
            s.energy = min(100, s.energy + 15)
        }
        s.attackCombo = 0
        s.critDrawUsedThisTurn = false
        s.lastCardIdThisTurn = nil

        if isLocalSide {
            oppTurnDmgTaken = 0
            if turnNumber >= 2 && turnNumber % 2 == 0 {
                let events: [FieldEvent] = [.catnipStorm, .midnightZoomies, .furFrenzy, .teaserWand]
                fieldEvent = events.randomElement() ?? .catnipStorm
                showToast(fieldEvent.rawValue)
                sayBubble(true, "场地变化了！注意看提示！", 2.1)
            } else if turnNumber >= 3 && turnNumber % 2 == 1 {
                draftChoices = CardDef.buildDraftChoices(local.breed)
                draftActive = true
            }
        }

        let drawCount = 4 + (fieldEvent == .teaserWand ? 1 : 0)
        s.drawCards(drawCount)
    }

    private func stepAiTurn() {
        if opp.stunned {
            opp.stunned = false
            showToast("💫 敌方被破招眩晕，跳过本回合！")
            sayBubble(false, "头好晕...动不了了喵...", 2.2)
            if opp.weakTurns > 0 { opp.weakTurns -= 1 }
            if opp.vulnTurns > 0 { opp.vulnTurns -= 1 }
            opp.attackCombo = 0
            turnNumber += 1
            isLocalTurn = true
            startSideTurn(local, isLocalSide: true)
            computeAiIntent()
            return
        }
        var bestIdx = -1
        var bestScore = -1
        for i in 0..<opp.hand.count {
            let c = opp.hand[i]
            if !canAfford(opp, c) { continue }
            let s = scoreAiCard(c)
            if s > bestScore {
                bestScore = s
                bestIdx = i
            }
        }
        if bestIdx >= 0 {
            let card = opp.hand.remove(at: bestIdx)
            opp.discardPile.append(card)
            executeCard(byLocal: false, actor: opp, target: local, card: card)
            if !matchEnded {
                aiThinkTimer = 0.85
            }
        } else {
            if opp.weakTurns > 0 { opp.weakTurns -= 1 }
            if opp.vulnTurns > 0 { opp.vulnTurns -= 1 }
            opp.attackCombo = 0
            turnNumber += 1
            isLocalTurn = true
            startSideTurn(local, isLocalSide: true)
            computeAiIntent()
        }
    }

    private func scoreAiCard(_ c: CardDef) -> Int {
        if c.id == .catGodUlt { return 100 }
        if c.id == .catnipCharge { return 90 }
        if c.id == .agileRoll { return 80 }
        if c.id == .lickHeal && opp.hp < opp.maxHp * 0.7 { return 75 }
        if c.type == .defense && opp.shield < 10 { return 60 }
        if c.type == .attack { return 50 + c.cost * 8 }
        return 35
    }

    private func computeAiIntent() {
        if lanMode {
            oppBreakThreshold = 0
            aiIntentText = "🎮 等待对手出牌"
            return
        }
        var atkCount = 0
        var defCount = 0
        for c in opp.hand {
            if c.type == .attack || c.type == .ultimate { atkCount += 1 }
            else if c.type == .defense { defCount += 1 }
        }
        oppTurnDmgTaken = 0
        if opp.energy >= 80 {
            oppBreakThreshold = 20
            aiIntentText = "🔥 蓄满能量·20伤破招!"
        } else if atkCount >= 2 {
            oppBreakThreshold = 18
            aiIntentText = "⚔️ 蓄力猛攻(18伤破招)"
        } else if defCount >= 2 {
            oppBreakThreshold = 0
            aiIntentText = "🛡️ 准备防守反击"
        } else {
            oppBreakThreshold = 0
            aiIntentText = "🐾 伺机而动"
        }
    }

    private func executeCard(byLocal: Bool, actor: CardSideState, target: CardSideState, card: CardDef) {
        let effCost = getEffectiveCost(actor, card)
        actor.mana = max(0, actor.mana - effCost)
        actor.firstCardPlayedThisTurn = true
        lastPlayedCard = card
        lastPlayedByLocal = byLocal
        lastPlayedTimer = 1.6

        var rawDmg: Float = 0
        var shieldGain = 0
        var healGain = 0
        var energyGain = 6
        var addBleed = 0
        var addVuln = 0
        var selfDmg = 0
        var breakHalfShield = false
        var applyWeak = false
        var isCrit = false

        switch card.id {
        case .clawCombo:
            rawDmg = 12 + (actor.attackCombo > 0 ? 6 : 0)
        case .screenKick:
            rawDmg = 20
        case .earthSlam:
            rawDmg = 26 + (actor.breed == .cougarBoss ? 8 : 0)
            applyWeak = true
        case .laowuShout:
            rawDmg = 16 + (actor.breed == .cougarBoss ? 8 : 0)
            energyGain += 18
        case .hissGuard:
            shieldGain = 16 + (actor.breed == .blackCat ? 5 : 0)
        case .perfectSub:
            shieldGain = 10 + (actor.breed == .blackCat ? 5 : 0)
            actor.substituteActive = true
        case .agileRoll:
            shieldGain = 6 + (actor.breed == .blackCat ? 5 : 0)
            actor.drawCards(1)
        case .lickHeal:
            healGain = 24
            actor.weakTurns = 0
        case .catnipCharge:
            actor.mana += 2
            energyGain += 15
        case .focusGaze:
            actor.drawCards(2)
        case .catGodUlt:
            rawDmg = 44 + max(0, actor.energy - 80) * 0.4
            actor.energy = 0
            energyGain = 0
            sayBubble(byLocal, "猫神降临！全员跪下喵！！", 2.2)
        case .sigCowAmbush:
            rawDmg = 16
            if Float.random(in: 0..<1) < 0.55 { rawDmg *= 1.6; isCrit = true }
        case .sigTabbyRush:
            rawDmg = 24
            actor.attackCombo += 1
            energyGain += 10
        case .sigBlackShadow:
            shieldGain = 14 + (actor.breed == .blackCat ? 5 : 0)
            actor.drawCards(2)
            energyGain += 12
        case .sigCalicoBargain:
            let stolen = min(14, target.shield)
            target.shield -= stolen
            shieldGain = Int(round(stolen))
            healGain = 14
        case .sigOrangeWeight:
            rawDmg = actor.shield + 18
        case .sigCougarRoar:
            rawDmg = 26 + (actor.hp <= actor.maxHp * 0.55 ? 14 : 0)
        case .bleedClaw:
            rawDmg = 8
            addBleed = 4
        case .vulnPounce:
            rawDmg = 10
            addVuln = 2
        case .thornFur:
            shieldGain = 10 + (actor.breed == .blackCat ? 5 : 0)
            actor.thornArmor += 8
        case .frenzyPaws:
            let hits = Int.random(in: 3...6)
            var sum = 0
            for _ in 0..<hits { sum += Int.random(in: 4...7) }
            rawDmg = Float(sum)
            if Float.random(in: 0..<1) < 0.25 {
                selfDmg = 6
                sayBubble(byLocal, "哎呀打太嗨咬到尾巴了！", 2.0)
            } else {
                sayBubble(byLocal, "木大木大木大！连打\(hits)拳！", 2.0)
            }
        case .allInGamble:
            selfDmg = 10
            actor.mana += 3
            actor.drawCards(3)
            sayBubble(byLocal, "拼了！小鱼干全押！！", 2.0)
        }

        if rawDmg > 0 {
            rawDmg += Float(actor.permAtkBonus)
            actor.attackCombo += 1
            if actor.breed == .tabbyCat && actor.attackCombo % 2 == 0 {
                rawDmg += 10
                energyGain += 8
            }
            if actor.breed == .cougarBoss && actor.hp <= actor.maxHp * 0.60 {
                rawDmg *= 1.35
            }
            let critChance: Float = (actor.breed == .cowCat ? 0.35 : 0) + (fieldEvent == .catnipStorm ? 0.30 : 0)
            if !isCrit && critChance > 0 && Float.random(in: 0..<1) < critChance {
                rawDmg *= 1.6
                isCrit = true
            }
            if isCrit && actor.breed == .cowCat && !actor.critDrawUsedThisTurn {
                actor.critDrawUsedThisTurn = true
                actor.drawCards(1)
            }
            if fieldEvent == .furFrenzy {
                rawDmg *= 1.40
            }
            if actor.weakTurns > 0 {
                rawDmg *= 0.60
            }
            if target.vulnTurns > 0 {
                rawDmg *= 1.50
            }
        }

        if shieldGain > 0 {
            shieldGain += actor.permShieldBonus
        }

        if actor.breed == .calicoCat {
            shieldGain = Int(round(Float(shieldGain) * 1.35))
            healGain = Int(round(Float(healGain) * 1.35))
            if healGain > 0 {
                rawDmg += Float(Int(round(Float(healGain) * 0.5)))
            }
        }

        var comboTriggered: String? = nil
        if let prev = actor.lastCardIdThisTurn {
            let prevMelee = prev == .clawCombo || prev == .sigCowAmbush || prev == .sigTabbyRush || prev == .bleedClaw || prev == .frenzyPaws
            if prevMelee && (card.id == .screenKick || card.id == .vulnPounce) {
                rawDmg += 10
                isCrit = true
                comboTriggered = "组合技·连爪飞踢 (+10伤)!"
            } else if (prev == .hissGuard && card.id == .perfectSub) || (prev == .perfectSub && card.id == .hissGuard) || (prev == .thornFur && card.id == .hissGuard) {
                shieldGain += 10
                energyGain += 12
                comboTriggered = "组合技·铁壁替身 (+10盾 +12能量)!"
            } else if (prev == .laowuShout || prev == .catnipCharge) && (card.id == .earthSlam || card.id == .sigOrangeWeight) {
                rawDmg += 12
                isCrit = true
                comboTriggered = "组合技·声波震地 (+12伤)!"
            }
        }
        actor.lastCardIdThisTurn = card.id
        if let cName = comboTriggered {
            showToast(cName)
            sayBubble(byLocal, "二连击！丝滑连招喵！", 1.9)
        } else if isCrit && card.id != .catGodUlt {
            sayBubble(byLocal, "暴击！小猫咪也是很凶的！", 1.7)
        }

        if selfDmg > 0 {
            applyDamageToSide(actor, selfDmg)
        }

        actor.shield += Float(shieldGain)
        if shieldGain > 0 && healGain == 0 {
            actor.hpFlashTimer = 0.20
            actor.hpDeltaText = "🛡+\(shieldGain)"
            actor.hpDeltaTimer = 1.0
        }
        if healGain > 0 {
            actor.hp = min(actor.maxHp, actor.hp + Float(healGain))
            actor.trailHp = max(actor.trailHp, actor.hp)
            actor.hpFlashTimer = 0.26
            actor.hpDeltaText = "+\(healGain)"
            actor.hpDeltaTimer = 1.1
        }
        if energyGain > 0 {
            actor.energy = min(100, actor.energy + Float(energyGain))
        }

        var finalDmg = Int(round(rawDmg))
        var subTriggered = false
        var counterDmg = 0

        if finalDmg > 0 {
            if card.id == .screenKick {
                target.shield *= 0.5
                breakHalfShield = true
            }
            if !lanMode {
                if target.substituteActive {
                    target.substituteActive = false
                    subTriggered = true
                    finalDmg = max(1, Int(round(Float(finalDmg) * 0.30)))
                    counterDmg = 12
                }
                if target.thornArmor > 0 {
                    counterDmg += target.thornArmor
                }
                applyDamageToSide(target, finalDmg)
                if addBleed > 0 { target.bleedStacks += addBleed }
                if addVuln > 0 { target.vulnTurns += addVuln }
                if applyWeak { target.weakTurns = max(target.weakTurns, 1) }
                if counterDmg > 0 {
                    applyDamageToSide(actor, counterDmg)
                }
                if byLocal && oppBreakThreshold > 0 && !opp.stunned {
                    oppTurnDmgTaken += finalDmg
                    if oppTurnDmgTaken >= oppBreakThreshold {
                        opp.stunned = true
                        oppBreakThreshold = 0
                        aiIntentText = "💫 破招眩晕·跳过回合!"
                        showToast("💥 破招打断！敌方眩晕 1 回合！")
                        sayBubble(true, "抓到破绽！破招拿下！", 2.1)
                        sayBubble(false, "呜哇！蓄力被打断了！", 2.1)
                    }
                }
            } else if byLocal {
                if applyWeak { target.weakTurns = max(target.weakTurns, 1) }
                if addBleed > 0 { target.bleedStacks += addBleed }
                if addVuln > 0 { target.vulnTurns += addVuln }
                applyDamageToSide(target, finalDmg)
                let pkt = "CARD_PLAY:\(card.id.rawValue),\(finalDmg),\(shieldGain),\(healGain),\(Int(round(actor.energy))),\(isCrit ? 1 : 0),\(applyWeak ? 1 : 0),\(breakHalfShield ? 1 : 0)"
                listener?.onSendLanCardPacket(pkt)
            }
        } else if lanMode && byLocal {
            let pkt = "CARD_PLAY:\(card.id.rawValue),0,\(shieldGain),\(healGain),\(Int(round(actor.energy))),0,0,0"
            listener?.onSendLanCardPacket(pkt)
        }

        if finalDmg >= 20 && !opp.stunned {
            sayBubble(!byLocal, "好痛！！要炸毛了喵！", 1.8)
        }
        checkDesperation(target, isLocalSide: !byLocal)
        checkDesperation(actor, isLocalSide: byLocal)

        listener?.onCardAnim(byLocal: byLocal, card: card, isCrit: isCrit, dmgToTarget: finalDmg, shieldGain: shieldGain, healGain: healGain, subTriggered: subTriggered, counterDmg: counterDmg, comboName: comboTriggered)
        checkMatchOver()
    }

    private func checkDesperation(_ s: CardSideState, isLocalSide: Bool) {
        if s.hp > 0 && s.hp <= s.maxHp * 0.30 && !s.desperationUsed {
            s.desperationUsed = true
            s.mana += 1
            s.energy = min(100, s.energy + 15)
            s.drawCards(2)
            showToast("\(isLocalSide ? "我方" : "敌方")触发【绝境哈气】！抽2牌+1费+15能量！")
            sayBubble(isLocalSide, "哈——！！别小看残血哈基米！", 2.4)
        }
    }

    private func applyDamageToSide(_ target: CardSideState, _ dmg: Int) {
        if dmg <= 0 { return }
        let absorbed = min(target.shield, Float(dmg))
        target.shield -= absorbed
        let remain = Float(dmg) - absorbed
        target.hp = max(0, target.hp - remain)
        target.hpFlashTimer = 0.30
        target.hpDeltaText = remain >= 1 ? "-\(Int(round(remain)))" : "🛡-\(Int(round(absorbed)))"
        target.hpDeltaTimer = 1.15
        target.energy = min(100, target.energy + min(12, remain * 0.35))
    }

    func handleLanPacket(_ line: String) {
        if matchEnded { return }
        if line.hasPrefix("CARD_PLAY:") {
            let parts = String(line.dropFirst(10)).split(separator: ",").map { String($0) }
            guard parts.count >= 8, let cid = CardId(rawValue: parts[0]) else { return }
            var dmg = Int(parts[1]) ?? 0
            let shieldGain = Int(parts[2]) ?? 0
            let healGain = Int(parts[3]) ?? 0
            let oppEnergy = Float(Int(parts[4]) ?? 0)
            let isCrit = (Int(parts[5]) ?? 0) == 1
            let applyWeak = (Int(parts[6]) ?? 0) == 1
            let breakHalf = (Int(parts[7]) ?? 0) == 1

            let card = CardDef.of(cid)
            opp.shield += Float(shieldGain)
            if healGain > 0 {
                opp.hp = min(opp.maxHp, opp.hp + Float(healGain))
                opp.trailHp = max(opp.trailHp, opp.hp)
                opp.hpFlashTimer = 0.26
                opp.hpDeltaText = "+\(healGain)"
                opp.hpDeltaTimer = 1.1
            }
            opp.energy = oppEnergy
            if cid == .perfectSub { opp.substituteActive = true }
            if cid == .sigCalicoBargain {
                let stolen = min(10, local.shield)
                local.shield -= stolen
            }

            lastPlayedCard = card
            lastPlayedByLocal = false
            lastPlayedTimer = 1.6

            var subTriggered = false
            var counterDmg = 0
            if dmg > 0 {
                if breakHalf { local.shield *= 0.5 }
                if local.substituteActive {
                    local.substituteActive = false
                    subTriggered = true
                    dmg = max(1, Int(round(Float(dmg) * 0.30)))
                    counterDmg = 12
                    applyDamageToSide(opp, counterDmg)
                    listener?.onSendLanCardPacket("CARD_COUNTER:\(counterDmg)")
                }
                applyDamageToSide(local, dmg)
                if applyWeak { local.weakTurns = max(local.weakTurns, 1) }
            }

            listener?.onCardAnim(byLocal: false, card: card, isCrit: isCrit, dmgToTarget: dmg, shieldGain: shieldGain, healGain: healGain, subTriggered: subTriggered, counterDmg: counterDmg, comboName: nil)
            checkMatchOver()
        } else if line.hasPrefix("CARD_COUNTER:") {
            let cDmg = Int(String(line.dropFirst(13))) ?? 0
            applyDamageToSide(local, cDmg)
            showToast("对手触发完美替身！反伤 \(cDmg)")
            checkMatchOver()
        } else if line == "CARD_ENDTURN" {
            if opp.weakTurns > 0 { opp.weakTurns -= 1 }
            if opp.vulnTurns > 0 { opp.vulnTurns -= 1 }
            opp.attackCombo = 0
            turnNumber += 1
            isLocalTurn = true
            startSideTurn(local, isLocalSide: true)
            showToast("轮到你的回合！")
        }
    }

    private func checkMatchOver() {
        if matchEnded { return }
        if opp.hp <= 0 {
            matchEnded = true
            listener?.onCardMatchOver(localWon: true)
        } else if local.hp <= 0 {
            matchEnded = true
            listener?.onCardMatchOver(localWon: false)
        }
    }
}
