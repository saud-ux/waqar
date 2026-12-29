import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// Widgets added 2026-11-03 (mockups in docs/design-proposals/2026-11-03-widgets/): «دعاء اليوم»,
// «حلقة الصلاة», «التقويم الهجري», «الختمة», «آية اليوم» and «مواقيت الصلاة» on the Lock Screen.
// Texts come only from the snapshot the app writes (official mushaf, released adhkar); without
// it each widget says so instead of showing a made-up text.

/// PostScript name of the official mushaf font bundled in the extension (same file as the app).
private let mushafFont = "kfgqpchafsv3"

extension WaqarWidgetFacts {
    var dailyText: WaqarWidgetDailyText? { snapshot.flatMap { WaqarWidgetTimeline.dailyText(in: $0, at: entry.date) } }
}

enum WidgetHero {
    static let top = Color(red: 44.0/255.0, green: 106.0/255.0, blue: 91.0/255.0)
    static let bottom = Color(red: 23.0/255.0, green: 59.0/255.0, blue: 50.0/255.0)
    static let cream = Color(red: 1.0, green: 249.0/255.0, blue: 236.0/255.0)
    static let gold = Color(red: 181.0/255.0, green: 135.0/255.0, blue: 63.0/255.0)
    static let lightGold = Color(red: 217.0/255.0, green: 181.0/255.0, blue: 110.0/255.0)
    static let paper = Color(red: 251.0/255.0, green: 246.0/255.0, blue: 234.0/255.0)
    static let arch = Color(red: 1.0, green: 253.0/255.0, blue: 247.0/255.0)
    static let goldSoft = Color(red: 243.0/255.0, green: 234.0/255.0, blue: 214.0/255.0)
    static let goldInk = Color(red: 110.0/255.0, green: 85.0/255.0, blue: 48.0/255.0)
    static var gradient: LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// A dua or ayah: the mushaf font for Quran text, the system font for Hisn al-Muslim.
struct DuaText: View {
    let text: String
    let isQuran: Bool
    let size: CGFloat
    var body: some View {
        Text(text)
            .arabicContent()
            .font(isQuran ? .custom(mushafFont, size: size) : .system(size: size * 0.8, weight: .semibold))
            .multilineTextAlignment(.center)
            .lineSpacing(isQuran ? 4 : 2)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Ornaments (drawn, decorative only)

/// Eight-point star lattice, faint, tiled over the whole widget.
struct StarLattice: View {
    var color: Color
    var opacity: Double
    var body: some View {
        Canvas { context, size in
            let cell: CGFloat = 34
            var path = Path()
            var y: CGFloat = 0
            while y < size.height + cell {
                var x: CGFloat = 0
                while x < size.width + cell {
                    let c = CGPoint(x: x + cell / 2, y: y + cell / 2)
                    for rotation in [0.0, Double.pi / 4] {
                        let r: CGFloat = 8.5
                        let corners = (0..<4).map { i -> CGPoint in
                            let a = rotation + Double(i) * .pi / 2 + .pi / 4
                            return CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a)))
                        }
                        path.addLines(corners + [corners[0]])
                    }
                    x += cell
                }
                y += cell
            }
            context.stroke(path, with: .color(color.opacity(opacity)), lineWidth: 0.8)
        }
        .accessibilityHidden(true)
    }
}

/// Mihrab arch: straight sides, pointed top, open at the bottom.
struct ArchShape: Shape {
    var topInset: CGFloat
    var sideInset: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let left = rect.minX + sideInset, right = rect.maxX - sideInset
        let shoulder = rect.minY + topInset + rect.height * 0.28
        p.move(to: CGPoint(x: left, y: rect.maxY + 2))
        p.addLine(to: CGPoint(x: left, y: shoulder))
        p.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY + topInset), control: CGPoint(x: left, y: rect.minY + topInset + 6))
        p.addQuadCurve(to: CGPoint(x: right, y: shoulder), control: CGPoint(x: right, y: rect.minY + topInset + 6))
        p.addLine(to: CGPoint(x: right, y: rect.maxY + 2))
        return p
    }
}

/// Small rosette for the corners of the verse frame.
struct Rosette: View {
    var body: some View {
        ZStack {
            Rectangle().stroke(lineWidth: 1.1).frame(width: 9, height: 9)
            Rectangle().stroke(lineWidth: 1.1).frame(width: 9, height: 9).rotationEffect(.degrees(45))
            Circle().stroke(lineWidth: 1.1).frame(width: 4, height: 4)
        }
        .foregroundStyle(WidgetHero.gold)
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }
}

/// Dunes and palms along the bottom of the sky (D249, owner 2026-12-25, in place of the city blocks):
/// a far dune with a small domed mosque, then a near dune with three palms. Drawn in a Canvas, which
/// is not mirrored in a right-to-left widget, so the two palms stand at the left and the mosque at
/// the right, where the sun sets. Units are the 158-pt small widget, measured up from the bottom edge.
struct DunesSkyline: View {
    /// The sky's ground colour, opaque; the two depths set their own opacity.
    let color: Color

