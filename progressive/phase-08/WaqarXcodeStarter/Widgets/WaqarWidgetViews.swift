import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

/// Approved WAQAR palette (same values as the app's WaqarPalette).
enum WidgetColors {
    static let forest = Color(red: 41.0/255.0, green: 73.0/255.0, blue: 54.0/255.0)
    static let sage = Color(red: 121.0/255.0, green: 148.0/255.0, blue: 129.0/255.0)
    static let sageSoft = Color(red: 228.0/255.0, green: 237.0/255.0, blue: 229.0/255.0)
    static let ivory = Color(red: 248.0/255.0, green: 246.0/255.0, blue: 239.0/255.0)
    static let sand = Color(red: 217.0/255.0, green: 201.0/255.0, blue: 170.0/255.0)
    static let ink = Color(red: 36.0/255.0, green: 63.0/255.0, blue: 49.0/255.0)
    static let muted = Color(red: 113.0/255.0, green: 133.0/255.0, blue: 115.0/255.0)
}

/// Facts every widget view reads from one entry, so all ten agree at the same moment.
struct WaqarWidgetFacts {
    let entry: WaqarWidgetEntry
    /// D270: what the person changed of WAQAR's own drawing.
    var own: WaqarOwnTweak?
    func shows(_ part: String) -> Bool { own?.on(part) ?? true }
    var snapshot: WaqarWidgetSnapshot? { entry.snapshot }
    var zone: TimeZone? { snapshot.flatMap(WaqarWidgetTimeline.timeZone(of:)) }
    var next: WaqarPrayerWidgetTime? { snapshot.flatMap { WaqarWidgetTimeline.nextPrayer(in: $0, at: entry.date) } }
    /// The approved 17th widget's live arc needs the REAL prior prayer boundary.
    /// Reuse the shared, tested widget timeline instead of inventing a timestamp.
    var previous: WaqarPrayerWidgetTime? { snapshot.flatMap { WaqarWidgetTimeline.previousPrayer(in: $0, at: entry.date) } }
    var today: WaqarWidgetPrayerDay? { snapshot.flatMap { WaqarWidgetTimeline.today(in: $0, at: entry.date) } }
    var performed: [String]? { snapshot.flatMap { WaqarWidgetTimeline.performedToday(in: $0, at: entry.date) } }
    var city: String? { snapshot?.city }
    var adhkarReleased: Bool { snapshot?.adhkarReleased ?? false }

    /// A time in the prayer location's zone; without a stored zone (pre-Phase-07 data) no clock
    /// time is shown at all rather than one in the device's possibly different zone.
    func clock(_ date: Date) -> String? {
        zone.map { zone in
            guard let style = own?.style else { return WaqarArabic.time(date, timeZone: zone) }
            if style.h24 == .h12 { return WaqarWidgetNumbers.shown(WaqarArabic.time(date, timeZone: zone), digits: style.dig) }
            return WaqarWidgetNumbers.time(date, zone: zone, clock: .h24, digits: style.dig)
        }
    }
}

// MARK: - Shared pieces

