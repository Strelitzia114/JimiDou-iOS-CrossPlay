import UIKit

final class HudRenderer {
    static let iconClaw = 1, iconLaoWu = 2, iconSlam = 3, iconUlt = 4
    static let iconHeal = 5, iconTruck = 6, iconHiss = 7, iconRoll = 8, iconJump = 9

    static let colInkBg: UInt32     = 0xE6111319
    static let colSurface: UInt32   = 0xCC1A1E29
    static let colSurfaceHi: UInt32 = 0xE6242A38
    static let colHairline: UInt32  = 0x38F4EFE6
    static let colParchment: UInt32 = 0xFFF4EFE6
    static let colMutedText: UInt32 = 0x99F4EFE6
    static let colAmber: UInt32     = 0xFFF5A623
    static let colCyan: UInt32      = 0xFF38D9E8
    static let colVermilion: UInt32 = 0xFFE84855
    static let colEmerald: UInt32   = 0xFF52E58C

    private func uiFont(_ size: CGFloat) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: .bold)
    }

    private func monoFont(_ size: CGFloat) -> UIFont {
        UIFont.monospacedSystemFont(ofSize: size, weight: .bold)
    }

    func drawTitleOverlay(_ c: CGContext, w: CGFloat, h: CGFloat, fps: Int,
                          btnArcade: CGRect, btnLan: CGRect, btnTraining: CGRect,
                          btnPrevChar: CGRect, btnNextChar: CGRect, selectedCat: CatFighter) {
        c.setFillColor(cgColor(0x520D1017))
        c.fill(CGRect(x: 0, y: 0, width: w, height: h))

        drawText("2.5D FELINE STANDOFF · V3.0 · \(fps) FPS", x: w * 0.5, baselineY: h * 0.12, font: monoFont(h * 0.025), color: Self.colAmber)
        drawText("基米斗", x: w * 0.5, baselineY: h * 0.28, font: uiFont(h * 0.145), color: Self.colParchment)

        let pillW = min(w * 0.44, h * 0.85)
        let pillH = h * 0.115
        let px = w * 0.5 - pillW * 0.5
        let py = h * 0.56
        let pillRect = CGRect(x: px, y: py, width: pillW, height: pillH)
        let pillPath = UIBezierPath(roundedRect: pillRect, cornerRadius: h * 0.018).cgPath
        c.setFillColor(cgColor(Self.colSurface))
        c.addPath(pillPath); c.fillPath()
        c.setStrokeColor(cgColor(Self.colHairline)); c.setLineWidth(1.5)
        c.addPath(pillPath); c.strokePath()

        drawText("\(selectedCat.name) · \(selectedCat.title)", x: w * 0.5, baselineY: py + pillH * 0.44, font: uiFont(h * 0.036), color: Self.colAmber)
        drawText(selectedCat.traitDesc, x: w * 0.5, baselineY: py + pillH * 0.80, font: uiFont(h * 0.023), color: Self.colMutedText)

        drawMinimalChip(c, r: btnPrevChar, label: "◀", bg: Self.colSurfaceHi, fg: Self.colParchment, textSize: h * 0.036)
        drawMinimalChip(c, r: btnNextChar, label: "▶", bg: Self.colSurfaceHi, fg: Self.colParchment, textSize: h * 0.036)

        drawInstrumentCard(c, r: btnLan, title: "好友联机", sub: "Wi-Fi / 热点对战", primary: true, accent: Self.colCyan, h: h)
        drawInstrumentCard(c, r: btnArcade, title: "人机闯关", sub: "九关猫科霸主", primary: false, accent: Self.colAmber, h: h)
        drawInstrumentCard(c, r: btnTraining, title: "自由练招", sub: "木桩 / 弹反特训", primary: false, accent: Self.colParchment, h: h)
    }

    func drawLanLobbyOverlay(_ c: CGContext, w: CGFloat, h: CGFloat, lanStatusText: String,
                             btnBack: CGRect, btnLanHost: CGRect, btnLanAutoJoin: CGRect, btnLanIpJoin: CGRect,
                             btnPrevChar: CGRect, btnNextChar: CGRect, selectedCat: CatFighter) {
        c.setFillColor(cgColor(Self.colInkBg))
        c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawMinimalChip(c, r: btnBack, label: "← 返回", bg: Self.colSurface, fg: Self.colParchment, textSize: h * 0.031)

        drawText("LOCAL WI-FI / HOTSPOT P2P", x: w * 0.5, baselineY: h * 0.16, font: monoFont(h * 0.025), color: Self.colCyan)
        drawText("好友联机对打", x: w * 0.5, baselineY: h * 0.26, font: uiFont(h * 0.085), color: Self.colParchment)

        let statusRect = CGRect(x: w * 0.20, y: h * 0.32, width: w * 0.60, height: h * 0.095)
        let sPath = UIBezierPath(roundedRect: statusRect, cornerRadius: h * 0.016).cgPath
        c.setFillColor(cgColor(Self.colSurface))
        c.addPath(sPath); c.fillPath()
        c.setStrokeColor(cgColor(Self.colHairline)); c.setLineWidth(1.5)
        c.addPath(sPath); c.strokePath()
        drawText(lanStatusText, x: w * 0.5, baselineY: statusRect.midY + h * 0.010, font: monoFont(h * 0.030), color: Self.colAmber)

        drawText("出战猫咪：\(selectedCat.name)（\(selectedCat.traitDesc)）", x: w * 0.5, baselineY: h * 0.49, font: uiFont(h * 0.030), color: Self.colParchment)
        drawMinimalChip(c, r: btnPrevChar, label: "◀", bg: Self.colSurfaceHi, fg: Self.colParchment, textSize: h * 0.032)
        drawMinimalChip(c, r: btnNextChar, label: "▶", bg: Self.colSurfaceHi, fg: Self.colParchment, textSize: h * 0.032)

        drawInstrumentCard(c, r: btnLanHost, title: "创建房间", sub: "房主 · \(selectedCat.name)", primary: true, accent: Self.colAmber, h: h)
        drawInstrumentCard(c, r: btnLanAutoJoin, title: "自动搜房", sub: "同 Wi-Fi 一键加入", primary: false, accent: Self.colCyan, h: h)
        drawInstrumentCard(c, r: btnLanIpJoin, title: "输入 IP 加入", sub: "热点直连房主", primary: false, accent: Self.colParchment, h: h)
    }

    func drawTrainingToolbar(_ c: CGContext, h: CGFloat, btnDummyMode: CGRect, btnFullEnergy: CGRect, dummyModeLabel: String) {
        drawMinimalChip(c, r: btnDummyMode, label: "木桩: \(dummyModeLabel)", bg: Self.colSurface, fg: Self.colCyan, textSize: h * 0.025)
        drawMinimalChip(c, r: btnFullEnergy, label: "满能量", bg: Self.colSurface, fg: Self.colAmber, textSize: h * 0.025)
    }

    func drawVirtualJoystick(_ c: CGContext, joyBaseX: CGFloat, joyBaseY: CGFloat, joyRadius: CGFloat,
                             joyKnobX: CGFloat, joyKnobY: CGFloat, active: Bool) {
        let baseRect = CGRect(x: joyBaseX - joyRadius, y: joyBaseY - joyRadius, width: joyRadius * 2, height: joyRadius * 2)
        c.setFillColor(cgColor(0x6612151E))
        c.fillEllipse(in: baseRect)
        c.setStrokeColor(cgColor(active ? 0xAA38D9E8 : Self.colHairline))
        c.setLineWidth(2.2)
        c.strokeEllipse(in: baseRect)

        c.setStrokeColor(cgColor(0x44F4EFE6))
        c.setLineWidth(2.0)
        let tIn = joyRadius * 0.72, tOut = joyRadius * 0.90
        c.beginPath()
        c.move(to: CGPoint(x: joyBaseX, y: joyBaseY - tIn)); c.addLine(to: CGPoint(x: joyBaseX, y: joyBaseY - tOut))
        c.move(to: CGPoint(x: joyBaseX, y: joyBaseY + tIn)); c.addLine(to: CGPoint(x: joyBaseX, y: joyBaseY + tOut))
        c.move(to: CGPoint(x: joyBaseX - tIn, y: joyBaseY)); c.addLine(to: CGPoint(x: joyBaseX - tOut, y: joyBaseY))
        c.move(to: CGPoint(x: joyBaseX + tIn, y: joyBaseY)); c.addLine(to: CGPoint(x: joyBaseX + tOut, y: joyBaseY))
        c.strokePath()

        let knobR = joyRadius * 0.38
        let knobRect = CGRect(x: joyKnobX - knobR, y: joyKnobY - knobR, width: knobR * 2, height: knobR * 2)
        c.setFillColor(cgColor(active ? Self.colAmber : Self.colSurfaceHi))
        c.fillEllipse(in: knobRect)
        c.setStrokeColor(cgColor(active ? Self.colParchment : 0x66F4EFE6))
        c.setLineWidth(2.0)
        c.strokeEllipse(in: knobRect)
    }

    func drawAuraInstrument(_ c: CGContext, cat: CatFighter, x: CGFloat, y: CGFloat, w: CGFloat, barH: CGFloat,
                            leftAlign: Bool, isMeBar: Bool, isLan: Bool, h: CGFloat) {
        let tagPrefix = isMeBar ? "我方 · " : (isLan ? "对手 · " : "敌方 · ")
        drawText(tagPrefix + cat.name, x: leftAlign ? x : x + w, baselineY: y + h * 0.026,
                 font: uiFont(h * 0.030), color: isMeBar ? Self.colCyan : Self.colVermilion, align: leftAlign ? .left : .right)
        drawText("\(Int(ceil(cat.aura)))", x: leftAlign ? x + w : x, baselineY: y + h * 0.026,
                 font: monoFont(h * 0.025), color: Self.colMutedText, align: leftAlign ? .right : .left)

        let by = y + h * 0.039
        let barRect = CGRect(x: x, y: by, width: w, height: barH)
        let barPath = UIBezierPath(roundedRect: barRect, cornerRadius: 4).cgPath
        c.setFillColor(cgColor(0x990D1017)); c.addPath(barPath); c.fillPath()
        c.setStrokeColor(cgColor(Self.colHairline)); c.setLineWidth(1.2); c.addPath(barPath); c.strokePath()

        let ratio = CGFloat(max(0, min(1, cat.aura / cat.maxAura)))
        let fillCol = ratio > 0.30 ? (leftAlign ? Self.colAmber : Self.colParchment) : Self.colVermilion
        let fillRect = leftAlign
            ? CGRect(x: x, y: by, width: w * ratio, height: barH)
            : CGRect(x: x + w * (1 - ratio), y: by, width: w * ratio, height: barH)
        c.setFillColor(cgColor(fillCol))
        c.addPath(UIBezierPath(roundedRect: fillRect, cornerRadius: 4).cgPath)
        c.fillPath()

        let ey = by + barH + h * 0.010
        let eh = max(4.0, barH * 0.28)
        c.setFillColor(cgColor(0x660D1017))
        c.fill(CGRect(x: x, y: ey, width: w, height: eh))
        let er = CGFloat(max(0, min(1, cat.codeEnergy / cat.maxCodeEnergy)))
        c.setFillColor(cgColor(er >= 1.0 ? Self.colAmber : Self.colCyan))
        if leftAlign { c.fill(CGRect(x: x, y: ey, width: w * er, height: eh)) }
        else { c.fill(CGRect(x: x + w * (1 - er), y: ey, width: w * er, height: eh)) }
    }

    func drawComboReadout(_ c: CGContext, combo: Int, totalDmg: Float, pad: CGFloat, h: CGFloat) {
        drawText("\(combo) HIT", x: pad * 1.1, baselineY: h * 0.28,
                 font: monoFont(h * (0.068 + min(0.024, CGFloat(combo) * 0.004))),
                 color: combo >= 5 ? Self.colVermilion : Self.colAmber, align: .left)
        let sub = (combo >= 4 ? "底层代码暴走" : "连段压制") + " · \(Int(round(totalDmg))) DMG"
        drawText(sub, x: pad * 1.1, baselineY: h * 0.325, font: uiFont(h * 0.026), color: Self.colMutedText, align: .left)
    }

    func drawTopLabel(_ c: CGContext, label: String, w: CGFloat, pad: CGFloat, h: CGFloat) {
        drawText(label, x: w * 0.5, baselineY: pad + h * 0.032, font: monoFont(h * 0.024), color: Self.colMutedText)
    }

    func drawUltimateCutin(_ c: CGContext, w: CGFloat, h: CGFloat, progress: Float, caster: CatFighter, renderer: CatRenderer) {
        let p = CGFloat(progress)
        let enter = min(1.0, p / 0.22)
        let exit = p > 0.80 ? (1.0 - p) / 0.20 : 1.0
        let alpha = max(0.0, min(1.0, exit))
        let a220 = UInt32(alpha * 225)
        let a255 = UInt32(alpha * 255)

        c.setFillColor(cgColor((a220 << 24) | 0x00090B11))
        c.fill(CGRect(x: 0, y: 0, width: w, height: h))

        let bandHalf = h * 0.23 * enter
        let cy = h * 0.50
        let skew = h * 0.10
        c.setFillColor(cgColor((UInt32(alpha * 235) << 24) | 0x001D2232))
        c.beginPath()
        c.move(to: CGPoint(x: 0, y: cy - bandHalf + skew))
        c.addLine(to: CGPoint(x: w, y: cy - bandHalf - skew))
        c.addLine(to: CGPoint(x: w, y: cy + bandHalf - skew))
        c.addLine(to: CGPoint(x: 0, y: cy + bandHalf + skew))
        c.closePath()
        c.fillPath()

        c.setStrokeColor(cgColor((a255 << 24) | 0x00F5A623))
        c.setLineWidth(h * 0.010)
        c.beginPath()
        c.move(to: CGPoint(x: 0, y: cy - bandHalf + skew)); c.addLine(to: CGPoint(x: w, y: cy - bandHalf - skew))
        c.move(to: CGPoint(x: 0, y: cy + bandHalf + skew)); c.addLine(to: CGPoint(x: w, y: cy + bandHalf - skew))
        c.strokePath()

        c.setStrokeColor(cgColor((UInt32(alpha * 110) << 24) | 0x00FFF0B8))
        c.setLineWidth(2.5)
        let offset = (p * w * 2.2).truncatingRemainder(dividingBy: w * 0.35)
        for i in -2..<10 {
            let lx = CGFloat(i) * (w * 0.14) + offset
            let ly = cy + CGFloat((i % 3) - 1) * bandHalf * 0.52
            c.beginPath()
            c.move(to: CGPoint(x: lx, y: ly))
            c.addLine(to: CGPoint(x: lx + w * 0.18, y: ly - h * 0.025))
            c.strokePath()
        }

        let slideX = w * (0.28 * enter + (1.0 - enter) * -0.15)
        renderer.drawCatPortrait(c, cat: caster, cx: slideX, cy: cy + h * 0.02, u: h * 0.34)

        let ultTitle: String
        switch caster.breed {
        case .cowCat: ultTitle = "老吴掌谱 · 纱窗终结式"
        case .tabbyCat: ultTitle = "初代街霸 · 狂风乱爪"
        case .blackCat: ultTitle = "绿影刺杀 · 暗夜连斩"
        case .calicoCat: ultTitle = "菜场震怒 · 泰山压顶"
        case .maodieOrange: ultTitle = "圆头觉醒 · 终极老吴"
        case .cougarBoss: ultTitle = "护崽绝学 · 裂地咆哮"
        }
        let textX = w * (0.64 + (1.0 - enter) * 0.25)
        drawText("奥义 · 底层代码觉醒", x: textX, baselineY: cy - h * 0.06, font: monoFont(h * 0.032), color: (a255 << 24) | 0x0038D9E8)
        drawText(ultTitle, x: textX, baselineY: cy + h * 0.035, font: uiFont(h * 0.072), color: (a255 << 24) | 0x00F5A623)

        let barH = h * 0.11 * enter
        c.setFillColor(cgColor((a255 << 24) | 0x0007090D))
        c.fill(CGRect(x: 0, y: 0, width: w, height: barH))
        c.fill(CGRect(x: 0, y: h - barH, width: w, height: barH))
    }

    func drawUltFinishBanner(_ c: CGContext, w: CGFloat, h: CGFloat, timer: Float) {
        let alpha = min(1.0, CGFloat(timer) / 0.25)
        let a = UInt32(alpha * 245)
        let rect = CGRect(x: w * 0.22, y: h * 0.36, width: w * 0.56, height: h * 0.18)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: h * 0.02).cgPath
        c.setFillColor(cgColor((a << 24) | 0x00111319)); c.addPath(path); c.fillPath()
        c.setStrokeColor(cgColor((a << 24) | 0x00F5A623)); c.setLineWidth(4.0); c.addPath(path); c.strokePath()
        drawText("奥义终结 · 一击破防", x: w * 0.5, baselineY: h * 0.468, font: uiFont(h * 0.078), color: (a << 24) | 0x00F5A623)
    }

    func drawResultOverlay(_ c: CGContext, w: CGFloat, h: CGFloat, isDefeat: Bool, isStageClear: Bool,
                           headline: String, subline: String, btnPrimary: CGRect, btnSecondary: CGRect) {
        c.setFillColor(cgColor(0xD40D1017))
        c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawText(isDefeat ? "STANDOFF LOST" : "STANDOFF VICTORY", x: w * 0.5, baselineY: h * 0.31,
                 font: monoFont(h * 0.028), color: isDefeat ? Self.colVermilion : Self.colAmber)
        drawText(headline, x: w * 0.5, baselineY: h * 0.42, font: uiFont(h * 0.088), color: Self.colParchment)
        drawText(subline, x: w * 0.5, baselineY: h * 0.51, font: uiFont(h * 0.036), color: Self.colMutedText)
        drawInstrumentCard(c, r: btnPrimary, title: isStageClear ? "挑战下一关" : "再来一局", sub: "", primary: true, accent: Self.colAmber, h: h)
        drawInstrumentCard(c, r: btnSecondary, title: "返回主菜单", sub: "", primary: false, accent: Self.colParchment, h: h)
    }

    func drawMinimalChip(_ c: CGContext, r: CGRect, label: String, bg: UInt32, fg: UInt32, textSize: CGFloat) {
        let path = UIBezierPath(roundedRect: r, cornerRadius: r.height * 0.28).cgPath
        c.setFillColor(cgColor(bg)); c.addPath(path); c.fillPath()
        c.setStrokeColor(cgColor(Self.colHairline)); c.setLineWidth(1.5); c.addPath(path); c.strokePath()
        drawText(label, x: r.midX, baselineY: r.midY + textSize * 0.35, font: uiFont(textSize), color: fg)
    }

    func drawInstrumentCard(_ c: CGContext, r: CGRect, title: String, sub: String, primary: Bool, accent: UInt32, h: CGFloat) {
        let path = UIBezierPath(roundedRect: r, cornerRadius: h * 0.020).cgPath
        c.setFillColor(cgColor(primary ? accent : Self.colSurface)); c.addPath(path); c.fillPath()
        c.setStrokeColor(cgColor(primary ? accent : ((accent & 0x00FFFFFF) | 0x66000000)))
        c.setLineWidth(primary ? 2.0 : 1.6); c.addPath(path); c.strokePath()

        let fg: UInt32 = primary ? 0xFF111319 : Self.colParchment
        if sub.isEmpty {
            drawText(title, x: r.midX, baselineY: r.midY + h * 0.015, font: uiFont(h * 0.044), color: fg)
        } else {
            drawText(title, x: r.midX, baselineY: r.midY - h * 0.004, font: uiFont(h * 0.042), color: fg)
            drawText(sub, x: r.midX, baselineY: r.midY + h * 0.033, font: uiFont(h * 0.025), color: primary ? 0xBB111319 : Self.colMutedText)
        }
    }

    func drawCircleKey(_ c: CGContext, r: CGRect, iconId: Int, label: String, accent: UInt32, cdRatio: Float, filled: Bool) {
        let cx = r.midX, cy = r.midY
        let rad = min(r.width, r.height) * 0.5
        let onCd = cdRatio > 0.01
        let circleRect = CGRect(x: cx - rad, y: cy - rad, width: rad * 2, height: rad * 2)

        c.setFillColor(cgColor(filled && !onCd ? accent : (onCd ? 0xAA11141D : Self.colSurface)))
        c.fillEllipse(in: circleRect)

        c.setStrokeColor(cgColor(onCd ? 0x26F4EFE6 : ((accent & 0x00FFFFFF) | (filled ? 0xFF000000 : 0xBB000000))))
        c.setLineWidth(filled ? 2.8 : 2.2)
        c.strokeEllipse(in: circleRect)

        if onCd {
            let p = CGMutablePath()
            addOvalArc(to: p, in: r, startDeg: -90, sweepDeg: 360 * (1.0 - CGFloat(min(1, cdRatio))), useCenter: false)
            c.setStrokeColor(cgColor(accent))
            c.setLineWidth(3.4)
            c.addPath(p)
            c.strokePath()
        }

        let iconCol: UInt32 = filled && !onCd ? 0xFF111319 : (onCd ? 0x66F4EFE6 : Self.colParchment)
        drawSkillIcon(c, iconId: iconId, cx: cx, cy: cy - rad * 0.14, s: rad * 0.44, col: iconCol)

        let lblCol: UInt32 = filled && !onCd ? 0xCC111319 : (onCd ? 0x55F4EFE6 : ((accent & 0x00FFFFFF) | 0xEE000000))
        drawText(label, x: cx, baselineY: cy + rad * 0.65, font: uiFont(rad * 0.34), color: lblCol)
    }

    private func drawSkillIcon(_ c: CGContext, iconId: Int, cx: CGFloat, cy: CGFloat, s: CGFloat, col: UInt32) {
        c.setFillColor(cgColor(col))
        c.setStrokeColor(cgColor(col))
        c.setLineCap(.round)
        c.setLineJoin(.round)

        switch iconId {
        case Self.iconClaw:
            let pts: [(CGFloat, CGFloat, CGFloat)] = [
                (cx, cy + s * 0.18, s * 0.34),
                (cx - s * 0.40, cy - s * 0.22, s * 0.15),
                (cx, cy - s * 0.40, s * 0.16),
                (cx + s * 0.40, cy - s * 0.22, s * 0.15)
            ]
            for (px, py, pr) in pts {
                c.fillEllipse(in: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2))
            }
        case Self.iconLaoWu:
            let r = s * 0.16
            c.fillEllipse(in: CGRect(x: cx - s * 0.46 - r, y: cy - r, width: r * 2, height: r * 2))
            c.setLineWidth(s * 0.18)
            let p1 = CGMutablePath()
            addOvalArc(to: p1, in: CGRect(x: cx - s * 0.48, y: cy - s * 0.40, width: s * 0.60, height: s * 0.80), startDeg: -55, sweepDeg: 110, useCenter: false)
            c.addPath(p1); c.strokePath()
            let p2 = CGMutablePath()
            addOvalArc(to: p2, in: CGRect(x: cx - s * 0.48, y: cy - s * 0.72, width: s * 0.96, height: s * 1.44), startDeg: -52, sweepDeg: 104, useCenter: false)
            c.addPath(p2); c.strokePath()
        case Self.iconSlam:
            c.setLineWidth(s * 0.20)
            c.beginPath()
            c.move(to: CGPoint(x: cx, y: cy - s * 0.68)); c.addLine(to: CGPoint(x: cx, y: cy + s * 0.12))
            c.move(to: CGPoint(x: cx - s * 0.34, y: cy - s * 0.18)); c.addLine(to: CGPoint(x: cx, y: cy + s * 0.18))
            c.move(to: CGPoint(x: cx + s * 0.34, y: cy - s * 0.18)); c.addLine(to: CGPoint(x: cx, y: cy + s * 0.18))
            c.strokePath()
            let p = CGMutablePath()
            addOvalArc(to: p, in: CGRect(x: cx - s * 0.76, y: cy + s * 0.22, width: s * 1.52, height: s * 0.46), startDeg: 195, sweepDeg: 150, useCenter: false)
            c.addPath(p); c.strokePath()
        case Self.iconUlt:
            c.beginPath()
            c.move(to: CGPoint(x: cx, y: cy - s * 0.82))
            c.addLine(to: CGPoint(x: cx + s * 0.24, y: cy - s * 0.24))
            c.addLine(to: CGPoint(x: cx + s * 0.82, y: cy))
            c.addLine(to: CGPoint(x: cx + s * 0.24, y: cy + s * 0.24))
            c.addLine(to: CGPoint(x: cx, y: cy + s * 0.82))
            c.addLine(to: CGPoint(x: cx - s * 0.24, y: cy + s * 0.24))
            c.addLine(to: CGPoint(x: cx - s * 0.82, y: cy))
            c.addLine(to: CGPoint(x: cx - s * 0.24, y: cy - s * 0.24))
            c.closePath()
            c.fillPath()
        case Self.iconHeal:
            c.addPath(UIBezierPath(roundedRect: CGRect(x: cx - s * 0.22, y: cy - s * 0.68, width: s * 0.44, height: s * 1.36), cornerRadius: s * 0.10).cgPath); c.fillPath()
            c.addPath(UIBezierPath(roundedRect: CGRect(x: cx - s * 0.68, y: cy - s * 0.22, width: s * 1.36, height: s * 0.44), cornerRadius: s * 0.10).cgPath); c.fillPath()
        case Self.iconTruck:
            c.addPath(UIBezierPath(roundedRect: CGRect(x: cx - s * 0.82, y: cy - s * 0.48, width: s * 0.92, height: s * 0.74), cornerRadius: s * 0.10).cgPath); c.fillPath()
            c.addPath(UIBezierPath(roundedRect: CGRect(x: cx + s * 0.18, y: cy - s * 0.30, width: s * 0.64, height: s * 0.56), cornerRadius: s * 0.12).cgPath); c.fillPath()
            let wr = s * 0.20
            c.fillEllipse(in: CGRect(x: cx - s * 0.46 - wr, y: cy + s * 0.44 - wr, width: wr * 2, height: wr * 2))
            c.fillEllipse(in: CGRect(x: cx + s * 0.48 - wr, y: cy + s * 0.44 - wr, width: wr * 2, height: wr * 2))
        case Self.iconHiss:
            c.setLineWidth(s * 0.18)
            c.beginPath()
            c.move(to: CGPoint(x: cx, y: cy - s * 0.72))
            c.addLine(to: CGPoint(x: cx + s * 0.62, y: cy - s * 0.38))
            c.addLine(to: CGPoint(x: cx + s * 0.50, y: cy + s * 0.30))
            c.addLine(to: CGPoint(x: cx, y: cy + s * 0.74))
            c.addLine(to: CGPoint(x: cx - s * 0.50, y: cy + s * 0.30))
            c.addLine(to: CGPoint(x: cx - s * 0.62, y: cy - s * 0.38))
            c.closePath()
            c.strokePath()
        case Self.iconRoll:
            c.setLineWidth(s * 0.18)
            let p = CGMutablePath()
            addOvalArc(to: p, in: CGRect(x: cx - s * 0.56, y: cy - s * 0.56, width: s * 1.12, height: s * 1.12), startDeg: -60, sweepDeg: 265, useCenter: false)
            c.addPath(p); c.strokePath()
            c.beginPath()
            c.move(to: CGPoint(x: cx + s * 0.25, y: cy - s * 0.52)); c.addLine(to: CGPoint(x: cx + s * 0.62, y: cy - s * 0.52))
            c.move(to: CGPoint(x: cx + s * 0.25, y: cy - s * 0.52)); c.addLine(to: CGPoint(x: cx + s * 0.32, y: cy - s * 0.16))
            c.strokePath()
        case Self.iconJump:
            c.setLineWidth(s * 0.20)
            c.beginPath()
            c.move(to: CGPoint(x: cx - s * 0.48, y: cy - s * 0.04)); c.addLine(to: CGPoint(x: cx, y: cy - s * 0.54))
            c.move(to: CGPoint(x: cx + s * 0.48, y: cy - s * 0.04)); c.addLine(to: CGPoint(x: cx, y: cy - s * 0.54))
            c.move(to: CGPoint(x: cx - s * 0.48, y: cy + s * 0.44)); c.addLine(to: CGPoint(x: cx, y: cy - s * 0.06))
            c.move(to: CGPoint(x: cx + s * 0.48, y: cy + s * 0.44)); c.addLine(to: CGPoint(x: cx, y: cy - s * 0.06))
            c.strokePath()
        default: break
        }
    }
}
