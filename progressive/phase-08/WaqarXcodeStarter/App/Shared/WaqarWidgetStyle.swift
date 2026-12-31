import Foundation
import WaqarWords

// D260 (owner, 2026-12-26): «الويدجت», the page under «المزيد» where each Home Screen widget gets its own look and
// content. One saved look per widget KIND (both sizes of a kind, and the same widget placed twice, share it), all
// kinds in one JSON map in the App Group under "waqar.widget.styles.v1". A kind with nothing saved is drawn exactly as
// before. This file is free of SwiftUI: the look, the 21 widgets of the page, which controls change which widget,
// the store and the undo history. Compiled in the app, the widget extension and the unit tests (project.yml).

/// A widget's look: the 17 keys of the approved editor (SPEC «BASE»). Unknown or bad values read as the default.
struct WaqarWidgetStyle: Codable, Equatable {
    enum Background: String, Codable, CaseIterable { case waqar, sky, clear, tint, glass, solid, frame }
    /// D270: what is changed. waqar: the widget as WAQAR draws it; styled: the plainer drawing of D260, which every ready
    /// look and every look saved before D270 has.
    enum Drawing: String, Codable, CaseIterable { case waqar, styled }
    enum Parts: String, Codable, CaseIterable { case fill, line, none }
    enum TextColor: String, Codable, CaseIterable { case auto, w, d }
    enum Typeface: String, Codable, CaseIterable { case waqar, plex, kufi }
    enum Digits: String, Codable, CaseIterable { case en, ar }
    enum Clock: String, Codable, CaseIterable { case h12 = "12", h24 = "24" }
    enum Countdown: String, Codable, CaseIterable { case sec, min }
    enum Marker: String, Codable, CaseIterable { case line, thick, fill }
    enum CellColor: String, Codable, CaseIterable { case plain, sky }
    enum Shadow: String, Codable, CaseIterable { case auto, on, off }

    var drawing: Drawing = .styled
    /// waqar («خلفية وقار») only with `drawing` waqar; frame («إطار عاجي», D293) only for the widgets on a photo.
    var bg: Background = .sky
    var op: Int = 92
    var solid: String = "#234F40"
    var radius: Int = 24
    /// «سمك الإطار»: the width in points of the line along the widget's edge, 0 (none) … 6.
    var bw: Int = 0
    var acc: String = "#D7C49E"
    var txt: TextColor = .auto
    var font: Typeface = .waqar
    var size: Int = 100
    var dig: Digits = .en
    var h24: Clock = .h12
    /// No control (owner): the live countdown stays as it is.
    var cd: Countdown = .sec
    /// "" = like «لون التمييز».
    var mk: String = ""
    var mks: Marker = .line
    var cg: CellColor = .plain
    var parts: Parts = .fill
    var tsh: Shadow = .auto

    static let base = WaqarWidgetStyle()

    static let opRange = 0...100
    static let radiusRange = 6...34
    static let sizeRange = 85...118
    /// D270: WAQAR's own drawing grows as a whole, so only as far as nothing in it touches.
    static let ownSizeRange = 85...104
    static let borderWidthRange = 0...6

    static let solidSwatches = ["#234F40", "#10161F", "#2B3F63", "#D7C49E", "#F8F6EF", "#6B3A3A"]
    static let accentSwatches = ["#D7C49E", "#8FD3A8", "#7FB8F0", "#F2A7B8", "#F5C451", "#FFFFFF", "#234F40"]
    static let markerSwatches = ["#D7C49E", "#F5C451", "#FFFFFF", "#8FD3A8", "#7FB8F0", "#F2A7B8"]

    init() {}

    private enum Key: String, CodingKey { case drawing, bg, op, solid, radius, bw, border, acc, txt, font, size, dig, h24, cd, mk, mks, cg, parts, tsh }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        func pick<T: RawRepresentable>(_ key: Key, _ fallback: T) -> T where T.RawValue == String {
            (try? c.decodeIfPresent(String.self, forKey: key)).flatMap { $0 }.flatMap(T.init(rawValue:)) ?? fallback
        }
        func number(_ key: Key, _ range: ClosedRange<Int>, _ fallback: Int) -> Int {
            guard let value = (try? c.decodeIfPresent(Int.self, forKey: key)).flatMap({ $0 }) else { return fallback }
            return min(range.upperBound, max(range.lowerBound, value))
        }
        func colour(_ key: Key, _ fallback: String, empty: Bool = false) -> String {
            guard let value = (try? c.decodeIfPresent(String.self, forKey: key)).flatMap({ $0 }) else { return fallback }
            if empty && value.isEmpty { return "" }
            return Self.isHex(value) ? value.uppercased() : fallback
        }
        let base = WaqarWidgetStyle.base
        drawing = pick(.drawing, base.drawing)
        bg = pick(.bg, drawing == .waqar ? .waqar : base.bg)
        if drawing == .waqar ? ![.waqar, .sky, .solid].contains(bg) : bg == .waqar { bg = drawing == .waqar ? .waqar : base.bg }
        op = number(.op, Self.opRange, base.op)
        solid = colour(.solid, base.solid)
        radius = number(.radius, Self.radiusRange, base.radius)
        // Before «سمك الإطار» (2026-12-26) the look saved `"border": true` for «إطار رفيع»: it reads as 1 pt. Only
        // `bw` is written from now on.
        let oldBorder = (try? c.decodeIfPresent(Bool.self, forKey: .border)).flatMap { $0 } ?? false
        bw = number(.bw, Self.borderWidthRange, oldBorder ? 1 : base.bw)
        acc = colour(.acc, base.acc)
        txt = pick(.txt, base.txt)
        font = pick(.font, base.font)
        size = number(.size, drawing == .waqar ? Self.ownSizeRange : Self.sizeRange, base.size)
        dig = pick(.dig, base.dig)
        h24 = pick(.h24, base.h24)
        cd = pick(.cd, base.cd)
        mk = colour(.mk, base.mk, empty: true)
        mks = pick(.mks, base.mks)
        cg = pick(.cg, base.cg)
        parts = pick(.parts, base.parts)
        tsh = pick(.tsh, base.tsh)
    }

    /// "#RRGGBB".
    static func isHex(_ text: String) -> Bool {
        text.count == 7 && text.first == "#" && text.dropFirst().allSatisfy { $0.isHexDigit }
    }

    /// 0xRRGGBB of "#RRGGBB"; nil for anything else.
    static func rgb(_ text: String) -> UInt32? {
        guard isHex(text) else { return nil }
        return UInt32(text.dropFirst(), radix: 16)
    }

    /// The prototype's brightness, `.3R + .59G + .11B`, 0 … 1.
    static func luminance(_ text: String) -> Double {
        guard let value = rgb(text) else { return 0 }
        let r = Double((value >> 16) & 0xFF) / 255, g = Double((value >> 8) & 0xFF) / 255, b = Double(value & 0xFF) / 255
        return 0.3 * r + 0.59 * g + 0.11 * b
    }

    /// The marker's colour: its own, or the accent's.
    var markerColour: String { mk.isEmpty ? acc : mk }

    /// SPEC `applyPick` for «الخلفية»: clear has text only; leaving clear brings the filled parts back and some ground.
    mutating func choose(background: Background) {
        bg = background
        if drawing == .waqar { return }
        if background == .clear {
            parts = .none
        } else {
            if parts == .none { parts = .fill }
            if op < 10 { op = 60 }
        }
    }

    /// «سمك الإطار»: true when a line is drawn along the widget's edge (on every ground).
    var drawsBorder: Bool { bw > 0 }

    /// Dark text (SPEC `isDark`); `lightSurroundings` stands for the wallpaper, which iOS does not tell a widget:
    /// the system plate under a faint ground is light in the light appearance.
    func darkText(lightSurroundings: Bool) -> Bool {
        switch txt {
        case .d: return true
        case .w: return false
        case .auto:
            if bg == .frame { return true }
            if bg == .solid && op > 50 { return Self.luminance(solid) > 0.55 }
            if bg == .sky && op > 50 { return false }
            return lightSurroundings
        }
    }

    /// «ظل للنص»: always, never, or on a clear or faint ground.
    var textShadow: Bool {
        switch tsh {
        case .on: return true
        case .off: return false
        case .auto: return bg == .clear || ((bg == .tint || bg == .glass) && op < 30) || op < 20
        }
    }
}