struct WidgetHeader: View {
    let title: String
    let symbol: String
    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(WidgetColors.muted)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

struct SampleBadge: View {
    var body: some View {
        Text(tr("معاينة"))
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(WidgetColors.sand.opacity(0.6), in: Capsule())
            .foregroundStyle(WidgetColors.ink)
            .accessibilityLabel(tr("معاينة ببيانات توضيحية"))
    }
}

struct EmptyHint: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(WidgetColors.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Countdown rendered by the system (no per-second refresh of our own).
struct Countdown: View {
    let to: Date
    var font: Font = .headline
    /// A timer text reserves the width of its longest value; the alignment places the digits in it.
    var alignment: TextAlignment = .leading
    var body: some View {
        Text(to, style: .timer)
            .font(font.monospacedDigit())
            .multilineTextAlignment(alignment)
    }
}

// MARK: - Small widgets

/// D158 (owner, 2026-11-28, option «أ»): the widget is the sky of the coming prayer, with its name,
/// time and city at the top and a large live countdown and a gold bar (previous prayer → this one)
/// at the bottom. The sky itself is `NextPrayerSkyBackground`.
struct NextPrayerSmallView: View {
    let facts: WaqarWidgetFacts
    static let cream = Color(red: 251.0/255.0, green: 243.0/255.0, blue: 228.0/255.0)
    static let gold = Color(red: 243.0/255.0, green: 210.0/255.0, blue: 154.0/255.0)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text(tr("الصلاة القادمة"))
                    .waqarFont(11, .semibold)
                    .foregroundStyle(Self.cream.opacity(0.8))
                    .lineLimit(1)
                    .waqarPart("title")
                Spacer(minLength: 0)
                if facts.entry.isSample { SampleBadge() }
                Image(systemName: NextPrayerSky(prayer: facts.next?.name).symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Self.cream.opacity(0.85))
                    .accessibilityHidden(true)
                    .waqarPart("icon")
            }
            if let next = facts.next {
                Text(next.title)
                    .waqarFont(26, .bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 4)
                Text([facts.clock(next.time), facts.city].compactMap { $0 }.joined(separator: " · "))
                    .waqarFont(12.5, .medium)
                    .opacity(0.88)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .waqarPart("time")
                Spacer(minLength: 0)
                Countdown(to: next.time, font: .system(size: 30, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .waqarPart("cd")
                if let previous = facts.previous, previous.time < next.time {
                    ProgressView(timerInterval: previous.time...next.time, countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                    .progressViewStyle(.linear)
                    .tint(Self.gold)
                    .padding(.top, 6)
                    .accessibilityHidden(true)
                    .waqarPart("bar")
                }
            } else {
                Spacer(minLength: 0)
                Text(tr("المواقيت غير محدّثة")).font(.subheadline.weight(.semibold))
                Text(tr("افتح وقار لتحديد مدينتك وتحديث المواقيت."))
                    .font(.caption)
                    .opacity(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(Self.cream)
    }
}

/// The sky of each coming prayer (D158), as approved on the 2026-11-28 canvas.
struct NextPrayerSky {
    let colors: [Color]
    let stars: Double
    let symbol: String

    init(prayer: String?) {
        func rgb(_ hex: UInt32) -> Color {
            Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
        }
        switch prayer {
        case "الفجر":
            colors = [rgb(0x0F1A38), rgb(0x36396A), rgb(0x9A7896), rgb(0xE6B097)]; stars = 1; symbol = "moon.stars"
        case "الشروق":
            colors = [rgb(0x24305E), rgb(0x5D5E92), rgb(0xC98C8C), rgb(0xF2C29A)]; stars = 0.3; symbol = "sunrise"
        case "الظهر":
            colors = [rgb(0x225E8C), rgb(0x3F80B0), rgb(0x6FA7CF)]; stars = 0; symbol = "sun.max"
        case "العصر":
            colors = [rgb(0x2A6A99), rgb(0x5E97BE), rgb(0xC9A469)]; stars = 0; symbol = "sun.min"
        case "المغرب":
            colors = [rgb(0x2A2A4E), rgb(0x7A4A64), rgb(0xD7775A), rgb(0xF2B36E)]; stars = 0; symbol = "sunset"
        default: // العشاء, and no data
            colors = [rgb(0x1B2B4A), rgb(0x3B3F6E), rgb(0x8E6A86)]; stars = 0.6; symbol = "moon"
        }
    }
}

/// The sky behind «الصلاة القادمة», a light shade at the bottom so the countdown reads on the
/// brighter day skies, and the same sky a little darker in dark mode.
struct NextPrayerSkyBackground: View {
    let facts: WaqarWidgetFacts
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let sky = NextPrayerSky(prayer: facts.next?.name)
        ZStack {
            LinearGradient(colors: sky.colors, startPoint: .top, endPoint: .bottom)
            if sky.stars > 0 { StarField().opacity(sky.stars) }
            LinearGradient(stops: [.init(color: .black.opacity(0), location: 0.45),
                                   .init(color: .black.opacity(0.22), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            if scheme == .dark { Color.black.opacity(0.32) }
        }
        .accessibilityHidden(true)
    }
}

/// D159 (owner, 2026-11-28, option «د٢»): a reading bookmark. A gold ribbon hangs from the top,
/// «وقفت عند» with the surah and page, the first words of the saved ayah in the mushaf font (the
/// official text, cut at two lines), its end-of-ayah mark with the number, and «تابع».
struct ResumeQuranSmallView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.colorScheme) private var scheme

    static let mushafFont = "kfgqpchafsv3"
    private var dark: Bool { scheme == .dark }
    private var forest: Color { dark ? Color(red: 207.0/255.0, green: 227.0/255.0, blue: 207.0/255.0) : WidgetColors.forest }
    private var ink: Color { dark ? Color(red: 242.0/255.0, green: 238.0/255.0, blue: 227.0/255.0) : WidgetColors.ink }
    private var muted: Color { dark ? Color(red: 169.0/255.0, green: 187.0/255.0, blue: 169.0/255.0) : WidgetColors.muted }
    static let gold = Color(red: 201.0/255.0, green: 162.0/255.0, blue: 90.0/255.0)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text(tr("وقفت عند")).waqarPart("title")
                Spacer(minLength: 4)
                if facts.entry.isSample { SampleBadge() }
                if let place = placeLine { Text(place).lineLimit(1).minimumScaleFactor(0.7).waqarPart("surah") }
            }
            .waqarFont(10.5, .semibold)
            .foregroundStyle(muted)
            // Keeps the header clear of the ribbon at the top-left corner.
            .padding(.trailing, 22)

            if let page = facts.snapshot?.quranPage {
                let parts = ayahParts
                if let words = parts.words {
                    Text(words)
                        .arabicContent()
                        .font(.custom(Self.mushafFont, size: 16))
                        .foregroundStyle(forest)
                        .lineSpacing(2)
                        .lineLimit(2)
                        .truncationMode(.tail)
                        .padding(.top, 8)
                } else if let surah = facts.snapshot?.quranSurahPlain {
                    // A snapshot from before D159 has no ayah text: the surah and the place instead.
                    Text(tr("سورة {}", surah))
                        .font(.custom(Self.mushafFont, size: 18))
                        .foregroundStyle(forest)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .padding(.top, 8)
                    Text(tr("الصفحة {}", WaqarArabic.digits(page)))
                        .font(.caption)
                        .foregroundStyle(ink)
                }
                Spacer(minLength: 4)
                HStack(alignment: .center) {
                    if let mark = parts.mark {
                        Text(mark)
                            .font(.custom(Self.mushafFont, size: 24))
                            .foregroundStyle(Self.gold)
                            .lineLimit(1)
                            .accessibilityLabel(tr("الآية {}", WaqarArabic.digits(facts.snapshot?.quranAyah ?? 0)))
                    }
                    Spacer(minLength: 4)
                    Text(tr("تابع ←"))
                        .waqarFont(11, .semibold)
                        .foregroundStyle(dark ? Color(red: 26.0/255.0, green: 20.0/255.0, blue: 7.0/255.0) : WidgetColors.ivory)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4)
                        .background(dark ? Self.gold : WidgetColors.forest, in: Capsule())
                        .waqarPart("btn")
                }
            } else {
                Spacer(minLength: 0)
                Text(tr("لم تبدأ القراءة بعد"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ink)
                Text(tr("افتح القرآن في وقار لتبدأ."))
                    .font(.caption)
                    .foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
    }

    /// «الأحزاب · 426»: the surah without its diacritics would change the official name, so it is
    /// shown as stored; the page uses the app's digits.
    private var placeLine: String? {
        guard let page = facts.snapshot?.quranPage else { return nil }
        let pageText = WaqarArabic.digits(page)
        guard let surah = facts.snapshot?.quranSurahPlain else { return pageText }
        return surah + " · " + pageText
    }

    /// The stored text split into the words and the final end-of-ayah mark with its number
    /// (U+06DD and digits, exactly as in the mushaf data). Without stored text, the mark is built
    /// from the ayah number so the reader still sees where they stopped.
    private var ayahParts: (words: String?, mark: String?) { Self.ayahParts(facts.snapshot) }

    static func ayahParts(_ snapshot: WaqarWidgetSnapshot?) -> (words: String?, mark: String?) {
        let ayah = snapshot?.quranAyah
        let built = ayah.map { "\u{06DD}" + Self.easternDigits($0) }
        guard let text = snapshot?.quranAyahText else { return (nil, built) }
        guard let range = text.range(of: "\u{06DD}", options: .backwards) else { return (text, built) }
        let words = text[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
        let mark = String(text[range.lowerBound...]).trimmingCharacters(in: .whitespaces)
        return (words.isEmpty ? nil : words, mark)
    }

    /// The mushaf numbers its ayat in Arabic-Indic digits.
    private static func easternDigits(_ n: Int) -> String {
        let digits: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
        return String(String(n).compactMap { $0.wholeNumberValue.map { digits[$0] } })
    }
}

/// The bookmark's paper (ivory, or Waqar green in dark mode) and its gold ribbon at the top-left.
struct ResumeQuranBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack(alignment: .topLeading) {
            scheme == .dark ? Color(red: 30.0/255.0, green: 53.0/255.0, blue: 40.0/255.0) : WidgetColors.ivory
            RibbonShape()
                .fill(ResumeQuranSmallView.gold)
                .frame(width: 15, height: 44)
                .padding(.leading, 16)
        }
        // Screen terms: the ribbon hangs at the left edge in both directions.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// A bookmark ribbon with a notched end.
struct RibbonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.78))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// «أذكار اليوم» (owner, 2026-11-19, D80): which adhkar fit now, morning or evening, by the clock of
/// the prayer location, and a tap opens the Adhkar tab. No count is shown: the app does not store one.
/// D160 (owner, 2026-11-28, «أفق الوقت»): the sky of the moment over a green horizon: a rising sun
/// for the morning, a high sun in a blue sky between noon and Asr, a crescent and stars for the
/// evening (drawn by `AdhkarSkyBackground`). The title is large, with a «ابدأ» button under it.
struct AdhkarSmallView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        let now = WaqarAdhkarMoment(date: facts.entry.date, zone: facts.zone)
        let look = AdhkarSkyLook(now.kind)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(tr("أذكار اليوم"))
                    .waqarFont(10.5, .semibold)
                    .opacity(0.78)
                    .waqarPart("title")
                Spacer(minLength: 0)
                if facts.entry.isSample { SampleBadge() }
            }
            Spacer(minLength: 0)
            Text(now.title)
                .waqarFont(21, .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(tr("ابدأ ←"))
                .waqarFont(11, .bold)
                .foregroundStyle(look.buttonText)
                .padding(.horizontal, 11)
                .padding(.vertical, 3)
                .background(look.button, in: Capsule())
                .padding(.top, 6)
                .accessibilityHidden(true)
                .waqarPart("btn")
        }
        .foregroundStyle(look.text)
        .accessibilityElement(children: .combine)
        .accessibilityHint(now.hint)
    }
}