    var body: some View {
        Canvas { context, size in
            let u = size.width / 158, v = min(u, size.height / 158), b = size.height
            func pt(_ x: CGFloat, _ up: CGFloat) -> CGPoint { CGPoint(x: x * u, y: b - up * v) }
            func dune(_ crests: [(CGFloat, CGFloat)]) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: 0, y: b))
                p.addLine(to: pt(crests[0].0, crests[0].1))
                for i in 1..<crests.count {
                    let (x0, y0) = crests[i - 1], (x1, y1) = crests[i], mid = (x0 + x1) / 2
                    p.addCurve(to: pt(x1, y1), control1: pt(mid, y0), control2: pt(mid, y1))
                }
                p.addLine(to: CGPoint(x: size.width, y: b))
                p.closeSubpath()
                return p
            }
            func palm(_ layer: GraphicsContext, x: CGFloat, base: CGFloat, height: CGFloat, lean: CGFloat) {
                let foot = CGPoint(x: x * u, y: b - (base - 2) * v)
                let top = CGPoint(x: x * u + lean * v, y: b - (base + height) * v)
                var trunk = Path()
                trunk.move(to: foot)
                trunk.addQuadCurve(to: top, control: CGPoint(x: x * u + lean * 0.2 * v, y: b - (base + height * 0.5) * v))
                layer.stroke(trunk, with: .color(color), style: StrokeStyle(lineWidth: 1.5 * v, lineCap: .round))
                let fronds: [(CGFloat, CGFloat, CGFloat)] = [(-9, 4, -5), (9, 4, -5), (-8.5, -1, -6), (8.5, -1, -6),
                                                             (-5, -6, -7), (5, -6, -7), (0.5, -8, -8)]
                var leaves = Path()
                for (dx, dy, lift) in fronds {
                    leaves.move(to: top)
                    leaves.addQuadCurve(to: CGPoint(x: top.x + dx * v, y: top.y + dy * v),
                                        control: CGPoint(x: top.x + dx * 0.45 * v, y: top.y + lift * v))
                }
                layer.stroke(leaves, with: .color(color), style: StrokeStyle(lineWidth: 1.25 * v, lineCap: .round))
            }

            var far = context
            far.opacity = 0.3
            far.drawLayer { layer in
                layer.fill(dune([(0, 30), (44, 22), (96, 34), (158, 24)]), with: .color(color))
                let centre = 109 * u
                var mosque = Path(CGRect(x: centre - 8 * v, y: b - 37 * v, width: 16 * v, height: 8 * v))
                mosque.addArc(center: CGPoint(x: centre, y: b - 37 * v), radius: 5 * v,
                              startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                layer.fill(mosque, with: .color(color))
            }
            var near = context
            near.opacity = 0.92
            near.drawLayer { layer in
                palm(layer, x: 22, base: 18, height: 34, lean: 4)
                palm(layer, x: 34, base: 20, height: 25, lean: -4)
                palm(layer, x: 140, base: 14, height: 28, lean: -3)
                layer.fill(dune([(0, 14), (38, 22), (84, 12), (126, 19), (158, 13)]), with: .color(color))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The moon for a Hijri day: thin crescent at the start, full on the 14th–15th, waning after.
/// Derived from the date only; decorative, not an astronomical reading.
struct MoonGlyph: View {
    let hijriDay: Int
    var lit: Color = WidgetHero.cream
    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let disc = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            context.fill(disc, with: .color(lit.opacity(0.18)))
            let day = Double(min(max(hijriDay, 1), 30))
            let waxing = day <= 15
            let k = waxing ? day / 15 : (30 - day) / 15          // 0 new … 1 full
            let shift = CGFloat(k) * r * 2 * (waxing ? -1 : 1)   // shadow slides off the lit side
            var shadow = Path(ellipseIn: CGRect(x: c.x - r + shift, y: c.y - r, width: r * 2, height: r * 2))
            shadow.addPath(disc)
            context.clip(to: disc)
            context.fill(shadow, with: .color(lit), style: FillStyle(eoFill: true))
        }
        .accessibilityHidden(true)
    }
}

/// Full-bleed backgrounds of the 2026-11-03 widgets, drawn behind the content margins.
@ViewBuilder
func waqarDailyBackground(_ type: WaqarWidgetType, family: WidgetFamily, facts: WaqarWidgetFacts) -> some View {
    switch (type, family) {
    case (.approvedPrayer, _):
        WaqarApprovedPrayerBackground()
    case (.nextPrayer, _), (.dailySummary, _):
        NextPrayerSkyBackground(facts: facts)
    case (.resumeQuran, _):
        ResumeQuranBackground()
    case (.adhkar, _):
        AdhkarSkyBackground(facts: facts)
    case (.prayerTimes, _), (.dailyWird, _):
        PrayerTimesSkyBackground(facts: facts)
    case (.dailyDua, .systemMedium):
        // Owner, 2026-11-26 (D146): no star lattice behind; the mihrab starts lower so «دعاء اليوم»
        // sits clearly above its apex instead of touching it.
        ZStack {
            WidgetHero.gradient
            ArchShape(topInset: 42, sideInset: 34).stroke(WidgetHero.lightGold.opacity(0.45), lineWidth: 1.3)
            ArchShape(topInset: 51, sideInset: 44).stroke(WidgetHero.lightGold.opacity(0.2), lineWidth: 1)
            VStack { Lantern().frame(width: 16, height: 24).padding(.top, 43); Spacer() }
        }
    case (.dailyDua, _):
        // Owner, 2026-11-28 (D164): no star lattice behind, and the arch starts a little lower so
        // «دعاء اليوم» sits above its apex instead of on it.
        ZStack {
            WidgetHero.paper
            ArchShape(topInset: 34, sideInset: 20).fill(WidgetHero.arch)
            ArchShape(topInset: 34, sideInset: 20).stroke(WidgetColors.sand, lineWidth: 1.4)
        }
    case (.prayerRing, .systemSmall):
        let sky = WidgetSky(facts: facts)
        ZStack(alignment: .bottom) {
            LinearGradient(colors: sky.colors, startPoint: .top, endPoint: .bottom)
            if sky.stars > 0.02 { StarField().opacity(sky.stars) }
            if let sun = sky.clockSun {
                WidgetSun(sun: sun)
            } else if sky.sun {
                Circle().fill(Color(red: 1.0, green: 194.0/255.0, blue: 122.0/255.0).opacity(0.8))
                    .frame(width: 32, height: 32)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 26).padding(.bottom, 14)
            }
            DunesSkyline(color: sky.city)
        }
    case (.hijriDate, _):
        HijriLeafBackground()
    case (.khatma, _), (.prayerList, _):
        D238PaperBackground()
    case (.prayerTidy, _), (.prayerCount, _):
        WaqarLookBackground()
    case (.qibla, _):
        QiblaMihrabBackground()
    case (.dailyVerse, _):
        ZStack {
            WidgetHero.paper
            RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(WidgetColors.sand, lineWidth: 1.5).padding(7)
            RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(WidgetColors.sand.opacity(0.55), lineWidth: 1).padding(11)
            VStack {
                HStack { Rosette(); Spacer(); Rosette() }
                Spacer()
                HStack { Rosette(); Spacer(); Rosette() }
            }
            .padding(3)
        }
    default:
        WidgetColors.ivory
    }
}