/// One saved widget: its look and which of its parts show (missing = the part's default).
struct WaqarWidgetStyleRecord: Codable, Equatable {
    var style = WaqarWidgetStyle()
    var content: [String: Bool] = [:]

    init(style: WaqarWidgetStyle = WaqarWidgetStyle(), content: [String: Bool] = [:]) {
        self.style = style
        self.content = content
    }

    private enum Key: String, CodingKey { case style, content }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        style = (try? c.decodeIfPresent(WaqarWidgetStyle.self, forKey: .style)).flatMap { $0 } ?? WaqarWidgetStyle()
        content = (try? c.decodeIfPresent([String: Bool].self, forKey: .content)).flatMap { $0 } ?? [:]
    }

    /// The defaults of `card`: the approved look and each part's own default.
    static func standard(for card: WaqarWidgetCard) -> WaqarWidgetStyleRecord {
        WaqarWidgetStyleRecord(style: .base, content: Dictionary(uniqueKeysWithValues: card.parts.map { ($0.id, $0.standard) }))
    }

    /// D270: this look changes WAQAR's own drawing.
    var isOwn: Bool { style.drawing == .waqar }

    /// Where «تعديل» starts on «تصميم وقار»: nothing of the widget differs until something is changed.
    static func waqar(for card: WaqarWidgetCard) -> WaqarWidgetStyleRecord {
        guard let own = card.own else { return standard(for: card) }
        var style = WaqarWidgetStyle.base
        style.drawing = .waqar
        style.bg = .waqar
        style.op = 100
        // iPhone's widgets are in the system's face.
        style.font = .plex
        return WaqarWidgetStyleRecord(style: style, content: Dictionary(uniqueKeysWithValues: own.parts.map { ($0.id, true) }))
    }

    /// Only the parts `card` has, every one of them written out.
    func normalized(for card: WaqarWidgetCard) -> WaqarWidgetStyleRecord {
        let card = card.fitting(self)
        return WaqarWidgetStyleRecord(style: style, content: Dictionary(uniqueKeysWithValues: card.parts.map { ($0.id, isOn($0.id, in: card)) }))
    }

    /// The part as chosen (its default when not chosen), before the parts it depends on.
    func isChosen(_ part: String, in card: WaqarWidgetCard) -> Bool {
        content[part] ?? card.fitting(self).part(part)?.standard ?? false
    }

    /// The part as drawn: chosen, and the part it lives in is shown too.
    func isOn(_ part: String, in card: WaqarWidgetCard) -> Bool {
        guard isChosen(part, in: card) else { return false }
        guard let parent = card.fitting(self).part(part)?.needs else { return true }
        return isOn(parent, in: card)
    }

    func isDefault(for card: WaqarWidgetCard) -> Bool { normalized(for: card) == Self.standard(for: card) }
}

// MARK: - The page's 23 widgets

struct WaqarWidgetPart: Equatable, Identifiable {
    let id: String
    /// The Arabic key of tr().
    let label: String
    var standard = true
    /// Shown only while this other part is (SPEC «deps»).
    var needs: String? = nil
    /// No element of its own in the widget: toggled from «المحتوى» only.
    var tappable = true
}

struct WaqarWidgetCard: Equatable, Identifiable {
    enum Size: String { case small, medium, large }
    enum Category: String, CaseIterable { case prayer, quran, adhkar, listening, calendar }

    /// The page's id («next», «times» …).
    let id: String
    /// The widget kind on iOS (`WaqarWidgetType.rawValue` and the D238/D243 kinds).
    let kind: String
    let size: Size
    let category: Category
    /// The Arabic key of tr().
    let name: String
    let parts: [WaqarWidgetPart]
    /// Phase 2 (owner, 2026-12-26, «كمل صفحات الويدجت كلها»): every widget of the page is styled.
    var styled: Bool { true }

