import SwiftUI
import WaqarPresentationCore

/// The «رمضان» page theme approved on 2026-11-19 (D75): cream paper with small flowers, blue and gold
/// ornamental bands, and a blue mihrab arch in a floral frame with a crescent, stars and two hanging
/// lanterns. Drawn in code (no image asset); the reference picture the owner shared is not bundled.
enum WaqarRamadanTheme {
    static let cream = Color(hex: 0xFBF4E6)
    static let paper = Color(hex: 0xF7EEDC)
    static let blue = Color(hex: 0x3D6A9C)
    static let blueDeep = Color(hex: 0x2A4E78)
    static let gold = Color(hex: 0xE6AD4E)
    static let goldLight = Color(hex: 0xF3C46E)
    static let pink = Color(hex: 0xE59AA6)
    static let sky = Color(hex: 0x8EB3D6)
    static let leaf = Color(hex: 0x8FB38F)
    static let ink = Color(hex: 0x2A3F5F)
}

private typealias R = WaqarRamadanTheme

/// One small four-petal flower, centred on the origin, for the paper and the frame.
private func flowerPath(radius r: CGFloat) -> Path {
    var path = Path()
    for angle in stride(from: 0.0, to: 360.0, by: 90.0) {
        let a = angle * .pi / 180
        let tip = CGPoint(x: cos(a) * r, y: sin(a) * r)
        let left = CGPoint(x: cos(a - 0.6) * r * 0.55, y: sin(a - 0.6) * r * 0.55)
        let right = CGPoint(x: cos(a + 0.6) * r * 0.55, y: sin(a + 0.6) * r * 0.55)
        path.move(to: .zero)
        path.addQuadCurve(to: tip, control: left)
        path.addQuadCurve(to: .zero, control: right)
    }
    return path
}

/// The page: cream paper with a faint repeat of small flowers.
struct WaqarRamadanPaper: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(R.paper))
            let step: CGFloat = 46
            var y: CGFloat = step / 2
            while y < size.height {
                var x: CGFloat = step / 2
                while x < size.width {
                    var flower = context
                    flower.translateBy(x: x, y: y)
                    flower.fill(flowerPath(radius: 7), with: .color(R.gold.opacity(0.10)))
                    flower.fill(Path(ellipseIn: CGRect(x: -2, y: -2, width: 4, height: 4)), with: .color(R.blue.opacity(0.10)))
                    x += step
                }
                y += step
            }
        }
        .accessibilityHidden(true)
    }
}