/// Sky behind the prayer ring. D121 (2026-11-26): the sky and the sun follow the CLOCK through the
/// day's stored times (`WaqarWidgetSkyClock`), so right after the Dhuhr adhan, while the ring
/// already counts down to Asr, the sun is still overhead. Without the day's six times it falls
/// back to the earlier sky keyed to the next prayer's name.
struct WidgetSky {
    let colors: [Color]
    /// The ground's colour, opaque (D249): `DunesSkyline` sets the opacity of each depth.
    let city: Color
    /// Star opacity, 0 … 1.
    let stars: Double
    /// Fallback sky only: the fixed sunset sun.
    let sun: Bool
    /// D121 sky: the sun at its place for this moment, nil at night.
    var clockSun: WaqarWidgetSkyClock.Sun? = nil
    /// Text on the sky: dark ink on the bright day sky, cream otherwise.
    let ink: Color
    let ring: Color

    init(facts: WaqarWidgetFacts) {
        if let zone = facts.zone,
           let clock = WaqarWidgetSkyClock(at: facts.entry.date, day: facts.today, timeZone: zone) {
            self.init(clock: clock)
        } else {
            self.init(prayer: facts.next?.name)
        }
    }

    private init(clock: WaqarWidgetSkyClock) {
        colors = clock.skyStops.map(\.color)
        city = Color(.sRGB, red: clock.city.r, green: clock.city.g, blue: clock.city.b, opacity: 1)
        stars = clock.stars
        sun = false
        clockSun = clock.sun
        ink = WidgetHero.cream
        ring = clock.creamRing ? WidgetHero.cream : WidgetHero.lightGold
    }

    init(prayer: String?) {
        func rgb(_ hex: UInt32) -> Color {
            Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
        }
        switch prayer {
        case "الفجر":
            colors = [rgb(0x0F1A38), rgb(0x36396A), rgb(0x9A7896), rgb(0xE6B097)]
            city = rgb(0x1E2440); stars = 1; sun = false
            ink = WidgetHero.cream; ring = WidgetHero.lightGold
        case "الظهر", "العصر":
            colors = [rgb(0x2A6896), rgb(0x5B9AC3), rgb(0xCFE3EA)]
            city = rgb(0x3A5A4A); stars = 0; sun = false
            ink = WidgetHero.cream; ring = WidgetHero.lightGold
        case "المغرب":
            colors = [rgb(0x2A2A4E), rgb(0x7A4A64), rgb(0xD7775A), rgb(0xF2B36E)]
            city = rgb(0x3A2A3A); stars = 0; sun = true
            ink = WidgetHero.cream; ring = WidgetHero.cream
        default:
            colors = [rgb(0x1B2B4A), rgb(0x3B3F6E), rgb(0x8E6A86)]
            city = rgb(0x0F1A2E); stars = 1; sun = false
            ink = WidgetHero.cream; ring = WidgetHero.lightGold
        }
    }
}

extension WaqarWidgetSkyClock.RGB {
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
}