    /// Where this widget's look is saved: its kind, or for a kind with one card per size (one iOS kind, two widgets
    /// of the page) the kind and the size, so each of those keeps its own look as the page lists them.
    var storeKey: String {
        WaqarWidgetCatalog.kindsWithSizes.contains(kind) ? kind + "|" + size.rawValue : kind
    }

    var title: String { tr(name) }

    /// D270: this widget as WAQAR draws it, with the parts that drawing has; nil where `parts` are those (the widgets on a photo).
    var own: WaqarWidgetCard? {
        WaqarWidgetCatalog.ownParts[id].map { WaqarWidgetCard(id: id, kind: kind, size: size, category: category, name: name, parts: $0) }
    }

    /// The card whose parts `record` has.
    func fitting(_ record: WaqarWidgetStyleRecord) -> WaqarWidgetCard { record.isOwn ? own ?? self : self }

    func part(_ id: String) -> WaqarWidgetPart? { parts.first { $0.id == id } }
}

extension WaqarWidgetCard.Category {
    /// The Arabic key of tr().
    var heading: String {
        switch self {
        case .prayer: return "الصلاة"
        case .quran: return "القرآن"
        case .adhkar: return "الأذكار والدعاء"
        case .listening: return "الاستماع"
        case .calendar: return "التقويم والقبلة"
        }
    }
}

extension WaqarWidgetCard.Size {
    /// The size word under a card.
    var word: String {
        switch self {
        case .small: return tr("صغير")
        case .medium: return tr("متوسط")
        case .large: return tr("كبير")
        }
    }
}

enum WaqarWidgetCatalog {
    /// «اسم اليوم»: listed only while the names of Allah are shown.
    static let nameOfDay = "name"
    /// «حديث اليوم» (D293): listed only while the hadiths are shown.
    static let hadithOfDay = "hadith"
    static let verseOfDay = "verse"
    static let verseKind = "waqar.widget.dailyVerse"
    /// D293 (owner: «الاساسي دائما الصور»): the widgets that WAQAR draws on a photo.
    static let onPhoto: Set<String> = [nameOfDay, hadithOfDay, verseOfDay]
    private typealias P = WaqarWidgetPart
    private static let title = P(id: "title", label: "عنوان الويدجت")
    private static let city = P(id: "city", label: "المدينة")
    private static let hijri = P(id: "hijri", label: "التاريخ الهجري", standard: false)
    private static let cd = P(id: "cd", label: "العد التنازلي")
    private static let name = P(id: "name", label: "اسم الصلاة القادمة")
    private static let time = P(id: "time", label: "وقتها")
    private static let pnames = P(id: "pnames", label: "أسماء الصلوات")
    private static let ptimes = P(id: "ptimes", label: "أوقات الصلوات")
    private static let sun = P(id: "sun", label: "الشروق", tappable: false)
    private static let mark = P(id: "mark", label: "تمييز الصلاة القادمة", tappable: false)
    private static let fade = P(id: "fade", label: "الصلوات التي مضت باهتة", tappable: false)

    private static func card(_ id: String, _ kind: String, _ size: WaqarWidgetCard.Size, _ category: WaqarWidgetCard.Category,
                             _ name: String, _ parts: [WaqarWidgetPart]) -> WaqarWidgetCard {
        WaqarWidgetCard(id: id, kind: kind, size: size, category: category, name: name, parts: parts)
    }

