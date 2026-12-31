import CoreText
import SwiftUI
import UIKit
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D260 (owner, 2026-12-26): the eight prayer widgets drawn in the look saved on «الويدجت» (the approved editor's
// widgets, SPEC-ALL §3 and §4.9), with the real times of the app's snapshot. Used only for a kind with a saved look;
// a kind with nothing saved keeps its own drawing. Compiled in the widget extension and in the app, whose editor
// draws its preview, its content tiles and the page's cards with this same code. Phase 2 (owner, «كمل صفحات الويدجت
// كلها»): the other thirteen widgets are drawn in WaqarStyledMoreWidgets.swift with the pieces below.

// MARK: - The editor's hooks (unset in a real widget)

private struct WaqarStyledTapKey: EnvironmentKey {
    static let defaultValue: ((String) -> Void)? = nil
}

private struct WaqarStyledFocusKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    /// The editor's preview: a tap on a part hides it.
    var waqarStyledTap: ((String) -> Void)? {
        get { self[WaqarStyledTapKey.self] }
        set { self[WaqarStyledTapKey.self] = newValue }
    }

    /// A content tile: this part is outlined and the others are dimmed.
    var waqarStyledFocus: String? {
        get { self[WaqarStyledFocusKey.self] }
        set { self[WaqarStyledFocusKey.self] = newValue }
    }
}

/// One part of a styled widget: tappable in the editor's preview, outlined in its content tile.
struct WaqarStyledPart: ViewModifier {
    let id: String
    let label: String
    /// Parts drawn inside this one (a tile of one of them keeps this one lit).
    var contains: Set<String> = []
    /// A part with no element of its own to tap (the box around the coming prayer).
    var tappable = true
    @Environment(\.waqarStyledTap) private var tap
    @Environment(\.waqarStyledFocus) private var focus

    @ViewBuilder func body(content: Content) -> some View {
        let dimmed = focus.map { $0 != id && !contains.contains($0) } ?? false
        if let tap, tappable {
            content
                .opacity(dimmed ? 0.12 : 1)
                .overlay { outline }
                .contentShape(Rectangle())
                .onTapGesture { tap(id) }
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(named: Text(tr("إخفاء {}", tr(label)))) { tap(id) }
        } else {
            content
                .opacity(dimmed ? 0.12 : 1)
                .overlay { outline }
        }
    }

    @ViewBuilder private var outline: some View {
        if focus == id {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(waqarStyledHex("#F5C451"), lineWidth: 2.2)
                .padding(-1.5)
                .allowsHitTesting(false)
        }
    }
}

/// "#RRGGBB" as a colour (black for anything else).
func waqarStyledHex(_ text: String, _ alpha: Double = 1) -> Color {
    let value = WaqarWidgetStyle.rgb(text) ?? 0
    return Color(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
                 blue: Double(value & 0xFF) / 255, opacity: alpha)
}

func styledRGB(_ value: UInt32, _ alpha: Double = 1) -> Color {
    Color(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
          blue: Double(value & 0xFF) / 255, opacity: alpha)
}

// MARK: - Fonts

/// «وقار»: Noto Kufi Arabic Bold headings and IBM Plex Sans Arabic Medium text; «بسيط»: the system font; «كوفي»: Noto
/// Kufi Arabic Bold. The files are bundled in the app and the widget extension (Widgets/Info.plist UIAppFonts); the
/// app registers them here the first time a styled widget is drawn.
enum WaqarStyledFonts {
    static let plex = "IBMPlexSansArabic-Medium"
    static let kufi = "NotoKufiArabic-Bold"
    /// The hadiths' face, so that a hadith is never taken for the Quran.
    static let amiri = "Amiri-Regular"

