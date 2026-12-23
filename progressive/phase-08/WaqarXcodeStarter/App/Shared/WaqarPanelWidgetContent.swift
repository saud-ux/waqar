import Foundation
import WaqarPresentationCore

/// D243 `panel_widget`: what the «من وقار» widget draws, from the control panel. Compiled into the app and the
/// widgets: the app reads the key, keeps the picture in the shared container and writes this to the shared
/// defaults; the widget reads it. Missing or bad: the widget shows the daily verse.
struct WaqarPanelWidgetContent: Equatable, Codable {
    enum Style: String, Codable, CaseIterable {
        case photoText = "photo_text"
        case bigText = "big_text"
        case numberTitle = "number_title"
    }

    static let key = "panel_widget"
    static let kind = "waqar.widget.fromWaqar"

    var style: Style
    var title: String
    var body: String
    var number: String?
    /// The picture's path in the panel's files (`panel-files/<path>`).
    var image: String?
    /// Where a tap goes, as the panel wrote it (D243 `opens`).
    var opens: String?

    static func decode(_ value: Any?) -> WaqarPanelWidgetContent? {
        guard let fields = value as? [String: Any],
              let style = (fields["style"] as? String).flatMap(Style.init(rawValue:)) else { return nil }
        let title = text(fields["title"], limit: 60) ?? ""
        let body = text(fields["body"], limit: 400) ?? ""
        guard !(title.isEmpty && body.isEmpty) else { return nil }
        var number: String?
        if let value = fields["number"] as? NSNumber, CFGetTypeID(value as CFTypeRef) != CFBooleanGetTypeID(),
           let whole = Int(exactly: value.doubleValue) {
            number = String(whole)
        } else {
            number = text(fields["number"], limit: 12)
        }
        let image = (fields["image"] as? String).flatMap(path)
        let opens = (fields["opens"] as? String).flatMap(target)
        return WaqarPanelWidgetContent(style: style, title: title, body: body, number: number, image: image, opens: opens)
    }

    private static func text(_ value: Any?, limit: Int) -> String? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty, text.count <= limit else { return nil }
        return text
    }

    /// 1–120 of A–Z a–z 0–9 . _ - /, no "..", no empty folder (as WaqarPanelFiles checks in the app).
    static func path(_ value: String) -> String? {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.range(of: "^[A-Za-z0-9._/-]{1,120}$", options: .regularExpression) != nil, !text.contains(".."),
              !text.hasPrefix("/"), !text.hasSuffix("/"), !text.contains("//") else { return nil }
        return text
    }

    static let places: Set<String> = ["quran", "adhkar", "qibla", "prayer_times", "ramadan", "umrah", "share_cards",
                                      "wallet_cards", "notifications", "adhan_sound", "calendar"]

    /// A known place, "page:<id>" or an https address; anything else (and "none") is no place.
    static func target(_ text: String) -> String? {
        let opens = text.trimmingCharacters(in: .whitespaces)
        if places.contains(opens) { return opens }
        if opens.range(of: "^page:[a-z0-9-]{1,40}$", options: .regularExpression) != nil { return opens }
        if opens.count <= 500,
           opens.range(of: "^https://[A-Za-z0-9.-]+(:[0-9]{1,5})?([/?#][^\\s]*)?$", options: .regularExpression) != nil {
            return opens
        }
        return nil
    }

    /// The app's address a tap opens: the places the widgets already open; Home for the others.
    var url: URL {
        switch opens {
        case "quran": return WaqarDeepLink.tab(.quran).url
        case "adhkar": return WaqarDeepLink.tab(.adhkar).url
        case "qibla": return WaqarDeepLink.qibla.url
        case "prayer_times": return WaqarDeepLink.prayerTimes.url
        case "notifications", "adhan_sound", "calendar", "umrah", "share_cards", "wallet_cards":
            return WaqarDeepLink.tab(.more).url
        default: return WaqarDeepLink.tab(.home).url
        }
    }

    // MARK: - Shared with the widget

    static let storeKey = "waqar.panel.widget"

    static func load(from defaults: UserDefaults?) -> WaqarPanelWidgetContent? {
        defaults?.data(forKey: storeKey).flatMap { try? JSONDecoder().decode(WaqarPanelWidgetContent.self, from: $0) }
    }

    /// True when the stored content changed.
    @discardableResult
    static func save(_ content: WaqarPanelWidgetContent?, to defaults: UserDefaults?) -> Bool {
        guard let defaults, load(from: defaults) != content else { return false }
        if let content, let data = try? JSONEncoder().encode(content) { defaults.set(data, forKey: storeKey) }
        else { defaults.removeObject(forKey: storeKey) }
        return true
    }

    /// The picture, made small, in the shared container (the widget cannot download).
    static var imageFile: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WaqarWidgetStorage.appGroup)?
            .appendingPathComponent("PanelWidget", isDirectory: true).appendingPathComponent("picture.jpg")
    }
}