    /// The approved catalogue in its order (SPEC-ALL §3).
    static let cards: [WaqarWidgetCard] = [
        // D293 (owner: «هذي الاشكال الرئيسيه لوقار»): the main three first.
        card("summary", "waqar.widget.dailySummary", .large, .prayer, "يومك كاملًا",
             [title, city, hijri, P(id: "label", label: "كلمة «الصلاة القادمة»"), name, time, cd, P(id: "bar", label: "شريط الوقت"),
              P(id: "mini", label: "الصلوات الصغيرة"), P(id: "sun", label: "الشروق", needs: "mini", tappable: false),
              P(id: "mark", label: "تمييز الصلاة القادمة", needs: "mini", tappable: false),
              P(id: "fade", label: "الصلوات التي مضت باهتة", needs: "mini", tappable: false),
              P(id: "verse", label: "آخر آية وقفت عندها"), P(id: "dhikr", label: "الأذكار"),
              P(id: "btn", label: "زر «ابدأ»", needs: "dhikr")]),
        card("list", "waqar.widget.prayerList", .large, .prayer, "المواقيت: قائمة",
             [title, city, hijri, pnames, ptimes, sun, cd, mark, fade]),
        card("ring", "waqar.widget.prayerRing", .small, .prayer, "الصلاة القادمة: حلقة",
             [P(id: "ring", label: "الحلقة"), P(id: "label", label: "كلمة «القادمة»"), name, cd]),
        card("next", "waqar.widget.nextPrayer", .small, .prayer, "الصلاة القادمة",
             [title, city, P(id: "icon", label: "الأيقونة"), name, time, cd,
              P(id: "left", label: "كلمة «بقي»", needs: "cd", tappable: false)]),
        card("approved", "waqar.widget.approvedPrayer", .small, .prayer, "الصلاة القادمة: كلاسيكي",
             [P(id: "title", label: "كلمة «القادمة»"), city, name, time, cd, P(id: "rest", label: "بقية الصلوات")]),
        card("times", "waqar.widget.prayerTimes", .medium, .prayer, "المواقيت: شريط",
             [title, city, hijri, P(id: "icons", label: "الأيقونات"), pnames, ptimes, sun, cd, mark, fade]),
        card("tidy", "waqar.widget.prayerTidy", .large, .prayer, "المواقيت: بطاقة",
             [title, city, hijri, P(id: "box", label: "مربع الصلاة القادمة", tappable: false), P(id: "label", label: "كلمة «القادمة»"),
              name, time, cd, P(id: "bar", label: "شريط الوقت"), P(id: "others", label: "بقية المواقيت"),
              P(id: "icons", label: "الأيقونات", needs: "others"), P(id: "pnames", label: "أسماء الصلوات", needs: "others"),
              P(id: "ptimes", label: "أوقات الصلوات", needs: "others"), P(id: "sun", label: "الشروق", needs: "others", tappable: false),
              P(id: "fade", label: "الصلوات التي مضت باهتة", needs: "others", tappable: false)]),
        card("count", "waqar.widget.prayerCount", .large, .prayer, "المواقيت: عدّ تنازلي",
             [title, city, hijri, P(id: "label", label: "كلمة «بقي على»"), name, cd, P(id: "table", label: "المواقيت الست"),
              P(id: "pnames", label: "أسماء الصلوات", needs: "table"), P(id: "ptimes", label: "أوقات الصلوات", needs: "table"),
              P(id: "sun", label: "الشروق", needs: "table", tappable: false),
              P(id: "mark", label: "تمييز الصلاة القادمة", needs: "table", tappable: false),
              P(id: "fade", label: "الصلوات التي مضت باهتة", needs: "table", tappable: false)]),
        card("resume", "waqar.widget.resumeQuran", .small, .quran, "تابع القراءة",
             [title, P(id: "surah", label: "اسم السورة"), P(id: "page", label: "الصفحة والجزء"), P(id: "bar", label: "شريط الختمة"),
              P(id: "btn", label: "زر «تابع»")]),
        card("khatma", "waqar.widget.khatma", .small, .quran, "الختمة",
             [title, P(id: "pct", label: "النسبة"), P(id: "juz", label: "الأجزاء الثلاثون"), P(id: "left", label: "كم بقي")]),
        // D293: its three sizes share this look, as the name's and the hadith's do.
        card(verseOfDay, verseKind, .medium, .quran, "آية اليوم",
             [title, P(id: "photo", label: "صورة الويدجت", tappable: false), P(id: "ref", label: "اسم السورة ورقم الآية"), P(id: "text", label: "نص الآية"),
              P(id: "share", label: "زر المشاركة", standard: false)]),
        card("wird", "waqar.widget.dailyWird", .medium, .quran, "ورد اليوم",
             [title, P(id: "date", label: "التاريخ"), P(id: "quran", label: "ورد القرآن"), P(id: "adhkar", label: "ورد الأذكار"),
              P(id: "check", label: "علامة «تم»", needs: "quran"), P(id: "btn", label: "زر «ابدأ»", needs: "adhkar")]),
        card("adhkar", "waqar.widget.adhkar", .small, .adhkar, "الأذكار",
             [title, P(id: "name", label: "اسم الأذكار"), P(id: "time", label: "وقتها"), P(id: "btn", label: "زر «ابدأ»")]),
        card("acount", "waqar.widget.adhkarCounter", .large, .adhkar, "عدّاد الأذكار",
             [title, P(id: "step", label: "رقم الذكر"), P(id: "text", label: "نص الذكر"), P(id: "arrows", label: "الأسهم"),
              P(id: "count", label: "دائرة العدّ"), P(id: "goal", label: "العدد المطلوب", needs: "count")]),
        card("acountm", "waqar.widget.adhkarCounter", .medium, .adhkar, "عدّاد الأذكار: متوسط",
             [title, P(id: "step", label: "رقم الذكر"), P(id: "text", label: "نص الذكر"), P(id: "count", label: "دائرة العدّ"),
              P(id: "goal", label: "العدد المطلوب", needs: "count")]),
        card("dua", "waqar.widget.dailyDua", .small, .adhkar, "دعاء اليوم",
             [title, P(id: "text", label: "نص الدعاء"), P(id: "src", label: "المصدر")]),
        // D268: its three sizes share this look; the page shows it medium, where the verse is. The photo is the ground, so it
        // comes off from «المحتوى» only.
        card(nameOfDay, "waqar.widget.nameOfDay", .medium, .adhkar, "اسم اليوم",
             [title, P(id: "photo", label: "صورة الاسم", tappable: false), P(id: "verse", label: "الآية"),
              P(id: "place", label: "مكان الآية", needs: "verse")]),
        card(hadithOfDay, "waqar.widget.hadithOfDay", .medium, .adhkar, "حديث اليوم",
             [title, P(id: "photo", label: "صورة الويدجت", tappable: false)]),
        card("listen", "waqar.widget.listening", .large, .listening, "قرّاؤك",
             [title, P(id: "status", label: "كلمة «يُتلى الآن»"), P(id: "photo", label: "صورة القارئ"), P(id: "surah", label: "اسم السورة"),
              P(id: "reciter", label: "اسم القارئ"), P(id: "bar", label: "تقدّم السورة"), P(id: "times", label: "الدقائق"),
              P(id: "controls", label: "أزرار التشغيل"), P(id: "fav", label: "سورك المفضلة")]),
        card("listens", "waqar.widget.listening", .small, .listening, "قرّاؤك: صغير",
             [P(id: "photo", label: "صورة القارئ"), P(id: "play", label: "زر التشغيل"), P(id: "surah", label: "اسم السورة"),
              P(id: "reciter", label: "اسم القارئ"), P(id: "bar", label: "تقدّم السورة")]),
        card("hijri", "waqar.widget.hijriDate", .small, .calendar, "التقويم الهجري",
             [P(id: "band", label: "الشهر والسنة"), P(id: "day", label: "رقم اليوم"), P(id: "weekday", label: "اليوم"),
              P(id: "greg", label: "التاريخ الميلادي"), P(id: "occ", label: "أقرب مناسبة")]),
        card("qibla", "waqar.widget.qibla", .small, .calendar, "القبلة",
             [title, city, P(id: "compass", label: "البوصلة"), P(id: "label", label: "كلمة «اتجاه مكة»")]),
        card("panel", "waqar.widget.fromWaqar", .small, .calendar, "من وقار",
             [title, P(id: "logo", label: "شعار وقار"), P(id: "text", label: "الرسالة"), P(id: "btn", label: "زر «افتح»")]),
    ]

