import Foundation

/// D267 `look`: how the app looks beyond the four colours of `colors`; the same rules as Android's `PanelLook`.
/// `{"colors": {"light": {"card": "#FFFFFF", "#2B5A3C": "#203A5C"}, "dark": {…}, "olive": {…}, "all": {…}},
/// "corners": 0–2, "text": {"all": 1, "home": 1.1}, "size": {"home": 0.95}, "hide": ["home.bell"], "new": ["widgets"]}`.
/// Every field alone; one that is missing or not this shape leaves the app as it is. The page of the mushaf being read
/// takes nothing from here.
public struct WaqarPanelLook: Equatable, Sendable {
    public static let key = "look"

    public enum Look: String, CaseIterable, Sendable { case light, dark, olive, all }

    /// The pages `text` and `size` know; the mushaf being read is not one.
    public enum Page: String, CaseIterable, Sendable {
        case home, quran, listening, adhkar, qibla, more, prayer, settings, ramadan, umrah, calendar, share, names, widgets
    }

    /// The small things a page can do without; what a page is for is not here.
    public enum Part: String, CaseIterable, Sendable {
        case homeBrand = "home.brand", homeBell = "home.bell", homeHijri = "home.hijri", homeSunrise = "home.sunrise"
        case homeLeaf = "home.leaf", homeFirstLogo = "home.first_logo"
        case duaListen = "dua.listen", duaCopy = "dua.copy", duaShare = "dua.share"
        case quranMarks = "quran.marks", quranKhatma = "quran.khatma"
        case readerListen = "reader.listen", readerSearch = "reader.search", verseListen = "verse.listen", verseCopy = "verse.copy"
        case sleepTimer = "listening.sleep", moreVersion = "more.version"
        case shareSnapchat = "share.snapchat", shareInstagram = "share.instagram"
        case qiblaFacts = "qibla.facts", qiblaCity = "qibla.city", umrahPhoto = "umrah.photo"
    }

    public static let textRange = 0.8...1.4
    public static let sizeRange = 0.85...1.2

    /// The central colours by name, as the app draws them in the light, charcoal and olive looks.
    public static let tokens: [String: (light: UInt32, dark: UInt32, olive: UInt32)] = [
        "page": (0xF5F0E8, 0x121110, 0x1C2620), "card": (0xFFFAF3, 0x1C1A17, 0x252F28), "ink": (0x25372B, 0xEEE8DF, 0xF1EBDD),
        "muted": (0x6B6459, 0xABA294, 0xB3AE9C), "accent": (0x254D32, 0xD9B56E, 0xD9B56E), "on_accent": (0xFFF9EE, 0x1A1407, 0x1C2620),
        "gold": (0xB5873F, 0xD9B56E, 0xD9B56E), "soft": (0xE1E5D5, 0x2A2620, 0x2F3A31), "track": (0xE7DFD1, 0x2B2722, 0x2E382F),
        "hero_top": (0x2B5A3C, 0x3A3226, 0x33402F), "hero_bottom": (0x183F29, 0x1E1B17, 0x18221C),
        "gold_soft": (0xF3EAD6, 0x3A3226, 0x33402F), "gold_ink": (0x6E5530, 0xE3C995, 0xE3C995), "chip": (0xEFE8DB, 0x24211D, 0x29332B),
    ]

    /// The look → the app's own colour → the owner's.
    var colors: [Look: [UInt32: UInt32]] = [:]
    /// Times every rounded corner: 0 is square, 1 the app's own.
    public var corners = 1.0
    var text: [String: Double] = [:]
    var size: [String: Double] = [:]
    var hidden = Set<String>()
    /// What carries «جديد»: ids of reciters and of rows in «المزيد»; nil is the app's own choice.
    var new: Set<String>?

    public init() {}

    public func shows(_ part: Part) -> Bool { !hidden.contains(part.rawValue) }
    public func isNew(_ id: String, own: Bool) -> Bool { new?.contains(id) ?? own }
    public var hasColors: Bool { !colors.isEmpty }

    /// The words of `page`, beside the phone's own text size.
    public func text(_ page: Page) -> Double { Self.within(Self.textRange, (text["all"] ?? 1) * (text[page.rawValue] ?? 1)) }
    public func size(_ page: Page) -> Double { Self.within(Self.sizeRange, (size["all"] ?? 1) * (size[page.rawValue] ?? 1)) }