/// Morning from midnight to noon, evening from 3 pm, both in between; in the prayer location's zone.
struct WaqarAdhkarMoment {
    enum Kind { case morning, midday, evening }
    let kind: Kind
    let title: String
    let hint: String
    let symbol: String

    init(date: Date, zone: TimeZone?) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone ?? .current
        let hour = calendar.component(.hour, from: date)
        if hour < 12 {
            kind = .morning; title = tr("أذكار الصباح"); hint = tr("اضغط لتبدأها في وقار"); symbol = "sun.horizon.fill"
        } else if hour >= 15 {
            kind = .evening; title = tr("أذكار المساء"); hint = tr("اضغط لتبدأها في وقار"); symbol = "moon.stars.fill"
        } else {
            kind = .midday; title = tr("أذكارك"); hint = tr("الصباح والمساء وبعد الصلاة"); symbol = "hands.sparkles.fill"
        }
    }
}

/// The colours of each moment (D160), as approved on the 2026-11-28 canvas.
struct AdhkarSkyLook {
    let sky: [Gradient.Stop]
    let hill: Color
    let text: Color
    let button: Color
    let buttonText: Color

    init(_ kind: WaqarAdhkarMoment.Kind) {
        func rgb(_ hex: UInt32) -> Color {
            Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
        }
        let cream = rgb(0xFBF3E4)
        switch kind {
        case .morning:
            sky = [.init(color: rgb(0x7FA7CF), location: 0), .init(color: rgb(0xE9C7A4), location: 0.62),
                   .init(color: rgb(0xF4D9A8), location: 1)]
            hill = rgb(0x294936).opacity(0.55); text = rgb(0x2B3A2E)
            button = rgb(0x294936); buttonText = rgb(0xF8F6EF)
        case .midday:
            sky = [.init(color: rgb(0x2F78B8), location: 0), .init(color: rgb(0x5C9CCF), location: 0.58),
                   .init(color: rgb(0xA9CDE6), location: 1)]
            hill = rgb(0x1F4E3A).opacity(0.45); text = cream
            button = cream; buttonText = rgb(0x1F4E7A)
        case .evening:
            sky = [.init(color: rgb(0x1B2348), location: 0), .init(color: rgb(0x3B3A6E), location: 0.55),
                   .init(color: rgb(0x8E6A86), location: 1)]
            hill = rgb(0x0A0E1E).opacity(0.55); text = cream
            button = rgb(0xF3D29A); buttonText = rgb(0x1A1407)
        }
    }
}

