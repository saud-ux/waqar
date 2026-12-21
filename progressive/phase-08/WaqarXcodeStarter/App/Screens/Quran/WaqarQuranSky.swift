import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

/// The Quran menu's arch «الساحة مع المواقيت» (D27, 2026-11-03), from the
/// [horizon-and-path demo](https://claude.ai/artifact/XneGYRcdu7bk15X8kP69cG), option 2.
/// The upper half is the sky of the moment: colours follow the day's prayer times minute by minute.
/// A dotted sun path carries the six times, the sun walks it by day, and the moon (its shape from
/// the Hijri day) and stars show at night. A mosque with two minarets stands on the horizon: its
/// windows light up at night, and its minaret pulses during the first ten minutes after an adhan.
/// The lower half, the courtyard, holds the caller's content. Without a place the sky still follows
/// the clock using fixed reference hours, but no prayer mark or time is drawn.
struct WaqarQuranSky<Courtyard: View>: View {
    let now: Date
    let day: WaqarPrayerDay?
    let timeZone: TimeZone
    let hijriDay: Int
    @ViewBuilder var courtyard: Courtyard
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static var skyHeight: CGFloat { 220 }
    private static var gold: Color { Color(hex: 0xE3C995) }

    var body: some View {
        let clock = WaqarSkyClock(now: now, day: day, timeZone: timeZone)
        VStack(spacing: 0) {
            sky(clock)
                .frame(height: Self.skyHeight)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(clock.summary)
            courtyard
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 20)
                .background(WaqarSkyClock.blend(Color.RGB(0x1E4A3F), Color.RGB(0x0F2620), clock.nightness).color)
        }
        .foregroundStyle(WaqarHorizonPalette.onHero)
        .clipShape(Self.arch(160, 26))
        .overlay(Self.arch(152, 20).stroke(Self.gold.opacity(0.6), lineWidth: 1.5).padding(8).allowsHitTesting(false))
        .shadow(color: Color(hex: 0x0E2621).opacity(0.24), radius: 14, y: 8)
    }

    private static func arch(_ top: CGFloat, _ bottom: CGFloat) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom,
                               bottomTrailingRadius: bottom, topTrailingRadius: top, style: .continuous)
    }

    // MARK: - Sky

    private func sky(_ clock: WaqarSkyClock) -> some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [clock.top.color, clock.bottom.color], startPoint: .top, endPoint: .bottom)
                stars(size).opacity(clock.nightness * 0.95)
                if clock.hasTimes {
                    sunPath(size)
                        .stroke(WaqarHorizonPalette.onHero.opacity(0.5), style: StrokeStyle(lineWidth: 1.2, dash: [2, 4]))
                }
                mosque(size, clock)
                if clock.hasTimes {
                    ForEach(clock.marks) { mark in
                        markView(mark).position(point(mark.position, size))
                    }
                }
                orb(clock).position(point(clock.orbPosition, size))
                if let adhan = clock.adhanNow {
                    Label(tr("حان أذان {}", adhan), systemImage: "clock")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(hex: 0x3A2C12))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color(hex: 0xFFE6A6).opacity(0.95), in: Capsule())
                        .position(x: size.width / 2, y: size.height * 0.44)
                }
            }
        }
    }

    private func point(_ unit: CGPoint, _ size: CGSize) -> CGPoint {
        CGPoint(x: unit.x * size.width, y: unit.y * size.height)
    }

    private func sunPath(_ size: CGSize) -> Path {
        Path { path in
            path.move(to: point(WaqarSkyClock.p0, size))
            path.addQuadCurve(to: point(WaqarSkyClock.p2, size), control: point(WaqarSkyClock.p1, size))
        }
    }

    private func markView(_ mark: WaqarSkyClock.Mark) -> some View {
        VStack(spacing: 2) {
            Circle()
                .fill(mark.isNext ? Color(hex: 0xFFF2CF) : WaqarHorizonPalette.onHero.opacity(mark.isPast ? 0.9 : 0.55))
                .frame(width: mark.isNext ? 12 : 8, height: mark.isNext ? 12 : 8)
                .shadow(color: mark.isNext ? Color(hex: 0xFFF2CF) : .clear, radius: 6)
            // Only the next prayer is named on the path; the courtyard row lists all six.
            if mark.isNext {
                Text(mark.name).font(.system(size: 10, weight: .semibold))
            }
        }
        .shadow(color: .black.opacity(0.35), radius: 2)
    }

    @ViewBuilder
    private func orb(_ clock: WaqarSkyClock) -> some View {
        if clock.isDay {
            Circle()
                .fill(Color(hex: 0xFFF0C4))
                .frame(width: 22, height: 22)
                .shadow(color: Color(hex: 0xFFECAA).opacity(0.95), radius: 12)
        } else {
            WaqarMoonPhase(hijriDay: hijriDay)
                .frame(width: 24, height: 24)
                .shadow(color: Color(hex: 0xF6EBCB).opacity(0.7), radius: 8)
        }
    }

    /// Fixed pseudo-random stars so they do not jump between renders.
    private func stars(_ size: CGSize) -> some View {
        Canvas { context, canvasSize in
            var seed: UInt64 = 0x5EED
            for _ in 0..<34 {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let x = CGFloat(seed >> 33 & 0xFFFF) / 65535 * canvasSize.width
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let y = CGFloat(seed >> 33 & 0xFFFF) / 65535 * canvasSize.height * 0.62
                let r = 0.4 + CGFloat(seed >> 20 & 0xFF) / 255 * 0.9
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)),
                             with: .color(.white.opacity(0.85)))
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Mosque on the horizon

    private func mosque(_ size: CGSize, _ clock: WaqarSkyClock) -> some View {
        let height: CGFloat = 70
        let scale = size.width / 360
        return ZStack(alignment: .topLeading) {
            Canvas { context, canvas in
                let s = canvas.width / 360
                let base = canvas.height
                func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                    CGRect(x: x * s, y: base - (70 - y) * s, width: w * s, height: h * s)
                }
                let ink = Color(red: 9 / 255, green: 24 / 255, blue: 20 / 255).opacity(0.62 + 0.3 * clock.nightness)
                var shape = Path()
                shape.addRect(CGRect(x: 0, y: base - 12 * s, width: canvas.width, height: 12 * s))
                for x in [CGFloat(64), 284] {                       // minarets
                    shape.addRect(rect(x, 10, 13, 52))
                    shape.move(to: CGPoint(x: (x - 2) * s, y: base - 60 * s))
                    shape.addLine(to: CGPoint(x: (x + 15) * s, y: base - 60 * s))
                    shape.addLine(to: CGPoint(x: (x + 6.5) * s, y: base - 73 * s))
                    shape.closeSubpath()
                }
                shape.addRect(rect(96, 44, 30, 18))
                shape.addRect(rect(236, 44, 30, 18))
                shape.addRect(rect(177, 0, 5, 16))
                shape.move(to: CGPoint(x: 128 * s, y: base - 8 * s))  // dome
                shape.addCurve(to: CGPoint(x: 232 * s, y: base - 8 * s),
                               control1: CGPoint(x: 128 * s, y: base - 68 * s), control2: CGPoint(x: 232 * s, y: base - 68 * s))
                shape.closeSubpath()
                context.fill(shape, with: .color(ink))
                if clock.nightness > 0.3 {
                    let lit = Color(hex: 0xFFE6A6)
                    for window in [rect(68, 30, 5, 8), rect(288, 32, 5, 8), rect(162, 40, 7, 12), rect(176, 36, 7, 16),
                                   rect(190, 40, 7, 12), rect(104, 50, 5, 7), rect(114, 50, 5, 7), rect(244, 50, 5, 7), rect(254, 50, 5, 7)] {
                        context.fill(Path(roundedRect: window, cornerRadius: window.width / 2), with: .color(lit))
                    }
                }
            }
            .frame(width: size.width, height: height)
            .position(x: size.width / 2, y: size.height - height / 2)
            if clock.adhanNow != nil {
                // Rings from the right-hand minaret's tip (73 units above the canvas bottom).
                WaqarMinaretCall(animated: !reduceMotion)
                    .frame(width: 34, height: 34)
                    .position(x: 70.5 * scale, y: size.height - 73 * scale)
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }
}

