import Foundation

/// D267 `defaults`: what a person has before choosing for themself; the same rules as Android's `PanelDefaults`. It never
/// changes a choice that was made.
public enum WaqarPanelDefaults {
    public static let key = "defaults"

    /// Each accepted default under the key the iPhone keeps that choice with, ready for `UserDefaults.register`.
    public static func registration(_ value: Any?) -> [String: Any] {
        guard let fields = value as? [String: Any] else { return [:] }
        var result: [String: Any] = [:]
        func text(_ name: String, _ stored: String, _ accepts: (String) -> Bool) {
            if let text = fields[name] as? String, accepts(text) { result[stored] = text }
        }
        func flag(_ name: String, _ stored: String) {
            if let on = WaqarPanelJSON.flag(fields[name]) { result[stored] = on }
        }
        text("appearance", "waqar.appearance") { ["system", "light", "dark", "olive"].contains($0) }
        text("adhan_sound", "waqar.adhan.sound") { ["first", "second", "system"].contains($0) }
        text("reciter", "waqar.recitations.reciter") { $0.range(of: "^[A-Za-z0-9_-]{1,60}$", options: .regularExpression) != nil }
        text("share_font", "waqar.share.font") { $0.range(of: "^[A-Za-z]{1,20}$", options: .regularExpression) != nil }
        if let scale = WaqarPanelJSON.number(fields["reader_text"]), [0.88, 1, 1.15, 1.3].contains(scale) { result["waqar.reader.fontScale"] = scale }
        if let level = WaqarPanelJSON.number(fields["adhkar_text"]), [0, 1, 2, 3].contains(level) { result["waqar.adhkar.textSize.v1"] = Int(level) }
        if let size = WaqarPanelJSON.number(fields["share_text"]), (0.8...1.5).contains(size) { result["waqar.share.textSize"] = size }
        flag("ramadan_notice", "waqar.ramadan.lockCountdown")
        flag("settings_night", "waqar.settingsPages.night")
        flag("share_logo", "waqar.share.brandLogo")
        flag("share_name", "waqar.share.brandName")
        flag("share_friday_note", "waqar.share.fridayNote")
        return result
    }

    /// Kinds of notice that start on after the first permission; nil keeps the app's own (D26).
    public static func firstNotices(_ value: Any?) -> [String]? {
        let known = ["adhan", "before_prayer", "iqama", "after_prayer", "morning_adhkar", "evening_adhkar", "daily_quran", "last_third", "friday", "iftar"]
        let kinds = ((value as? [String: Any])?["notices"] as? [Any] ?? []).compactMap { $0 as? String }.filter(known.contains)
        return kinds.isEmpty ? nil : kinds
    }
}

/// D267 `numbers`: a few of the app's own numbers, each within what still works; the same as Android's `PanelNumbers`.
public enum WaqarPanelNumber: String, CaseIterable, Sendable {
    case enteredMinutes = "entered_minutes", sleepShort = "sleep_short", sleepLong = "sleep_long", controlsSeconds = "controls_seconds"
    case adhkarNextSeconds = "adhkar_next_seconds", iftarMinutes = "iftar_minutes", citySuggestions = "city_suggestions"

    public static let key = "numbers"

    public var own: Double {
        switch self {
        case .enteredMinutes, .sleepLong: return 30
        case .sleepShort: return 15
        case .controlsSeconds: return 2.5
        case .adhkarNextSeconds: return 0.65
        case .iftarMinutes: return 20
        case .citySuggestions: return 12
        }
    }

    var range: ClosedRange<Double> {
        switch self {
        case .enteredMinutes, .sleepShort, .iftarMinutes: return 5...60
        case .sleepLong: return 10...180
        case .controlsSeconds: return 1...15
        case .adhkarNextSeconds: return 0.2...5
        case .citySuggestions: return 4...40
        }
    }

    public func value(in json: Any?) -> Double {
        guard let number = WaqarPanelJSON.number((json as? [String: Any])?[rawValue]), range.contains(number) else { return own }
        return number
    }
}

/// D267 `lists`: the app's own small lists, by ids and never by text; the same as Android's `PanelLists`.
public enum WaqarPanelLists {
    public static let key = "lists"

    public enum Adhkar: String, Sendable {
        case calendar = "calendar_dhikr", iftar = "iftar_dua", tasbih, widgetMorning = "widget_morning", widgetEvening = "widget_evening"
    }

    public enum Order: String, Sendable { case shareTemplates = "share_templates", shareFonts = "share_fonts", widgets }

    /// The owner's ids, or `own`.
    public static func ids(_ list: Adhkar, own: [String], in json: Any?) -> [String] {
        var seen = Set<String>()
        let listed = ((json as? [String: Any])?[list.rawValue] as? [Any] ?? []).compactMap { $0 as? String }
            .filter { $0.range(of: "^[A-Za-z0-9_-]{1,64}$", options: .regularExpression) != nil && seen.insert($0).inserted }
        return listed.isEmpty ? own : Array(listed.prefix(60))
    }

    /// `items` in the owner's order without the hidden; all of them when nothing would be left.
    public static func arranged<T>(_ order: Order, _ items: [T], in json: Any?, id: (T) -> String) -> [T] {
        guard let fields = (json as? [String: Any])?[order.rawValue] as? [String: Any] else { return items }
        func strings(_ name: String) -> [String] { (fields[name] as? [Any] ?? []).compactMap { $0 as? String } }
        let hidden = Set(strings("hide"))
        var place: [String: Int] = [:]
        for (index, id) in strings("order").enumerated() where place[id] == nil { place[id] = index }
        let shown = items.enumerated().filter { !hidden.contains(id($0.element)) }
            .sorted { (place[id($0.element)] ?? .max, $0.offset) < (place[id($1.element)] ?? .max, $1.offset) }.map(\.element)
        return shown.isEmpty ? items : shown
    }
}
