import SwiftUI
import UIKit
import WaqarPrayerCore

/// The app-wide design tokens. Since 2026-11-10 (D48) the light values are the warm ivory and
/// forest green of the approved Home (D42/D45), as shown in the Qibla and prayer-times designs the
/// owner chose that day; the dark values stay «فحمي دافئ» (D31). The aqua «أُفق» tone is retired.
enum WaqarHorizonPalette {
    // Light «عاجي وقار» / dark «فحمي دافئ» (D31): every token follows the appearance.
    static let page = Color(light: 0xF5F0E8, dark: 0x121110)
    static let card = Color(light: 0xFFFAF3, dark: 0x1C1A17)
    static let ink = Color(light: 0x25372B, dark: 0xEEE8DF)
    /// About 5:1 on `page` and 5.4:1 on `card` (WCAG AA for body text).
    static let muted = Color(light: 0x6B6459, dark: 0xABA294)
    static let accent = Color(light: 0x254D32, dark: 0xD9B56E)
    static let onAccent = Color(light: 0xFFF9EE, dark: 0x1A1407)
    /// Decorative only (performed-prayer dot, rehal); never carries text.
    static let gold = Color(light: 0xB5873F, dark: 0xD9B56E)
    static let soft = Color(light: 0xE1E5D5, dark: 0x2A2620)
    static let track = Color(light: 0xE7DFD1, dark: 0x2B2722)
    /// Text on the always-dark hero surfaces (skies, night cards, hero gradients): cream in both modes.
    static let onHero = Color(hex: 0xFFF9EC)
    /// Hero gradient (verse card, reading art, leaf header): deep green by day, warm charcoal by night.
    static let heroTop = Color(light: 0x2B5A3C, dark: 0x3A3226)
    static let heroBottom = Color(light: 0x183F29, dark: 0x1E1B17)
    /// Soft gold chip and its text (badges, white days, «رواية حفص» pill).
    static let goldSoft = Color(light: 0xF3EAD6, dark: 0x3A3226)
    static let goldInk = Color(light: 0x6E5530, dark: 0xE3C995)
    /// Quiet neutral chip.
    static let chip = Color(light: 0xEFE8DB, dark: 0x24211D)
    /// Warm shadow of the ivory cards (the approved Home's shadow tone).
    static let shadow = Color(hex: 0x4B3620)
}

/// Card surface of the Home design: white, large radius, soft two-layer shadow instead of a border.
struct WaqarHorizonCard: ViewModifier {
    var radius: CGFloat = 26
    var lifted = false
    func body(content: Content) -> some View {
        content
            .background(WaqarHorizonPalette.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: Color(hex: 0x142A20).opacity(lifted ? 0.07 : 0.05), radius: 1, y: 1)
            .shadow(color: Color(hex: 0x142A20).opacity(lifted ? 0.16 : 0.07), radius: lifted ? 20 : 12, y: lifted ? 10 : 6)
    }
}

extension View {
    func waqarHorizonCard(radius: CGFloat = 26, lifted: Bool = false) -> some View {
        modifier(WaqarHorizonCard(radius: radius, lifted: lifted))
    }
}

/// The sky follows the real time of day, derived from the next prayer (never from a guessed time).
enum WaqarSkyPhase: Equatable {
    case night      // after Isha until Fajr
    case day        // Fajr → shortly before Maghrib
    case sunset     // the last hour before Maghrib
    case dusk       // Maghrib → Isha, and the default when no times are known

    static func current(next: (prayer: WaqarPrayer, time: Date)?, now: Date = .now) -> WaqarSkyPhase {
        guard let next else { return .dusk }
        switch next.prayer {
        case .fajr: return .night
        case .dhuhr, .asr: return .day
        case .maghrib: return next.time.timeIntervalSince(now) <= 3600 ? .sunset : .day
        case .isha: return .dusk
        }
    }