    private static let registered: Bool = {
        for (file, name) in [("IBMPlexSansArabic-Medium", plex), ("NotoKufiArabic-Bold", kufi), ("ArefRuqaa-Bold", "ArefRuqaa-Bold"), (amiri, amiri)] where UIFont(name: name, size: 12) == nil {
            if let url = Bundle.main.url(forResource: file, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
        return true
    }()

    static func ensure() { _ = registered }
}

// MARK: - The look, resolved

/// The colours and type of one look (SPEC `shell()`): white text on the sky, dark text on a light ground.
struct WaqarStyledInk {
    let style: WaqarWidgetStyle
    let darkText: Bool

    init(style: WaqarWidgetStyle, scheme: ColorScheme) {
        self.style = style
        darkText = style.darkText(lightSurroundings: scheme == .light)
        WaqarStyledFonts.ensure()
    }

    var k: CGFloat { CGFloat(style.size) / 100 }
    var cellRadius: CGFloat { CGFloat(style.radius) * 0.5 }
    var t: Color { darkText ? styledRGB(0x1E2A25) : .white }
    var t2: Color { darkText ? styledRGB(0x1E2A25, 0.68) : Color.white.opacity(0.74) }
    var cell: Color { darkText ? Color.white.opacity(0.4) : Color.white.opacity(0.12) }
    var ln: Color { darkText ? styledRGB(0x1E2A25, 0.2) : Color.white.opacity(0.26) }
    var pill: Color { darkText ? styledRGB(0x1E2A25, 0.1) : Color.black.opacity(0.22) }
    var acc: Color { waqarStyledHex(style.acc) }
    /// Text on the accent.
    var goT: Color { WaqarWidgetStyle.luminance(style.acc) > 0.5 ? styledRGB(0x2A2A22) : .white }
    var mk: Color { waqarStyledHex(style.markerColour) }
    var mkT: Color { WaqarWidgetStyle.luminance(style.markerColour) > 0.5 ? styledRGB(0x2A2A22) : .white }
    var shadow: Bool { style.textShadow }
    var shadowColor: Color { darkText ? Color.white.opacity(0.6) : Color.black.opacity(0.5) }

    func heading(_ size: CGFloat) -> Font {
        switch style.font {
        case .plex: return .system(size: size * k, weight: .bold)
        case .waqar, .kufi: return .custom(WaqarStyledFonts.kufi, fixedSize: size * k)
        }
    }

    func body(_ size: CGFloat, bold: Bool = false) -> Font {
        switch style.font {
        case .plex: return .system(size: size * k, weight: bold ? .bold : .medium)
        case .waqar: return .custom(WaqarStyledFonts.plex, fixedSize: size * k)
        case .kufi: return .custom(WaqarStyledFonts.kufi, fixedSize: size * k)
        }
    }
}

// MARK: - Background

/// The widget's ground: «سماء الوقت» is the sky of the coming prayer (as «الصلاة القادمة» draws it), «لون» a colour,
/// both at «قوة الخلفية»; «شفافة» draws nothing (iOS shows its own plate), «ظل خفيف» and «زجاج» a tint (iOS cannot blur
/// the wallpaper). «سمك الإطار» (bw > 0) is a line of bw pt along the widget's edge, in the text colour at 70%: it
/// follows the system's own corners (ContainerRelativeShape), sits inside the edge so nothing clips it, and is the
/// top layer of the ground (the content sits inside the widget's margins, clear of it).
struct WaqarStyledBackground: View {
    let style: WaqarWidgetStyle
    let facts: WaqarWidgetFacts
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = WaqarStyledInk(style: style, scheme: scheme)
        let o = Double(style.op) / 100
        ZStack {
            // iOS puts its own plate, light or dark as the PHONE is, under a ground that can be seen through; the words
            // follow the app's look. A plate of the same look under every ground keeps them readable, here and in the page.
            (scheme == .dark ? styledRGB(0x1C1A17) : styledRGB(0xFFFAF3)).opacity(style.bg == .clear ? 0 : 1)
            switch style.bg {
            case .clear, .waqar:
                Color.clear
            case .sky:
                let sky = NextPrayerSky(prayer: facts.next?.name)
                ZStack {
                    LinearGradient(colors: sky.colors, startPoint: .top, endPoint: .bottom)
                    if sky.stars > 0 { StarField().opacity(sky.stars) }
                }
                .opacity(o)
            case .tint:
                (ink.darkText ? Color.white : styledRGB(0x0A1018)).opacity(o * 0.8)
            case .glass:
                Color.white.opacity(o * 0.55)
            case .solid:
                waqarStyledHex(style.solid).opacity(o)
            case .frame:
                WaqarFrameGround()
            }
            if style.drawsBorder {
                ContainerRelativeShape().strokeBorder(ink.t.opacity(0.7), lineWidth: CGFloat(style.bw))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The widget

struct WaqarStyledWidget: View {
    let card: WaqarWidgetCard
    let record: WaqarWidgetStyleRecord
    let facts: WaqarWidgetFacts
    /// What the adhkar counter, the listening widgets, «من وقار» and «القبلة» draw besides the snapshot.
    var extras = WaqarStyledExtras()
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        WaqarStyledLayout(card: card, record: record, facts: facts, extras: extras,
                          ink: WaqarStyledInk(style: record.style, scheme: scheme))
    }
}

/// Phase 2: the data of the widgets that have their own (the adhkar counter's count, the recitation, the panel's
/// widget, the Qibla's bearing), as their own widgets read it from the App Group.
struct WaqarStyledExtras {
    var count: WaqarWidgetAdhkarCount?
    var listening: WaqarWidgetListening?
    var panel: WaqarPanelWidgetContent?
    var qibla: Double?
    /// D293: today's hadith; nil, and the widget has the verse.
    var hadith: String?
    /// The app has not been opened yet: what «حديث اليوم» says until then.
    var waits = false

    init(count: WaqarWidgetAdhkarCount? = nil, listening: WaqarWidgetListening? = nil,
         panel: WaqarPanelWidgetContent? = nil, qibla: Double? = nil, hadith: String? = nil, waits: Bool = false) {
        self.count = count
        self.listening = listening
        self.panel = panel
        self.qibla = qibla
        self.hadith = hadith
        self.waits = waits
    }

    /// Everything, from the App Group (the app's previews).
    static func stored(in group: UserDefaults?) -> WaqarStyledExtras {
        WaqarStyledExtras(count: WaqarWidgetAdhkarCount.load(from: group), listening: WaqarWidgetListening.load(from: group),
                          panel: WaqarPanelWidgetContent.load(from: group), qibla: WaqarWidgetQibla.load(from: group), hadith: WaqarHadithWidgetContent.load(from: group)?.on(.now)?.text)
    }
}

extension WidgetFamily {
    /// The page's size word of a Home Screen family (nil on the Lock Screen).
    var waqarCardSize: WaqarWidgetCard.Size? {
        switch self {
        case .systemSmall: return .small
        case .systemMedium: return .medium
        case .systemLarge, .systemExtraLarge: return .large
        default: return nil
        }
    }
}

/// One of the day's six times (sunrise is a marker, not a prayer).
private struct WaqarStyledRow: Identifiable {
    let name: String
    let time: Date
    let isNext: Bool
    let passed: Bool
    var id: String { name }
    var title: String { tr(name) }

    /// The sky of each time for «تدرّج وقت كل صلاة» (SPEC pz0 … pz5).
    var sky: [Color] {
        let stops: (UInt32, UInt32)
        switch name {
        case "الفجر": stops = (0x262A4E, 0x6A5478)
        case "الشروق": stops = (0x463C66, 0xA08476)
        case "الظهر": stops = (0x2F4F7C, 0x5C7499)
        case "العصر": stops = (0x34507A, 0x80765E)
        case "المغرب": stops = (0x4A3758, 0xA0705A)
        default: stops = (0x262B50, 0x5E4C70)
        }
        return [styledRGB(stops.0, 0.92), styledRGB(stops.1, 0.92)]
    }
}

struct WaqarStyledLayout: View {
    let card: WaqarWidgetCard
    let record: WaqarWidgetStyleRecord
    let facts: WaqarWidgetFacts
    var extras = WaqarStyledExtras()
    let ink: WaqarStyledInk
    @Environment(\.waqarStyledTap) var tap
    @Environment(\.widgetFamily) private var widgetFamily
    /// The app's previews set the size; a real widget has none and keeps WidgetKit's.
    @Environment(\.waqarShownFamily) private var shownFamily
    var family: WidgetFamily { shownFamily ?? widgetFamily }

    var style: WaqarWidgetStyle { record.style }
    func on(_ part: String) -> Bool { record.isOn(part, in: card) }
    func label(_ part: String) -> String { card.part(part)?.label ?? "" }

    var body: some View {
        Group {
            switch card.id {
            case "next": next
            case "ring": ring
            case "approved": approved
            case "times": times
            case "list": list
            case "tidy": tidy
            case "count": count
            case "summary": summary
            default: more
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: Pieces

    func text(_ value: String, _ font: Font, _ color: Color? = nil, shadow: Bool? = nil) -> some View {
        Text(value)
            .font(font)
            .foregroundStyle(color ?? ink.t)
            .shadow(color: (shadow ?? ink.shadow) ? ink.shadowColor : .clear, radius: ink.darkText ? 1 : 1.5, y: 1)
    }

    func clock(_ date: Date) -> String? {
        facts.zone.map { WaqarWidgetNumbers.time(date, zone: $0, clock: style.h24, digits: style.dig) }
    }

    /// The system's live countdown, in the chosen digits.
    func countdown(_ to: Date, _ size: CGFloat, _ color: Color? = nil, alignment: TextAlignment = .leading) -> some View {
        Text(to, style: .timer)
            .font(ink.body(size, bold: true))
            .monospacedDigit()
            .multilineTextAlignment(alignment)
            .foregroundStyle(color ?? ink.t)
            .shadow(color: ink.shadow ? ink.shadowColor : .clear, radius: 1.5, y: 1)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .environment(\.locale, Locale(identifier: WaqarWidgetNumbers.countdownLocaleIdentifier(style.dig,
                                                                                             appLocale: WaqarArabic.locale.identifier)))
    }

    var hijri: String? {
        guard let zone = facts.zone else { return nil }
        let date = WidgetHijriDate(date: facts.entry.date, zone: zone, offset: facts.snapshot?.hijriDayOffset ?? 0)
        return date.day + " " + date.month
    }

    /// The title on the reading side; the Hijri date and the city across from it.
    func header(_ title: String) -> some View {
        HStack(spacing: 6) {
            if on("title") {
                text(title, ink.heading(11.5)).lineLimit(1).minimumScaleFactor(0.7).modifier(WaqarStyledPart(id: "title", label: label("title")))
            }
            Spacer(minLength: 4)
            if on("hijri"), let hijri {
                text(hijri, ink.body(10.5), ink.t2).lineLimit(1).modifier(WaqarStyledPart(id: "hijri", label: label("hijri")))
            }
            if on("city"), let city = facts.city {
                HStack(spacing: 2) {
                    Image(systemName: "location.fill").font(.system(size: 8 * ink.k)).foregroundStyle(ink.t2)
                    text(city, ink.body(10.5), ink.t2).lineLimit(1)
                }
                .modifier(WaqarStyledPart(id: "city", label: label("city")))
            }
        }
    }

    var empty: some View {
        VStack(alignment: .leading, spacing: 2) {
            Spacer(minLength: 0)
            text(tr("المواقيت غير محدّثة"), ink.heading(13))
            text(tr("افتح وقار لتحديد مدينتك وتحديث المواقيت."), ink.body(11), ink.t2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Small rounded label: filled, outlined, or words only.
    func pill<V: View>(_ content: V) -> some View {
        let shape = Capsule()
        return content
            .padding(.horizontal, style.parts == .none ? 0 : 8 * ink.k)
            .padding(.vertical, style.parts == .none ? 0 : 3 * ink.k)
            .background { if style.parts == .fill { shape.fill(ink.pill) } }
            .overlay { if style.parts == .line { shape.strokeBorder(ink.ln, lineWidth: 1) } }
    }

    /// The colours of text inside a box: the marker's own on a filled marker, white on «تدرّج وقت كل صلاة».
    private func boxText(marked: Bool, row: WaqarStyledRow?) -> (Color, Color) {
        if marked && on("mark") && style.mks == .fill && style.parts != .none { return (ink.mkT, ink.mkT.opacity(0.8)) }
        if marked && on("mark") && style.parts == .none { return (ink.mk, ink.mk.opacity(0.85)) }
        if row != nil && style.cg == .sky && style.parts == .fill { return (.white, Color.white.opacity(0.78)) }
        return (ink.t, ink.t2)
    }

    /// A box (SPEC `.cell`): filled, outlined or bare; the coming prayer outlined, thick or filled in its marker colour.
    private func box<V: View>(_ content: V, row: WaqarStyledRow? = nil, marked: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: ink.cellRadius, style: .continuous)
        let showMarker = marked && on("mark")
        return content
            .background {
                if showMarker && style.mks == .fill && style.parts != .none {
                    shape.fill(ink.mk)
                } else if style.parts == .fill {
                    if let row, style.cg == .sky {
                        shape.fill(LinearGradient(colors: row.sky, startPoint: .top, endPoint: .bottom))
                    } else {
                        shape.fill(ink.cell)
                    }
                }
            }
            .overlay {
                if style.parts == .line && !(showMarker && style.mks == .fill) {
                    shape.strokeBorder(ink.ln, lineWidth: 1)
                }
                if showMarker && style.parts != .none && style.mks != .fill {
                    shape.strokeBorder(ink.mk, lineWidth: style.mks == .thick ? 3.5 : 2)
                }
            }
    }

    /// A box of the other widgets (SPEC `.cell`): filled, outlined or bare, in «الزوايا».
    func cell<V: View>(_ content: V) -> some View { box(content) }

    /// The time bar from the last prayer to the coming one, filling from the reading side.
    func bar(_ fraction: Double) -> some View {
        let f = min(1, max(0, fraction))
        return Capsule()
            .fill(style.parts == .fill ? ink.ln : Color.clear)
            .overlay { if style.parts == .line { Capsule().strokeBorder(ink.ln, lineWidth: 1) } }
            .frame(height: 5 * ink.k)
            .overlay {
                GeometryReader { g in
                    Capsule().fill(ink.acc)
                        .frame(width: f > 0 ? max(5 * ink.k, g.size.width * f) : 0)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .accessibilityHidden(true)
    }

    /// An accent button (SPEC `.go`).
    func go(_ title: String) -> some View {
        let shape = Capsule()
        return text(title, ink.heading(10.5), style.parts == .fill ? ink.goT : ink.acc, shadow: style.parts == .fill ? false : nil)
            .padding(.horizontal, style.parts == .none ? 0 : 11 * ink.k)
            .padding(.vertical, style.parts == .none ? 0 : 3 * ink.k)
            .background { if style.parts == .fill { shape.fill(ink.acc) } }
            .overlay { if style.parts == .line { shape.strokeBorder(ink.acc, lineWidth: 1.5) } }
    }

    /// Opens `url` in a real widget; in the editor a tap hides the part instead.
    @ViewBuilder func linked<V: View>(_ url: URL, _ content: V) -> some View {
        if tap == nil { Link(destination: url) { content } } else { content }
    }

    var fraction: Double {
        guard let next = facts.next, let previous = facts.previous, previous.time < next.time else { return 0 }
        return facts.entry.date.timeIntervalSince(previous.time) / next.time.timeIntervalSince(previous.time)
    }

    /// Fajr, Sunrise (when shown), Dhuhr, Asr, Maghrib, Isha.
    private func rows(sun: Bool) -> [WaqarStyledRow] {
        guard let today = facts.today else { return [] }
        let now = facts.entry.date
        let nextTime = facts.next?.time
        var out: [WaqarStyledRow] = []
        for (index, prayer) in today.prayers.enumerated() {
            let isNext = prayer.time == nextTime
            out.append(WaqarStyledRow(name: prayer.name, time: prayer.time, isNext: isNext, passed: !isNext && prayer.time < now))
            if index == 0, sun, let sunrise = today.sunrise {
                out.append(WaqarStyledRow(name: "الشروق", time: sunrise, isNext: false, passed: sunrise < now))
            }
        }
        return out
    }

    private func faded(_ row: WaqarStyledRow) -> Double { row.passed && on("fade") ? 0.45 : 1 }

    // MARK: «الصلاة القادمة»

    private var next: some View {
        VStack(alignment: .leading, spacing: 0) {
            header(tr("الصلاة القادمة"))
            if let next = facts.next {
                if on("icon") {
                    Image(systemName: NextPrayerSky(prayer: next.name).symbol)
                        .font(.system(size: 20 * ink.k, weight: .semibold))
                        .foregroundStyle(ink.t)
                        .padding(.top, 6)
                        .modifier(WaqarStyledPart(id: "icon", label: label("icon")))
                }
                Spacer(minLength: 0)
                if on("name") {
                    text(next.title, ink.heading(26)).lineLimit(1).minimumScaleFactor(0.6)
                        .modifier(WaqarStyledPart(id: "name", label: label("name")))
                }
                if on("time"), let time = clock(next.time) {
                    text(time, ink.body(12.5), ink.t2).lineLimit(1)
                        .modifier(WaqarStyledPart(id: "time", label: label("time")))
                }
                if on("cd") {
                    pill(HStack(spacing: 3) {
                        if on("left") { text(tr("بقي"), ink.body(11.5)) }
                        countdown(next.time, 12.5)
                    })
                    .padding(.top, 6)
                    .modifier(WaqarStyledPart(id: "cd", label: label("cd")))
                }
            } else {
                empty
            }
        }
    }

    // MARK: «حلقة الصلاة القادمة»

    private var ring: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            if let next = facts.next {
                ZStack {
                    if on("ring") {
                        ZStack {
                            if style.parts != .none { Circle().stroke(ink.ln, lineWidth: 7) }
                            Circle()
                                .trim(from: 0, to: max(0.02, min(1, fraction)))
                                .stroke(ink.acc, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                        .modifier(WaqarStyledPart(id: "ring", label: label("ring")))
                    }
                    VStack(spacing: 1) {
                        if on("label") {
                            text(tr("القادمة"), ink.body(10.5), ink.t2).modifier(WaqarStyledPart(id: "label", label: label("label")))
                        }
                        if on("name") {
                            text(next.title, ink.heading(22)).lineLimit(1).minimumScaleFactor(0.6)
                                .modifier(WaqarStyledPart(id: "name", label: label("name")))
                        }
                        if on("cd") {
                            countdown(next.time, 13, alignment: .center).modifier(WaqarStyledPart(id: "cd", label: label("cd")))
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .frame(width: 112, height: 112)
            } else {
                empty
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: «الصلاة القادمة — التصميم المعتمد»

    /// The three prayers after the coming one.
    private var following: [WaqarPrayerWidgetTime] {
        guard let next = facts.next else { return [] }
        let all = (facts.snapshot?.days ?? []).flatMap(\.prayers)
        return Array(all.filter { $0.time > next.time }.sorted { $0.time < $1.time }.prefix(3))
    }

    private var approved: some View {
        VStack(alignment: .leading, spacing: 2) {
            header(tr("القادمة"))
            if let next = facts.next {
                if on("name") {
                    text(next.title, ink.heading(24)).lineLimit(1).minimumScaleFactor(0.6).padding(.top, 4)
                        .modifier(WaqarStyledPart(id: "name", label: label("name")))
                }
                if on("time"), let time = clock(next.time) {
                    text(time, ink.body(17)).lineLimit(1).modifier(WaqarStyledPart(id: "time", label: label("time")))
                }
                if on("cd") {
                    HStack(spacing: 3) {
                        text(tr("بقي"), ink.body(11.5), ink.t2)
                        countdown(next.time, 11.5, ink.t2)
                    }
                    .modifier(WaqarStyledPart(id: "cd", label: label("cd")))
                }
                Spacer(minLength: 4)
                if on("rest"), !following.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(following, id: \.time) { prayer in
                            box(text(prayer.title, ink.heading(10)).lineLimit(1).minimumScaleFactor(0.6)
                                    .padding(.vertical, 5 * ink.k).frame(maxWidth: .infinity))
                        }
                    }
                    .modifier(WaqarStyledPart(id: "rest", label: label("rest")))
                }
            } else {
                empty
            }
        }
    }

    // MARK: «مواقيت الصلاة»

    private func column(_ row: WaqarStyledRow) -> some View {
        let marked = row.isNext
        let colours = boxText(marked: marked, row: row)
        return box(VStack(spacing: 1) {
            if on("icons") {
                Image(systemName: PrayerTimesMediumView.look(row.name).symbol)
                    .font(.system(size: 13 * ink.k, weight: .semibold))
                    .foregroundStyle(colours.0)
                    .modifier(WaqarStyledPart(id: "icons", label: label("icons")))
            }
            if on("pnames") {
                text(row.title, ink.heading(11), colours.0).lineLimit(1).minimumScaleFactor(0.6)
                    .modifier(WaqarStyledPart(id: "pnames", label: label("pnames")))
            }
            if on("ptimes"), let time = clock(row.time) {
                text(time, ink.body(10.5, bold: true), colours.0).lineLimit(1).minimumScaleFactor(0.5)
                    .modifier(WaqarStyledPart(id: "ptimes", label: label("ptimes")))
            }
            if row.isNext, card.part("cd") != nil, on("cd") {
                pill(countdown(row.time, 9.5, colours.0, alignment: .center))
                    .modifier(WaqarStyledPart(id: "cd", label: label("cd")))
            }
        }
        .padding(.horizontal, 2)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity), row: row, marked: marked)
        .opacity(faded(row))
    }

    private var times: some View {
        VStack(alignment: .leading, spacing: 6) {
            header(tr("مواقيت الصلاة"))
            if facts.today != nil, facts.zone != nil {
                HStack(spacing: 4) {
                    ForEach(rows(sun: on("sun"))) { row in column(row) }
                }
                .frame(maxHeight: .infinity)
            } else {
                empty
            }
        }
    }

    // MARK: «قائمة الصلوات»

    private var list: some View {
        VStack(alignment: .leading, spacing: 4) {
            header(tr("مواقيت اليوم"))
            if facts.today != nil, facts.zone != nil {
                ForEach(rows(sun: on("sun"))) { row in
                    if row.isNext {
                        let colours = boxText(marked: true, row: nil)
                        let coming = HStack(alignment: .center) {
                            if on("pnames") {
                                text(row.title, ink.heading(17), colours.0).modifier(WaqarStyledPart(id: "pnames", label: label("pnames")))
                            }
                            Spacer(minLength: 6)
                            VStack(alignment: .trailing, spacing: 0) {
                                if on("ptimes"), let time = clock(row.time) {
                                    text(time, ink.body(16, bold: true), colours.0).modifier(WaqarStyledPart(id: "ptimes", label: label("ptimes")))
                                }
                                if on("cd") {
                                    HStack(spacing: 3) {
                                        text(tr("بقي"), ink.body(11), colours.1)
                                        countdown(row.time, 11, colours.1)
                                    }
                                    .modifier(WaqarStyledPart(id: "cd", label: label("cd")))
                                }
                            }
                        }
                        .padding(10 * ink.k)
                        if on("mark") { box(coming, marked: true) } else { coming }
                    } else {
                        HStack {
                            if on("pnames") {
                                text(row.title, ink.heading(12.5)).modifier(WaqarStyledPart(id: "pnames", label: label("pnames")))
                            }
                            Spacer(minLength: 6)
                            if on("ptimes"), let time = clock(row.time) {
                                text(time, ink.body(12.5)).modifier(WaqarStyledPart(id: "ptimes", label: label("ptimes")))
                            }
                        }
                        .padding(.horizontal, 10 * ink.k)
                        .padding(.vertical, 3)
                        .opacity(faded(row))
                    }
                }
                Spacer(minLength: 0)
            } else {
                empty
            }
        }
    }

    // MARK: «مواقيت اليوم — مرتّبة»

    private var tidy: some View {
        VStack(alignment: .leading, spacing: 8) {
            header(tr("مواقيت اليوم"))
            if let next = facts.next {
                let boxed = VStack(spacing: 8) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 0) {
                            if on("label") {
                                text(tr("القادمة"), ink.body(11), ink.t2).modifier(WaqarStyledPart(id: "label", label: label("label")))
                            }
                            if on("name") {
                                text(next.title, ink.heading(24)).lineLimit(1).minimumScaleFactor(0.6)
                                    .modifier(WaqarStyledPart(id: "name", label: label("name")))
                            }
                        }
                        Spacer(minLength: 6)
                        VStack(alignment: .trailing, spacing: 2) {
                            if on("time"), let time = clock(next.time) {
                                text(time, ink.body(16, bold: true)).modifier(WaqarStyledPart(id: "time", label: label("time")))
                            }
                            if on("cd") {
                                HStack(spacing: 3) {
                                    text(tr("بقي"), ink.body(11), ink.t2)
                                    countdown(next.time, 11, ink.t2)
                                }
                                .modifier(WaqarStyledPart(id: "cd", label: label("cd")))
                            }
                        }
                    }
                    if on("bar") { bar(fraction).modifier(WaqarStyledPart(id: "bar", label: label("bar"))) }
                }
                .padding(12 * ink.k)
                Group { if on("box") { box(boxed) } else { boxed } }
                    .modifier(WaqarStyledPart(id: "box", label: label("box"), contains: ["label", "name", "time", "cd", "bar"], tappable: false))
                if on("others"), facts.zone != nil {
                    HStack(spacing: 4) {
                        ForEach(rows(sun: on("sun")).filter { !$0.isNext }) { row in column(row) }
                    }
                    .frame(maxHeight: .infinity)
                    .modifier(WaqarStyledPart(id: "others", label: label("others"), contains: ["icons", "pnames", "ptimes", "sun", "fade"]))
                } else {
                    Spacer(minLength: 0)
                }
            } else {
                empty
            }
        }
    }

    // MARK: «العدّ للصلاة القادمة»

    private func tableRow(_ row: WaqarStyledRow) -> some View {
        let colours = boxText(marked: row.isNext, row: nil)
        return box(HStack {
            if on("pnames") {
                text(row.title, ink.heading(12.5), colours.0).lineLimit(1).modifier(WaqarStyledPart(id: "pnames", label: label("pnames")))
            }
            Spacer(minLength: 4)
            if on("ptimes"), let time = clock(row.time) {
                text(time, ink.body(12.5, bold: true), colours.0).lineLimit(1).minimumScaleFactor(0.7)
                    .modifier(WaqarStyledPart(id: "ptimes", label: label("ptimes")))
            }
        }
        .padding(.horizontal, 10 * ink.k)
        .padding(.vertical, 8 * ink.k)
        .frame(maxWidth: .infinity, maxHeight: .infinity), marked: row.isNext)
        .opacity(faded(row))
    }

    private var count: some View {
        VStack(alignment: .leading, spacing: 10) {
            header(tr("العدّ للصلاة"))
            if let next = facts.next {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 0) {
                        if on("label") {
                            text(tr("بقي على"), ink.body(12), ink.t2).modifier(WaqarStyledPart(id: "label", label: label("label")))
                        }
                        if on("name") {
                            text(next.title, ink.heading(22)).lineLimit(1).minimumScaleFactor(0.6)
                                .modifier(WaqarStyledPart(id: "name", label: label("name")))
                        }
                    }
                    Spacer(minLength: 6)
                    if on("cd") {
                        countdown(next.time, 44, alignment: .trailing)
                            .frame(maxWidth: 190, alignment: .trailing)
                            .modifier(WaqarStyledPart(id: "cd", label: label("cd")))
                    }
                }
                if on("table"), facts.zone != nil {
                    let all = rows(sun: on("sun"))
                    let half = (all.count + 1) / 2
                    HStack(spacing: 6) {
                        VStack(spacing: 6) { ForEach(Array(all.prefix(half))) { row in tableRow(row) } }
                        VStack(spacing: 6) { ForEach(Array(all.dropFirst(half))) { row in tableRow(row) } }
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                    .modifier(WaqarStyledPart(id: "table", label: label("table"), contains: ["pnames", "ptimes", "sun", "mark", "fade"]))
                } else {
                    Spacer(minLength: 0)
                }
            } else {
                empty
            }
        }
    }

    // MARK: «ملخص اليوم»

    private var verseCell: some View {
        let parts = ResumeQuranSmallView.ayahParts(facts.snapshot)
        let place: String? = facts.snapshot?.quranPage.map { page in
            (facts.snapshot?.quranSurahPlain.map { $0 + " " } ?? "") + WaqarArabic.digits(page)
        }
        return box(VStack(alignment: .leading, spacing: 3) {
            text(place.map { tr("وقفت عند · {}", $0) } ?? tr("القرآن"), ink.body(10), ink.t2).lineLimit(1).minimumScaleFactor(0.7)
            if let words = parts.words {
                Text(words)
                    .arabicContent()
                    .font(.custom(ResumeQuranSmallView.mushafFont, size: 15 * ink.k))
                    .foregroundStyle(ink.t)
                    .lineLimit(2)
                    .truncationMode(.tail)
            } else if place == nil {
                text(tr("افتح القرآن لتبدأ وردك."), ink.body(11))
            }
            Spacer(minLength: 0)
        }
        .padding(10 * ink.k)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading))
    }

    private var dhikrCell: some View {
        let moment = WaqarAdhkarMoment(date: facts.entry.date, zone: facts.zone)
        return box(VStack(alignment: .leading, spacing: 3) {
            text(tr("الأذكار"), ink.body(10), ink.t2)
            text(moment.title, ink.heading(14)).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            if on("btn") {
                go(tr("ابدأ ←")).modifier(WaqarStyledPart(id: "btn", label: label("btn")))
            }
        }
        .padding(10 * ink.k)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading))
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 8) {
            header(tr("ملخص اليوم"))
            if let next = facts.next {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 0) {
                        if on("label") {
                            text(tr("الصلاة القادمة"), ink.body(10.5), ink.t2).modifier(WaqarStyledPart(id: "label", label: label("label")))
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            if on("name") {
                                text(next.title, ink.heading(20)).lineLimit(1).modifier(WaqarStyledPart(id: "name", label: label("name")))
                            }
                            if on("time"), let time = clock(next.time) {
                                text(time, ink.body(12), ink.t2).lineLimit(1).modifier(WaqarStyledPart(id: "time", label: label("time")))
                            }
                        }
                    }
                    Spacer(minLength: 6)
                    if on("cd") {
                        countdown(next.time, 24, alignment: .trailing)
                            .frame(maxWidth: 140, alignment: .trailing)
                            .modifier(WaqarStyledPart(id: "cd", label: label("cd")))
                    }
                }
                if on("bar") { bar(fraction).modifier(WaqarStyledPart(id: "bar", label: label("bar"))) }
            }
            if on("mini"), facts.today != nil, facts.zone != nil {
                HStack(spacing: 4) {
                    ForEach(rows(sun: on("sun"))) { row in
                        let colours = boxText(marked: row.isNext, row: nil)
                        box(VStack(spacing: 1) {
                            text(row.title, ink.heading(9.5), colours.0).lineLimit(1).minimumScaleFactor(0.6)
                            if let time = clock(row.time) {
                                text(time, ink.body(10, bold: true), colours.0).lineLimit(1).minimumScaleFactor(0.5)
                            }
                        }
                        .padding(.vertical, 6 * ink.k)
                        .padding(.horizontal, 2)
                        .frame(maxWidth: .infinity), marked: row.isNext)
                        .opacity(faded(row))
                    }
                }
                .modifier(WaqarStyledPart(id: "mini", label: label("mini"), contains: ["sun", "mark", "fade"]))
            }
            if facts.next == nil && facts.today == nil { empty }
            Spacer(minLength: 0)
            if on("verse") || on("dhikr") {
                HStack(spacing: 6) {
                    if on("verse") {
                        linked(WaqarDeepLink.quranResume.url, verseCell).modifier(WaqarStyledPart(id: "verse", label: label("verse")))
                    }
                    if on("dhikr") {
                        linked(WaqarDeepLink.tab(.adhkar).url, dhikrCell)
                            .frame(maxWidth: on("verse") ? 128 : .infinity)
                            .modifier(WaqarStyledPart(id: "dhikr", label: label("dhikr"), contains: ["btn"]))
                    }
                }
                .frame(height: 92 * ink.k)
            }
        }
    }
}
