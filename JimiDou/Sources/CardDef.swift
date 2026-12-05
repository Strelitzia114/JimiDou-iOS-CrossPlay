import Foundation

enum CardType: Int {
    case attack = 0
    case defense = 1
    case skill = 2
    case ultimate = 3
}

enum CardId: String {
    case clawCombo = "CLAW_COMBO"
    case screenKick = "SCREEN_KICK"
    case earthSlam = "EARTH_SLAM"
    case laowuShout = "LAOWU_SHOUT"
    case hissGuard = "HISS_GUARD"
    case perfectSub = "PERFECT_SUB"
    case agileRoll = "AGILE_ROLL"
    case lickHeal = "LICK_HEAL"
    case catnipCharge = "CATNIP_CHARGE"
    case focusGaze = "FOCUS_GAZE"
    case catGodUlt = "CAT_GOD_ULT"
    case sigCowAmbush = "SIG_COW_AMBUSH"
    case sigTabbyRush = "SIG_TABBY_RUSH"
    case sigBlackShadow = "SIG_BLACK_SHADOW"
    case sigCalicoBargain = "SIG_CALICO_BARGAIN"
    case sigOrangeWeight = "SIG_ORANGE_WEIGHT"
    case sigCougarRoar = "SIG_COUGAR_ROAR"
    case bleedClaw = "BLEED_CLAW"
    case vulnPounce = "VULN_POUNCE"
    case thornFur = "THORN_FUR"
    case frenzyPaws = "FRENZY_PAWS"
    case allInGamble = "ALL_IN_GAMBLE"
}

struct DraftChoice {
    let title: String
    let subtitle: String
    let badge: String
    let accentColor: UInt32
    let cardId: CardId?
    let buffType: Int // 0=card, 1=+4 ATK, 2=+4 SHIELD, 3=+35 HP & +25 Energy
}

struct CardDef {
    let id: CardId
    let name: String
    let cost: Int
    let type: CardType
    let desc: String
    let animTag: String