/// The sky, its sun or crescent and stars, and the horizon; a little darker in dark mode. Drawn in
/// screen terms so the sun and the crescent sit at the left, away from the right-aligned title.
struct AdhkarSkyBackground: View {
    let facts: WaqarWidgetFacts
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            AdhkarSkyScene(kind: WaqarAdhkarMoment(date: facts.entry.date, zone: facts.zone).kind)
            if scheme == .dark { Color.black.opacity(0.28) }
        }
        .accessibilityHidden(true)
    }
}

/// The adhkar sky itself (D160), full size for «أذكار اليوم» or smaller for the card in «ورد اليوم»
/// (D162). Drawn in screen terms so the sun and the crescent sit at the left.
struct AdhkarSkyScene: View {
    let kind: WaqarAdhkarMoment.Kind
    var compact = false

    var body: some View {
        let look = AdhkarSkyLook(kind)
        let k: CGFloat = compact ? 0.68 : 1
        ZStack(alignment: .topLeading) {
            LinearGradient(stops: look.sky, startPoint: .top, endPoint: .bottom)
            switch kind {
            case .morning:
                Circle()
                    .fill(Color(red: 1, green: 214.0/255.0, blue: 154.0/255.0))
                    .shadow(color: Color(red: 1, green: 214.0/255.0, blue: 154.0/255.0).opacity(0.7), radius: 16 * k)
                    .frame(width: 46 * k, height: 46 * k)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.leading, compact ? 14 : 28)
                    .padding(.bottom, compact ? 24 : 38)
            case .midday:
                Circle()
                    .fill(Color(red: 1, green: 242.0/255.0, blue: 201.0/255.0))
                    .shadow(color: Color(red: 1, green: 242.0/255.0, blue: 201.0/255.0).opacity(0.75), radius: 14 * k)
                    .frame(width: 32 * k, height: 32 * k)
                    .padding(.leading, compact ? 12 : 22)
                    .padding(.top, compact ? 16 : 26)
            case .evening:
                StarField()
                Circle()
                    .fill(Color(red: 243.0/255.0, green: 210.0/255.0, blue: 154.0/255.0))
                    .mask {
                        Rectangle()
                            .overlay(Circle().offset(x: -9 * k, y: -6 * k).blendMode(.destinationOut))
                            .compositingGroup()
                    }
                    .frame(width: 38 * k, height: 38 * k)
                    .padding(.leading, compact ? 12 : 22)
                    .padding(.top, compact ? 16 : 30)
            }
            Ellipse()
                .fill(look.hill)
                .frame(height: 110 * k)
                .padding(.horizontal, -20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .offset(y: 60 * k)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// A shortcut only: no live compass and no direction is drawn in the widget. Look «ج٢ محراب كامل»
/// (owner, 2026-11-24, D88): the Waqar arch fills the widget like a mihrab, with the Kaaba inside
/// (drawn by `QiblaMihrabBackground`), and the words sit inside the arch at the bottom.
struct QiblaSmallView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        VStack(spacing: 1) {
            HStack { Spacer(minLength: 0); if facts.entry.isSample { SampleBadge() } }
            Spacer(minLength: 0)
            Text(tr("وجّهني للقبلة"))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(WidgetColors.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .waqarPart("title")
            Text(tr("اضغط لفتح البوصلة"))
                .font(.caption2)
                .foregroundStyle(WidgetColors.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .waqarPart("label")
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("القبلة"))
        .accessibilityHint(tr("يفتح بوصلة القبلة في وقار"))
    }
}

/// The mihrab behind the Qibla widget, edge to edge: the outer arch in forest green over a sand
/// fill, the inner arch in sage over ivory, the Kaaba near the top and a sand line under it.
/// Drawn on a 170-point grid and scaled to the widget, so every small-widget size keeps the look.
struct QiblaMihrabBackground: View {
    private static let archFill = Color(red: 239.0/255.0, green: 232.0/255.0, blue: 216.0/255.0)

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let sx = w / 170, sy = h / 170
            ZStack {
                WidgetColors.ivory
                MihrabArch(left: 18, right: 152, top: 8, shoulder: 82).fill(Self.archFill)
                MihrabArch(left: 18, right: 152, top: 8, shoulder: 82).stroke(WidgetColors.forest, lineWidth: 5 * sx)
                MihrabArch(left: 34, right: 136, top: 28, shoulder: 88).fill(WidgetColors.ivory)
                MihrabArch(left: 34, right: 136, top: 28, shoulder: 88).stroke(WidgetColors.sage, lineWidth: 3 * sx)
                KaabaGlyph()
                    .frame(width: 30 * sx, height: 28 * sx)
                    .position(x: w / 2, y: 74 * sy)
                Path { p in
                    p.move(to: CGPoint(x: 50 * sx, y: 100 * sy))
                    p.addQuadCurve(to: CGPoint(x: 120 * sx, y: 100 * sy), control: CGPoint(x: 85 * sx, y: 94 * sy))
                }
                .stroke(WidgetColors.sand, style: StrokeStyle(lineWidth: 2.4 * sx, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A pointed arch open at the bottom, given in the 170-point grid of `QiblaMihrabBackground`:
/// straight sides from the bottom up to `shoulder`, then two curves meeting at `top` in the middle.
private struct MihrabArch: Shape {
    let left: CGFloat, right: CGFloat, top: CGFloat, shoulder: CGFloat

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 170, sy = rect.height / 170
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        let mid: CGFloat = 85
        let rise = shoulder - top
        var p = Path()
        p.move(to: pt(left, 172))
        p.addLine(to: pt(left, shoulder))
        p.addCurve(to: pt(mid, top), control1: pt(left, shoulder - rise * 0.43),
                   control2: pt(left + (mid - left) * 0.42, top + rise * 0.24))
        p.addCurve(to: pt(right, shoulder), control1: pt(right - (right - mid) * 0.42, top + rise * 0.24),
                   control2: pt(right, shoulder - rise * 0.43))
        p.addLine(to: pt(right, 172))
        return p
    }
}

/// The Kaaba: a dark cube with its gold band (kiswa) and door.
struct KaabaGlyph: View {
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: w * 0.09, style: .continuous)
                    .fill(Color(red: 27.0/255.0, green: 26.0/255.0, blue: 24.0/255.0))
                Rectangle()
                    .fill(Color(red: 214.0/255.0, green: 174.0/255.0, blue: 94.0/255.0))
                    .frame(width: w, height: h * 0.17)
                    .offset(y: h * 0.24)
                RoundedRectangle(cornerRadius: w * 0.04)
                    .fill(Color(red: 58.0/255.0, green: 56.0/255.0, blue: 50.0/255.0))
                    .frame(width: w * 0.19, height: h * 0.44)
                    .offset(x: w * 0.64, y: h * 0.56)
            }
            // The widget is right-to-left; the door's offset is measured from the left edge.
            .environment(\.layoutDirection, .leftToRight)
        }
    }
}

// MARK: - Medium widgets

/// D161 (owner, 2026-11-28, option «ج١»): the day's six times as tiles, each in the sky of its own
/// time (Fajr night, Sunrise rose, Dhuhr blue, Asr gold, Maghrib orange, Isha violet). Times that
/// have passed fade; the coming prayer is outlined in gold, a little larger, with its countdown.
struct PrayerTimesMediumView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.colorScheme) private var scheme

