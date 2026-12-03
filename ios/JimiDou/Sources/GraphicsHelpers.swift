import UIKit

extension UIColor {
    convenience init(argb: UInt32) {
        let a = CGFloat((argb >> 24) & 0xFF) / 255.0
        let r = CGFloat((argb >> 16) & 0xFF) / 255.0
        let g = CGFloat((argb >> 8) & 0xFF) / 255.0
        let b = CGFloat(argb & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: a)
    }

    static func blendARGB(_ c1: UInt32, _ c2: UInt32, ratio: CGFloat) -> UInt32 {
        let inv = 1.0 - ratio
        let r1 = CGFloat((c1 >> 16) & 0xFF), g1 = CGFloat((c1 >> 8) & 0xFF), b1 = CGFloat(c1 & 0xFF)
        let r2 = CGFloat((c2 >> 16) & 0xFF), g2 = CGFloat((c2 >> 8) & 0xFF), b2 = CGFloat(c2 & 0xFF)
        let r = UInt32(max(0, min(255, r1 * inv + r2 * ratio)))
        let g = UInt32(max(0, min(255, g1 * inv + g2 * ratio)))
        let b = UInt32(max(0, min(255, b1 * inv + b2 * ratio)))
        return 0xFF000000 | (r << 16) | (g << 8) | b
    }
}

func cgColor(_ argb: UInt32) -> CGColor {
    return UIColor(argb: argb).cgColor
}

/// Draws an elliptical arc matching Android's `Canvas.drawArc(rect, startAngleDeg, sweepAngleDeg, useCenter, paint)`
func addOvalArc(to path: CGMutablePath, in rect: CGRect, startDeg: CGFloat, sweepDeg: CGFloat, useCenter: Bool) {
    guard rect.width > 0.001, rect.height > 0.001 else { return }
    let cx = rect.midX
    let cy = rect.midY
    let rx = rect.width * 0.5
    let ry = rect.height * 0.5
    var t = CGAffineTransform(translationX: cx, y: cy).scaledBy(x: rx, y: ry)
    let startRad = startDeg * .pi / 180.0
    let endRad = (startDeg + sweepDeg) * .pi / 180.0
    if useCenter {
        path.move(to: CGPoint(x: cx, y: cy))
    }
    // In UIKit's top-left origin CGContext, clockwise: false visually sweeps clockwise (+angle).
    path.addArc(center: .zero, radius: 1.0, startAngle: startRad, endAngle: endRad, clockwise: sweepDeg < 0, transform: t)
    if useCenter {
        path.closeSubpath()
    }
}

enum TextAlign {
    case left, center, right
}

func drawText(_ text: String, x: CGFloat, baselineY: CGFloat, font: UIFont, color: UInt32, align: TextAlign = .center) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: UIColor(argb: color)
    ]
    let ns = text as NSString
    let size = ns.size(withAttributes: attrs)
    let drawX: CGFloat
    switch align {
    case .left: drawX = x
    case .center: drawX = x - size.width * 0.5
    case .right: drawX = x - size.width
    }
    let drawY = baselineY - font.ascender
    ns.draw(at: CGPoint(x: drawX, y: drawY), withAttributes: attrs)
}

func measureTextWidth(_ text: String, font: UIFont) -> CGFloat {
    return (text as NSString).size(withAttributes: [.font: font]).width
}