    static func of(_ id: CardId) -> CardDef {
        switch id {
        case .clawCombo:
            return CardDef(id: id, name: "猫猫连爪", cost: 1, type: .attack, desc: "造成12伤害\n连击+6伤害", animTag: "MELEE")
        case .screenKick:
            return CardDef(id: id, name: "纱窗飞踢", cost: 2, type: .attack, desc: "造成20伤害\n击碎50%护盾", animTag: "AIR")
        case .earthSlam:
            return CardDef(id: id, name: "撼地掌", cost: 3, type: .attack, desc: "造成26伤害\n敌方虚弱1回合", animTag: "SLAM")
        case .laowuShout:
            return CardDef(id: id, name: "老吴怒吼", cost: 2, type: .attack, desc: "造成16伤害\n能量+18", animTag: "SHOUT")
        case .hissGuard:
            return CardDef(id: id, name: "哈气警戒", cost: 1, type: .defense, desc: "获得16护盾", animTag: "HISS")
        case .perfectSub:
            return CardDef(id: id, name: "完美替身", cost: 2, type: .defense, desc: "10护盾+替身\n减伤70%并反伤12", animTag: "SUB")
        case .agileRoll:
            return CardDef(id: id, name: "灵活翻滚", cost: 0, type: .skill, desc: "获得6护盾\n抽1张牌", animTag: "ROLL")
        case .lickHeal:
            return CardDef(id: id, name: "舔毛回血", cost: 2, type: .skill, desc: "恢复24体力\n清除虚弱", animTag: "HEAL")
        case .catnipCharge:
            return CardDef(id: id, name: "猫条充能", cost: 1, type: .skill, desc: "猫粮+2\n能量+15", animTag: "CHARGE")
        case .focusGaze:
            return CardDef(id: id, name: "专注凝视", cost: 1, type: .skill, desc: "抽2张牌", animTag: "GAZE")
        case .catGodUlt:
            return CardDef(id: id, name: "奥义·猫神", cost: 3, type: .ultimate, desc: "需80能量\n造成44巨伤", animTag: "ULT")
        case .sigCowAmbush:
            return CardDef(id: id, name: "纱窗奇袭", cost: 1, type: .attack, desc: "造成16伤害\n55%暴击(1.6x)", animTag: "MELEE")
        case .sigTabbyRush:
            return CardDef(id: id, name: "八段连打", cost: 2, type: .attack, desc: "造成24伤害\n2次连击+10能量", animTag: "MELEE")
        case .sigBlackShadow:
            return CardDef(id: id, name: "绿影瞬身", cost: 1, type: .defense, desc: "14护盾+抽2牌\n能量+12", animTag: "ROLL")
        case .sigCalicoBargain:
            return CardDef(id: id, name: "菜场霸王餐", cost: 1, type: .skill, desc: "偷取至多14盾\n恢复14体力", animTag: "HEAL")
        case .sigOrangeWeight:
            return CardDef(id: id, name: "橘座压顶", cost: 2, type: .attack, desc: "造成护盾+18\n点巨额伤害", animTag: "SLAM")
        case .sigCougarRoar:
            return CardDef(id: id, name: "护崽狂怒", cost: 2, type: .attack, desc: "造成26伤害\n半血以下40伤", animTag: "SHOUT")
        case .bleedClaw:
            return CardDef(id: id, name: "撕裂猫爪", cost: 1, type: .attack, desc: "造成8伤害\n附加4层流血", animTag: "MELEE")
        case .vulnPounce:
            return CardDef(id: id, name: "破甲飞扑", cost: 1, type: .attack, desc: "造成10伤害\n易伤2回合(+50%)", animTag: "AIR")
        case .thornFur:
            return CardDef(id: id, name: "炸毛反震", cost: 1, type: .defense, desc: "10护盾\n受击反伤8点", animTag: "HISS")
        case .frenzyPaws:
            return CardDef(id: id, name: "疯狂猫拳", cost: 0, type: .attack, desc: "连打3~6拳\n25%误伤自己6血", animTag: "MELEE")
        case .allInGamble:
            return CardDef(id: id, name: "孤注一掷", cost: 0, type: .skill, desc: "扣10血·猫粮+3\n抽3张牌", animTag: "CHARGE")
        }
    }

    static func buildDraftChoices(_ breed: CatFighter.Breed) -> [DraftChoice] {
        let sig = of(signatureFor(breed))
        var cardPool: [DraftChoice] = [
            DraftChoice(title: "疯狂猫拳", subtitle: "0费 · 连打3~6拳\n25%概率咬伤自己6血", badge: "🎲 风险牌", accentColor: 0xFFE55353, cardId: .frenzyPaws, buffType: 0),
            DraftChoice(title: "孤注一掷", subtitle: "0费 · 扣10血换3猫粮\n直接抽3张牌！", badge: "🎲 赌狗牌", accentColor: 0xFFF5B041, cardId: .allInGamble, buffType: 0),
            DraftChoice(title: "撕裂猫爪", subtitle: "1费 · 8伤+4层流血\n每回合持续流血", badge: "🩸 流血", accentColor: 0xFFE55353, cardId: .bleedClaw, buffType: 0),
            DraftChoice(title: "破甲飞扑", subtitle: "1费 · 10伤+易伤2回合\n敌方受击+50%伤害", badge: "💥 易伤", accentColor: 0xFFE55353, cardId: .vulnPounce, buffType: 0),
            DraftChoice(title: "炸毛反震", subtitle: "1费 · 10盾+8反伤\n挨打必咬敌方一口", badge: "🦔 反伤", accentColor: 0xFF4DD0E1, cardId: .thornFur, buffType: 0),
            DraftChoice(title: sig.name, subtitle: "\(sig.cost)费 · 额外招牌卡\n\(sig.desc)", badge: "⭐ 招牌", accentColor: 0xFFF5B041, cardId: sig.id, buffType: 0),
            DraftChoice(title: "奥义·猫神", subtitle: "3费 · 额外奥义卡\n80能量倾泻44巨伤", badge: "🔥 奥义", accentColor: 0xFFF5B041, cardId: .catGodUlt, buffType: 0)
        ]
        cardPool.shuffle()

        var buffPool: [DraftChoice] = [
            DraftChoice(title: "磨爪进化", subtitle: "本局所有攻击牌\n永久 +4 伤害", badge: "⚡ 进化", accentColor: 0xFFF5B041, cardId: nil, buffType: 1),
            DraftChoice(title: "厚实猫毛", subtitle: "本局所有防御/技能盾\n永久 +4 护盾", badge: "🛡️ 进化", accentColor: 0xFF4DD0E1, cardId: nil, buffType: 2),
            DraftChoice(title: "猫窝小鱼干", subtitle: "立刻恢复 35 体力\n并充能 +25 能量", badge: "🐟 补给", accentColor: 0xFF52D681, cardId: nil, buffType: 3)
        ]
        buffPool.shuffle()

        return [cardPool[0], cardPool[1], buffPool[0]]
    }