    fileprivate var colors: (sky: [Color], glow: Color, far: Color, window: Color) {
        switch self {
        case .night:
            return ([Color(hex: 0x0F1A38), Color(hex: 0x36396A), Color(hex: 0x9A7896), Color(hex: 0xE6B097)],
                    Color(hex: 0xF1B9A0), Color(hex: 0x46566C), Color(hex: 0xF3D08A))
        case .day:
            return ([Color(hex: 0x2A6896), Color(hex: 0x5B9AC3), Color(hex: 0xA6CDE1), Color(hex: 0xE2EEF1)],
                    .white, Color(hex: 0x6F8F86), Color(hex: 0x3A5A4A))
        case .sunset:
            return ([Color(hex: 0x2A2A4E), Color(hex: 0x7A4A64), Color(hex: 0xD7775A), Color(hex: 0xF2B36E)],
                    Color(hex: 0xFFC27A), Color(hex: 0x5E5160), Color(hex: 0xF7C979))
        case .dusk:
            return ([Color(hex: 0x14303A), Color(hex: 0x3C6470), Color(hex: 0xB99C77), Color(hex: 0xE4CC9E)],
                    Color(hex: 0xF3D9A4), Color(hex: 0x4F6E66), Color(hex: 0xF3D08A))
        }
    }

    fileprivate var showsStars: Bool { self == .night || self == .dusk }
}

/// Original code-drawn scene (no photograph or third-party artwork): sky, far city with lit windows,
/// a mosque with two minarets, palms, and a fade into the page colour at the bottom. Drawn in a
/// 390×350 design space and scaled to fill, anchored to the bottom edge.
struct WaqarHorizonScene: View {
    var phase: WaqarSkyPhase
    var fadeTo: Color = WaqarHorizonPalette.page