    /// D270: the kinds whose own drawing follows light and dark on a plain ground, which can take another colour; one that
    /// is a picture of its own (a sky, an arch, a leaf of paper) keeps it.
    static let plainGround: Set<String> = ["approved", "times", "list", "tidy", "count", "resume", "khatma", "wird", "acount", "acountm", "listen", "listens"]
    /// The kinds that show times of day.
    static let withClock: Set<String> = ["next", "ring", "approved", "times", "list", "tidy", "count", "summary"]

    /// D270: the parts of WAQAR's own drawing that can go, by widget; the same as Android's.
    static let ownParts: [String: [WaqarWidgetPart]] = {
        let left = P(id: "left", label: "كلمة «بقي»"), bar = P(id: "bar", label: "شريط الوقت")
        let icons = P(id: "icons", label: "الأيقونات", tappable: false)
        return [
            "next": [title, P(id: "icon", label: "الأيقونة"), time, cd, bar],
            "ring": [title, time, cd],
            "approved": [title, time, left, cd],
            "times": [title, city, icons, sun, cd],
            "list": [title, city, icons, sun, cd],
            "tidy": [title, city, icons, sun, bar, left, cd],
            "count": [title, city, icons, sun, left, cd],
            "summary": [title, city, cd, bar, P(id: "mini", label: "الصلوات الصغيرة"),
                        P(id: "sun", label: "الشروق", needs: "mini", tappable: false),
                        P(id: "verse", label: "آخر آية وقفت عندها"), P(id: "dhikr", label: "الأذكار")],
            "resume": [title, P(id: "surah", label: "اسم السورة"), P(id: "btn", label: "زر «تابع»")],
            "khatma": [title, P(id: "pct", label: "النسبة"), P(id: "surah", label: "اسم السورة"), P(id: "page", label: "الصفحة والجزء"),
                       P(id: "juz", label: "الأجزاء الثلاثون"), P(id: "left", label: "كم بقي")],
            "wird": [title, P(id: "pct", label: "النسبة"), P(id: "quran", label: "ورد القرآن"), P(id: "adhkar", label: "ورد الأذكار")],
            "adhkar": [title, P(id: "btn", label: "زر «ابدأ»")],
            "acount": [title, P(id: "step", label: "رقم الذكر"), P(id: "bar", label: "شريط التقدّم"), P(id: "arrows", label: "الأسهم")],
            "acountm": [title, P(id: "bar", label: "شريط التقدّم")],
            "dua": [title, P(id: "src", label: "المصدر")],
            "listen": [P(id: "status", label: "كلمة «يُتلى الآن»"), P(id: "reciter", label: "اسم القارئ"), P(id: "bar", label: "تقدّم السورة"),
                       P(id: "reciters", label: "القرّاء"), P(id: "fav", label: "سورك المفضلة")],
            "listens": [P(id: "surah", label: "اسم السورة"), P(id: "times", label: "الدقائق")],
            "hijri": [P(id: "weekday", label: "اليوم"), P(id: "greg", label: "التاريخ الميلادي"), P(id: "occ", label: "أقرب مناسبة")],
            "qibla": [title, P(id: "label", label: "السطر الثاني")],
            "panel": [],
        ]
    }()

    static func card(_ id: String) -> WaqarWidgetCard? { cards.first { $0.id == id } }

    /// The card a widget of `kind` at `size` is drawn by: the one of that size for a kind with one card per size
    /// («عدّاد الأذكار» large and medium, «الاستماع» large and small), else the kind's only card (a medium
    /// «دعاء اليوم», «من وقار» or «التصميم المعتمد» takes its small card's look). Nil for a kind not on the page.
    static func styledCard(kind: String, size: WaqarWidgetCard.Size? = nil) -> WaqarWidgetCard? {
        let all = cards.filter { $0.kind == kind && $0.styled }
        return all.first { $0.size == size } ?? all.first
    }

    /// Kinds that have more than one card (one per size): their «في جوالك» also checks the size.
    static let kindsWithSizes: Set<String> = {
        var seen = Set<String>(), twice = Set<String>()
        for card in cards where !seen.insert(card.kind).inserted { twice.insert(card.kind) }
        return twice
    }()
}

// MARK: - Which controls change a widget (SPEC «relevance»)

enum WaqarWidgetControl: String, CaseIterable {
    case bg, parts, op, solid, radius, bw, acc, cg, mk, mks, txt, tsh, font, size, dig, h24
}

enum WaqarWidgetRelevance {
    /// What the widget draws with `record`, as the prototype's render reads it.
    struct Drawn: Equatable {
        /// Numbers that follow «الأرقام»: prayer times and the countdown (owner: the countdown follows it too).
        var digits = false
        /// A clock time that follows «الساعة».
        var clock = false
        /// A part drawn in «لون التمييز» (ring, bar, button).
        var accent = false
        /// Boxes, pills, bars or buttons that «الأجزاء التي داخلها» changes.
        var parts = false
        /// Rounded boxes whose corners follow «الزوايا».
        var cells = false
        /// The coming prayer's marker.
        var marker = false
        /// The prayers' columns, which «لون المربعات» colours.
        var columns = false
    }