    static func signatureFor(_ breed: CatFighter.Breed) -> CardId {
        switch breed {
        case .cowCat: return .sigCowAmbush
        case .tabbyCat: return .sigTabbyRush
        case .blackCat: return .sigBlackShadow
        case .calicoCat: return .sigCalicoBargain
        case .maodieOrange: return .sigOrangeWeight
        case .cougarBoss: return .sigCougarRoar
        }
    }

    static func breedPassiveDesc(_ breed: CatFighter.Breed) -> String {
        switch breed {
        case .cowCat: return "奶牛被动：35%暴击(1.6x)，暴击抽1牌(每回合1次)"
        case .tabbyCat: return "狸花被动：每第2次攻击+10伤并+8能量"
        case .blackCat: return "黑猫被动：猫粮上限5 · 开局抽6牌 · 防御+5盾"
        case .calicoCat: return "三花被动：盾/回血+35% · 回血反伤敌方50%"
        case .maodieOrange: return "橘猫被动：300血 · 开局10盾 · 每回合+8盾"
        case .cougarBoss: return "美洲狮被动：撼地/怒吼+8伤 · 60%血以下+35%攻"
        }
    }

    static func buildStarterDeck(_ breed: CatFighter.Breed) -> [CardDef] {
        var deck: [CardDef] = [
            of(.clawCombo), of(.screenKick), of(.hissGuard), of(.perfectSub),
            of(.agileRoll), of(.lickHeal), of(.catnipCharge), of(.focusGaze),
            of(.catGodUlt)
        ]
        switch breed {
        case .cowCat:
            deck.append(contentsOf: [of(.clawCombo), of(.screenKick), of(.agileRoll), of(.laowuShout)])
        case .tabbyCat:
            deck.append(contentsOf: [of(.clawCombo), of(.screenKick), of(.laowuShout), of(.catnipCharge)])
        case .blackCat:
            deck.append(contentsOf: [of(.agileRoll), of(.agileRoll), of(.focusGaze), of(.clawCombo)])
        case .calicoCat:
            deck.append(contentsOf: [of(.hissGuard), of(.lickHeal), of(.perfectSub), of(.clawCombo)])
        case .maodieOrange:
            deck.append(contentsOf: [of(.hissGuard), of(.hissGuard), of(.earthSlam), of(.perfectSub)])
        case .cougarBoss:
            deck.append(contentsOf: [of(.earthSlam), of(.laowuShout), of(.screenKick), of(.clawCombo)])
        }
        let sig = signatureFor(breed)
        deck.append(of(sig))
        deck.append(of(sig))
        deck.shuffle()
        return deck
    }
}
