import UIKit

final class CatRenderer {
    final class DayunTruck {
        var x: Float, laneY: Float, vx: Float, sealTimer: Float, wheelDeg: Float
        var fromLeft: Bool, hitDealt: Bool, targetIsEnemy: Bool

        init(startX: Float, laneY: Float, vx: Float, fromLeft: Bool, targetIsEnemy: Bool) {
            self.x = startX; self.laneY = laneY; self.vx = vx
            self.fromLeft = fromLeft; self.targetIsEnemy = targetIsEnemy
            self.sealTimer = 0.55; self.wheelDeg = 0; self.hitDealt = false
        }
    }

    final class SonicWave {
        var x: Float, laneY: Float, screenY: Float, vx: Float, radius: Float, alpha: Float, power: Float
        var color: UInt32
        var fromLeft: Bool
        var label: String?
        var piercing: Bool

        init(x: Float, laneY: Float, screenY: Float, vx: Float, power: Float, fromLeft: Bool, color: UInt32, label: String?, piercing: Bool) {
            self.x = x; self.laneY = laneY; self.screenY = screenY; self.vx = vx; self.power = power
            self.fromLeft = fromLeft; self.color = color; self.label = label
            self.piercing = piercing; self.radius = 22 + 28 * power; self.alpha = 1
        }
    }

    final class Shockwave {
        var x: Float, y: Float, radius: Float, maxRadius: Float, alpha: Float
        var color: UInt32

        init(x: Float, y: Float, maxRadius: Float, color: UInt32) {
            self.x = x; self.y = y; self.radius = 16; self.maxRadius = maxRadius
            self.alpha = 1; self.color = color
        }
    }

    final class SlashEffect {
        var x: Float, y: Float, angleDeg: Float, scale: Float, life: Float, maxLife: Float
        var color: UInt32
        var facingRight: Bool

        init(x: Float, y: Float, angleDeg: Float, scale: Float, color: UInt32, facingRight: Bool) {
            self.x = x; self.y = y; self.angleDeg = angleDeg; self.scale = scale
            self.color = color; self.facingRight = facingRight
            self.life = 0; self.maxLife = 0.18
        }
    }

    final class HitSpark {
        var x: Float, y: Float, vx: Float, vy: Float, size: Float, life: Float, maxLife: Float
        var color: UInt32

        init(x: Float, y: Float, vx: Float, vy: Float, size: Float, color: UInt32) {
            self.x = x; self.y = y; self.vx = vx; self.vy = vy
            self.size = size; self.color = color; self.life = 0; self.maxLife = 0.28
        }
    }

    final class GroundCrack {
        var x: Float, y: Float, width: Float, alpha: Float

        init(x: Float, y: Float, width: Float) {
            self.x = x; self.y = y; self.width = width; self.alpha = 1
        }
    }

    final class FloatingBubble {
        var x: Float, y: Float, vy: Float, life: Float, maxLife: Float, scale: Float
        var text: String
        var bgColor: UInt32, textColor: UInt32

        init(x: Float, y: Float, text: String, bgColor: UInt32, textColor: UInt32, scale: Float) {
            self.x = x; self.y = y; self.vy = -48; self.life = 0; self.maxLife = 0.68
            self.text = text; self.bgColor = bgColor; self.textColor = textColor; self.scale = scale * 0.88
        }
    }

    static func laneToScreenY(_ laneY: Float, h: CGFloat) -> CGFloat {
        return h * CGFloat(0.58 + laneY * 0.24)
    }

    static func laneScale(_ laneY: Float) -> CGFloat {
        return CGFloat(0.88 + laneY * 0.20)
    }

    private var cachedBg: UIImage?
    private var cachedW: Int = -1
    private var cachedH: Int = -1
    private var cachedStage: Int = -1

    func release() {
        cachedBg = nil
    }

    private func loadStageImage(stageIndex: Int) -> UIImage? {
        let count = 5
        let idx = (stageIndex >= 8) ? (count - 1) : (max(0, stageIndex) % (count - 1))
        let name = "bg_stage_\(idx + 1)"
        for ext in ["webp", "png", "jpg"] {
            if let path = Bundle.main.path(forResource: name, ofType: ext),
               let img = UIImage(contentsOfFile: path) {
                return img
            }
        }
        return nil
    }

    private func ensureBackgroundCache(w: Int, h: Int, stageIndex: Int) {
        if cachedBg != nil && cachedW == w && cachedH == h && cachedStage == stageIndex {
            return
        }
        cachedW = w; cachedH = h; cachedStage = stageIndex
        let size = CGSize(width: w, height: h)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        cachedBg = renderer.image { ctx in
            let cg = ctx.cgContext
            if let raw = loadStageImage(stageIndex: stageIndex), let cgImg = raw.cgImage {
                let rw = CGFloat(cgImg.width)
                let rh = CGFloat(cgImg.height)
                let srcAspect = rw / rh
                let dstAspect = CGFloat(w) / CGFloat(h)
                var cropRect: CGRect
                if dstAspect > srcAspect {
                    let cropH = rw / dstAspect
                    let top = max(0, (rh - cropH) * 0.5)
                    cropRect = CGRect(x: 0, y: top, width: rw, height: min(rh - top, cropH))
                } else {
                    let cropW = rh * dstAspect
                    let left = max(0, (rw - cropW) * 0.5)
                    cropRect = CGRect(x: left, y: 0, width: min(rw - left, cropW), height: rh)
                }
                if let cropped = cgImg.cropping(to: cropRect) {
                    UIImage(cgImage: cropped).draw(in: CGRect(origin: .zero, size: size))
                } else {
                    raw.draw(in: CGRect(origin: .zero, size: size))
                }
            } else {
                cg.setFillColor(cgColor(0xFF151822))
                cg.fill(CGRect(origin: .zero, size: size))
            }

            cg.setFillColor(cgColor(0x460B0E14))
            cg.fill(CGRect(origin: .zero, size: size))

            let cs = CGColorSpaceCreateDeviceRGB()
            if let topGrad = CGGradient(colorsSpace: cs, colors: [cgColor(0x990B0E14), cgColor(0x000B0E14)] as CFArray, locations: [0, 1]) {
                cg.drawLinearGradient(topGrad, start: .zero, end: CGPoint(x: 0, y: CGFloat(h) * 0.24), options: [])
            }
            if let botGrad = CGGradient(colorsSpace: cs, colors: [cgColor(0x000B0E14), cgColor(0x880B0E14)] as CFArray, locations: [0, 1]) {
                cg.drawLinearGradient(botGrad, start: CGPoint(x: 0, y: CGFloat(h) * 0.76), end: CGPoint(x: 0, y: CGFloat(h)), options: [])
            }
        }
    }