/// Rings rising from the minaret's tip while an adhan is due.
private struct WaqarMinaretCall: View {
    let animated: Bool
    @State private var phase = false
    var body: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { index in
                Circle()
                    .stroke(Color(hex: 0xFFE6A6), lineWidth: 1.5)
                    .scaleEffect(phase ? 1 : 0.2)
                    .opacity(phase ? 0 : 1)
                    .animation(animated ? .easeOut(duration: 1.6).repeatForever(autoreverses: false).delay(Double(index) * 0.8) : nil,
                               value: phase)
            }
        }
        .onAppear { phase = animated }
    }
}

/// The moon's lit part for a Hijri day (approximate, decorative): waxing lit on the right, waning on the left.
struct WaqarMoonPhase: View {
    let hijriDay: Int
    var body: some View {
        GeometryReader { geo in
            let r = min(geo.size.width, geo.size.height) / 2
            let age = max(0.6, Double(hijriDay) - 0.5)
            let lit = (1 - cos(2 * .pi * age / 29.53)) / 2
            let waxing = age < 14.77
            ZStack {
                Circle().fill(Color(hex: 0xF6EBCB))
                Circle()
                    .fill(Color.black.opacity(0.55))
                    .offset(x: (waxing ? -1 : 1) * 2 * r * lit)
            }
            .clipShape(Circle())
        }
        .accessibilityHidden(true)
    }
}