    static func drawn(_ card: WaqarWidgetCard, _ record: WaqarWidgetStyleRecord) -> Drawn {
        func on(_ part: String) -> Bool { record.isOn(part, in: card) }
        switch card.id {
        case "next":
            return Drawn(digits: on("time") || on("cd"), clock: on("time"), parts: on("cd"))
        case "ring":
            return Drawn(digits: on("cd"), accent: on("ring"))
        case "approved":
            return Drawn(digits: on("time") || on("cd"), clock: on("time"), parts: on("rest"), cells: on("rest"))
        case "times":
            return Drawn(digits: on("ptimes") || on("cd"), clock: on("ptimes"), parts: true, cells: true,
                         marker: on("mark"), columns: true)
        case "list":
            return Drawn(digits: on("ptimes") || on("cd"), clock: on("ptimes"), parts: on("mark"), cells: on("mark"), marker: on("mark"))
        case "tidy":
            return Drawn(digits: on("time") || on("cd") || on("ptimes"), clock: on("time") || on("ptimes"), accent: on("bar"),
                         parts: on("box") || on("bar") || on("others"), cells: on("box") || on("others"), columns: on("others"))
        case "count":
            return Drawn(digits: on("cd") || on("ptimes"), clock: on("ptimes"), parts: on("table"), cells: on("table"), marker: on("mark"))
        case "summary":
            return Drawn(digits: on("time") || on("cd") || on("mini"), clock: on("time") || on("mini"),
                         accent: on("bar") || on("btn"), parts: on("bar") || on("mini") || on("verse") || on("dhikr"),
                         cells: on("mini") || on("verse") || on("dhikr"), marker: on("mark"))
        // Phase 2: the other thirteen, as their drawing reads the look (Widgets/WaqarStyledMoreWidgets.swift).
        case "resume":
            return Drawn(digits: on("page"), accent: on("bar") || on("btn"), parts: on("bar") || on("btn"))
        case "khatma":
            return Drawn(digits: on("pct") || on("left"), accent: on("juz"), parts: on("juz"))
        case "verse":
            return Drawn(digits: on("ref"), accent: on("share"), parts: on("share"))
        case "wird":
            return Drawn(digits: on("date") || on("quran"), accent: on("btn"), parts: on("quran") || on("adhkar"),
                         cells: on("quran") || on("adhkar"))
        case "adhkar":
            return Drawn(accent: on("btn"), parts: on("btn"))
        case "acount":
            return Drawn(digits: on("step") || on("count"), accent: on("count"), parts: on("count") || on("arrows"))
        case "acountm":
            return Drawn(digits: on("step") || on("count"), accent: on("count"), parts: on("count"))
        case "listen":
            return Drawn(digits: on("times"), accent: on("bar") || on("controls") || on("fav"),
                         parts: on("bar") || on("controls") || on("fav"), cells: on("fav"))
        case "listens":
            return Drawn(accent: on("play") || on("bar"), parts: on("play") || on("bar"))
        case "hijri":
            return Drawn(digits: on("band") || on("day") || on("greg"), accent: on("band"), parts: on("band") || on("occ"))
        case "qibla":
            return Drawn(accent: on("compass"), parts: on("compass"))
        case "panel":
            return Drawn(accent: on("logo") || on("btn"), parts: on("btn"))
        default:
            // «دعاء اليوم»: words only, nothing that the accent, the parts or the numbers change.
            return Drawn()
        }
    }

    /// The controls the editor shows for `card` with `record`, on iOS: a control is hidden when it would not change
    /// the widget. iOS widgets keep the system's own corners, so «الزوايا» shapes the boxes inside only.
    static func controls(_ card: WaqarWidgetCard, _ record: WaqarWidgetStyleRecord) -> Set<WaqarWidgetControl> {
        let s = record.style
        if record.isOwn {
            var shown: Set<WaqarWidgetControl> = [.font, .size, .bw]
            if WaqarWidgetCatalog.plainGround.contains(card.id) {
                shown.insert(.bg)
                if s.bg == .solid { shown.insert(.solid) }
            }
            if WaqarWidgetCatalog.withClock.contains(card.id) { shown.formUnion([.dig, .h24]) }
            return shown
        }
        let d = drawn(card, record)
        var shown: Set<WaqarWidgetControl> = [.bg, .txt, .tsh, .font, .size]
        if d.digits { shown.insert(.dig) }
        if d.clock { shown.insert(.h24) }
        if d.accent { shown.insert(.acc) }
        if d.parts { shown.insert(.parts) }
        if s.bg != .clear, s.bg != .frame { shown.insert(.op) }
        if s.bg == .solid { shown.insert(.solid) }
        // «سمك الإطار» changes every widget, so it is always shown. On iOS the line follows the system's own corners,
        // so a line alone does not bring «الزوايا» (it shows only where it changes the inner boxes).
        shown.insert(.bw)
        if d.cells && s.parts != .none { shown.insert(.radius) }
        if d.marker {
            shown.insert(.mk)
            if s.parts != .none { shown.insert(.mks) }
        }
        if d.columns && s.parts == .fill { shown.insert(.cg) }
        // The photo is over the ground, so nothing of the ground can be seen.
        if WaqarWidgetCatalog.onPhoto.contains(card.id), record.isOn("photo", in: card) { shown.subtract([.bg, .op, .solid]) }
        return shown
    }

    /// The content tiles: a part is listed while toggling it would change the widget (the part it lives in is on).
    static func tiles(_ card: WaqarWidgetCard, _ record: WaqarWidgetStyleRecord) -> [WaqarWidgetPart] {
        card.fitting(record).parts.filter { part in part.needs.map { record.isOn($0, in: card) } ?? true }
    }

    /// iOS offers «سماء الوقت» and «لون» only: transparency comes from the phone itself.
    static let iOSBackgrounds: [WaqarWidgetStyle.Background] = [.sky, .solid]
    static func backgrounds(for card: WaqarWidgetCard) -> [WaqarWidgetStyle.Background] {
        WaqarWidgetCatalog.onPhoto.contains(card.id) ? [.frame] + iOSBackgrounds : iOSBackgrounds
    }
}

// MARK: - Storage

/// D269: the ready looks of the editor, after «تصميم وقار» (nothing saved, the widget as WAQAR draws it). The same list and
/// ids as Android's `WidgetReady`, but «شفافة»: iOS does not let a widget show the wallpaper.
enum WaqarWidgetReady: String, CaseIterable, Identifiable {
    case sky, green, ivory, night, sand
    /// D293: for the widgets on a photo.
    case frame

    static func all(for card: WaqarWidgetCard) -> [WaqarWidgetReady] {
        WaqarWidgetCatalog.onPhoto.contains(card.id) ? allCases : allCases.filter { $0 != .frame }
    }