    /// Faded cream on the dark sky background (D168), the paper's muted ink by day.
    private var muted: Color { scheme == .dark ? Self.cream.opacity(0.72) : WidgetColors.muted }
    private static let cream = Color(red: 251.0/255.0, green: 243.0/255.0, blue: 228.0/255.0)
    private static let gold = Color(red: 243.0/255.0, green: 210.0/255.0, blue: 154.0/255.0)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text(tr("مواقيت الصلاة"))
                    .waqarFont(11, .semibold)
                    .waqarPart("title")
                Spacer(minLength: 4)
                if facts.entry.isSample { SampleBadge() }
                if let city = facts.city {
                    Label(city, systemImage: "location.fill")
                        .waqarFont(10.5, .medium)
                        .lineLimit(1)
                        .waqarPart("city")
                }
            }
            .foregroundStyle(muted)
            if let today = facts.today, facts.zone != nil {
                HStack(spacing: 4) {
                    ForEach(cells(today), id: \.name) { cell in tile(cell) }
                }
                .frame(maxHeight: .infinity)
            } else {
                Spacer(minLength: 0)
                Text(tr("المواقيت غير محدّثة"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(scheme == .dark ? Self.cream : WidgetColors.ink)
                EmptyHint(text: tr("افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم."))
            }
        }
    }

    private func tile(_ cell: Cell) -> some View {
        let look = Self.look(cell.name)
        let passed = !cell.isNext && cell.time < facts.entry.date
        return VStack(spacing: 1) {
            Image(systemName: look.symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Self.gold)
                .accessibilityHidden(true)
                .waqarPart("icons")
            Text(cell.title)
                .waqarFont(9.5, cell.isNext ? .bold : .medium)
                .opacity(0.85)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(facts.clock(cell.time) ?? "—")
                .waqarFont(12, .bold, mono: true)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if cell.isNext {
                Countdown(to: cell.time, font: .system(size: 9, weight: .semibold), alignment: .center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 4)
                    .background(Color.black.opacity(0.25), in: Capsule())
                    .padding(.top, 1)
                    .waqarPart("cd")
            }
        }
        .foregroundStyle(Self.cream)
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: look.sky, startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            if cell.isNext {
                RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Self.gold, lineWidth: 2)
            }
        }
        .opacity(passed ? 0.42 : 1)
        .scaleEffect(cell.isNext ? 1.04 : 1)
        .zIndex(cell.isNext ? 1 : 0)
        .accessibilityElement(children: .combine)
    }

    private struct Cell { let name: String; let time: Date; let isNext: Bool; var title: String { tr(name) } }

    /// Fajr, Sunrise (a time marker, not a prayer), Dhuhr, Asr, Maghrib, Isha.
    private func cells(_ day: WaqarWidgetPrayerDay) -> [Cell] {
        var out = [Cell]()
        for (index, prayer) in day.prayers.enumerated() {
            out.append(Cell(name: prayer.name, time: prayer.time, isNext: prayer.time == facts.next?.time))
            if index == 0, facts.shows("sun"), let sunrise = day.sunrise { out.append(Cell(name: "الشروق", time: sunrise, isNext: false)) }
        }
        return out
    }

    /// The sky of each time and its symbol (D161).
    static func look(_ name: String) -> (sky: [Color], symbol: String) {
        func rgb(_ hex: UInt32) -> Color {
            Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
        }
        switch name {
        case "الفجر": return ([rgb(0x0F1A38), rgb(0x36396A), rgb(0x9A7896)], "moon.stars")
        case "الشروق": return ([rgb(0x24305E), rgb(0xC98C8C), rgb(0xF2C29A)], "sunrise")
        case "الظهر": return ([rgb(0x225E8C), rgb(0x3F80B0), rgb(0x6FA7CF)], "sun.max")
        case "العصر": return ([rgb(0x2A6A99), rgb(0x5E97BE), rgb(0xC9A469)], "sun.min")
        case "المغرب": return ([rgb(0x2A2A4E), rgb(0xD7775A), rgb(0xF2B36E)], "sunset")
        default: return ([rgb(0x1B2B4A), rgb(0x3B3F6E), rgb(0x8E6A86)], "moon")
        }
    }
}