/// Where the day stands: sky colours, sun or moon position and the six prayer marks.
struct WaqarSkyClock {
    struct Mark: Identifiable {
        let id: String
        let name: String
        let position: CGPoint
        let isNext: Bool
        let isPast: Bool
    }

    static let p0 = CGPoint(x: 0.88, y: 0.86)
    static let p1 = CGPoint(x: 0.5, y: -0.24)
    static let p2 = CGPoint(x: 0.12, y: 0.86)

    let minute: Double
    let times: [(name: String, minute: Double, isPrayer: Bool)]
    let hasTimes: Bool
    let top: Color.RGB
    let bottom: Color.RGB

    init(now: Date, day: WaqarPrayerDay?, timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let start = calendar.startOfDay(for: now)
        let current = now.timeIntervalSince(start) / 60
        func m(_ date: Date?) -> Double? { date.map { $0.timeIntervalSince(start) / 60 } }
        let list: [(name: String, minute: Double, isPrayer: Bool)]
        let real: Bool
        if let day, let fajr = m(day.times[.fajr]), let sunrise = m(day.sunrise), let dhuhr = m(day.times[.dhuhr]),
           let asr = m(day.times[.asr]), let maghrib = m(day.times[.maghrib]), let isha = m(day.times[.isha]) {
            list = [(tr("الفجر"), fajr, true), (tr("الشروق"), sunrise, false), (tr("الظهر"), dhuhr, true),
                    (tr("العصر"), asr, true), (tr("المغرب"), maghrib, true), (tr("العشاء"), isha, true)]
            real = true
        } else {
            // Reference hours for the colours only; nothing is shown as a time.
            list = [(tr("الفجر"), 300, true), (tr("الشروق"), 375, false), (tr("الظهر"), 720, true),
                    (tr("العصر"), 915, true), (tr("المغرب"), 1065, true), (tr("العشاء"), 1155, true)]
            real = false
        }
        let sky = Self.colours(at: current, list.map { $0.minute })
        minute = current
        times = list
        hasTimes = real
        top = sky.0
        bottom = sky.1
    }

    private var sunrise: Double { times[1].minute }
    private var maghrib: Double { times[4].minute }
    var isDay: Bool { minute >= sunrise && minute < maghrib }

    /// 0 by day, rising to 1 within an hour after maghrib or before sunrise.
    var nightness: Double {
        if isDay { return 0 }
        return minute < sunrise ? min(1, (sunrise - minute) / 60) : min(1, (minute - maghrib) / 60)
    }

    private func t(_ m: Double) -> Double { (m - sunrise) / (maghrib - sunrise) }

    private static func bezier(_ t: Double) -> CGPoint {
        let u = 1 - t
        return CGPoint(x: u * u * p0.x + 2 * u * t * p1.x + t * t * p2.x,
                       y: u * u * p0.y + 2 * u * t * p1.y + t * t * p2.y)
    }

    var orbPosition: CGPoint { isDay ? Self.bezier(t(minute)) : CGPoint(x: 0.26, y: 0.2) }

    var nextIndex: Int { times.firstIndex { $0.minute > minute } ?? 0 }