    func drawStageBackground(_ c: CGContext, w: CGFloat, h: CGFloat, stageIndex: Int, superDim: Float) {
        ensureBackgroundCache(w: Int(w), h: Int(h), stageIndex: stageIndex)
        cachedBg?.draw(in: CGRect(x: 0, y: 0, width: w, height: h))
        if superDim > 0.01 {
            let a = UInt32(min(255, max(0, superDim * 175)))
            c.setFillColor(cgColor((a << 24) | 0x00080A12))
            c.fill(CGRect(x: -40, y: -40, width: w + 80, height: h + 80))
        }
    }

    func drawGroundCracks(_ c: CGContext, cracks: [GroundCrack]) {
        c.setLineCap(.round)
        c.setLineJoin(.round)
        c.setLineWidth(4.0)
        for gc in cracks {
            let a = UInt32(max(0, min(1, gc.alpha)) * 210)
            c.setStrokeColor(cgColor((a << 24) | 0x000B0D12))
            let x = CGFloat(gc.x), y = CGFloat(gc.y), w = CGFloat(gc.width)
            c.beginPath()
            c.move(to: CGPoint(x: x - w * 0.5, y: y + 3))
            c.addLine(to: CGPoint(x: x - w * 0.15, y: y + 11))
            c.addLine(to: CGPoint(x: x + w * 0.22, y: y + 4))
            c.addLine(to: CGPoint(x: x + w * 0.5, y: y + 13))
            c.strokePath()
        }
    }

    private func breedColors(_ breed: CatFighter.Breed) -> (body: UInt32, patch: UInt32, second: UInt32, eye: UInt32, nose: UInt32) {
        switch breed {
        case .cowCat: return (0xFFF4F1EA, 0xFF1A1E28, 0, 0xFFF5B83D, 0xFFE5878B)
        case .tabbyCat: return (0xFF917D69, 0xFF332B24, 0, 0xFF9BE05C, 0xFFC97B74)
        case .blackCat: return (0xFF20242E, 0xFF0E1016, 0, 0xFF52F278, 0xFF4C4E5A)
        case .calicoCat: return (0xFFF8F4EC, 0xFFE6832E, 0xFF22242C, 0xFFF5B83D, 0xFFE88D96)
        case .maodieOrange: return (0xFFEA9B4C, 0xFFB3601C, 0, 0xFFFDE055, 0xFFE58282)
        case .cougarBoss: return (0xFFC99968, 0xFF4D321E, 0, 0xFFFFBA35, 0xFF5D3A32)
        }
    }