/// The D121 sun: a soft glow and a disc, placed in screen terms (Canvas is not mirrored in RTL),
/// so it rises at the left and sets at the right, behind the dunes by the small mosque.
struct WidgetSun: View {
    let sun: WaqarWidgetSkyClock.Sun
    var body: some View {
        Canvas { context, size in
            let unit = size.width / 158
            let c = CGPoint(x: sun.x * size.width, y: sun.y * size.height)
            let glow = (28 + 20 * sun.height) * unit
            let disc = (12 + 5 * (1 - sun.height)) * unit
            context.fill(Path(ellipseIn: CGRect(x: c.x - glow, y: c.y - glow, width: glow * 2, height: glow * 2)),
                         with: .radialGradient(Gradient(colors: [sun.color.color.opacity(0.55), sun.color.color.opacity(0)]),
                                               center: c, startRadius: 0, endRadius: glow))
            context.fill(Path(ellipseIn: CGRect(x: c.x - disc, y: c.y - disc, width: disc * 2, height: disc * 2)),
                         with: .color(sun.color.color))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct StarField: View {
    var body: some View {
        Canvas { context, size in
            let points: [(CGFloat, CGFloat, CGFloat)] = [(0.13, 0.19, 1.1), (0.88, 0.14, 1.3), (0.81, 0.38, 0.9),
                                                         (0.19, 0.5, 0.9), (0.55, 0.08, 0.8), (0.95, 0.55, 0.7)]
            for (x, y, r) in points {
                context.fill(Path(ellipseIn: CGRect(x: x * size.width - r, y: y * size.height - r, width: r * 2, height: r * 2)),
                             with: .color(.white.opacity(0.85)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Hanging lantern at the top of the mihrab arch.
struct Lantern: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let gold = GraphicsContext.Shading.color(WidgetHero.lightGold)
            var cord = Path(); cord.move(to: CGPoint(x: w / 2, y: 0)); cord.addLine(to: CGPoint(x: w / 2, y: h * 0.15))
            context.stroke(cord, with: gold, lineWidth: 1)
            var cap = Path()
            cap.addLines([CGPoint(x: w * 0.2, y: h * 0.25), CGPoint(x: w * 0.8, y: h * 0.25),
                          CGPoint(x: w * 0.68, y: h * 0.35), CGPoint(x: w * 0.32, y: h * 0.35)])
            cap.closeSubpath()
            context.fill(cap, with: gold)
            var body = Path()
            body.addLines([CGPoint(x: w * 0.25, y: h * 0.35), CGPoint(x: w * 0.75, y: h * 0.35), CGPoint(x: w * 0.85, y: h * 0.6),
                           CGPoint(x: w / 2, y: h * 0.78), CGPoint(x: w * 0.15, y: h * 0.6)])
            body.closeSubpath()
            context.fill(body, with: .color(WidgetHero.lightGold.opacity(0.9)))
            var glow = Path()
            glow.addLines([CGPoint(x: w * 0.4, y: h * 0.42), CGPoint(x: w * 0.6, y: h * 0.42), CGPoint(x: w * 0.65, y: h * 0.58),
                           CGPoint(x: w / 2, y: h * 0.68), CGPoint(x: w * 0.35, y: h * 0.58)])
            glow.closeSubpath()
            context.fill(glow, with: .color(Color(red: 1.0, green: 231.0/255.0, blue: 168.0/255.0)))
            context.fill(Path(ellipseIn: CGRect(x: w / 2 - 1.5, y: h * 0.84, width: 3, height: 3)), with: gold)
        }
        .accessibilityHidden(true)
    }
}

/// Ring of 30 segments, one per juz', filled by the confirmed khatma pages; the segment in progress
/// is gold. The segments mark the fraction only, not real juz' boundaries.
struct SegmentedRing: View {
    let fraction: Double
    var filled: Color = WidgetColors.forest
    var empty: Color = WidgetColors.sageSoft
    var body: some View {
        Canvas { context, size in
            let lineWidth: CGFloat = 8
            let r = min(size.width, size.height) / 2 - lineWidth / 2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let done = fraction * 30
            for i in 0..<30 {
                let start = -90 + Double(i) * 12 + 2.5
                var arc = Path()
                arc.addArc(center: c, radius: r, startAngle: .degrees(start), endAngle: .degrees(start + 7), clockwise: false)
                let color: Color = Double(i) + 1 <= done ? filled : (Double(i) < done ? WidgetHero.gold : empty)
                context.stroke(arc, with: .color(color), lineWidth: lineWidth)
            }
        }
        .accessibilityHidden(true)
    }
}

/// «◆ title ◆» header in gold, centred.
struct OrnateHeader: View {
    let title: String
    var color: Color = WidgetHero.goldInk
    var body: some View {
        HStack(spacing: 5) {
            Diamond(); Text(title).font(.caption2.weight(.semibold)); Diamond()
        }
        .foregroundStyle(color)
        .frame(maxWidth: .infinity)
    }
    private struct Diamond: View {
        var body: some View {
            Rectangle().fill(WidgetHero.gold).frame(width: 5, height: 5).rotationEffect(.degrees(45)).accessibilityHidden(true)
        }
    }
}

// MARK: - دعاء اليوم (small, medium, Lock Screen rectangular)

struct DailyDuaView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.widgetFamily) private var widgetFamily
    /// The app's previews set the size; a real widget has none and keeps WidgetKit's.
    @Environment(\.waqarShownFamily) private var shownFamily
    private var family: WidgetFamily { shownFamily ?? widgetFamily }
    @Environment(\.waqarLockTextScale) private var k

    var body: some View {
        switch family {
        case .accessoryRectangular: lock
        case .systemMedium: medium
        default: small
        }
    }

    private var small: some View {
        VStack(spacing: 2) {
            OrnateHeader(title: tr("دعاء اليوم")).waqarPart("title")
                .overlay(alignment: .leading) { if facts.entry.isSample { SampleBadge().scaleEffect(0.8) } }
                .padding(.top, -6)
            if let text = facts.dailyText, let dua = text.dua {
                // D208 (owner, 2026-12-13): larger dua text; the «دعاء اليوم» title stays as it was.
                DuaText(text: dua, isQuran: text.duaIsQuran, size: 22)
                    .foregroundStyle(WidgetColors.forest)
                    .padding(.horizontal, 10)
                    .padding(.top, 10)
                if let reference = text.duaReference {
                    Text(reference)
                        .waqarFont(10, .medium)
                        .foregroundStyle(WidgetHero.goldInk)
                        .lineLimit(1)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 1)
                        .background(WidgetHero.goldSoft, in: Capsule())
                        .overlay(Capsule().stroke(WidgetColors.sand, lineWidth: 1))
                        .waqarPart("src")
                }
            } else {
                Spacer(minLength: 0)
                EmptyHint(text: tr("افتح وقار ليظهر دعاء اليوم.")).multilineTextAlignment(.center)
                Spacer(minLength: 0)
            }
        }
    }

    private var medium: some View {
        VStack(spacing: 2) {
            OrnateHeader(title: tr("دعاء اليوم"), color: WidgetHero.lightGold).waqarPart("title")
                .overlay(alignment: .leading) { if facts.entry.isSample { SampleBadge().scaleEffect(0.8) } }
            if let text = facts.dailyText, let dua = text.dua {
                // D208: larger dua text, title unchanged.
                DuaText(text: dua, isQuran: text.duaIsQuran, size: 23)
                    .foregroundStyle(WidgetHero.cream)
                    .padding(.horizontal, 22)
                    .padding(.top, 24)
                if let reference = text.duaReference {
                    Text(reference).waqarFont(10.5).foregroundStyle(WidgetHero.goldSoft.opacity(0.8)).lineLimit(1).waqarPart("src")
                }
            } else {
                Spacer(minLength: 0)
                Text(tr("افتح وقار ليظهر دعاء اليوم.")).font(.caption).foregroundStyle(WidgetHero.cream.opacity(0.8))
                Spacer(minLength: 0)
            }
        }
    }

    /// This rectangular Lock Screen family is extremely small. Daily rotation chooses only
    /// verified short complete duas; one that still does not fit shrinks step by step (D198), and
    /// past the smallest step shows an honest open-detail prompt rather than a cut-off of sacred text.
    private var lock: some View {
        VStack(alignment: .leading, spacing: 1) {
            // Owner, 2026-12-08: larger text on every Lock Screen widget («تكبير الخط لكل الي بشاشه القفل»).
            Label(tr("دعاء اليوم"), systemImage: "sparkle")
                .waqarFont(13 * k, .bold)
                .widgetAccentable()
            if let text = facts.dailyText, let dua = text.dua {
                // D198 (owner, 2026-12-08): the same rule as a long dhikr on its page (D182). A dua that
                // does not fit is drawn a little smaller, one step of `WaqarDhikrTextSize.fitScales` at a
                // time, until the whole of it fits. Sacred text is never cut: if it does not fit even at
                // the smallest step, an explicit link to the COMPLETE prayer shows instead.
                ViewThatFits(in: .vertical) {
                    ForEach(WaqarDhikrTextSize.fitScales, id: \.self) { scale in
                        Text(dua)
                            .arabicContent()
                            .font(text.duaIsQuran ? .custom(mushafFont, size: 16.5 * k * scale)
                                                  : .system(size: 16 * k * scale, weight: .medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(tr("اضغط لقراءة الدعاء كاملًا")).waqarFont(14 * k, .medium)
                }
                .multilineTextAlignment(.leading)
                .accessibilityLabel(tr("دعاء اليوم: {}", dua))
            } else {
                Text(tr("افتح وقار ليظهر الدعاء")).font(.caption).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - حلقة الصلاة القادمة (small, Lock Screen circular)

struct PrayerRingView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.widgetFamily) private var widgetFamily
    /// The app's previews set the size; a real widget has none and keeps WidgetKit's.
    @Environment(\.waqarShownFamily) private var shownFamily
    private var family: WidgetFamily { shownFamily ?? widgetFamily }
    @Environment(\.waqarLockTextScale) private var k

    var body: some View {
        if family == .accessoryCircular { lock } else { small }
    }

    /// From the last prayer that passed to the next one, drawn by the system so it moves on its own.
    @ViewBuilder private func ring(_ tint: Color) -> some View {
        if let next = facts.next, let previous = facts.previous, previous.time < next.time {
            ProgressView(timerInterval: previous.time...next.time, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.circular)
            .tint(tint)
        } else {
            Circle().stroke(tint.opacity(0.3), lineWidth: 6)
        }
    }

    private var small: some View {
        let sky = WidgetSky(facts: facts)
        return VStack(spacing: 4) {
            HStack {
                Text(tr("الصلاة القادمة")).waqarFont(11, .semibold).opacity(0.85).waqarPart("title")
                Spacer(minLength: 0)
                if facts.entry.isSample { SampleBadge().scaleEffect(0.8) }
                else if let next = facts.next, let clock = facts.clock(next.time) {
                    Text(clock).waqarFont(11, .bold).waqarPart("time")
                }
            }
            // D121: the sun now passes behind the heading by day, so keep it legible on the glow.
            .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
            if let next = facts.next {
                ZStack {
                    ring(sky.ring)
                    VStack(spacing: 0) {
                        Text(next.title).waqarFont(20, .bold).minimumScaleFactor(0.7)
                        // Owner report 2026-11-26: the time sat right of centre (the timer was
                        // leading-aligned in its reserved width, which is the right side in Arabic).
                        Countdown(to: next.time, font: .system(size: 11), alignment: .center)
                            .frame(maxWidth: .infinity)
                            .opacity(0.85)
                            .waqarPart("cd")
                    }
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                    .padding(.horizontal, 12)
                }
                .frame(width: 92, height: 92)
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                Text(tr("افتح وقار لتحديد مدينتك وتحديث المواقيت.")).font(.caption).multilineTextAlignment(.center)
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(sky.ink)
    }

    /// Accessory circle: NO progress ring. Show the next prayer's name and a live
    /// countdown so the user immediately knows what the small circle means.
    /// The separate systemSmall artwork remains unchanged.
    private var lock: some View {
        ZStack {
            // Intentionally transparent: show the user's Lock Screen wallpaper.
            // Do not apply any colored or system accessory background here.
            if let next = facts.next {
                VStack(spacing: 0) {
                    Image(systemName: "bell")
                        .font(.system(size: 13.5 * k, weight: .semibold))
                        .accessibilityHidden(true)
                    Text(next.title)
                        .waqarFont(20 * k, .bold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Countdown(to: next.time, font: .system(size: 14 * k, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(3)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tr("الصلاة القادمة: {}، العد التنازلي حتى الأذان", next.title))
            } else {
                VStack(spacing: 2) {
                    Image(systemName: "bell.slash")
                    Text(tr("المواقيت"))
                        .waqarFont(14 * k, .semibold)
                }
                .accessibilityLabel(tr("افتح وقار لتحديث مواقيت الصلاة"))
            }
        }
    }
}

// MARK: - التقويم الهجري (small, Lock Screen circular)

/// Umm al-Qura on the device, in the prayer location's zone, with the user's correction (D29).
struct WidgetHijriDate {
    let dayNumber: Int
    let day: String
    let month: String
    let year: String
    let weekday: String
    let gregorian: String
    /// Hijri day numbers from three days before to three days after, today in the middle.
    let week: [Int]

    init(date: Date, zone: TimeZone, offset: Int) {
        var gregorianCalendar = Calendar(identifier: .gregorian)
        gregorianCalendar.timeZone = zone
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = zone
        func hijriDay(_ shift: Int) -> Int {
            let shifted = gregorianCalendar.date(byAdding: .day, value: offset + shift, to: date) ?? date
            return hijri.component(.day, from: shifted)
        }
        let shifted = gregorianCalendar.date(byAdding: .day, value: offset, to: date) ?? date
        let parts = hijri.dateComponents([.day, .year], from: shifted)
        dayNumber = parts.day ?? 1
        day = WaqarArabic.digits(dayNumber)
        year = WaqarArabic.digits(parts.year ?? 1)
        week = (-3...3).map(hijriDay)
        let monthFormatter = DateFormatter()
        monthFormatter.calendar = hijri
        monthFormatter.locale = WaqarArabic.locale
        monthFormatter.timeZone = zone
        monthFormatter.dateFormat = "MMMM"
        month = WaqarArabic.hijriMonth(hijri.component(.month, from: shifted)) ?? monthFormatter.string(from: shifted)
        let plain = DateFormatter()
        plain.calendar = gregorianCalendar
        plain.locale = WaqarArabic.locale
        plain.timeZone = zone
        plain.dateFormat = "EEEE"
        weekday = plain.string(from: date)
        plain.dateFormat = "d MMMM y"
        gregorian = plain.string(from: date)
    }

    /// Fixed Hijri dates only (month × 100 + day), as the app's calendar (`WaqarHijriCalendar.occasions`).
    static let occasions: [Int: String] = [
        101: "رأس السنة الهجرية",
        110: "يوم عاشوراء",
        901: "بداية شهر رمضان",
        1001: "عيد الفطر",
        1209: "يوم عرفة",
        1210: "عيد الأضحى",
    ]

    /// D238: the occasion nearest to `date` (today included), or the white days when they come first:
    /// «اليوم من الأيام البيض», «اليوم يوم عرفة», «بكرة عيد الأضحى», «يوم عاشوراء بعد 5 أيام». Empty if none.
    static func nearestOccasion(date: Date, zone: TimeZone, offset: Int) -> String {
        var gregorianCalendar = Calendar(identifier: .gregorian)
        gregorianCalendar.timeZone = zone
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = zone
        func hijriDay(_ shift: Int) -> (day: Int, key: Int) {
            let shifted = gregorianCalendar.date(byAdding: .day, value: offset + shift, to: date) ?? date
            let parts = hijri.dateComponents([.day, .month], from: shifted)
            let day = parts.day ?? 1
            return (day, (parts.month ?? 1) * 100 + day)
        }
        let today = hijriDay(0)
        if (13...15).contains(today.day), occasions[today.key] == nil { return tr("اليوم من الأيام البيض") }
        var occasion: (name: String, days: Int)?
        for shift in 0..<400 {
            if let found = occasions[hijriDay(shift).key] {
                occasion = (tr(found), shift)
                break
            }
        }
        let white = (0..<40).first { hijriDay($0).day == 13 }
        let name: String
        let days: Int
        if let occasion, occasion.days <= (white ?? Int.max) {
            name = occasion.name
            days = occasion.days
        } else if let white {
            name = tr("الأيام البيض")
            days = white
        } else {
            return ""
        }
        switch days {
        case 0: return tr("اليوم {}", name)
        case 1: return tr("غدًا {}", name)
        default: return name + " " + tr("بعد {}", WaqarArabic.days(days))
        }
    }
}

/// D238 «د»: the leaf on its wall, with the sheets of the days to come under it and two rings at the top.
struct HijriLeafBackground: View {
    static let band = D238Palette.hex(0x254D32)
    static let cream = D238Palette.hex(0xFFF9EE)
    @Environment(\.colorScheme) private var scheme

    private var leafShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 14, bottomTrailingRadius: 14,
                               topTrailingRadius: 5, style: .continuous)
    }

    var body: some View {
        let dark = scheme == .dark
        ZStack(alignment: .top) {
            D238Palette.hex(dark ? 0x24211D : 0xE9DDC6)
            leafShape.fill(D238Palette.hex(dark ? 0xA79F8E : 0xE4D8C0))
                .padding(.horizontal, 12).padding(.top, 21).padding(.bottom, 5)
            leafShape.fill(D238Palette.hex(dark ? 0xC9C1B0 : 0xF3EBDA))
                .padding(.horizontal, 11).padding(.top, 18).padding(.bottom, 8)
            leafShape.fill(D238Palette.hex(dark ? 0xEAE4D7 : 0xFFFDF6))
                .overlay(alignment: .top) { Self.band.frame(height: 28) }
                .clipShape(leafShape)
                .padding(.horizontal, 10).padding(.top, 14).padding(.bottom, 12)
            HStack(spacing: 52) {
                ring
                ring
            }
            .padding(.top, 8)
        }
    }

    private var ring: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(LinearGradient(colors: [D238Palette.hex(0x8E8A80), D238Palette.hex(0xD9D5CC), D238Palette.hex(0x8E8A80)],
                                 startPoint: .leading, endPoint: .trailing))
            .frame(width: 8, height: 16)
            .shadow(color: .black.opacity(0.3), radius: 0, x: 0, y: 1)
    }
}

struct HijriDateView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.widgetFamily) private var widgetFamily
    /// The app's previews set the size; a real widget has none and keeps WidgetKit's.
    @Environment(\.waqarShownFamily) private var shownFamily
    private var family: WidgetFamily { shownFamily ?? widgetFamily }
    @Environment(\.waqarLockTextScale) private var k

    private var hijri: WidgetHijriDate {
        WidgetHijriDate(date: facts.entry.date, zone: facts.zone ?? .current, offset: facts.snapshot?.hijriDayOffset ?? 0)
    }

    var body: some View {
        if family == .accessoryCircular { lock } else { small }
    }

    /// D238 «د»: the leaf of the app's own Hijri calendar, with the nearest occasion at its foot. The
    /// leaf (`HijriLeafBackground`) stays paper in the dark too, so its words keep their colours.
    private var small: some View {
        let h = hijri
        let coming = WidgetHijriDate.nearestOccasion(date: facts.entry.date, zone: facts.zone ?? .current,
                                                     offset: facts.snapshot?.hijriDayOffset ?? 0)
        return VStack(spacing: 0) {
            // Sits on the green band of the leaf (14…42 pt from the top of the widget).
            HStack {
                Text(h.month).waqarFont(12.5, .bold).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                Text(h.year).waqarFont(10.5).opacity(0.85)
            }
            .foregroundStyle(HijriLeafBackground.cream)
            .padding(.horizontal, 4)
            .frame(height: 22)
            Spacer(minLength: 0)
            Text(h.day)
                .waqarFont(46, .bold)
                .foregroundStyle(HijriLeafBackground.band)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(h.weekday)
                .waqarFont(13, .bold)
                .foregroundStyle(D238Palette.hex(0x25372B))
                .lineLimit(1)
                .waqarPart("weekday")
            Text(h.gregorian)
                .waqarFont(10.5)
                .foregroundStyle(D238Palette.hex(0x6B6459))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .waqarPart("greg")
            Spacer(minLength: 0)
            if !coming.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "moon.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(WidgetHero.gold)
                        .accessibilityHidden(true)
                    Text(coming)
                        .waqarFont(10.5, .bold)
                        .foregroundStyle(D238Palette.hex(0x8A6224))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(.bottom, 2)
                .waqarPart("occ")
            }
        }
        .overlay(alignment: .topTrailing) {
            if facts.entry.isSample { SampleBadge().scaleEffect(0.75).offset(y: 26) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("{} {} {} {} هـ", h.weekday, h.day, h.month, h.year) + tr("، ") + h.gregorian
                            + (coming.isEmpty ? "" : tr("، ") + coming))
    }

    /// Lock Screen: owner's approved 2026-11-06 borderless Hijri date.
    /// The accessoryCircular SLOT is an iOS family constraint, not a painted disc.
    /// Intentionally no AccessoryWidgetBackground(), fill, border or capsule.
    /// Use the system's adaptive foreground color so the wallpaper remains visible.
    private var lock: some View {
        let h = hijri
        return VStack(spacing: 0) {
            MoonGlyph(hijriDay: h.dayNumber, lit: .primary)
                .frame(width: 13 * k, height: 13 * k)
                .accessibilityHidden(true)
            Text(h.day)
                .font(.system(size: 32 * k, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(h.month)
                .waqarFont(12 * k, .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("التاريخ الهجري: {}", h.day + " " + tr("{} {} هـ", h.month, h.year)))
    }
}

// MARK: - الختمة (small, Lock Screen rectangular)

struct KhatmaView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.widgetFamily) private var widgetFamily
    /// The app's previews set the size; a real widget has none and keeps WidgetKit's.
    @Environment(\.waqarShownFamily) private var shownFamily
    private var family: WidgetFamily { shownFamily ?? widgetFamily }
    @Environment(\.colorScheme) private var scheme
    @Environment(\.waqarLockTextScale) private var k
    private var pages: Int { facts.snapshot?.khatmaPagesConfirmed ?? 0 }
    private var percent: String { WaqarArabic.progressPercent(Double(pages) / 604) }
    private var surah: String? { facts.snapshot?.quranSurahPlain.map { tr("سورة {}", $0) } }

    var body: some View {
        if family == .accessoryRectangular { lock } else { small }
    }

    /// The first page of each juz (Madinah mushaf, as the app's index).
    static let juzStarts = [1, 22, 42, 62, 82, 102, 121, 142, 162, 182, 202, 222, 242, 262, 282,
                            302, 322, 342, 362, 382, 401, 422, 441, 462, 482, 502, 522, 542, 562, 582]

    static func juz(of page: Int) -> Int { (juzStarts.lastIndex { $0 <= page } ?? 0) + 1 }

    /// D238 «هـ»: the surah, the juz and the page, the thirty juz in two rows, and what is left.
    private var small: some View {
        let p = D238Palette(scheme, veiled: facts.own?.veiled ?? false)
        let page = facts.snapshot?.quranPage
        let left = 604 - min(604, max(0, pages))
        let footer = left == 0 ? tr("اكتملت الختمة") : tr("بقي {}", WaqarArabic.pages(left))
        let done = D238Palette.hex(p.dark ? 0x9FC2A3 : 0x254D32)
        let gold = D238Palette.hex(p.dark ? 0xD9B56E : 0xCEAA62)
        let place = page.map { tr("الجزء {} · صفحة {}", WaqarArabic.digits(Self.juz(of: $0)), WaqarArabic.digits($0)) }
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(tr("الختمة")).waqarFont(11.5, .bold).foregroundStyle(p.muted).waqarPart("title")
                if facts.entry.isSample { SampleBadge().scaleEffect(0.8) }
                Spacer(minLength: 4)
                Text(percent).waqarFont(15, .bold).foregroundStyle(done).waqarPart("pct")
            }
            Text(surah ?? tr("لم تبدأ القراءة بعد"))
                .waqarFont(page == nil ? 15 : 19, .bold)
                .foregroundStyle(p.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.top, 4)
                .waqarPart("surah")
            if let place {
                Text(place).waqarFont(11.5).foregroundStyle(p.muted).lineLimit(1).minimumScaleFactor(0.8).waqarPart("page")
            }
            Spacer(minLength: 4)
            VStack(spacing: 2.5) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: 2.5) {
                        ForEach(0..<15, id: \.self) { column in
                            juzCell(row * 15 + column, done: done, gold: gold, track: p.track)
                        }
                    }
                }
            }
            .frame(height: 26.5)
            .accessibilityHidden(true)
            .waqarPart("juz")
            Text(footer).waqarFont(11).foregroundStyle(p.muted).padding(.top, 5).waqarPart("left")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([tr("الختمة {}", percent), surah ?? tr("لم تبدأ القراءة بعد"), place ?? "", footer]
            .filter { !$0.isEmpty }.joined(separator: tr("، ")))
    }

    /// One juz: read through, being read (gold up to the page), or still ahead.
    private func juzCell(_ index: Int, done: Color, gold: Color, track: Color) -> some View {
        let read = min(604, max(0, pages))
        let start = Self.juzStarts[index]
        let end = (index + 1 < Self.juzStarts.count ? Self.juzStarts[index + 1] : 605) - 1
        let part = read >= end ? 1 : (read >= start ? Double(read - start + 1) / Double(end - start + 1) : 0)
        return RoundedRectangle(cornerRadius: 2)
            .fill(read >= end ? done : track)
            .overlay {
                if read >= start && read < end {
                    GeometryReader { g in
                        Rectangle().fill(gold)
                            .frame(width: g.size.width * part)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                }
            }
            .frame(height: 12)
    }

    private var lock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(tr("الختمة · {}", percent)).waqarFont(14 * k, .semibold).widgetAccentable()
            Text(surah ?? tr("لم تبدأ بعد")).waqarFont(24 * k, .bold).lineLimit(1).minimumScaleFactor(0.6)
            ProgressView(value: Double(pages), total: 604)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - آية اليوم (medium)

struct DailyVerseView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        VStack(spacing: 2) {
            Text(tr("آية اليوم"))
                .waqarFont(11, .semibold)
                .foregroundStyle(WidgetHero.goldInk)
                .padding(.horizontal, 14)
                .padding(.vertical, 1)
                .background(WidgetHero.goldSoft, in: Capsule())
                .overlay(Capsule().stroke(WidgetColors.sand, lineWidth: 1))
                .waqarPart("title")
                .frame(maxWidth: .infinity)
                .overlay(alignment: .leading) { if facts.entry.isSample { SampleBadge().scaleEffect(0.8) } }
            if let text = facts.dailyText, let verse = text.verse {
                DuaText(text: verse, isQuran: true, size: 19).foregroundStyle(WidgetColors.forest).padding(.horizontal, 8)
                if let reference = text.verseReference {
                    HStack(spacing: 6) {
                        Rectangle().fill(WidgetColors.sand).frame(width: 26, height: 1)
                        Text(tr("سورة {}", WaqarPlainName.of(reference))).waqarFont(10.5).foregroundStyle(WidgetHero.goldInk)
                        Rectangle().fill(WidgetColors.sand).frame(width: 26, height: 1)
                    }
                    .waqarPart("ref")
                }
            } else {
                Spacer(minLength: 0)
                EmptyHint(text: tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."))
                Spacer(minLength: 0)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - مواقيت الصلاة (Lock Screen rectangular)

struct LockPrayerTimesView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.waqarLockTextScale) private var k
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(tr("مواقيت الصلاة")).waqarFont(14 * k, .semibold).widgetAccentable()
            if let today = facts.today, let zone = facts.zone {
                HStack(spacing: 2) {
                    ForEach(today.prayers, id: \.name) { prayer in
                        let isNext = prayer.name == facts.next?.name && prayer.time == facts.next?.time
                        let isPast = prayer.time < facts.entry.date
                        VStack(spacing: 0) {
                            Text(prayer.title).waqarFont(11.5 * k, .semibold)
                            Text(shortTime(prayer.time, zone: zone)).waqarFont(13.5 * k, .bold, mono: true)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 1)
                        .opacity(isPast && !isNext ? 0.6 : 1)
                        .background {
                            if isNext { RoundedRectangle(cornerRadius: 6).fill(.primary.opacity(0.3)) }
                        }
                    }
                }
            } else {
                Text(tr("افتح وقار لتحديث المواقيت")).waqarFont(14 * k, .medium).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// "2:54" without the ص/م marker, to fit five times in one row.
    private func shortTime(_ date: Date, zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = zone
        formatter.dateFormat = "h:mm"
        return formatter.string(from: date)
    }
}