    var marks: [Mark] {
        let next = nextIndex
        return times.enumerated().map { index, time in
            let tt = t(time.minute)
            let position = tt < 0 ? CGPoint(x: 0.94, y: 0.93) : tt > 1 ? CGPoint(x: 0.06, y: 0.93) : Self.bezier(tt)
            return Mark(id: time.name, name: time.name, position: position,
                        isNext: index == next, isPast: time.minute <= minute && index != next)
        }
    }

    /// The prayer whose adhan was within the last ten minutes (sunrise excluded).
    var adhanNow: String? {
        guard hasTimes else { return nil }
        return times.first { $0.isPrayer && minute >= $0.minute && minute - $0.minute <= 10 }?.name
    }

    var period: String {
        if minute < times[0].minute { return tr("الليل") }
        if minute < sunrise { return tr("بعد الفجر") }
        if minute < times[2].minute { return tr("الضحى") }
        if minute < times[3].minute { return tr("بعد الظهر") }
        if minute < maghrib { return tr("بعد العصر") }
        if minute < times[5].minute { return tr("بعد المغرب") }
        return tr("الليل")
    }

    var summary: String {
        guard hasTimes else { return tr("سماء الوقت الآن") }
        let next = times[nextIndex]
        var away = next.minute - minute
        if away < 0 { away += 1440 }
        return tr("{}، {} بعد {}", period, next.name, Self.duration(Int(away.rounded())))
    }

    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if !WaqarWords.isArabic {
            if h == 0 { return WaqarArabic.count(m, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق") }
            if m == 0 { return WaqarArabic.count(h, singular: "ساعة", dual: "ساعتين", plural: "ساعات") }
        }
        if h == 0 { return tr("{} دقيقة", WaqarArabic.digits(m)) }
        if m == 0 { return tr("{} ساعة", WaqarArabic.digits(h)) }
        return tr("{} س {} د", WaqarArabic.digits(h), WaqarArabic.digits(m))
    }

    // MARK: Colours

    static func blend(_ a: Color.RGB, _ b: Color.RGB, _ f: Double) -> Color.RGB {
        Color.RGB(r: a.r + (b.r - a.r) * f, g: a.g + (b.g - a.g) * f, b: a.b + (b.b - a.b) * f)
    }

    /// Sky keys between the prayer times: night, dawn, sunrise, day, afternoon gold, sunset, dusk.
    private static func colours(at minute: Double, _ t: [Double]) -> (Color.RGB, Color.RGB) {
        let (fajr, sunrise, dhuhr, asr, maghrib, isha) = (t[0], t[1], t[2], t[3], t[4], t[5])
        let keys: [(Double, UInt32, UInt32)] = [
            (0, 0x0B1624, 0x1C3A50), (fajr - 40, 0x0E1B2A, 0x21455A), (fajr, 0x2B3A5C, 0xB58FA0),
            (sunrise, 0x5F93B8, 0xF0C9A0), (sunrise + 60, 0x2E6E5E, 0x3E8A74), (dhuhr, 0x2C6A5B, 0x1E4A3F),
            (asr, 0x3F6E55, 0xB89A5A), (maghrib - 25, 0x7A4E52, 0xE2A066), (maghrib, 0x4B3150, 0xC0705A),
            (isha, 0x1A2742, 0x3A4A6A), (isha + 60, 0x0E1B2A, 0x21455A), (1440, 0x0B1624, 0x1C3A50),
        ]
        for (a, b) in zip(keys, keys.dropFirst()) where minute >= a.0 && minute <= b.0 {
            let f = (minute - a.0) / max(1, b.0 - a.0)
            return (blend(Color.RGB(a.1), Color.RGB(b.1), f), blend(Color.RGB(a.2), Color.RGB(b.2), f))
        }
        return (Color.RGB(0x0E1B2A), Color.RGB(0x21455A))
    }
}

extension Color {
    /// A colour that can be mixed with another.
    struct RGB {
        var r: Double, g: Double, b: Double
        init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
        init(_ hex: UInt32) {
            r = Double(hex >> 16 & 0xFF) / 255
            g = Double(hex >> 8 & 0xFF) / 255
            b = Double(hex & 0xFF) / 255
        }
        var color: Color { Color(red: r, green: g, blue: b) }
    }
}
