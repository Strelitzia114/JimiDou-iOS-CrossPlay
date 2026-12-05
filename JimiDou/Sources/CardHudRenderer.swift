import UIKit

final class CardHudRenderer {
    private static let colInk: UInt32 = 0xE8141820
    private static let colSurface: UInt32 = 0xD81B2230
    private static let colSurfaceHi: UInt32 = 0xF0252E40
    private static let colAmber: UInt32 = 0xFFF5B041
    private static let colCyan: UInt32 = 0xFF4DD0E1
    private static let colCrimson: UInt32 = 0xFFE55353
    private static let colEmerald: UInt32 = 0xFF52D681
    private static let colParchment: UInt32 = 0xFFF3EFE6
    private static let colMuted: UInt32 = 0xFF9AA7B8

    private func uiFont(_ size: CGFloat, bold: Bool = true) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: bold ? .bold : .regular)
    }

    private func monoFont(_ size: CGFloat) -> UIFont {
        UIFont.monospacedSystemFont(ofSize: size, weight: .bold)
    }

    func getEndTurnRect(w: CGFloat, h: CGFloat) -> CGRect {
        let pad = h * 0.025
        let btnW = min(w * 0.145, h * 0.28)
        let btnH = h * 0.12
        return CGRect(x: w - pad - btnW, y: h - pad - btnH - h * 0.08, width: btnW, height: btnH)
    }

    func getPileRect(w: CGFloat, h: CGFloat) -> CGRect {
        return CGRect(x: w * 0.014, y: h * 0.905, width: w * 0.144, height: h * 0.067)
    }

    func getDraftCardRect(idx: Int, w: CGFloat, h: CGFloat) -> CGRect {
        let cardW = w * 0.21
        let cardH = h * 0.44
        let gap = w * 0.028
        let totalW = cardW * 3 + gap * 2
        let startX = w * 0.5 - totalW * 0.5
        let topY = h * 0.29
        return CGRect(x: startX + CGFloat(idx) * (cardW + gap), y: topY, width: cardW, height: cardH)
    }

    func getCardRect(idx: Int, total: Int, w: CGFloat, h: CGFloat, selected: Bool) -> CGRect {
        if total <= 0 { return .zero }
        let trayLeft = w * 0.17
        let trayRight = w * 0.82
        let trayW = trayRight - trayLeft
        let cardW = min(w * 0.115, (trayW - CGFloat(total - 1) * w * 0.010) / CGFloat(max(1, total)))
        let gap = w * 0.010
        let totalRowW = cardW * CGFloat(total) + gap * CGFloat(total - 1)
        let startX = (trayLeft + trayRight) * 0.5 - totalRowW * 0.5
        let cardH = h * 0.30
        let baseY = h - h * 0.022 - cardH - (selected ? h * 0.048 : 0)
        let cx = startX + CGFloat(idx) * (cardW + gap)
        return CGRect(x: cx, y: baseY, width: cardW, height: cardH)
    }

    func hitTestCard(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, handSize: Int, selectedIdx: Int) -> Int {
        let pt = CGPoint(x: x, y: y)
        for i in stride(from: handSize - 1, through: 0, by: -1) {
            let r = getCardRect(idx: i, total: handSize, w: w, h: h, selected: i == selectedIdx)
            if r.contains(pt) { return i }
        }
        return -1
    }

    private func fillRR(_ c: CGContext, _ r: CGRect, radius: CGFloat, color: UInt32) {
        let p = UIBezierPath(roundedRect: r, cornerRadius: radius).cgPath
        c.setFillColor(cgColor(color))
        c.addPath(p); c.fillPath()
    }

    private func strokeRR(_ c: CGContext, _ r: CGRect, radius: CGFloat, color: UInt32, width: CGFloat) {
        let p = UIBezierPath(roundedRect: r, cornerRadius: radius).cgPath
        c.setStrokeColor(cgColor(color))
        c.setLineWidth(width)
        c.addPath(p); c.strokePath()
    }

    func draw(_ c: CGContext, w: CGFloat, h: CGFloat, eng: CardBattleEngine, p1: CatFighter, opp: CatFighter,
              btnBack: CGRect, btnMute: CGRect, muted: Bool) {
        let pad = h * 0.024

        c.setFillColor(cgColor(0x880B0E14))
        c.fill(CGRect(x: 0, y: 0, width: w, height: h * 0.19))

        drawChip(c, rect: btnBack, label: "← 退出", bg: Self.colSurface, fg: Self.colParchment, textSize: h * 0.026)
        drawChip(c, rect: btnMute, label: muted ? "🔇" : "🔊", bg: Self.colSurface, fg: Self.colParchment, textSize: h * 0.028)

        let turnW = w * 0.22
        let turnRect = CGRect(x: w * 0.5 - turnW * 0.5, y: pad, width: turnW, height: h * 0.072)
        fillRR(c, turnRect, radius: h * 0.016, color: eng.isLocalTurn ? 0xE0253328 : 0xE0332325)
        strokeRR(c, turnRect, radius: h * 0.016, color: eng.isLocalTurn ? Self.colEmerald : Self.colCrimson, width: 2)
        let turnStr = "第 \(eng.turnNumber) 回合 · \(eng.isLocalTurn ? "我方行动" : "敌方行动")"
        drawText(turnStr, x: turnRect.midX, baselineY: turnRect.midY + h * 0.010, font: uiFont(h * 0.028), color: Self.colParchment)

        if eng.fieldEvent != .none {
            let fw = w * 0.30
            let fRect = CGRect(x: w * 0.5 - fw * 0.5, y: pad + h * 0.080, width: fw, height: h * 0.038)
            fillRR(c, fRect, radius: h * 0.010, color: 0xDC1C2A24)
            strokeRR(c, fRect, radius: h * 0.010, color: Self.colEmerald, width: 1.5)
            drawText(eng.fieldEvent.rawValue, x: fRect.midX, baselineY: fRect.midY + h * 0.006, font: uiFont(h * 0.0185), color: Self.colEmerald)
        }

        let barW = w * 0.23
        let leftX = btnBack.maxX + pad * 0.8
        drawSidePanel(c, x: leftX, y: pad, barW: barW, h: h, name: p1.name, s: eng.local, isLocal: true)

        let rightX = btnMute.minX - pad * 0.8 - barW
        drawSidePanel(c, x: rightX, y: pad, barW: barW, h: h, name: opp.name, s: eng.opp, isLocal: false)

        let intentRect = CGRect(x: rightX, y: pad + h * 0.132, width: barW, height: h * 0.043)
        fillRR(c, intentRect, radius: h * 0.010, color: Self.colInk)
        var intentDisp = eng.aiIntentText
        if !eng.opp.stunned && eng.oppBreakThreshold > 0 && eng.isLocalTurn {
            intentDisp += " [\(eng.oppTurnDmgTaken)/\(eng.oppBreakThreshold)]"
        }
        drawText(intentDisp, x: intentRect.midX, baselineY: intentRect.midY + h * 0.008, font: uiFont(h * 0.021), color: eng.opp.stunned ? Self.colCyan : Self.colAmber)

        if let card = eng.lastPlayedCard, eng.lastPlayedTimer > 0 {
            let pw = w * 0.25
            let ph = h * 0.085
            let pr = CGRect(x: w * 0.5 - pw * 0.5, y: h * 0.14, width: pw, height: ph)
            fillRR(c, pr, radius: h * 0.016, color: Self.colInk)
            strokeRR(c, pr, radius: h * 0.016, color: eng.lastPlayedByLocal ? Self.colCyan : Self.colCrimson, width: 2.2)
            drawText(eng.lastPlayedByLocal ? "我方出牌" : "对手出牌", x: pr.midX, baselineY: pr.minY + h * 0.028, font: uiFont(h * 0.021), color: eng.lastPlayedByLocal ? Self.colCyan : Self.colCrimson)
            drawText("【\(card.name)】", x: pr.midX, baselineY: pr.minY + h * 0.066, font: uiFont(h * 0.030), color: Self.colParchment)
        }

        if eng.toastTimer > 0 && !eng.toastMsg.isEmpty {
            let tw = w * 0.34
            let tr = CGRect(x: w * 0.5 - tw * 0.5, y: h * 0.25, width: tw, height: h * 0.060)
            fillRR(c, tr, radius: h * 0.014, color: 0xE82A1A1A)
            strokeRR(c, tr, radius: h * 0.014, color: Self.colAmber, width: 2)
            drawText(eng.toastMsg, x: tr.midX, baselineY: tr.midY + h * 0.009, font: uiFont(h * 0.024), color: Self.colAmber)
        }

        c.setFillColor(cgColor(0x960A0D13))
        c.fill(CGRect(x: 0, y: h * 0.67, width: w, height: h * 0.33))

        let orbCx = w * 0.085
        let orbCy = h * 0.78
        let orbR = h * 0.068
        let orbRect = CGRect(x: orbCx - orbR, y: orbCy - orbR, width: orbR * 2, height: orbR * 2)
        c.setFillColor(cgColor(eng.local.mana > 0 ? 0xFF1F4E5F : 0xFF252A34))
        c.fillEllipse(in: orbRect)
        c.setStrokeColor(cgColor(Self.colCyan)); c.setLineWidth(3)
        c.strokeEllipse(in: orbRect)
        drawText("\(eng.local.mana)/\(eng.local.maxMana)", x: orbCx, baselineY: orbCy + h * 0.014, font: monoFont(h * 0.042), color: Self.colParchment)
        drawText("猫粮", x: orbCx, baselineY: orbCy + orbR + h * 0.026, font: uiFont(h * 0.020), color: Self.colCyan)

        let pileR = getPileRect(w: w, h: h)
        fillRR(c, pileR, radius: h * 0.012, color: 0xD81A2230)
        strokeRR(c, pileR, radius: h * 0.012, color: 0x664DD0E1, width: 1.6)
        drawText("📖 牌库 \(eng.local.drawPile.count) · 弃牌 \(eng.local.discardPile.count)", x: pileR.midX, baselineY: pileR.midY + h * 0.007, font: uiFont(h * 0.019), color: Self.colCyan)

        let comboHint = eng.getComboGuideHint()
        if comboHint.hasPrefix("⚡") {
            let cw = w * 0.54
            let cRect = CGRect(x: w * 0.5 - cw * 0.5, y: h * 0.606, width: cw, height: h * 0.036)
            fillRR(c, cRect, radius: h * 0.010, color: 0xE834240E)
            strokeRR(c, cRect, radius: h * 0.010, color: Self.colAmber, width: 2)
            drawText(comboHint, x: w * 0.5, baselineY: h * 0.631, font: uiFont(h * 0.021), color: Self.colAmber)
        } else {
            drawText(comboHint, x: w * 0.5, baselineY: h * 0.635, font: uiFont(h * 0.0185), color: Self.colMuted)
        }
        drawText(CardDef.breedPassiveDesc(eng.local.breed), x: w * 0.5, baselineY: h * 0.662, font: uiFont(h * 0.0175), color: 0xFF93B7CE)

        let hand = eng.local.hand
        for i in 0..<hand.count {
            if i == eng.selectedHandIdx { continue }
            let card = hand[i]
            drawCard(c, rect: getCardRect(idx: i, total: hand.count, w: w, h: h, selected: false),
                     card: card, effCost: eng.getEffectiveCost(eng.local, card),
                     playable: eng.isLocalTurn && eng.canAfford(eng.local, card),
                     selected: false, comboReady: eng.isComboReady(card), h: h)
        }
        if eng.selectedHandIdx >= 0 && eng.selectedHandIdx < hand.count {
            let sel = hand[eng.selectedHandIdx]
            drawCard(c, rect: getCardRect(idx: eng.selectedHandIdx, total: hand.count, w: w, h: h, selected: true),
                     card: sel, effCost: eng.getEffectiveCost(eng.local, sel),
                     playable: eng.isLocalTurn && eng.canAfford(eng.local, sel),
                     selected: true, comboReady: eng.isComboReady(sel), h: h)
        }

        if eng.localBubbleTimer > 0 && !eng.localBubble.isEmpty {
            drawSpeechBubble(c, cx: w * 0.25, cy: h * 0.34, h: h, msg: eng.localBubble, isLocal: true)
        }
        if eng.oppBubbleTimer > 0 && !eng.oppBubble.isEmpty {
            drawSpeechBubble(c, cx: w * 0.75, cy: h * 0.34, h: h, msg: eng.oppBubble, isLocal: false)
        }

        let endR = getEndTurnRect(w: w, h: h)
        fillRR(c, endR, radius: h * 0.020, color: eng.isLocalTurn ? 0xFF3A2B14 : 0xFF1E222B)
        strokeRR(c, endR, radius: h * 0.020, color: eng.isLocalTurn ? Self.colAmber : Self.colMuted, width: 2.5)
        drawText(eng.isLocalTurn ? "结束回合" : "等待中...", x: endR.midX, baselineY: endR.midY + h * 0.010, font: uiFont(h * 0.030), color: eng.isLocalTurn ? Self.colAmber : Self.colMuted)
    }

    private func drawSidePanel(_ c: CGContext, x: CGFloat, y: CGFloat, barW: CGFloat, h: CGFloat, name: String, s: CardSideState, isLocal: Bool) {
        var tags = ""
        if s.substituteActive { tags += " [替身]" }
        if s.weakTurns > 0 { tags += " [虚弱]" }
        if s.bleedStacks > 0 { tags += " [流血\(s.bleedStacks)]" }
        if s.vulnTurns > 0 { tags += " [易伤\(s.vulnTurns)]" }
        if s.thornArmor > 0 { tags += " [反伤\(s.thornArmor)]" }
        if s.stunned { tags += " [眩晕]" }
        if s.permAtkBonus > 0 { tags += " [攻+\(s.permAtkBonus)]" }
        if s.permShieldBonus > 0 { tags += " [盾+\(s.permShieldBonus)]" }
        drawText(name + tags, x: x, baselineY: y + h * 0.026, font: uiFont(h * 0.025), color: Self.colParchment, align: .left)

        let hpY = y + h * 0.038
        let hpH = h * 0.038
        let shakeX: CGFloat = (s.hpFlashTimer > 0 && s.hpDeltaText.hasPrefix("-")) ? CGFloat(sin(Double(s.hpFlashTimer) * 65.0)) * h * 0.004 : 0
        let bx = x + shakeX
        let fullBar = CGRect(x: bx, y: hpY, width: barW, height: hpH)
        fillRR(c, fullBar, radius: h * 0.008, color: 0xFF1A1F29)

        let trailFrac = CGFloat(max(0, min(1, s.trailHp / max(1, s.maxHp))))
        let hpFrac = CGFloat(max(0, min(1, s.hp / max(1, s.maxHp))))
        if trailFrac > hpFrac + 0.002 {
            fillRR(c, CGRect(x: bx, y: hpY, width: barW * trailFrac, height: hpH), radius: h * 0.008, color: 0xFFFDE68A)
        }

        let hpCol: UInt32 = s.hpFlashTimer > 0.16 ? 0xFFFFFFFF : (isLocal ? Self.colEmerald : Self.colCrimson)
        fillRR(c, CGRect(x: bx, y: hpY, width: barW * hpFrac, height: hpH), radius: h * 0.008, color: hpCol)

        if s.shield >= 1 {
            let shFrac = CGFloat(min(1, s.shield / max(1, s.maxHp)))
            fillRR(c, CGRect(x: bx, y: hpY + hpH * 0.68, width: barW * shFrac, height: hpH * 0.32), radius: h * 0.004, color: Self.colCyan)
        }

        strokeRR(c, fullBar, radius: h * 0.008, color: s.hpFlashTimer > 0 ? 0xFFFFFFFF : 0x55FFFFFF, width: s.hpFlashTimer > 0 ? 2.4 : 1.2)

        let hpText = "\(Int(round(s.hp)))/\(Int(round(s.maxHp)))" + (s.shield >= 1 ? "  🛡️\(Int(round(s.shield)))" : "")
        drawText(hpText, x: bx + barW * 0.5, baselineY: hpY + hpH * 0.72, font: monoFont(h * 0.023), color: Self.colParchment)

        if s.hpDeltaTimer > 0 && !s.hpDeltaText.isEmpty {
            let deltaX = isLocal ? (bx + barW + h * 0.012) : (bx - h * 0.012)
            let col: UInt32 = s.hpDeltaText.hasPrefix("+") ? Self.colEmerald : (s.hpDeltaText.hasPrefix("🛡") ? Self.colCyan : Self.colAmber)
            drawText(s.hpDeltaText, x: deltaX, baselineY: hpY + hpH * 0.80 - CGFloat(1.15 - s.hpDeltaTimer) * h * 0.012,
                     font: monoFont(h * 0.028), color: col, align: isLocal ? .left : .right)
        }

        let enY = hpY + hpH + h * 0.010
        let enH = h * 0.024
        fillRR(c, CGRect(x: x, y: enY, width: barW, height: enH), radius: h * 0.006, color: 0xFF1A1E28)
        let enFrac = CGFloat(max(0, min(1, s.energy / 100)))
        fillRR(c, CGRect(x: x, y: enY, width: barW * enFrac, height: enH), radius: h * 0.006, color: s.energy >= 80 ? Self.colAmber : Self.colCyan)
        drawText("能量 \(Int(round(s.energy)))/100", x: x + barW * 0.5, baselineY: enY + enH * 0.80, font: monoFont(h * 0.018), color: Self.colParchment)
    }

    private func drawCard(_ c: CGContext, rect r: CGRect, card: CardDef, effCost: Int, playable: Bool, selected: Bool, comboReady: Bool, h: CGFloat) {
        var accent = Self.colAmber
        if card.type == .attack { accent = Self.colCrimson }
        else if card.type == .defense { accent = Self.colCyan }
        else if card.type == .skill { accent = Self.colEmerald }

        let ultReady = (card.id == .catGodUlt) && playable
        let ultPulse: CGFloat = ultReady ? CGFloat(0.5 + 0.5 * sin(CACurrentMediaTime() * 8.0)) : 0

        if ultReady {
            let haloRect = r.insetBy(dx: -h * 0.006, dy: -h * 0.006)
            let haloAlpha = UInt32(0x55 + Int(ultPulse * 0x99))
            strokeRR(c, haloRect, radius: h * 0.022, color: (haloAlpha << 24) | (Self.colAmber & 0x00FFFFFF), width: 4.5 + ultPulse * 4.5)
        }

        let bg: UInt32 = selected ? Self.colSurfaceHi : (ultReady ? 0xF035260C : (playable ? (comboReady ? 0xE82B2416 : Self.colSurface) : 0xB8141820))
        fillRR(c, r, radius: h * 0.018, color: bg)
        let borderCol: UInt32 = (selected || ultReady || (playable && comboReady)) ? Self.colAmber : (playable ? accent : 0x55667788)
        strokeRR(c, r, radius: h * 0.018, color: borderCol, width: (selected || ultReady || (playable && comboReady)) ? 3.8 : 2)

        let topRect = CGRect(x: r.minX + 2, y: r.minY + 2, width: r.width - 4, height: r.height * 0.19)
        fillRR(c, topRect, radius: h * 0.014, color: playable ? ((accent & 0x00FFFFFF) | 0x44000000) : 0x22444444)

        drawCardWatermark(c, rect: r, tag: card.animTag, accent: accent, playable: playable)

        let badgeR = h * 0.025
        let bx = r.minX + badgeR * 1.15
        let by = r.minY + badgeR * 1.15
        let discounted = effCost < card.cost
        c.setFillColor(cgColor(discounted ? Self.colEmerald : (playable ? accent : 0xFF454E5C)))
        c.fillEllipse(in: CGRect(x: bx - badgeR, y: by - badgeR, width: badgeR * 2, height: badgeR * 2))
        drawText("\(effCost)", x: bx, baselineY: by + h * 0.009, font: monoFont(h * 0.026), color: 0xFF101318)

        drawText(card.name, x: r.midX + badgeR * 0.35, baselineY: r.minY + r.height * 0.29, font: uiFont(h * 0.024), color: playable ? Self.colParchment : Self.colMuted)

        let lines = card.desc.split(separator: "\n").map { String($0) }
        let startY = r.minY + r.height * 0.54
        for (i, line) in lines.enumerated() {
            drawText(line, x: r.midX, baselineY: startY + CGFloat(i) * h * 0.032, font: uiFont(h * 0.020, bold: false), color: playable ? 0xFFD9E1EB : 0xFF707B8A)
        }

        if ultReady {
            let badgeRect = CGRect(x: r.maxX - r.width * 0.56, y: r.minY - h * 0.016, width: r.width * 0.53, height: h * 0.032)
            fillRR(c, badgeRect, radius: h * 0.008, color: Self.colAmber)
            drawText("🔥奥义可释", x: badgeRect.midX, baselineY: badgeRect.midY + h * 0.006, font: uiFont(h * 0.016), color: 0xFF101318)
        } else if comboReady && playable {
            let badgeRect = CGRect(x: r.maxX - r.width * 0.44, y: r.minY - h * 0.014, width: r.width * 0.40, height: h * 0.030)
            fillRR(c, badgeRect, radius: h * 0.008, color: Self.colAmber)
            drawText("⚡连携", x: badgeRect.midX, baselineY: badgeRect.midY + h * 0.006, font: uiFont(h * 0.016), color: 0xFF101318)
        }

        if selected {
            drawText("▲ 再点打出", x: r.midX, baselineY: r.maxY - h * 0.014, font: uiFont(h * 0.019), color: Self.colAmber)
        }
    }

    private func drawCardWatermark(_ c: CGContext, rect r: CGRect, tag: String, accent: UInt32, playable: Bool) {
        let wmColor: UInt32 = (accent & 0x00FFFFFF) | (playable ? 0x36000000 : 0x18000000)
        let cx = r.midX
        let cy = r.minY + r.height * 0.56
        let s = min(r.width, r.height) * 0.28
        c.setStrokeColor(cgColor(wmColor))
        c.setFillColor(cgColor(wmColor))
        c.setLineWidth(max(2.5, s * 0.12))
        c.setLineCap(.round)

        if tag == "MELEE" {
            for i in -1...1 {
                let off = CGFloat(i) * s * 0.42
                c.beginPath()
                c.move(to: CGPoint(x: cx - s * 0.6 + off, y: cy - s * 0.7))
                c.addLine(to: CGPoint(x: cx + s * 0.5 + off, y: cy + s * 0.7))
                c.strokePath()
            }
        } else if tag == "AIR" {
            c.beginPath()
            c.move(to: CGPoint(x: cx - s * 0.8, y: cy - s * 0.6)); c.addLine(to: CGPoint(x: cx + s * 0.8, y: cy + s * 0.6))
            c.move(to: CGPoint(x: cx - s * 0.3, y: cy - s * 0.8)); c.addLine(to: CGPoint(x: cx + s * 0.9, y: cy + s * 0.1))
            c.strokePath()
            c.strokeEllipse(in: CGRect(x: cx + s * 0.27, y: cy + s * 0.17, width: s * 0.56, height: s * 0.56))
        } else if tag == "SLAM" {
            c.fillEllipse(in: CGRect(x: cx - s * 0.42, y: cy - s * 0.57, width: s * 0.84, height: s * 0.84))
            c.strokeEllipse(in: CGRect(x: cx - s * 0.95, y: cy + s * 0.15, width: s * 1.9, height: s * 0.60))
        } else if tag == "SHOUT" || tag == "CHARGE" || tag == "GAZE" {
            c.fillEllipse(in: CGRect(x: cx - s * 0.59, y: cy - s * 0.24, width: s * 0.48, height: s * 0.48))
            for i in 1...3 {
                let rad = s * (0.38 * CGFloat(i))
                c.beginPath()
                c.addArc(center: CGPoint(x: cx - s * 0.35, y: cy), radius: rad, startAngle: -0.73, endAngle: 0.73, clockwise: false)
                c.strokePath()
            }
        } else if tag == "HISS" {
            c.beginPath()
            c.move(to: CGPoint(x: cx - s * 0.75, y: cy - s * 0.4))
            c.addLine(to: CGPoint(x: cx - s * 0.35, y: cy + s * 0.45))
            c.addLine(to: CGPoint(x: cx, y: cy - s * 0.2))
            c.addLine(to: CGPoint(x: cx + s * 0.35, y: cy + s * 0.45))
            c.addLine(to: CGPoint(x: cx + s * 0.75, y: cy - s * 0.4))
            c.strokePath()
            c.strokeEllipse(in: CGRect(x: cx - s * 0.85, y: cy - s * 0.85, width: s * 1.7, height: s * 1.7))
        } else if tag == "SUB" || tag == "ROLL" {
            c.strokeEllipse(in: CGRect(x: cx - s * 0.68, y: cy - s * 0.68, width: s * 1.36, height: s * 1.36))
            c.strokeEllipse(in: CGRect(x: cx - s * 0.35, y: cy - s * 0.35, width: s * 0.70, height: s * 0.70))
        } else if tag == "HEAL" {
            c.beginPath()
            c.move(to: CGPoint(x: cx, y: cy - s * 0.65)); c.addLine(to: CGPoint(x: cx, y: cy + s * 0.65))
            c.move(to: CGPoint(x: cx - s * 0.65, y: cy)); c.addLine(to: CGPoint(x: cx + s * 0.65, y: cy))
            c.strokePath()
            c.strokeEllipse(in: CGRect(x: cx - s * 0.85, y: cy - s * 0.85, width: s * 1.7, height: s * 1.7))
        } else if tag == "ULT" {
            c.fillEllipse(in: CGRect(x: cx - s * 0.45, y: cy - s * 0.45, width: s * 0.90, height: s * 0.90))
            for i in 0..<8 {
                let a = CGFloat(i) * .pi / 4.0
                c.beginPath()
                c.move(to: CGPoint(x: cx + cos(a) * s * 0.55, y: cy + sin(a) * s * 0.55))
                c.addLine(to: CGPoint(x: cx + cos(a) * s * 0.95, y: cy + sin(a) * s * 0.95))
                c.strokePath()
            }
        }
        c.setLineCap(.butt)
    }

    private func drawSpeechBubble(_ c: CGContext, cx: CGFloat, cy: CGFloat, h: CGFloat, msg: String, isLocal: Bool) {
        let bw = max(h * 0.24, CGFloat(msg.count) * h * 0.024 + h * 0.05)
        let bh = h * 0.058
        let r = CGRect(x: cx - bw * 0.5, y: cy - bh * 0.5, width: bw, height: bh)
        fillRR(c, r, radius: h * 0.018, color: 0xF0FFFDF7)
        strokeRR(c, r, radius: h * 0.018, color: isLocal ? Self.colCyan : Self.colCrimson, width: 2.6)
        drawText(msg, x: cx, baselineY: cy + h * 0.008, font: uiFont(h * 0.023), color: 0xFF141820)
    }

    func drawDraftOverlay(_ c: CGContext, w: CGFloat, h: CGFloat, eng: CardBattleEngine) {
        if !eng.draftActive || eng.draftChoices.isEmpty { return }
        c.setFillColor(cgColor(0xCC090C12))
        c.fill(CGRect(x: 0, y: 0, width: w, height: h))

        drawText("🎁 猫窝补给 · 三选一强化", x: w * 0.5, baselineY: h * 0.16, font: uiFont(h * 0.040), color: Self.colAmber)
        drawText("点击一张奖励直接加入战斗！", x: w * 0.5, baselineY: h * 0.21, font: uiFont(h * 0.022), color: Self.colMuted)

        for i in 0..<min(3, eng.draftChoices.count) {
            let ch = eng.draftChoices[i]
            let r = getDraftCardRect(idx: i, w: w, h: h)
            fillRR(c, r, radius: h * 0.022, color: 0xF01C2433)
            strokeRR(c, r, radius: h * 0.022, color: ch.accentColor, width: 3.5)

            let badgeR = CGRect(x: r.minX + r.width * 0.14, y: r.minY + h * 0.025, width: r.width * 0.72, height: h * 0.045)
            fillRR(c, badgeR, radius: h * 0.012, color: ch.accentColor)
            drawText(ch.badge, x: badgeR.midX, baselineY: badgeR.midY + h * 0.007, font: uiFont(h * 0.021), color: 0xFF101318)

            drawText(ch.title, x: r.midX, baselineY: r.minY + r.height * 0.36, font: uiFont(h * 0.032), color: Self.colParchment)

            let lines = ch.subtitle.split(separator: "\n").map { String($0) }
            let sy = r.minY + r.height * 0.54
            for (li, line) in lines.enumerated() {
                drawText(line, x: r.midX, baselineY: sy + CGFloat(li) * h * 0.040, font: uiFont(h * 0.023, bold: false), color: 0xFFD9E1EB)
            }
            drawText("点击选择", x: r.midX, baselineY: r.maxY - h * 0.028, font: uiFont(h * 0.022), color: ch.accentColor)
        }
    }

    func drawPileOverlay(_ c: CGContext, w: CGFloat, h: CGFloat, eng: CardBattleEngine) {
        c.setFillColor(cgColor(0xBA090C12))
        c.fill(CGRect(x: 0, y: 0, width: w, height: h))

        let mw = w * 0.76
        let mh = h * 0.74
        let mx = (w - mw) * 0.5
        let my = (h - mh) * 0.5
        let modalR = CGRect(x: mx, y: my, width: mw, height: mh)
        fillRR(c, modalR, radius: h * 0.024, color: 0xF5151B26)
        strokeRR(c, modalR, radius: h * 0.024, color: Self.colCyan, width: 2.5)

        drawText("牌库与弃牌堆详情", x: w * 0.5, baselineY: my + h * 0.055, font: uiFont(h * 0.034), color: Self.colParchment)

        let colW = (mw - h * 0.08) * 0.5
        let leftColX = mx + h * 0.03
        let rightColX = leftColX + colW + h * 0.02
        drawPileColumn(c, x: leftColX, y: my + h * 0.085, w: colW, colH: mh - h * 0.145, h: h,
                       title: "剩余牌库 (\(eng.local.drawPile.count))", pile: eng.local.drawPile, titleColor: Self.colCyan)
        drawPileColumn(c, x: rightColX, y: my + h * 0.085, w: colW, colH: mh - h * 0.145, h: h,
                       title: "弃牌堆 (\(eng.local.discardPile.count))", pile: eng.local.discardPile, titleColor: Self.colAmber)
        drawText("点击任意位置关闭", x: w * 0.5, baselineY: my + mh - h * 0.024, font: uiFont(h * 0.022), color: Self.colMuted)
    }

    private func drawPileColumn(_ c: CGContext, x: CGFloat, y: CGFloat, w: CGFloat, colH: CGFloat, h: CGFloat,
                                title: String, pile: [CardDef], titleColor: UInt32) {
        let colR = CGRect(x: x, y: y, width: w, height: colH)
        fillRR(c, colR, radius: h * 0.014, color: 0x990D1119)
        strokeRR(c, colR, radius: h * 0.014, color: 0x33FFFFFF, width: 1.2)
        drawText(title, x: x + w * 0.5, baselineY: y + h * 0.038, font: uiFont(h * 0.025), color: titleColor)

        if pile.isEmpty {
            drawText("（空）", x: x + w * 0.5, baselineY: y + colH * 0.5, font: uiFont(h * 0.022), color: Self.colMuted)
            return
        }

        var order: [CardId] = []
        var counts: [CardId: Int] = [:]
        var defs: [CardId: CardDef] = [:]
        for card in pile {
            if counts[card.id] == nil {
                order.append(card.id)
                defs[card.id] = card
            }
            counts[card.id] = (counts[card.id] ?? 0) + 1
        }

        var rowY = y + h * 0.068
        let rowH = min(h * 0.052, (colH - h * 0.08) / CGFloat(max(1, order.count)))
        for cid in order {
            guard let card = defs[cid], let cnt = counts[cid] else { continue }
            var accent = Self.colAmber
            if card.type == .attack { accent = Self.colCrimson }
            else if card.type == .defense { accent = Self.colCyan }
            else if card.type == .skill { accent = Self.colEmerald }

            let rowR = CGRect(x: x + h * 0.014, y: rowY, width: w - h * 0.028, height: rowH - h * 0.006)
            fillRR(c, rowR, radius: h * 0.008, color: 0xCC1B2230)
            let dotR = h * 0.011
            c.setFillColor(cgColor(accent))
            c.fillEllipse(in: CGRect(x: rowR.minX + h * 0.020 - dotR, y: rowR.midY - dotR, width: dotR * 2, height: dotR * 2))
            drawText("\(card.name)  (\(card.cost)费)", x: rowR.minX + h * 0.038, baselineY: rowR.midY + h * 0.007, font: uiFont(h * 0.021), color: Self.colParchment, align: .left)
            drawText("×\(cnt)", x: rowR.maxX - h * 0.016, baselineY: rowR.midY + h * 0.007, font: monoFont(h * 0.022), color: accent, align: .right)
            rowY += rowH
        }
    }

    private func drawChip(_ c: CGContext, rect r: CGRect, label: String, bg: UInt32, fg: UInt32, textSize: CGFloat) {
        fillRR(c, r, radius: r.height * 0.25, color: bg)
        strokeRR(c, r, radius: r.height * 0.25, color: 0x44FFFFFF, width: 1.5)
        drawText(label, x: r.midX, baselineY: r.midY + textSize * 0.35, font: uiFont(textSize), color: fg)
    }
}