    var id: String { rawValue }
    /// The Arabic key of tr().
    var label: String {
        switch self {
        case .sky: return "سماء الوقت"
        case .green: return "أخضر"
        case .ivory: return "عاجي"
        case .night: return "ليلي"
        case .sand: return "رملي"
        case .frame: return "إطار عاجي"
        }
    }

    /// The Arabic key of tr().
    var about: String {
        switch self {
        case .sky: return "تتغيّر مع وقت الصلاة"
        case .green: return "أخضر وقار"
        case .ivory: return "فاتح وهادئ"
        case .night: return "داكن"
        case .sand: return "بلون الرمل"
        case .frame: return "إطار مذهّب"
        }
    }

    private var style: WaqarWidgetStyle {
        var style = WaqarWidgetStyle.base
        style.op = 100
        let ground: String?
        switch self {
        case .sky: ground = nil
        case .frame:
            ground = nil
            style.bg = .frame
        case .green: ground = "#234F40"
        case .ivory: ground = "#F8F6EF"
        case .night: ground = "#10161F"
        case .sand: ground = "#D7C49E"
        }
        if let ground {
            style.bg = .solid
            style.solid = ground
        }
        if self == .ivory || self == .sand { style.acc = "#234F40" }
        return style
    }

    /// On `card`, with every part as it starts; a widget on a photo without it, for it would cover the ground.
    func record(for card: WaqarWidgetCard) -> WaqarWidgetStyleRecord {
        var record = WaqarWidgetStyleRecord.standard(for: card)
        record.style = style
        if WaqarWidgetCatalog.onPhoto.contains(card.id) { record.content["photo"] = false }
        return record
    }

    /// The ready look `record` is, or nil when the person made it.
    static func of(_ record: WaqarWidgetStyleRecord, in card: WaqarWidgetCard) -> WaqarWidgetReady? {
        let record = record.normalized(for: card)
        return all(for: card).first { $0.record(for: card) == record }
    }
}

enum WaqarWidgetStyles {
    static let storageKey = "waqar.widget.styles.v1"
    /// D269: the last look the person made of each widget, kept while another is shown («تصميمي»).
    static let mineKey = "waqar.widget.styles.mine.v1"

    /// Every saved kind; a missing key, bad JSON or a bad entry reads as nothing saved.
    static func load(from defaults: UserDefaults?, key: String = storageKey) -> [String: WaqarWidgetStyleRecord] {
        guard let data = defaults?.data(forKey: key) else { return [:] }
        return decode(data)
    }

    static func decode(_ data: Data) -> [String: WaqarWidgetStyleRecord] {
        guard let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        var out: [String: WaqarWidgetStyleRecord] = [:]
        for (kind, value) in raw {
            guard value is [String: Any], let one = try? JSONSerialization.data(withJSONObject: value),
                  let record = try? JSONDecoder().decode(WaqarWidgetStyleRecord.self, from: one) else { continue }
            out[kind] = onPhoto(kind, record)
        }
        return out
    }

    /// D293: «آية اليوم» is on a photo now. A look saved before that keeps the ground the person chose, and WAQAR's own
    /// drawing of then, which they had changed, is the frame.
    private static func onPhoto(_ kind: String, _ record: WaqarWidgetStyleRecord) -> WaqarWidgetStyleRecord {
        guard kind == WaqarWidgetCatalog.verseKind, record.content["photo"] == nil else { return record }
        var record = record
        record.content["photo"] = false
        if record.isOwn {
            record.style.drawing = .styled
            if record.style.bg == .waqar { record.style.bg = .frame }
        }
        return record
    }

    /// The saved look under `key` (a card's `storeKey`: its kind, or its kind and size).
    static func record(for key: String, in defaults: UserDefaults?) -> WaqarWidgetStyleRecord? { load(from: defaults)[key] }

    /// Saves `record` for `card` (the editor saves on its first change, so from then on the widget is drawn as the
    /// editor shows it, defaults included). True when the stored value changed.
    @discardableResult
    static func save(_ record: WaqarWidgetStyleRecord, for card: WaqarWidgetCard, to defaults: UserDefaults?) -> Bool {
        if WaqarWidgetReady.of(record, in: card) == nil { _ = set(record.normalized(for: card), for: card.storeKey, in: defaults, key: mineKey) }
        return set(record.normalized(for: card), for: card.storeKey, in: defaults)
    }

    /// «تصميمي»: the last look the person made of `card`; one saved before D269 is theirs too.
    static func mine(for card: WaqarWidgetCard, in defaults: UserDefaults?) -> WaqarWidgetStyleRecord? {
        load(from: defaults, key: mineKey)[card.storeKey]
            ?? record(for: card.storeKey, in: defaults).flatMap { WaqarWidgetReady.of($0, in: card) == nil ? $0.normalized(for: card) : nil }
    }

    /// «تراجع» puts «تصميمي» back too.
    static func keepMine(_ record: WaqarWidgetStyleRecord?, for card: WaqarWidgetCard, in defaults: UserDefaults?) {
        _ = set(record, for: card.storeKey, in: defaults, key: mineKey)
    }

    /// Forgets the look under `kind` (a card's `storeKey`): its widgets are drawn as they were before the page. True
    /// when something was saved.
    @discardableResult
    static func remove(kind: String, from defaults: UserDefaults?) -> Bool { set(nil, for: kind, in: defaults) }

    private static func set(_ record: WaqarWidgetStyleRecord?, for kind: String, in defaults: UserDefaults?, key: String = storageKey) -> Bool {
        guard let defaults else { return false }
        var all = load(from: defaults, key: key)
        let before = all[kind]
        all[kind] = record
        guard all[kind] != before else { return false }
        if all.isEmpty {
            defaults.removeObject(forKey: key)
        } else if let data = try? JSONEncoder().encode(all) {
            defaults.set(data, forKey: key)
        } else {
            return false
        }
        return true
    }