/// The blue band with gold arches (top) or gold diamonds (bottom).
struct WaqarRamadanBand: View {
    var height: CGFloat
    var bottom = false

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(R.blue))
            let rim = bottom ? CGRect(x: 0, y: 0, width: size.width, height: 6)
                             : CGRect(x: 0, y: size.height - 8, width: size.width, height: 8)
            context.fill(Path(rim), with: .color(R.gold))
            var x: CGFloat = -4
            while x < size.width {
                if bottom {
                    var d = Path()
                    d.move(to: CGPoint(x: x + 24, y: 10)); d.addLine(to: CGPoint(x: x + 34, y: 24))
                    d.addLine(to: CGPoint(x: x + 24, y: 38)); d.addLine(to: CGPoint(x: x + 14, y: 24)); d.closeSubpath()
                    context.fill(d, with: .color(R.gold))
                    context.fill(d.applying(CGAffineTransform(translationX: -(x + 24), y: -24).scaledBy(x: 0.5, y: 0.5)
                        .concatenating(CGAffineTransform(translationX: x + 24, y: 24))), with: .color(R.sky))
                } else {
                    let base = size.height - 8
                    var outer = Path()
                    outer.move(to: CGPoint(x: x, y: base)); outer.addLine(to: CGPoint(x: x, y: 22))
                    outer.addQuadCurve(to: CGPoint(x: x + 24, y: 0), control: CGPoint(x: x, y: 4))
                    outer.addQuadCurve(to: CGPoint(x: x + 48, y: 22), control: CGPoint(x: x + 48, y: 4))
                    outer.addLine(to: CGPoint(x: x + 48, y: base)); outer.closeSubpath()
                    context.fill(outer, with: .color(R.gold))
                    var inner = Path()
                    inner.move(to: CGPoint(x: x + 8, y: base)); inner.addLine(to: CGPoint(x: x + 8, y: 26))
                    inner.addQuadCurve(to: CGPoint(x: x + 24, y: 9), control: CGPoint(x: x + 8, y: 12))
                    inner.addQuadCurve(to: CGPoint(x: x + 40, y: 26), control: CGPoint(x: x + 40, y: 12))
                    inner.addLine(to: CGPoint(x: x + 40, y: base)); inner.closeSubpath()
                    context.fill(inner, with: .color(R.paper))
                    var gem = Path()
                    gem.move(to: CGPoint(x: x + 24, y: 16)); gem.addLine(to: CGPoint(x: x + 28, y: 24))
                    gem.addLine(to: CGPoint(x: x + 24, y: 32)); gem.addLine(to: CGPoint(x: x + 20, y: 24)); gem.closeSubpath()
                    context.fill(gem, with: .color(R.sky))
                }
                x += 50
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// The hero: a floral frame around a blue arch with the crescent, stars and two swinging lanterns,
/// the title in large cream type, a subtitle, and `content` (the countdown) below them.
struct WaqarRamadanArch<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var swing = false
    @State private var twinkle = false

    private let archShape = UnevenRoundedRectangle(topLeadingRadius: WaqarLook.corner(150), bottomLeadingRadius: WaqarLook.corner(8),
                                                   bottomTrailingRadius: WaqarLook.corner(8), topTrailingRadius: WaqarLook.corner(150), style: .continuous)

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .top) {
                // The arch: gold rim, cream gap, blue night.
                archShape.fill(R.gold)
                archShape.fill(R.paper).padding(4)
                ZStack(alignment: .top) {
                    archShape.fill(R.blue)
                    sky
                    lantern(length: 30).offset(x: -96, y: 34)
                    lantern(length: 44).offset(x: 96, y: 34)
                    Capsule().fill(R.gold).frame(width: 46, height: 10).offset(y: -4)
                    VStack(spacing: 6) {
                        Text(title)
                            .font(.system(size: WaqarLook.text(44, .ramadan), weight: .bold, design: .serif))
                            .foregroundStyle(R.cream)
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(R.cream.opacity(0.85))
                            .multilineTextAlignment(.center)
                        content
                            .foregroundStyle(R.cream)
                            .padding(.top, 6)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 96)
                    .padding(.bottom, 20)
                }
                .clipShape(archShape)
                .padding(7)
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            Rectangle()
                .fill(LinearGradient(stops: [.init(color: R.gold, location: 0), .init(color: R.gold, location: 0.5),
                                             .init(color: R.sky, location: 0.5), .init(color: R.sky, location: 1)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 8)
                .padding(.horizontal, 18)
                .padding(.bottom, 12)
        }
        .background { frame }
        .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(6)).strokeBorder(R.blue, lineWidth: 2))
        .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(4)).strokeBorder(R.gold, lineWidth: 1).padding(5))
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) { swing = true }
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) { twinkle = true }
        }
    }

    /// Cream frame with flowers in the corners and along the sides, and a green vine.
    private var frame: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(R.cream))
            var vine = Path()
            vine.move(to: CGPoint(x: 12, y: size.height - 20))
            vine.addCurve(to: CGPoint(x: 14, y: 40), control1: CGPoint(x: 4, y: size.height * 0.6), control2: CGPoint(x: 22, y: size.height * 0.3))
            vine.addQuadCurve(to: CGPoint(x: size.width - 14, y: 40), control: CGPoint(x: size.width / 2, y: -10))
            vine.addCurve(to: CGPoint(x: size.width - 12, y: size.height - 20), control1: CGPoint(x: size.width - 22, y: size.height * 0.3),
                          control2: CGPoint(x: size.width - 4, y: size.height * 0.6))
            context.stroke(vine, with: .color(R.leaf.opacity(0.8)), lineWidth: 1.6)
            let colours = [R.gold, R.pink, R.sky, R.gold]
            let spots: [CGPoint] = [
                CGPoint(x: 24, y: 22), CGPoint(x: 96, y: 12), CGPoint(x: size.width - 96, y: 12), CGPoint(x: size.width - 24, y: 22),
                CGPoint(x: 14, y: size.height * 0.3), CGPoint(x: size.width - 14, y: size.height * 0.32),
                CGPoint(x: 12, y: size.height * 0.55), CGPoint(x: size.width - 12, y: size.height * 0.57),
                CGPoint(x: 16, y: size.height * 0.8), CGPoint(x: size.width - 16, y: size.height * 0.8),
            ]
            for (index, point) in spots.enumerated() {
                var flower = context
                flower.translateBy(x: point.x, y: point.y)
                flower.rotate(by: .degrees(Double(index * 37 % 90)))
                flower.fill(flowerPath(radius: 9), with: .color(colours[index % colours.count]))
                flower.fill(Path(ellipseIn: CGRect(x: -3, y: -3, width: 6, height: 6)), with: .color(R.paper))
                flower.fill(Path(ellipseIn: CGRect(x: 12, y: 6, width: 8, height: 4)), with: .color(R.leaf))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(6)))
        .accessibilityHidden(true)
    }

    /// Crescent and small four-point stars.
    private var sky: some View {
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2 + 6, y: 56)
            var moon = Path(ellipseIn: CGRect(x: c.x - 20, y: c.y - 20, width: 40, height: 40))
            moon = moon.subtracting(Path(ellipseIn: CGRect(x: c.x - 12, y: c.y - 24, width: 36, height: 36)))
            context.fill(moon, with: .color(R.gold))
            let points: [CGPoint] = [
                CGPoint(x: 0.15, y: 0.22), CGPoint(x: 0.26, y: 0.12), CGPoint(x: 0.74, y: 0.13), CGPoint(x: 0.85, y: 0.24),
                CGPoint(x: 0.12, y: 0.45), CGPoint(x: 0.88, y: 0.42), CGPoint(x: 0.2, y: 0.66), CGPoint(x: 0.8, y: 0.68),
                CGPoint(x: 0.34, y: 0.3), CGPoint(x: 0.66, y: 0.32),
            ]
            for point in points {
                let p = CGPoint(x: point.x * size.width, y: point.y * size.height)
                var star = Path()
                star.move(to: CGPoint(x: p.x, y: p.y - 5)); star.addLine(to: CGPoint(x: p.x + 1.6, y: p.y - 1.6))
                star.addLine(to: CGPoint(x: p.x + 5, y: p.y)); star.addLine(to: CGPoint(x: p.x + 1.6, y: p.y + 1.6))
                star.addLine(to: CGPoint(x: p.x, y: p.y + 5)); star.addLine(to: CGPoint(x: p.x - 1.6, y: p.y + 1.6))
                star.addLine(to: CGPoint(x: p.x - 5, y: p.y)); star.addLine(to: CGPoint(x: p.x - 1.6, y: p.y - 1.6))
                star.closeSubpath()
                context.fill(star, with: .color(R.gold))
            }
        }
        .opacity(twinkle ? 1 : 0.7)
        .accessibilityHidden(true)
    }

    private func lantern(length: CGFloat) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(R.gold).frame(width: 1, height: length)
            WaqarLantern().frame(width: 20, height: 38)
        }
        .rotationEffect(.degrees(swing ? 5 : -5), anchor: .top)
        .accessibilityHidden(true)
    }
}

extension View {
    /// A cream card with a double blue and gold rule, for the Ramadan page.
    func waqarRamadanCard() -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(R.cream, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous).strokeBorder(R.blue, lineWidth: 1.5))
            .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(15), style: .continuous).strokeBorder(R.gold.opacity(0.7), lineWidth: 1).padding(4))
    }
}