    public func color(_ own: UInt32, in look: Look?) -> UInt32 {
        guard hasColors else { return own }
        return look.flatMap { colors[$0]?[own] } ?? colors[.all]?[own] ?? own
    }

    private static func within(_ range: ClosedRange<Double>, _ value: Double) -> Double { min(max(value, range.lowerBound), range.upperBound) }

    public init(json value: Any?) {
        guard let fields = value as? [String: Any] else { return }
        for (name, own) in fields["colors"] as? [String: Any] ?? [:] {
            guard let look = Look(rawValue: name) else { continue }
            colors[look] = Self.colors(look, own as? [String: Any] ?? [:])
        }
        if let corners = WaqarPanelJSON.number(fields["corners"]), (0...2).contains(corners) { self.corners = corners }
        text = Self.scales(fields["text"], Self.textRange)
        size = Self.scales(fields["size"], Self.sizeRange)
        hidden = Set((fields["hide"] as? [Any] ?? []).compactMap { $0 as? String }.filter { Part(rawValue: $0) != nil })
        new = (fields["new"] as? [Any]).map { Set($0.compactMap { $0 as? String }) }
    }

    /// One look's colours. When the words on the page or on a card would be hard to read (ink under 4.5:1, the quieter
    /// words under 3:1), the whole look keeps the app's own.
    private static func colors(_ look: Look, _ fields: [String: Any]) -> [UInt32: UInt32]? {
        var new: [UInt32: UInt32] = [:]
        for name in fields.keys.sorted().prefix(200) {
            let own: UInt32? = tokens[name].flatMap { look == .light ? $0.light : look == .dark ? $0.dark : look == .olive ? $0.olive : nil } ?? WaqarPanelJSON.color(name)
            if let own, let color = WaqarPanelJSON.color(fields[name]) { new[own] = color }
        }
        guard !new.isEmpty else { return nil }
        let looks: [Look] = look == .all ? [.light, .dark, .olive] : [look]
        for look in looks {
            func shown(_ name: String) -> UInt32 {
                guard let token = tokens[name] else { return 0 }
                let own = look == .light ? token.light : look == .dark ? token.dark : token.olive
                return new[own] ?? own
            }
            for ground in ["page", "card"] where WaqarPanelJSON.contrast(shown("ink"), shown(ground)) < 4.5 || WaqarPanelJSON.contrast(shown("muted"), shown(ground)) < 3 { return nil }
            if WaqarPanelJSON.contrast(shown("on_accent"), shown("accent")) < 4.5 { return nil }
        }
        return new
    }

    private static func scales(_ value: Any?, _ range: ClosedRange<Double>) -> [String: Double] {
        var result: [String: Double] = [:]
        for (page, scale) in value as? [String: Any] ?? [:] where page == "all" || Page(rawValue: page) != nil {
            if let scale = WaqarPanelJSON.number(scale), range.contains(scale) { result[page] = scale }
        }
        return result
    }
}

/// The small readers of the panel's values: anything not of the agreed type is nil.
public enum WaqarPanelJSON {
    /// A JSON true or false only: JSONSerialization also reads 1 and 0 as Bool.
    public static func flag(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber, isBool(number) else { return nil }
        return number.boolValue
    }

    public static func number(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, !isBool(number) else { return nil }
        return number.doubleValue
    }

    static func isBool(_ number: NSNumber) -> Bool { String(cString: number.objCType) == "c" }

    /// "#RRGGBB" only.
    public static func color(_ value: Any?) -> UInt32? {
        guard let text = value as? String, text.range(of: "^#[0-9A-Fa-f]{6}$", options: .regularExpression) != nil else { return nil }
        return UInt32(text.dropFirst(), radix: 16)
    }

    /// The WCAG contrast ratio of two sRGB colours (1…21).
    public static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func luminance(_ hex: UInt32) -> Double {
            func channel(_ shift: UInt32) -> Double {
                let c = Double((hex >> shift) & 0xFF) / 255
                return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
        }
        let (la, lb) = (luminance(a), luminance(b))
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }
}