/// D168 (owner, 2026-11-30, option «ج»), and D169 for «ورد اليوم» (option «أ»): behind the prayer
/// time tiles and the wird cards, ivory paper by day; in dark
/// mode, a deeper shade of the coming prayer's sky instead of Waqar green, so the background moves
/// with the day (Isha's night violet now, Maghrib's dim orange before it, and so on).
struct PrayerTimesSkyBackground: View {
    let facts: WaqarWidgetFacts
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if scheme == .dark {
            LinearGradient(colors: Self.night(facts.next?.name), startPoint: .top, endPoint: .bottom)
        } else {
            WidgetColors.ivory
        }
    }

    /// The tiles' skies (`PrayerTimesMediumView.look`) taken down so the tiles stand out on them.
    static func night(_ name: String?) -> [Color] {
        func rgb(_ hex: UInt32) -> Color {
            Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
        }
        switch name {
        case "الفجر": return [rgb(0x0B1228), rgb(0x1F2245), rgb(0x3A2E48)]
        case "الظهر": return [rgb(0x0F2A42), rgb(0x183B57), rgb(0x23496A)]
        case "العصر": return [rgb(0x12304A), rgb(0x1F4560), rgb(0x4A402E)]
        case "المغرب": return [rgb(0x1A1A33), rgb(0x45283A), rgb(0x5E3A26)]
        default: return [rgb(0x121B33), rgb(0x232849), rgb(0x3A2F4C)]   // Isha, or no schedule yet
        }
    }
}