    /// «تصميم وقار»: forgets `card`'s saved look, so its widgets are drawn exactly as before the page, and keeps
    /// `current` in `history` so «تراجع» saves it again. True when something was saved (nothing changes otherwise).
    @discardableResult
    static func restoreOriginal(_ current: WaqarWidgetStyleRecord, for card: WaqarWidgetCard, in defaults: UserDefaults?,
                                history: inout WaqarWidgetStyleHistory) -> Bool {
        guard remove(kind: card.storeKey, from: defaults) else { return false }
        history.restored(from: current)
        return true
    }

    /// What a widget of `kind` at `size` draws with: its card's saved look, nil for «as it was».
    static func styledRecord(kind: String, size: WaqarWidgetCard.Size? = nil,
                             in defaults: UserDefaults?) -> (WaqarWidgetCard, WaqarWidgetStyleRecord)? {
        guard let card = WaqarWidgetCatalog.styledCard(kind: kind, size: size),
              let record = record(for: card.storeKey, in: defaults) else { return nil }
        return (card, record)
    }
}

// MARK: - The Qibla's direction for «القبلة»

/// D260 phase 2: the Qibla's bearing from true north at the prayer location, written by the app next to the widget
/// snapshot (which has no coordinates) and read by «القبلة» in a saved look. Missing: no direction is drawn.
enum WaqarWidgetQibla {
    static let key = "waqar.widget.qibla.v1"

    static func load(from defaults: UserDefaults?) -> Double? {
        guard let value = defaults?.object(forKey: key) as? Double, value.isFinite, (0..<360).contains(value) else { return nil }
        return value
    }

    /// Keeps `bearing` (nil forgets it), whole degrees only so a small move does not redraw the widget. True when it changed.
    @discardableResult
    static func save(_ bearing: Double?, to defaults: UserDefaults?) -> Bool {
        guard let defaults else { return false }
        let rounded = bearing.flatMap { $0.isFinite ? (($0.rounded().truncatingRemainder(dividingBy: 360)) + 360)
            .truncatingRemainder(dividingBy: 360) : nil }
        guard load(from: defaults) != rounded else { return false }
        if let rounded { defaults.set(rounded, forKey: key) } else { defaults.removeObject(forKey: key) }
        return true
    }
}

// MARK: - Undo «تراجع»

/// 50 steps back, no redo; emptied whenever the editor opens (SPEC §7).
struct WaqarWidgetStyleHistory {
    /// A step back: the record, and whether it was saved then (false: nothing was saved, the widget drew as before).
    struct Step: Equatable {
        let record: WaqarWidgetStyleRecord
        let saved: Bool
    }

    /// D269: «تصميمي» at each step, in the editor's own keeping: its steps are as many as these.
    var mine: [WaqarWidgetStyleRecord?] = []

    static let depth = 50
    private(set) var steps: [WaqarWidgetStyleRecord] = []
    /// One per step: whether that step's record was saved.
    private var savedSteps: [Bool] = []

    var canUndo: Bool { !steps.isEmpty }

    /// `before` was the record until a change (`saved`: it was saved then); nothing is kept when nothing changed.
    mutating func changed(from before: WaqarWidgetStyleRecord, to after: WaqarWidgetStyleRecord, saved: Bool = true) {
        guard before != after else { return }
        keep(before, saved: saved)
    }

    /// «تصميم وقار» forgot the saved `before`: kept even when it was the defaults, so «تراجع» saves it again.
    mutating func restored(from before: WaqarWidgetStyleRecord) { keep(before, saved: true) }

    /// A look chosen from the list over `before`.
    mutating func chosen(over before: WaqarWidgetStyleRecord, saved: Bool) { keep(before, saved: saved) }

    private mutating func keep(_ before: WaqarWidgetStyleRecord, saved: Bool) {
        steps.append(before)
        savedSteps.append(saved)
        if steps.count > Self.depth {
            steps.removeFirst(steps.count - Self.depth)
            savedSteps.removeFirst(savedSteps.count - Self.depth)
        }
    }

    mutating func undoStep() -> Step? {
        guard let record = steps.popLast() else { return nil }
        return Step(record: record, saved: savedSteps.popLast() ?? true)
    }

    mutating func undo() -> WaqarWidgetStyleRecord? { undoStep()?.record }
}

// MARK: - Numbers

/// D260: «الأرقام» and «الساعة» of a styled widget's own times and countdown; the rest of the app keeps Western digits.
enum WaqarWidgetNumbers {
    private static let arabicIndic: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]

    /// `text` with its Western digits written as Arabic-Indic ones when `digits` is «١٢٣».
    static func shown(_ text: String, digits: WaqarWidgetStyle.Digits) -> String {
        guard digits == .ar else { return text }
        return String(text.map { character in
            guard let value = character.wholeNumberValue, character.isASCII else { return character }
            return arabicIndic[value]
        })
    }

    /// A clock time in the prayer location's zone: «3:27 م» or «15:27» (English «3:27 PM»), in the chosen digits.
    static func time(_ date: Date, zone: TimeZone, clock: WaqarWidgetStyle.Clock, digits: WaqarWidgetStyle.Digits) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let hour = parts.hour ?? 0, minute = parts.minute ?? 0
        let mm = minute < 10 ? "0\(minute)" : "\(minute)"
        let text: String
        switch clock {
        case .h24:
            text = "\(hour):\(mm)"
        case .h12:
            let h = hour % 12 == 0 ? 12 : hour % 12
            // «AM» in English, «ÖÖ» in Turkish: each language's own words (D282).
            text = "\(h):\(mm) " + (hour < 12 ? tr("ص") : tr("م"))
        }
        return shown(text, digits: digits)
    }

    /// The locale a system countdown is drawn in: Arabic-Indic digits for «١٢٣», the app's own otherwise.
    static func countdownLocaleIdentifier(_ digits: WaqarWidgetStyle.Digits, appLocale: String) -> String {
        guard digits == .ar else { return appLocale }
        let language = appLocale.split(separator: "@").first.map(String.init) ?? appLocale
        return language + "@numbers=arab"
    }
}