    var body: some View {
        let palette = phase.colors
        ZStack {
            LinearGradient(stops: [.init(color: palette.sky[0], location: 0),
                                   .init(color: palette.sky[1], location: 0.45),
                                   .init(color: palette.sky[2], location: 0.72),
                                   .init(color: palette.sky[3], location: 0.9)],
                           startPoint: .top, endPoint: .bottom)
            GeometryReader { geometry in
                RadialGradient(colors: [palette.glow.opacity(0.5), palette.glow.opacity(0)],
                               center: UnitPoint(x: 0.5, y: 0.72), startRadius: 0,
                               endRadius: geometry.size.width * 0.6)
            }
            Canvas { context, size in
                let scale = max(size.width / 390, size.height / 350)
                context.translateBy(x: (size.width - 390 * scale) / 2, y: size.height - 350 * scale)
                context.scaleBy(x: scale, y: scale)
                drawSky(&context, palette: palette)
                drawCity(&context, palette: palette)
                drawMosque(&context, palette: palette)
                drawGround(&context)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: phase)
        .accessibilityHidden(true)
    }

    private func drawSky(_ context: inout GraphicsContext, palette: (sky: [Color], glow: Color, far: Color, window: Color)) {
        if phase.showsStars {
            let stars: [(CGFloat, CGFloat, CGFloat)] = [(34, 130, 1.1), (118, 44, 1), (176, 104, 1.3), (236, 34, 0.9),
                                                        (356, 150, 1.1), (268, 92, 0.8), (22, 72, 0.9), (206, 160, 0.7), (150, 180, 0.8)]
            for (x, y, r) in stars {
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFF6DF)))
            }
            // Crescent: a disc minus an offset disc. Sun and moon sit on the left so they never sit
            // behind the right-aligned (RTL) city and date text.
            let moon = CGPath(ellipseIn: CGRect(x: 70, y: 112, width: 35, height: 35), transform: nil)
            let bite = CGPath(ellipseIn: CGRect(x: 79, y: 106, width: 32, height: 32), transform: nil)
            context.fill(Path(ellipseIn: CGRect(x: 53, y: 96, width: 68, height: 68)), with: .color(Color(hex: 0xF6E8C3).opacity(0.12)))
            context.fill(Path(moon.subtracting(bite)), with: .color(Color(hex: 0xF6E8C3)))
        }
        switch phase {
        case .day:
            context.fill(Path(ellipseIn: CGRect(x: 40, y: 64, width: 96, height: 96)), with: .color(Color(hex: 0xFFF6D8).opacity(0.3)))
            context.fill(Path(ellipseIn: CGRect(x: 66, y: 90, width: 44, height: 44)), with: .color(Color(hex: 0xFFF2C6)))
        case .sunset:
            context.fill(Path(ellipseIn: CGRect(x: 28, y: 180, width: 112, height: 112)), with: .color(Color(hex: 0xFFD08A).opacity(0.3)))
            context.fill(Path(ellipseIn: CGRect(x: 60, y: 212, width: 48, height: 48)), with: .color(Color(hex: 0xFFC97A)))
        case .night, .dusk:
            break
        }
        for cloud in [CGRect(x: 186, y: 170, width: 108, height: 12), CGRect(x: 248, y: 164, width: 56, height: 10),
                      CGRect(x: 40, y: 91, width: 80, height: 10)] {
            context.fill(Path(ellipseIn: cloud), with: .color(.white.opacity(0.14)))
        }
    }

    private func drawCity(_ context: inout GraphicsContext, palette: (sky: [Color], glow: Color, far: Color, window: Color)) {
        let buildings: [CGRect] = [CGRect(x: 0, y: 232, width: 22, height: 40), CGRect(x: 24, y: 214, width: 16, height: 58),
                                   CGRect(x: 42, y: 240, width: 26, height: 32), CGRect(x: 70, y: 204, width: 12, height: 68),
                                   CGRect(x: 84, y: 236, width: 30, height: 36), CGRect(x: 290, y: 226, width: 24, height: 46),
                                   CGRect(x: 316, y: 208, width: 14, height: 64), CGRect(x: 332, y: 238, width: 30, height: 34),
                                   CGRect(x: 364, y: 220, width: 26, height: 52)]
        for building in buildings { context.fill(Path(building), with: .color(palette.far.opacity(0.75))) }
        for (x, y) in [(28, 222), (33, 232), (73, 214), (73, 230), (92, 246), (320, 218), (320, 236), (370, 230), (296, 236)] as [(CGFloat, CGFloat)] {
            context.fill(Path(CGRect(x: x, y: y, width: 3, height: 4)), with: .color(palette.window.opacity(0.7)))
        }
        let haze = Path(CGRect(x: 0, y: 200, width: 390, height: 80))
        context.fill(haze, with: .linearGradient(Gradient(colors: [palette.sky[3].opacity(0), palette.sky[3].opacity(0.45)]),
                                                startPoint: CGPoint(x: 0, y: 200), endPoint: CGPoint(x: 0, y: 280)))
    }

    private func drawMosque(_ context: inout GraphicsContext, palette: (sky: [Color], glow: Color, far: Color, window: Color)) {
        let stone = GraphicsContext.Shading.color(Color(hex: 0x1C3529))
        func minaret(_ x: CGFloat) {
            var shaft = Path()
            shaft.move(to: CGPoint(x: x, y: 286))
            shaft.addLine(to: CGPoint(x: x, y: 176))
            shaft.addLine(to: CGPoint(x: x + 7, y: 158))
            shaft.addLine(to: CGPoint(x: x + 14, y: 176))
            shaft.addLine(to: CGPoint(x: x + 14, y: 286))
            shaft.closeSubpath()
            context.fill(shaft, with: stone)
            context.fill(Path(roundedRect: CGRect(x: x - 4, y: 194, width: 22, height: 4), cornerRadius: 1), with: stone)
            context.fill(Path(roundedRect: CGRect(x: x - 3, y: 222, width: 20, height: 3), cornerRadius: 1), with: stone)
            context.fill(Path(ellipseIn: CGRect(x: x + 4.6, y: 150.6, width: 4.8, height: 4.8)), with: stone)
        }
        func dome(_ left: CGFloat, _ base: CGFloat, _ right: CGFloat, _ top: CGFloat, _ shoulder: CGFloat) {
            var path = Path()
            let mid = (left + right) / 2
            path.move(to: CGPoint(x: left, y: base))
            path.addQuadCurve(to: CGPoint(x: mid, y: top), control: CGPoint(x: left, y: shoulder))
            path.addQuadCurve(to: CGPoint(x: right, y: base), control: CGPoint(x: right, y: shoulder))
            path.closeSubpath()
            context.fill(path, with: stone)
        }
        minaret(110)
        minaret(266)
        context.fill(Path(CGRect(x: 132, y: 236, width: 126, height: 50)), with: stone)
        dome(148, 238, 242, 180, 192)
        context.fill(Path(roundedRect: CGRect(x: 144, y: 234, width: 102, height: 6), cornerRadius: 1), with: stone)
        dome(132, 238, 162, 218, 222)
        dome(228, 238, 258, 218, 222)
        var finial = Path()
        finial.move(to: CGPoint(x: 195, y: 180))
        finial.addLine(to: CGPoint(x: 195, y: 164))
        context.stroke(finial, with: stone, lineWidth: 2)
        let crescent = CGPath(ellipseIn: CGRect(x: 189, y: 155, width: 11, height: 11), transform: nil)
            .subtracting(CGPath(ellipseIn: CGRect(x: 192.5, y: 153, width: 10, height: 10), transform: nil))
        context.fill(Path(crescent), with: stone)

        // Lit arched windows and door: a rectangle with a round top.
        let light = GraphicsContext.Shading.color(palette.window)
        func arch(_ x: CGFloat, _ top: CGFloat, _ width: CGFloat, _ bottom: CGFloat) {
            context.fill(Path(CGRect(x: x, y: top + width / 2, width: width, height: bottom - top - width / 2)), with: light)
            context.fill(Path(ellipseIn: CGRect(x: x, y: top, width: width, height: width)), with: light)
        }
        for x in [144, 162, 218, 236] as [CGFloat] { arch(x, 259, 10, 278) }
        arch(186, 253, 18, 286)
        arch(168, 216, 8, 230)
        arch(191, 214, 8, 230)
        arch(214, 216, 8, 230)
        context.fill(Path(roundedRect: CGRect(x: 115, y: 202, width: 4, height: 7), cornerRadius: 2), with: light)
        context.fill(Path(roundedRect: CGRect(x: 271, y: 202, width: 4, height: 7), cornerRadius: 2), with: light)
    }

    private func drawGround(_ context: inout GraphicsContext) {
        let leaf = GraphicsContext.Shading.color(Color(hex: 0x183026))
        func palm(trunkFrom base: CGPoint, bend: CGFloat, crown: CGPoint) {
            var trunk = Path()
            trunk.move(to: base)
            trunk.addQuadCurve(to: crown, control: CGPoint(x: base.x + bend, y: (base.y + crown.y) / 2))
            var fronds = Path()
            let tips: [(CGPoint, CGPoint)] = [(CGPoint(x: -14, y: -2), CGPoint(x: -22, y: 6)), (CGPoint(x: -10, y: -10), CGPoint(x: -22, y: -8)),
                                              (CGPoint(x: 4, y: -12), CGPoint(x: 16, y: -14)), (CGPoint(x: 12, y: -4), CGPoint(x: 20, y: 4)),
                                              (CGPoint(x: 2, y: 8), CGPoint(x: -6, y: 14))]
            for (control, tip) in tips {
                fronds.move(to: crown)
                fronds.addQuadCurve(to: CGPoint(x: crown.x + tip.x, y: crown.y + tip.y),
                                    control: CGPoint(x: crown.x + control.x, y: crown.y + control.y))
            }
            let style = StrokeStyle(lineWidth: 2.6, lineCap: .round)
            context.stroke(trunk, with: leaf, style: style)
            context.stroke(fronds, with: leaf, style: style)
        }
        palm(trunkFrom: CGPoint(x: 44, y: 292), bend: 4, crown: CGPoint(x: 44, y: 242))
        palm(trunkFrom: CGPoint(x: 348, y: 292), bend: -4, crown: CGPoint(x: 348, y: 250))

        var ground = Path()
        ground.move(to: CGPoint(x: 0, y: 284))
        ground.addQuadCurve(to: CGPoint(x: 210, y: 282), control: CGPoint(x: 110, y: 272))
        ground.addQuadCurve(to: CGPoint(x: 390, y: 278), control: CGPoint(x: 310, y: 292))
        ground.addLine(to: CGPoint(x: 390, y: 350))
        ground.addLine(to: CGPoint(x: 0, y: 350))
        ground.closeSubpath()
        context.fill(ground, with: leaf)

        context.fill(Path(CGRect(x: 0, y: 250, width: 390, height: 100)),
                     with: .linearGradient(Gradient(stops: [.init(color: fadeTo.opacity(0), location: 0),
                                                            .init(color: fadeTo, location: 0.75)]),
                                           startPoint: CGPoint(x: 0, y: 250), endPoint: CGPoint(x: 0, y: 350)))
    }
}