    func drawCat(_ c: CGContext, cat: CatFighter, w: CGFloat, h: CGFloat, baseU: CGFloat, showBadge: Bool, isFriendly: Bool, badgeLabel: String) {
        let px = CGFloat(cat.x) * w
        let footY = Self.laneToScreenY(cat.y, h: h)
        let depthScale = Self.laneScale(cat.y)
        let u = baseU * depthScale
        let py = footY - CGFloat(cat.z) * u * 2.0
        let catScale = CGFloat(cat.scale)

        c.setLineCap(.round)
        c.setLineJoin(.round)

        // 0. Ghost afterimages
        for ai in cat.afterimages {
            c.saveGState()
            let ax = CGFloat(ai.x) * w
            let ay = Self.laneToScreenY(ai.y, h: h) - CGFloat(ai.z) * u * 2.0
            c.translateBy(x: ax, y: ay - u * 0.50)
            c.rotate(by: CGFloat(ai.rollDeg) * .pi / 180.0)
            let alpha = UInt32(max(0, min(1, ai.alpha)) * 56)
            c.setFillColor(cgColor((ai.tint & 0x00FFFFFF) | (alpha << 24)))
            let r = u * 0.45 * catScale
            c.fillEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
            c.restoreGState()
        }

        // Ground shadow + Faction ring
        let shadowScale = CGFloat(max(0.42, 1.0 - cat.z * 0.68))
        let ringRx = u * 0.92 * shadowScale * catScale
        let ringRy = u * 0.16 * shadowScale * catScale
        var ringRect = CGRect(x: px - ringRx, y: footY - ringRy, width: ringRx * 2, height: ringRy * 2)
        c.setFillColor(cgColor(0x60000000))
        c.fillEllipse(in: ringRect)

        let factionCol: UInt32 = isFriendly ? 0xFF38D9E8 : 0xFFE84855
        if showBadge {
            if isFriendly {
                ringRect = ringRect.insetBy(dx: -u * 0.14, dy: -u * 0.05)
                c.setFillColor(cgColor(0x2838D9E8))
                c.fillEllipse(in: ringRect)
                c.setStrokeColor(cgColor(0xFF38D9E8))
                c.setLineWidth(max(3.2, u * 0.044))
                c.strokeEllipse(in: ringRect)
                ringRect = ringRect.insetBy(dx: -u * 0.10, dy: -u * 0.035)
                c.setStrokeColor(cgColor(0x6638D9E8))
                c.setLineWidth(max(1.8, u * 0.020))
                c.strokeEllipse(in: ringRect)
            } else {
                ringRect = ringRect.insetBy(dx: -u * 0.06, dy: -u * 0.025)
                c.setStrokeColor(cgColor(0xAAE84855))
                c.setLineWidth(max(2.0, u * 0.026))
                c.strokeEllipse(in: ringRect)
            }
        }

        var cols = breedColors(cat.breed)
        if cat.hitFlash > 0.2 {
            cols.body = UIColor.blendARGB(cols.body, 0xFFFFFFFF, ratio: CGFloat(cat.hitFlash * 0.75))
        }

        c.saveGState()
        let dir: CGFloat = cat.facingRight ? 1.0 : -1.0
        c.translateBy(x: px, y: py)
        c.scaleBy(x: dir * catScale, y: catScale)

        if cat.state == .roll {
            c.translateBy(x: 0, y: -u * 0.44)
            c.rotate(by: CGFloat(cat.rollDeg) * .pi / 180.0)
            let r = u * 0.42
            let arcRect = CGRect(x: -r, y: -r, width: r * 2, height: r * 2)
            c.setFillColor(cgColor(cols.body))
            c.fillEllipse(in: arcRect)

            let p1 = CGMutablePath()
            addOvalArc(to: p1, in: arcRect, startDeg: -40, sweepDeg: 150, useCenter: true)
            c.setFillColor(cgColor(cols.patch))
            c.addPath(p1)
            c.fillPath()

            let p2 = CGMutablePath()
            addOvalArc(to: p2, in: arcRect, startDeg: 0, sweepDeg: 240, useCenter: false)
            c.setStrokeColor(cgColor(factionCol))
            c.setLineWidth(u * 0.055)
            c.addPath(p2)
            c.strokePath()

            c.restoreGState()
            if showBadge {
                drawOverheadBadge(c, cx: px, topY: py - u * 1.15 * catScale, u: u, accent: factionCol, label: badgeLabel)
            }
            return
        }

        c.rotate(by: CGFloat(cat.tiltDeg) * .pi / 180.0)
        let sqY = CGFloat(cat.squashY)
        c.scaleBy(x: 1.0 / sqrt(max(0.1, sqY)), y: sqY)

        let arch = CGFloat(cat.backArch)
        let legHeight = u * (0.48 + 0.24 * arch)
        let hipX = -u * (0.58 - 0.18 * arch)
        let shoulderX = u * (0.36 - 0.08 * arch)
        let hipY = -legHeight
        let shoulderY = -legHeight - u * 0.04
        let archPeakY = -legHeight - u * (0.34 + 0.40 * arch)
        let bellyArchY = -legHeight + u * (0.04 - 0.32 * arch)

        // 1. Tail
        let tailWag = CGFloat(sin(cat.tailPhase)) * (0.22 + 0.25 * arch)
        c.setStrokeColor(cgColor(cat.breed == .blackCat ? 0xFF282D3A : cols.patch))
        c.setLineWidth(u * (0.13 + 0.14 * arch))
        c.beginPath()
        c.move(to: CGPoint(x: hipX - u * 0.10, y: hipY - u * 0.14))
        if arch > 0.45 {
            c.addCurve(to: CGPoint(x: hipX - u * (0.45 - 0.20 * tailWag), y: hipY - u * 0.35),
                       control1: CGPoint(x: hipX - u * 0.48, y: hipY - u * 0.72),
                       control2: CGPoint(x: hipX - u * (0.68 + 0.12 * tailWag), y: hipY - u * 0.92))
        } else {
            c.addCurve(to: CGPoint(x: hipX - u * (0.56 - 0.22 * tailWag), y: hipY - u * 0.95),
                       control1: CGPoint(x: hipX - u * 0.45, y: hipY - u * 0.18),
                       control2: CGPoint(x: hipX - u * (0.72 + 0.14 * tailWag), y: hipY - u * 0.68))
        }
        c.strokePath()

        // 2. Far legs
        let walkSwing: CGFloat = cat.state == .walk ? CGFloat(sin(cat.walkPhase)) * 26.0 : 0
        let farLegCol = UIColor.blendARGB(cols.body, 0xFF000000, ratio: 0.16)
        drawLeg(c, x: hipX + u * 0.08, y: hipY + u * 0.04, len: legHeight, thick: u * 0.13, angleDeg: -walkSwing, col: farLegCol)
        drawLeg(c, x: shoulderX - u * 0.08, y: shoulderY + u * 0.04, len: legHeight, thick: u * 0.12, angleDeg: walkSwing, col: farLegCol)

        // 3. Torso
        let torsoPath = CGMutablePath()
        torsoPath.move(to: CGPoint(x: hipX - u * 0.18, y: hipY + u * 0.02))
        torsoPath.addCurve(to: CGPoint(x: shoulderX + u * 0.16, y: shoulderY - u * 0.12),
                           control1: CGPoint(x: hipX - u * 0.12, y: archPeakY),
                           control2: CGPoint(x: shoulderX + u * 0.04, y: archPeakY))
        torsoPath.addQuadCurve(to: CGPoint(x: shoulderX + u * 0.02, y: shoulderY + u * 0.16),
                               control: CGPoint(x: shoulderX + u * 0.22, y: shoulderY + u * 0.14))
        torsoPath.addCurve(to: CGPoint(x: hipX - u * 0.18, y: hipY + u * 0.02),
                           control1: CGPoint(x: shoulderX - u * 0.12, y: bellyArchY),
                           control2: CGPoint(x: hipX + u * 0.16, y: bellyArchY))
        torsoPath.closeSubpath()
        c.setFillColor(cgColor(cols.body))
        c.addPath(torsoPath)
        c.fillPath()

        if cat.breed == .blackCat {
            c.setStrokeColor(cgColor(0x5552F278))
            c.setLineWidth(u * 0.026)
            c.addPath(torsoPath)
            c.strokePath()
        }

        // 4. Spine Hackle Bristles
        if arch > 0.25 {
            let bristle = (arch - 0.25) / 0.75
            c.setStrokeColor(cgColor(cat.breed == .blackCat ? 0xFF343B4D : cols.patch))
            c.setLineWidth(u * 0.040)
            for i in 0..<9 {
                let t = 0.08 + (CGFloat(i) / 8.0) * 0.84
                let omt = 1.0 - t
                let sx = omt * omt * (hipX - u * 0.14) + 2 * omt * t * ((hipX + shoulderX) * 0.5) + t * t * (shoulderX + u * 0.12)
                let sy = omt * omt * (hipY - u * 0.06) + 2 * omt * t * (archPeakY + u * 0.06) + t * t * (shoulderY - u * 0.14)
                let len = u * (0.08 + 0.11 * bristle * (1.0 - abs(t - 0.5) * 0.7))
                c.beginPath()
                c.move(to: CGPoint(x: sx, y: sy + u * 0.03))
                c.addLine(to: CGPoint(x: sx + (t - 0.5) * 0.65 * len, y: sy - len))
                c.strokePath()
            }
        }

        // Markings
        c.setFillColor(cgColor(cols.patch))
        if cat.breed == .cowCat {
            let midX = (hipX + shoulderX) * 0.5
            let midY = (archPeakY + bellyArchY) * 0.45
            let r1 = u * 0.19, r2 = u * 0.13
            c.fillEllipse(in: CGRect(x: midX - u * 0.10 - r1, y: midY - r1, width: r1 * 2, height: r1 * 2))
            c.fillEllipse(in: CGRect(x: midX + u * 0.14 - r2, y: midY + u * 0.04 - r2, width: r2 * 2, height: r2 * 2))
        } else if cat.breed == .calicoCat {
            let midX = (hipX + shoulderX) * 0.5
            let midY = (archPeakY + bellyArchY) * 0.45
            let r1 = u * 0.20, r2 = u * 0.16
            c.fillEllipse(in: CGRect(x: midX - u * 0.12 - r1, y: midY - u * 0.02 - r1, width: r1 * 2, height: r1 * 2))
            c.setFillColor(cgColor(cols.second))
            c.fillEllipse(in: CGRect(x: midX + u * 0.13 - r2, y: midY + u * 0.03 - r2, width: r2 * 2, height: r2 * 2))
        } else if cat.breed == .tabbyCat || cat.breed == .maodieOrange {
            c.setStrokeColor(cgColor(cols.patch))
            c.setLineWidth(u * 0.052)
            for i in 0..<4 {
                let sx = hipX + (shoulderX - hipX) * (0.24 + CGFloat(i) * 0.17)
                c.beginPath()
                c.move(to: CGPoint(x: sx, y: archPeakY + u * 0.16))
                c.addLine(to: CGPoint(x: sx + u * 0.03, y: bellyArchY - u * 0.04))
                c.strokePath()
            }
        }

        // 5. Near Legs / Attack Paw
        drawLeg(c, x: hipX - u * 0.06, y: hipY + u * 0.04, len: legHeight, thick: u * 0.14, angleDeg: walkSwing, col: cols.body)
        if cat.state == .melee1 || cat.state == .melee2 || cat.state == .airSlash || cat.state == .ultimate {
            drawLeg(c, x: shoulderX + u * 0.06, y: shoulderY + u * 0.02, len: u * 0.72, thick: u * 0.13, angleDeg: -84, col: cols.body)
        } else if cat.state == .melee3 {
            drawLeg(c, x: shoulderX + u * 0.06, y: shoulderY + u * 0.02, len: u * 0.74, thick: u * 0.13, angleDeg: -124, col: cols.body)
        } else if cat.state == .slamLeap {
            drawLeg(c, x: shoulderX + u * 0.06, y: shoulderY + u * 0.02, len: u * 0.64, thick: u * 0.14, angleDeg: -112, col: cols.body)
        } else if cat.state == .slamImpact {
            drawLeg(c, x: shoulderX + u * 0.08, y: shoulderY + u * 0.04, len: u * 0.60, thick: u * 0.14, angleDeg: 34, col: cols.body)
        } else {
            drawLeg(c, x: shoulderX + u * 0.04, y: shoulderY + u * 0.04, len: legHeight, thick: u * 0.13, angleDeg: -walkSwing, col: cols.body)
        }

        // 6. Head & Face
        let hx = shoulderX + u * (0.30 - 0.05 * arch)
        let hy = shoulderY - u * (0.28 - 0.06 * arch)
        let headR = u * (cat.breed == .maodieOrange ? 0.44 : 0.39)

        let earAngle = CGFloat(cat.earFlatten) * 64.0
        drawEar(c, x: hx - headR * 0.42, y: hy - headR * 0.66, size: u * 0.24, angleDeg: -14 - earAngle, color: cols.patch)
        drawEar(c, x: hx + headR * 0.28, y: hy - headR * 0.68, size: u * 0.24, angleDeg: 10 - earAngle * 0.85,
                color: cat.breed == .calicoCat ? cols.second : cols.patch)

        let headRect = CGRect(x: hx - headR * 1.06, y: hy - headR * 0.94, width: headR * 2.12, height: headR * 1.84)
        c.setFillColor(cgColor(cols.body))
        c.fillEllipse(in: headRect)

        if cat.breed == .cowCat || cat.breed == .calicoCat {
            let p = CGMutablePath()
            addOvalArc(to: p, in: headRect, startDeg: 185, sweepDeg: 155, useCenter: false)
            p.addLine(to: CGPoint(x: hx + headR * 0.24, y: hy - headR * 0.08))
            p.addLine(to: CGPoint(x: hx - headR * 0.96, y: hy + headR * 0.12))
            p.closeSubpath()
            c.setFillColor(cgColor(cols.patch))
            c.addPath(p)
            c.fillPath()
        }

        let ex = hx + headR * 0.40
        let ey = hy - headR * 0.12
        c.setFillColor(cgColor(cols.eye))
        c.fillEllipse(in: CGRect(x: ex - u * 0.115, y: ey - u * 0.09, width: u * 0.23, height: u * 0.18))
        c.setFillColor(cgColor(0xFF111319))
        c.fillEllipse(in: CGRect(x: ex - u * 0.032, y: ey - u * 0.075, width: u * 0.08, height: u * 0.15))
        c.setStrokeColor(cgColor(cols.patch))
        c.setLineWidth(u * 0.052)
        c.beginPath()
        c.move(to: CGPoint(x: ex - u * 0.12, y: ey - u * 0.13))
        c.addLine(to: CGPoint(x: ex + u * 0.13, y: ey - u * 0.05))
        c.strokePath()

        let nr = u * 0.052
        c.setFillColor(cgColor(cols.nose))
        c.fillEllipse(in: CGRect(x: hx + headR * 0.82 - nr, y: hy + headR * 0.12 - nr, width: nr * 2, height: nr * 2))

        let mx = hx + headR * 0.68
        let my = hy + headR * 0.34
        if cat.jawOpen > 0.12 {
            let mh = u * 0.21 * CGFloat(cat.jawOpen)
            let mw = u * (0.14 + 0.07 * CGFloat(cat.jawOpen))
            c.setFillColor(cgColor(0xFFC9444A))
            c.fillEllipse(in: CGRect(x: mx - mw, y: my - mh * 0.45, width: mw * 2, height: mh * 1.45))
            if cat.jawOpen > 0.55 {
                let fr = u * 0.034
                c.setFillColor(cgColor(0xFFFFFFFF))
                c.fillEllipse(in: CGRect(x: mx + mw * 0.46 - fr, y: my - mh * 0.14 - fr, width: fr * 2, height: fr * 2))
            }
        } else {
            c.setStrokeColor(cgColor(0xFF2B2424))
            c.setLineWidth(u * 0.038)
            c.beginPath()
            c.move(to: CGPoint(x: mx - u * 0.08, y: my))
            c.addLine(to: CGPoint(x: mx + u * 0.12, y: my - u * 0.03))
            c.strokePath()
        }

        if cat.state == .hissGuard {
            let p = CGMutablePath()
            addOvalArc(to: p, in: CGRect(x: -u * 0.25, y: -u * 1.48, width: u * 1.50, height: u * 1.52), startDeg: -62, sweepDeg: 124, useCenter: false)
            c.setStrokeColor(cgColor(cat.justGuardWindow ? 0xFF38D9E8 : 0x8838D9E8))
            c.setLineWidth(u * (cat.justGuardWindow ? 0.085 : 0.045))
            c.addPath(p)
            c.strokePath()
        }

        if cat.superArmorTimer > 0 {
            let r = u * 1.05
            let armorRect = CGRect(x: -r, y: -u * 0.64 - r, width: r * 2, height: r * 2)
            c.setFillColor(cgColor(0x28FFD166))
            c.fillEllipse(in: armorRect)
            c.setStrokeColor(cgColor(0xEEFFD166))
            c.setLineWidth(u * 0.055)
            c.strokeEllipse(in: armorRect)
        }

        if cat.state == .laowuCharge {
            let r = u * (1.15 - 0.32 * CGFloat(cat.chargeRatio))
            c.setStrokeColor(cgColor(0xCCF5A623))
            c.setLineWidth(u * (0.035 + 0.05 * CGFloat(cat.chargeRatio)))
            c.strokeEllipse(in: CGRect(x: -r, y: -u * 0.64 - r, width: r * 2, height: r * 2))
        }

        c.restoreGState()

        if showBadge {
            let topY = py - u * (1.42 + 0.30 * arch) * catScale
            let col: UInt32 = cat.superArmorTimer > 0 ? 0xFFFFD166 : factionCol
            let lbl = cat.superArmorTimer > 0 ? "\(badgeLabel) · 霸体" : badgeLabel
            drawOverheadBadge(c, cx: px, topY: topY, u: u, accent: col, label: lbl)
        }
    }

