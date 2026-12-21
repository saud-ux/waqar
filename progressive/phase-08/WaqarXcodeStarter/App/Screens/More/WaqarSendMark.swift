import SwiftUI

/// The app's logo for a sent note (D227): two arches over a sand ground line, exactly as in
/// «48-send-all» number 7 «الشعار ينرسم». Its units are those of the 1024 icon, centred on 0.
enum WaqarSendMark {
    /// M-294 312V20Q-294 -164 0 -335Q294 -164 294 20V312
    static let outer: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -294, y: 312))
        p.addLine(to: CGPoint(x: -294, y: 20))
        p.addQuadCurve(to: CGPoint(x: 0, y: -335), control: CGPoint(x: -294, y: -164))
        p.addQuadCurve(to: CGPoint(x: 294, y: 20), control: CGPoint(x: 294, y: -164))
        p.addLine(to: CGPoint(x: 294, y: 312))
        return p
    }()

    /// M-185 313V58Q-185 -67 0 -172Q185 -67 185 58V313
    static let inner: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -185, y: 313))
        p.addLine(to: CGPoint(x: -185, y: 58))
        p.addQuadCurve(to: CGPoint(x: 0, y: -172), control: CGPoint(x: -185, y: -67))
        p.addQuadCurve(to: CGPoint(x: 185, y: 58), control: CGPoint(x: 185, y: -67))
        p.addLine(to: CGPoint(x: 185, y: 313))
        return p
    }()

    /// M-212 340Q0 310 211 340
    static let ground: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -212, y: 340))
        p.addQuadCurve(to: CGPoint(x: 211, y: 340), control: CGPoint(x: 0, y: 310))
        return p
    }()

    /// M-84 118l58 58L88 46
    static let tick: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -84, y: 118))
        p.addLine(to: CGPoint(x: -26, y: 176))
        p.addLine(to: CGPoint(x: 88, y: 46))
        return p
    }()

    /// How far below the centre the ground line stands.
    static let groundY: CGFloat = 332
    static let sand = Color(hex: 0xD7C49E)
    /// The logo's greens; dark appearance uses the night greens (owner, D227).
    static let outerColor = Color(light: 0x234F40, dark: 0xB9D3C2)
    static let innerColor = Color(light: 0x748D7B, dark: 0x7FA68E)

    /// Draws the logo at `center`, `scale` points to a unit. `outerGrown` and `innerGrown` say how far
    /// each arch has grown from its two feet (1 = they met at the top); `check` how much of the check is
    /// drawn inside, in the outer green, never gold.
    static func draw(in context: GraphicsContext, center: CGPoint, scale: CGFloat,
                     outerGrown: CGFloat, innerGrown: CGFloat, check: CGFloat) {
        var c = context
        c.translateBy(x: center.x, y: center.y)
        c.scaleBy(x: scale, y: scale)
        grow(ground, 1, in: c, color: sand, width: 17, opacity: 0.86)
        grow(outer, outerGrown, in: c, color: outerColor, width: 40)
        grow(inner, innerGrown, in: c, color: innerColor, width: 31)
        if check > 0 {
            c.stroke(tick.trimmedPath(from: 0, to: min(check, 1)), with: .color(outerColor),
                     style: StrokeStyle(lineWidth: 40, lineCap: .round, lineJoin: .round))
        }
    }

    /// An arch grows from both its feet at once and meets itself at the top.
    private static func grow(_ path: Path, _ t: CGFloat, in context: GraphicsContext,
                             color: Color, width: CGFloat, opacity: Double = 1) {
        guard t > 0 else { return }
        var c = context
        c.opacity = opacity
        let style = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        if t >= 1 {
            c.stroke(path, with: .color(color), style: style)
            return
        }
        var piece = path.trimmedPath(from: 0, to: t / 2)
        piece.addPath(path.trimmedPath(from: 1 - t / 2, to: 1))
        c.stroke(piece, with: .color(color), style: style)
    }

    /// The design's easings, both cubic.
    static func inOut(_ t: CGFloat) -> CGFloat {
        t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }

    static func easeOut(_ t: CGFloat) -> CGFloat { 1 - pow(1 - t, 3) }
}