/// Open mushaf on a rehal, drawn in code for the continue-reading card.
struct WaqarMushafArt: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 104, size.height / 90)
            context.translateBy(x: (size.width - 104 * scale) / 2, y: (size.height - 90 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            var pages = Path()
            pages.move(to: CGPoint(x: 52, y: 30))
            pages.addCurve(to: CGPoint(x: 8, y: 23), control1: CGPoint(x: 40, y: 22), control2: CGPoint(x: 24, y: 20))
            pages.addLine(to: CGPoint(x: 8, y: 63))
            pages.addCurve(to: CGPoint(x: 52, y: 70), control1: CGPoint(x: 24, y: 60), control2: CGPoint(x: 40, y: 62))
            pages.addCurve(to: CGPoint(x: 96, y: 63), control1: CGPoint(x: 64, y: 62), control2: CGPoint(x: 80, y: 60))
            pages.addLine(to: CGPoint(x: 96, y: 23))
            pages.addCurve(to: CGPoint(x: 52, y: 30), control1: CGPoint(x: 80, y: 20), control2: CGPoint(x: 64, y: 22))
            pages.closeSubpath()
            context.fill(pages, with: .color(Color(hex: 0xF5EEDC)))
            var spine = Path()
            spine.move(to: CGPoint(x: 52, y: 30))
            spine.addLine(to: CGPoint(x: 52, y: 70))
            context.stroke(spine, with: .color(Color(hex: 0xC9B48C)), lineWidth: 1.2)
            var lines = Path()
            for y in [33, 41, 49] as [CGFloat] {
                lines.move(to: CGPoint(x: 16, y: y))
                lines.addQuadCurve(to: CGPoint(x: 45, y: y + 3), control: CGPoint(x: 31, y: y - 1.5))
                lines.move(to: CGPoint(x: 59, y: y + 3))
                lines.addQuadCurve(to: CGPoint(x: 88, y: y), control: CGPoint(x: 73, y: y - 1.5))
            }
            context.stroke(lines, with: .color(Color(hex: 0xB9A57E)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            var rehal = Path()
            rehal.move(to: CGPoint(x: 22, y: 70))
            rehal.addLine(to: CGPoint(x: 82, y: 86))
            rehal.move(to: CGPoint(x: 82, y: 70))
            rehal.addLine(to: CGPoint(x: 22, y: 86))
            context.stroke(rehal, with: .color(WaqarHorizonPalette.gold), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

/// Thin circular progress in the Home palette.
struct WaqarHorizonRing<Center: View>: View {
    let fraction: Double
    var lineWidth: CGFloat = 6
    @ViewBuilder var center: Center

    var body: some View {
        ZStack {
            Circle().stroke(WaqarHorizonPalette.track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(WaqarHorizonPalette.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            center
        }
    }
}

/// D129 «زيتوني»: the dark appearance in the olive night of the settings pages (D126). Each warm
/// charcoal tone of «فحمي دافئ» has its olive counterpart; text and accents stay as they are, with
/// the cream text a touch warmer, so contrast holds.
enum WaqarOlive {
    static func night(for charcoal: UInt32) -> UInt32 {
        switch charcoal {
        case 0x121110: return 0x1C2620   // page
        case 0x1C1A17: return 0x252F28   // card
        case 0x1E1B17: return 0x18221C   // hero bottom
        case 0x24211D: return 0x29332B   // chip
        case 0x2A2620: return 0x2F3A31   // soft
        case 0x2B2722: return 0x2E382F   // track
        case 0x3A3226: return 0x33402F   // hero top, gold chip
        case 0x494237: return 0x3F4A3A
        case 0x4D3D34: return 0x46473A
        case 0x1A1407: return 0x1C2620   // text on the gold accent
        case 0xEEE8DF, 0xF2EBDF: return 0xF1EBDD
        case 0xABA294: return 0xB3AE9C   // muted, about 5:1 on the olive page
        case 0xC2B8A8: return 0xC5C0AE
        case 0x8A7A5E: return 0x8C8A62
        case 0x8C8476: return 0x8E9078
        case 0x0E1526: return 0x121B15   // D190: the Home hero's evening veil, an olive night
        default: return charcoal
        }
    }
}

extension Color {
    /// A colour for light and one for dark appearance (D31); dark follows «زيتوني» when chosen (D129).
    init(light: UInt32, dark: UInt32) {
        // Only the two numbers are captured, so the provider closure stays Sendable-clean.
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark
                ? (WaqarAppearance.oliveIsChosen ? WaqarOlive.night(for: dark) : dark)
                : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }

    /// 0xRRGGBB in sRGB.
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}