    private func drawOverheadBadge(_ c: CGContext, cx: CGFloat, topY: CGFloat, u: CGFloat, accent: UInt32, label: String) {
        let isFriendly = label.hasPrefix("我方")
        let ts = u * (isFriendly ? 0.22 : 0.18)
        let font = UIFont.systemFont(ofSize: ts, weight: .bold)
        let tw = measureTextWidth(label, font: font)
        let padX = u * 0.13
        let padY = u * 0.07
        let rect = CGRect(x: cx - tw * 0.5 - padX, y: topY - ts - padY * 1.4, width: tw + padX * 2, height: ts + padY * 1.4)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: u * 0.09).cgPath
        c.setFillColor(cgColor(isFriendly ? accent : 0xCC111319))
        c.addPath(path)
        c.fillPath()
        c.setStrokeColor(cgColor(accent))
        c.setLineWidth(max(1.8, u * 0.022))
        c.addPath(path)
        c.strokePath()

        drawText(label, x: cx, baselineY: topY - padY * 0.9, font: font, color: isFriendly ? 0xFF0B1117 : accent, align: .center)

        c.setFillColor(cgColor(accent))
        c.beginPath()
        c.move(to: CGPoint(x: cx - u * 0.075, y: topY + u * 0.02))
        c.addLine(to: CGPoint(x: cx + u * 0.075, y: topY + u * 0.02))
        c.addLine(to: CGPoint(x: cx, y: topY + u * 0.13))
        c.closePath()
        c.fillPath()
    }

    private func drawLeg(_ c: CGContext, x: CGFloat, y: CGFloat, len: CGFloat, thick: CGFloat, angleDeg: CGFloat, col: UInt32) {
        c.saveGState()
        c.translateBy(x: x, y: y)
        c.rotate(by: angleDeg * .pi / 180.0)
        c.setFillColor(cgColor(col))
        let r1 = CGRect(x: -thick * 0.55, y: -thick * 0.2, width: thick * 1.10, height: len + thick * 0.2)
        c.addPath(UIBezierPath(roundedRect: r1, cornerRadius: thick * 0.45).cgPath)
        c.fillPath()
        let r2 = CGRect(x: -thick * 0.52, y: len - thick * 0.55, width: thick * 1.37, height: thick * 0.67)
        c.fillEllipse(in: r2)
        c.restoreGState()
    }

    private func drawEar(_ c: CGContext, x: CGFloat, y: CGFloat, size: CGFloat, angleDeg: CGFloat, color: UInt32) {
        c.saveGState()
        c.translateBy(x: x, y: y)
        c.rotate(by: angleDeg * .pi / 180.0)
        c.setFillColor(cgColor(color))
        c.beginPath()
        c.move(to: CGPoint(x: -size * 0.52, y: size * 0.34))
        c.addLine(to: CGPoint(x: 0, y: -size * 0.84))
        c.addLine(to: CGPoint(x: size * 0.52, y: size * 0.34))
        c.closePath()
        c.fillPath()
        c.restoreGState()
    }

    func drawDayunTrucks(_ c: CGContext, trucks: [DayunTruck], w: CGFloat, h: CGFloat, baseU: CGFloat) {
        for tr in trucks {
            let footY = Self.laneToScreenY(tr.laneY, h: h)
            let u = baseU * Self.laneScale(tr.laneY)

            if tr.sealTimer > 0 {
                let p = CGFloat(tr.sealTimer / 0.55)
                let a = UInt32(p * 230)
                let sealX = tr.fromLeft ? w * 0.14 : w * 0.86
                let r = u * (1.8 + (1 - p) * 0.5)
                c.setStrokeColor(cgColor((a << 24) | 0x00F5A623))
                c.setLineWidth(u * 0.045)
                let sRect = CGRect(x: sealX - r, y: footY - r * 0.28, width: r * 2, height: r * 0.56)
                c.strokeEllipse(in: sRect)
                c.setLineWidth(u * 0.028)
                c.strokeEllipse(in: sRect.insetBy(dx: r * 0.22, dy: r * 0.06))
            }

            c.saveGState()
            c.translateBy(x: CGFloat(tr.x), y: footY)
            c.scaleBy(x: tr.fromLeft ? 1 : -1, y: 1)

            c.setFillColor(cgColor(0x77000000))
            c.fillEllipse(in: CGRect(x: -u * 1.95, y: -u * 0.16, width: u * 3.90, height: u * 0.34))

            c.setFillColor(cgColor(0x40FFF0A8))
            c.beginPath()
            c.move(to: CGPoint(x: u * 1.65, y: -u * 0.58))
            c.addLine(to: CGPoint(x: u * 3.45, y: -u * 0.95))
            c.addLine(to: CGPoint(x: u * 3.45, y: -u * 0.08))
            c.addLine(to: CGPoint(x: u * 1.65, y: -u * 0.34))
            c.closePath()
            c.fillPath()

            c.setFillColor(cgColor(0xFFDDE3EC))
            c.addPath(UIBezierPath(roundedRect: CGRect(x: -u * 1.90, y: -u * 1.85, width: u * 2.28, height: u * 1.43), cornerRadius: u * 0.08).cgPath)
            c.fillPath()

            c.setFillColor(cgColor(0xFF1D5FD6))
            c.fill(CGRect(x: -u * 1.88, y: -u * 1.25, width: u * 2.24, height: u * 0.33))

            c.saveGState()
            if !tr.fromLeft { c.scaleBy(x: -1, y: 1) }
            drawText("大运重卡", x: tr.fromLeft ? -u * 0.76 : u * 0.76, baselineY: -u * 0.98, font: UIFont.systemFont(ofSize: u * 0.34, weight: .bold), color: 0xFFFFFFFF, align: .center)
            c.restoreGState()

            c.setFillColor(cgColor(0xFF1A56C4))
            c.addPath(UIBezierPath(roundedRect: CGRect(x: u * 0.44, y: -u * 1.72, width: u * 1.26, height: u * 1.34), cornerRadius: u * 0.14).cgPath)
            c.fillPath()

            c.setFillColor(cgColor(0xFF8ED8F8))
            c.addPath(UIBezierPath(roundedRect: CGRect(x: u * 0.96, y: -u * 1.56, width: u * 0.66, height: u * 0.54), cornerRadius: u * 0.08).cgPath)
            c.fillPath()

            c.setFillColor(cgColor(0xFFB8C4D4))
            c.fill(CGRect(x: u * 1.48, y: -u * 0.92, width: u * 0.24, height: u * 0.44))
            c.setFillColor(cgColor(0xFFFFF4B8))
            let hr = u * 0.11
            c.fillEllipse(in: CGRect(x: u * 1.66 - hr, y: -u * 0.56 - hr, width: hr * 2, height: hr * 2))

            c.setFillColor(cgColor(0xFF161922))
            c.fill(CGRect(x: -u * 1.85, y: -u * 0.44, width: u * 3.53, height: u * 0.20))

            let wheelXs: [CGFloat] = [-u * 1.38, -u * 0.42, u * 1.18]
            let rad = CGFloat(tr.wheelDeg) * .pi / 180.0
            for wx in wheelXs {
                let wr = u * 0.28, ir = u * 0.13
                c.setFillColor(cgColor(0xFF14161D))
                c.fillEllipse(in: CGRect(x: wx - wr, y: -u * 0.28 - wr, width: wr * 2, height: wr * 2))
                c.setFillColor(cgColor(0xFF9EA8BA))
                c.fillEllipse(in: CGRect(x: wx - ir, y: -u * 0.28 - ir, width: ir * 2, height: ir * 2))
                c.setStrokeColor(cgColor(0xFF2B3140))
                c.setLineWidth(u * 0.04)
                c.beginPath()
                c.move(to: CGPoint(x: wx - cos(rad) * u * 0.12, y: -u * 0.28 - sin(rad) * u * 0.12))
                c.addLine(to: CGPoint(x: wx + cos(rad) * u * 0.12, y: -u * 0.28 + sin(rad) * u * 0.12))
                c.strokePath()
            }
            c.restoreGState()
        }
    }

    func drawEffects(_ c: CGContext, waves: [SonicWave], shocks: [Shockwave], slashes: [SlashEffect], sparks: [HitSpark], bubbles: [FloatingBubble], u: CGFloat) {
        c.setLineCap(.round)
        for sl in slashes {
            let p = CGFloat(sl.life / sl.maxLife)
            let a = UInt32((1 - p) * 255)
            c.saveGState()
            c.translateBy(x: CGFloat(sl.x), y: CGFloat(sl.y))
            c.scaleBy(x: sl.facingRight ? 1 : -1, y: 1)
            c.rotate(by: CGFloat(sl.angleDeg) * .pi / 180.0)
            c.setStrokeColor(cgColor((sl.color & 0x00FFFFFF) | (a << 24)))
            for k in -1...1 {
                let r = u * (0.65 + 0.16 * p) * CGFloat(sl.scale)
                c.setLineWidth(u * (0.07 - 0.038 * p) * (k == 0 ? 1.25 : 0.85))
                let path = CGMutablePath()
                addOvalArc(to: path, in: CGRect(x: -r, y: -r + CGFloat(k) * u * 0.15, width: r * 2, height: r * 2), startDeg: -58, sweepDeg: 116, useCenter: false)
                c.addPath(path)
                c.strokePath()
            }
            c.restoreGState()
        }

        for sp in sparks {
            let p = CGFloat(sp.life / sp.maxLife)
            let a = UInt32((1 - p) * 255)
            c.setStrokeColor(cgColor((sp.color & 0x00FFFFFF) | (a << 24)))
            c.setLineWidth(CGFloat(sp.size) * (1 - p * 0.5))
            c.beginPath()
            c.move(to: CGPoint(x: CGFloat(sp.x), y: CGFloat(sp.y)))
            c.addLine(to: CGPoint(x: CGFloat(sp.x - sp.vx * 0.032), y: CGFloat(sp.y - sp.vy * 0.032)))
            c.strokePath()
        }

        for w in waves {
            let a = UInt32(max(0, min(1, w.alpha)) * 255)
            let col = (w.color & 0x00FFFFFF) | (a << 24)
            let wr = CGFloat(w.radius), wx = CGFloat(w.x), wy = CGFloat(w.screenY)
            c.setStrokeColor(cgColor(col))
            c.setLineWidth(u * (0.06 + 0.075 * CGFloat(w.power)))
            let arcRect = CGRect(x: wx - wr, y: wy - wr, width: wr * 2, height: wr * 2)
            let p1 = CGMutablePath()
            addOvalArc(to: p1, in: arcRect, startDeg: w.fromLeft ? -58 : 122, sweepDeg: 116, useCenter: false)
            c.addPath(p1)
            c.strokePath()

            let innerRect = arcRect.insetBy(dx: wr * 0.26, dy: wr * 0.26)
            c.setLineWidth(u * 0.042)
            let p2 = CGMutablePath()
            addOvalArc(to: p2, in: innerRect, startDeg: w.fromLeft ? -48 : 132, sweepDeg: 96, useCenter: false)
            c.addPath(p2)
            c.strokePath()

            if let lbl = w.label {
                drawText(lbl, x: wx, baselineY: wy - wr * 0.34, font: UIFont.systemFont(ofSize: u * (0.27 + 0.15 * CGFloat(w.power)), weight: .bold), color: col, align: .center)
            }
        }

        for s in shocks {
            let a = UInt32(max(0, min(1, s.alpha)) * 235)
            c.setStrokeColor(cgColor((s.color & 0x00FFFFFF) | (a << 24)))
            c.setLineWidth(u * 0.09 * CGFloat(s.alpha))
            let sr = CGFloat(s.radius)
            c.strokeEllipse(in: CGRect(x: CGFloat(s.x) - sr, y: CGFloat(s.y) - sr * 0.24, width: sr * 2, height: sr * 0.48))
        }

        for b in bubbles {
            let p = CGFloat(b.life / b.maxLife)
            let alpha = p < 0.72 ? 1.0 : (1.0 - p) / 0.28
            let a = UInt32(max(0, min(1, alpha)) * 242)
            let pop = p < 0.12 ? (0.68 + 0.32 * (p / 0.12)) : 1.0
            let ts = u * 0.25 * CGFloat(b.scale) * pop
            let font = UIFont.systemFont(ofSize: ts, weight: .bold)
            let tw = measureTextWidth(b.text, font: font)
            let padX = u * 0.18 * CGFloat(b.scale)
            let padY = u * 0.10 * CGFloat(b.scale)
            let bx = CGFloat(b.x), by = CGFloat(b.y)
            let rect = CGRect(x: bx - tw * 0.5 - padX, y: by - ts * 0.85 - padY, width: tw + padX * 2, height: ts * 1.07 + padY * 2)
            c.setFillColor(cgColor((b.bgColor & 0x00FFFFFF) | (a << 24)))
            c.addPath(UIBezierPath(roundedRect: rect, cornerRadius: u * 0.14).cgPath)
            c.fillPath()
            drawText(b.text, x: bx, baselineY: by, font: font, color: (b.textColor & 0x00FFFFFF) | (a << 24), align: .center)
        }
    }

    func drawCatPortrait(_ c: CGContext, cat: CatFighter, cx: CGFloat, cy: CGFloat, u: CGFloat) {
        let cols = breedColors(cat.breed)
        c.saveGState()
        c.translateBy(x: cx, y: cy)
        c.scaleBy(x: cat.facingRight ? 1 : -1, y: 1)
        let headR = u * (cat.breed == .maodieOrange ? 0.44 : 0.39)
        drawEar(c, x: -headR * 0.42, y: -headR * 0.66, size: u * 0.26, angleDeg: -68, color: cols.patch)
        drawEar(c, x: headR * 0.28, y: -headR * 0.68, size: u * 0.26, angleDeg: -45, color: cat.breed == .calicoCat ? cols.second : cols.patch)

        let headRect = CGRect(x: -headR * 1.06, y: -headR * 0.94, width: headR * 2.12, height: headR * 1.84)
        c.setFillColor(cgColor(cols.body))
        c.fillEllipse(in: headRect)

        if cat.breed == .cowCat || cat.breed == .calicoCat {
            let p = CGMutablePath()
            addOvalArc(to: p, in: headRect, startDeg: 185, sweepDeg: 155, useCenter: false)
            p.addLine(to: CGPoint(x: headR * 0.24, y: -headR * 0.08))
            p.addLine(to: CGPoint(x: -headR * 0.96, y: headR * 0.12))
            p.closeSubpath()
            c.setFillColor(cgColor(cols.patch))
            c.addPath(p)
            c.fillPath()
        }

        let ex = headR * 0.40, ey = -headR * 0.12
        c.setFillColor(cgColor(cols.eye))
        c.fillEllipse(in: CGRect(x: ex - u * 0.125, y: ey - u * 0.095, width: u * 0.25, height: u * 0.19))
        c.setFillColor(cgColor(0xFF111319))
        c.fillEllipse(in: CGRect(x: ex - u * 0.030, y: ey - u * 0.08, width: u * 0.075, height: u * 0.16))
        c.setStrokeColor(cgColor(cols.patch))
        c.setLineWidth(u * 0.056)
        c.beginPath()
        c.move(to: CGPoint(x: ex - u * 0.13, y: ey - u * 0.14))
        c.addLine(to: CGPoint(x: ex + u * 0.14, y: ey - u * 0.04))
        c.strokePath()

        let nr = u * 0.054
        c.setFillColor(cgColor(cols.nose))
        c.fillEllipse(in: CGRect(x: headR * 0.82 - nr, y: headR * 0.12 - nr, width: nr * 2, height: nr * 2))

        c.setFillColor(cgColor(0xFFC9444A))
        c.fillEllipse(in: CGRect(x: headR * 0.48, y: headR * 0.24, width: headR * 0.42, height: headR * 0.38))
        let fr = u * 0.042
        c.setFillColor(cgColor(0xFFFFFFFF))
        c.fillEllipse(in: CGRect(x: headR * 0.78 - fr, y: headR * 0.31 - fr, width: fr * 2, height: fr * 2))
        c.restoreGState()
    }
}