/// D162 (owner, 2026-11-28, option «ب١»): two cards on paper, the same families as the approved
/// small widgets. The Quran card is the reading bookmark (D159): ribbon, «وقفت عند», the saved ayah's
/// first words in the mushaf font, its end-of-ayah mark and «تابع». The adhkar card is the sky of the
/// moment (D160) with «ابدأ». Each card opens its own place; the khatma share sits in the header.
struct DailyWirdMediumView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.colorScheme) private var scheme

    private var dark: Bool { scheme == .dark }
    /// In dark mode the widget sits on the coming prayer's sky (D169), so its ink is cream, not green.
    private static let cream = Color(red: 251.0/255.0, green: 243.0/255.0, blue: 228.0/255.0)
    private var forest: Color { dark ? Self.cream : WidgetColors.forest }
    private var muted: Color { dark ? Self.cream.opacity(0.72) : WidgetColors.muted }
    private var cardFill: Color { dark ? Color.white.opacity(0.10) : WidgetColors.sageSoft }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(tr("ورد اليوم")).waqarPart("title")
                Spacer(minLength: 4)
                if facts.entry.isSample { SampleBadge() }
                Text(tr("الختمة {}", WaqarArabic.progressPercent(Double(facts.snapshot?.khatmaPagesConfirmed ?? 0) / 604)))
                    .lineLimit(1)
                    .waqarPart("pct")
            }
            .waqarFont(10.5, .semibold)
            .foregroundStyle(muted)
            HStack(spacing: 6) {
                Link(destination: WaqarDeepLink.quranResume.url) { quranCard }.waqarPart("quran")
                // One card alone takes the whole width.
                Link(destination: WaqarDeepLink.tab(.adhkar).url) { adhkarCard }
                    .frame(width: facts.shows("quran") ? 124 : nil)
                    .waqarPart("adhkar")
            }
            .frame(maxHeight: .infinity)
        }
    }

    private var quranCard: some View {
        let parts = ResumeQuranSmallView.ayahParts(facts.snapshot)
        return VStack(alignment: .leading, spacing: 0) {
            Text(placeLine)
                .waqarFont(10, .semibold)
                .foregroundStyle(muted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.trailing, 18)
            if facts.snapshot?.quranPage == nil {
                Text(tr("افتح القرآن لتبدأ وردك."))
                    .font(.caption)
                    .foregroundStyle(forest)
                    .padding(.top, 6)
            } else if let words = parts.words {
                Text(words)
                    .arabicContent()
                    .font(.custom(ResumeQuranSmallView.mushafFont, size: 14))
                    .foregroundStyle(forest)
                    .lineSpacing(1)
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .padding(.top, 3)
            } else if let surah = facts.snapshot?.quranSurahPlain {
                Text(tr("سورة {}", surah))
                    .font(.custom(ResumeQuranSmallView.mushafFont, size: 16))
                    .foregroundStyle(forest)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 3)
            }
            Spacer(minLength: 2)
            HStack {
                if facts.snapshot?.quranPage != nil, let mark = parts.mark {
                    Text(mark)
                        .font(.custom(ResumeQuranSmallView.mushafFont, size: 20))
                        .foregroundStyle(ResumeQuranSmallView.gold)
                        .lineLimit(1)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 4)
                Text(facts.snapshot?.quranPage == nil ? tr("ابدأ ←") : tr("تابع ←"))
                    .waqarFont(10.5, .bold)
                    .foregroundStyle(dark ? Color(red: 26.0/255.0, green: 20.0/255.0, blue: 7.0/255.0) : WidgetColors.ivory)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 2)
                    .background(dark ? ResumeQuranSmallView.gold : WidgetColors.forest, in: Capsule())
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(cardFill)
        .overlay(alignment: .topTrailing) {
            // In right-to-left layout the trailing edge is the card's left side, as in the design.
            RibbonShape()
                .fill(ResumeQuranSmallView.gold)
                .frame(width: 12, height: 30)
                .padding(.trailing, 8)
                .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var adhkarCard: some View {
        let moment = WaqarAdhkarMoment(date: facts.entry.date, zone: facts.zone)
        let look = AdhkarSkyLook(moment.kind)
        return VStack(alignment: .leading, spacing: 0) {
            Text(tr("الأذكار"))
                .waqarFont(10, .semibold)
                .opacity(0.8)
            Spacer(minLength: 0)
            Text(moment.title)
                .waqarFont(15, .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(tr("ابدأ ←"))
                .waqarFont(10.5, .bold)
                .foregroundStyle(look.buttonText)
                .padding(.horizontal, 10)
                .padding(.vertical, 2)
                .background(look.button, in: Capsule())
                .padding(.top, 4)
        }
        .foregroundStyle(look.text)
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                AdhkarSkyScene(kind: moment.kind, compact: true)
                if dark { Color.black.opacity(0.26) }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            // A sky card on a sky background (D169): a faint gold line keeps it apart.
            if dark {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color(red: 243.0/255.0, green: 210.0/255.0, blue: 154.0/255.0).opacity(0.35), lineWidth: 1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// «وقفت عند · الأَحۡزَابِ 426», or the plain label before any reading.
    private var placeLine: String {
        guard let page = facts.snapshot?.quranPage else { return tr("القرآن") }
        let surah = facts.snapshot?.quranSurahPlain.map { $0 + " " } ?? ""
        return tr("وقفت عند · {}", surah + WaqarArabic.digits(page))
    }
}

// MARK: - Large widget

/// D163 (owner, 2026-11-28, option «ج»): the whole widget is the coming prayer's sky (D158). On it:
/// the next prayer with a large countdown and a gold bar, the day's six times as glass tiles (passed
/// ones faded, ✓ on prayers recorded as performed, the coming one outlined in gold), then glass
/// cards for the Quran bookmark (D159) and the adhkar of the moment (D160), each opening its place.
struct DailySummaryLargeView: View {
    let facts: WaqarWidgetFacts

    private static let cream = Color(red: 251.0/255.0, green: 243.0/255.0, blue: 228.0/255.0)
    private static let gold = Color(red: 243.0/255.0, green: 210.0/255.0, blue: 154.0/255.0)
    private static let glass = Color.white.opacity(0.16)
    private static let glassLine = Color.white.opacity(0.22)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                Text(tr("ملخص اليوم")).waqarPart("title")
                Spacer(minLength: 4)
                if facts.entry.isSample { SampleBadge() }
                if let city = facts.city {
                    Label(city, systemImage: "location.fill").lineLimit(1).waqarPart("city")
                }
            }
            .waqarFont(11, .semibold)
            .opacity(0.85)

            if let next = facts.next {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(tr("الصلاة القادمة")).waqarFont(10.5).opacity(0.8)
                            HStack(alignment: .firstTextBaseline, spacing: 5) {
                                Text(next.title).waqarFont(24, .bold).lineLimit(1)
                                if let clock = facts.clock(next.time) {
                                    Text(clock).waqarFont(12, .medium).opacity(0.85)
                                }
                            }
                        }
                        Spacer(minLength: 6)
                        Countdown(to: next.time, font: .system(size: 28, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: 140, alignment: .trailing)
                            .waqarPart("cd")
                    }
                    if let previous = facts.previous, previous.time < next.time {
                        ProgressView(timerInterval: previous.time...next.time, countsDown: false) {
                            EmptyView()
                        } currentValueLabel: {
                            EmptyView()
                        }
                        .progressViewStyle(.linear)
                        .tint(Self.gold)
                        .accessibilityHidden(true)
                        .waqarPart("bar")
                    }
                }
            }

            if let today = facts.today, facts.zone != nil {
                HStack(spacing: 4) {
                    ForEach(cells(today), id: \.name) { cell in tile(cell) }
                }
                .frame(height: 66)
                .waqarPart("mini")
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("المواقيت غير محدّثة")).font(.subheadline.weight(.semibold))
                    Text(tr("افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم.")).font(.caption).opacity(0.85)
                }
            }

            HStack(spacing: 6) {
                Link(destination: WaqarDeepLink.quranResume.url) { quranCard }.waqarPart("verse")
                Link(destination: WaqarDeepLink.tab(.adhkar).url) { adhkarCard }
                    .frame(width: facts.shows("verse") ? 118 : nil)
                    .waqarPart("dhikr")
            }
            .frame(maxHeight: .infinity)
        }
        .foregroundStyle(Self.cream)
    }

    // MARK: Times

    private struct Cell { let name: String; let time: Date; let isNext: Bool; let performed: Bool; var title: String { tr(name) } }

    private func cells(_ day: WaqarWidgetPrayerDay) -> [Cell] {
        let performed = Set(facts.performed ?? [])
        var out = [Cell]()
        for (index, prayer) in day.prayers.enumerated() {
            out.append(Cell(name: prayer.name, time: prayer.time, isNext: prayer.time == facts.next?.time,
                            performed: performed.contains(prayer.name)))
            if index == 0, facts.shows("sun"), let sunrise = day.sunrise {
                out.append(Cell(name: "الشروق", time: sunrise, isNext: false, performed: false))
            }
        }
        return out
    }

    private func tile(_ cell: Cell) -> some View {
        let passed = !cell.isNext && cell.time < facts.entry.date
        return VStack(spacing: 1) {
            Image(systemName: PrayerTimesMediumView.look(cell.name).symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Self.gold)
                .accessibilityHidden(true)
            Text(cell.title).waqarFont(9.5, cell.isNext ? .bold : .medium).opacity(0.85)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(facts.clock(cell.time) ?? "—").waqarFont(11.5, .bold, mono: true)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Self.glass, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(cell.isNext ? Self.gold : Self.glassLine, lineWidth: cell.isNext ? 2 : 1)
        }
        .overlay(alignment: .topTrailing) {
            if cell.performed {
                Image(systemName: "checkmark")
                    .font(.system(size: 7, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 13, height: 13)
                    .background(Color(red: 78.0/255.0, green: 138.0/255.0, blue: 94.0/255.0), in: Circle())
                    .padding(3)
                    .accessibilityLabel(tr("صلّيتها"))
            }
        }
        .opacity(passed ? (cell.performed ? 0.75 : 0.45) : 1)
        .accessibilityElement(children: .combine)
    }

    // MARK: Cards

    private var quranCard: some View {
        let parts = ResumeQuranSmallView.ayahParts(facts.snapshot)
        let page = facts.snapshot?.quranPage
        return VStack(alignment: .leading, spacing: 0) {
            Text(page.map { tr("وقفت عند · {}", (facts.snapshot?.quranSurahPlain.map { $0 + " " } ?? "") + WaqarArabic.digits($0)) } ?? tr("القرآن"))
                .waqarFont(10, .semibold)
                .opacity(0.8)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.trailing, 18)
            if page == nil {
                Text(tr("افتح القرآن لتبدأ وردك.")).font(.caption).padding(.top, 6)
            } else if let words = parts.words {
                Text(words)
                    .arabicContent()
                    .font(.custom(ResumeQuranSmallView.mushafFont, size: 15))
                    .lineSpacing(1)
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .padding(.top, 3)
            } else if let surah = facts.snapshot?.quranSurahPlain {
                Text(tr("سورة {}", surah)).font(.custom(ResumeQuranSmallView.mushafFont, size: 17)).lineLimit(1).padding(.top, 3)
            }
            Spacer(minLength: 2)
            HStack {
                if page != nil, let mark = parts.mark {
                    Text(mark).font(.custom(ResumeQuranSmallView.mushafFont, size: 20)).foregroundStyle(Self.gold)
                        .lineLimit(1).accessibilityHidden(true)
                }
                Spacer(minLength: 4)
                Text(page == nil ? tr("ابدأ ←") : tr("تابع ←"))
                    .waqarFont(10.5, .bold)
                    .foregroundStyle(Color(red: 26.0/255.0, green: 20.0/255.0, blue: 7.0/255.0))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 2)
                    .background(Self.gold, in: Capsule())
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Self.glass)
        .overlay(alignment: .topTrailing) {
            RibbonShape()
                .fill(ResumeQuranSmallView.gold)
                .frame(width: 12, height: 30)
                .padding(.trailing, 8)
                .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Self.glassLine, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private var adhkarCard: some View {
        let moment = WaqarAdhkarMoment(date: facts.entry.date, zone: facts.zone)
        let look = AdhkarSkyLook(moment.kind)
        return VStack(alignment: .leading, spacing: 0) {
            Text(tr("الأذكار")).waqarFont(10, .semibold).opacity(0.8)
            Spacer(minLength: 0)
            Text(moment.title).waqarFont(15, .bold).lineLimit(1).minimumScaleFactor(0.7)
            Text(tr("ابدأ ←"))
                .waqarFont(10.5, .bold)
                .foregroundStyle(look.buttonText)
                .padding(.horizontal, 10)
                .padding(.vertical, 2)
                .background(look.button, in: Capsule())
                .padding(.top, 4)
        }
        .foregroundStyle(look.text)
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { AdhkarSkyScene(kind: moment.kind, compact: true) }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.28), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Lock Screen (system accessory rendering; no forced colours)

struct LockPrayerRectangularView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.waqarLockTextScale) private var k
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(tr("الصلاة القادمة")).waqarFont(14 * k, .semibold).widgetAccentable()
            if let next = facts.next {
                HStack(spacing: 4) {
                    Text(next.title).waqarFont(24 * k, .bold).lineLimit(1).minimumScaleFactor(0.6)
                    if let clock = facts.clock(next.time) { Text(clock).waqarFont(16 * k, .medium).lineLimit(1) }
                }
                Countdown(to: next.time, font: .system(size: 16 * k, weight: .medium))
            } else {
                Text(tr("افتح وقار لتحديث المواقيت")).waqarFont(14 * k, .medium).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Quran Lock Screen shortcut. The prior unexplained number ("67") and progress ring
/// are intentionally absent from this circular family. Tapping resumes the saved reading
/// position through the existing .quranResume link, which is unchanged.
struct LockQuranCircularView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.waqarLockTextScale) private var k

    var body: some View {
        ZStack {
            // Intentionally transparent: show the user's Lock Screen wallpaper.
            // Do not apply any colored or system accessory background here.
            VStack(spacing: 2) {
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 28 * k, weight: .regular))
                    .accessibilityHidden(true)
                Text(tr("القرآن"))
                    .waqarFont(14.5 * k, .bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(facts.snapshot?.quranPage == nil
                ? tr("القرآن، افتح المصحف لبدء القراءة")
                : tr("متابعة قراءة القرآن من آخر موضع محفوظ"))
        }
    }
}

struct LockQiblaInlineView: View {
    var body: some View {
        Label(tr("القبلة في وقار"), systemImage: "location.north.circle")
    }
}
