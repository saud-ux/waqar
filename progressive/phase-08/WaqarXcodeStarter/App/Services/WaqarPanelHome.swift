import Foundation

/// D243: a card the owner adds to Home (`"card-<a-z0-9->"` in `home_sections`), drawn like the «يومك» cards.
struct WaqarOwnerCard: Equatable {
    let id: String
    let title: String
    let body: String
    let image: String?
    let opens: WaqarOpens
}

/// One part of Home below the photo: one of the app's own (by its panel id) or an owner's card.
enum WaqarHomeItem: Equatable, Identifiable {
    case section(String)
    case card(WaqarOwnerCard)

    var id: String {
        switch self {
        case .section(let id): return id
        case .card(let card): return card.id
        }
    }
}

/// D243 `home_sections`, extending D240. When the list names any of `topIDs`, the whole Home below the photo follows
/// it (`followsList`); otherwise only the «يومك» cards do, as in D240, plus the owner's cards where listed.
struct WaqarHomeLayout: Equatable {
    var followsList = false
    /// In order, without the hidden ones. With `followsList`, "title" stays in as the announcement's place.
    var items: [WaqarHomeItem] = []
    var titleHidden = false
    var shortcuts: [String] = WaqarPanelHome.shortcutIDs

    /// True when something of «يومك» follows (a card or one of the four D240 sections).
    var hasDayItems: Bool {
        items.contains { item in
            if case .section(let id) = item { return WaqarAppConfig.homeSectionIDs.contains(id) }
            return true
        }
    }
}

enum WaqarPanelHome {
    static let topIDs = ["prayer_times", "ramadan", "shortcuts", "title"]
    /// The app's own order of everything below the photo.
    static let allIDs = topIDs + WaqarAppConfig.homeSectionIDs
    static let shortcutIDs = ["quran", "adhkar", "qibla"]

    /// nil when the key is missing or not a list: Home as D240 reads it.
    static func layout(_ value: Any?) -> WaqarHomeLayout? {
        guard let list = value as? [Any] else { return nil }
        var layout = WaqarHomeLayout()
        var listed: [WaqarHomeItem] = []
        var seen = Set<String>()
        var hidden = Set<String>()
        for entry in list {
            guard let fields = entry as? [String: Any], let id = fields["id"] as? String, !seen.contains(id) else { continue }
            let isHidden = WaqarRemoteConfig.flag(fields["hidden"]) == true
            if allIDs.contains(id) {
                seen.insert(id)
                if isHidden { hidden.insert(id) }
                listed.append(.section(id))
                if id == "shortcuts", let items = shortcuts(fields["items"]) { layout.shortcuts = items }
            } else if id.range(of: "^card-[a-z0-9-]{1,40}$", options: .regularExpression) != nil {
                seen.insert(id)
                if !isHidden, let card = card(id, fields) { listed.append(.card(card)) }
            }
        }
        layout.followsList = listed.contains { topIDs.contains($0.id) }
        let own = layout.followsList ? allIDs : WaqarAppConfig.homeSectionIDs
        let rest = own.filter { !seen.contains($0) }.map(WaqarHomeItem.section)
        // Without the full list, the four top ids stay where Home has them.
        let shown = (listed + rest).filter { layout.followsList || !topIDs.contains($0.id) }
        layout.titleHidden = hidden.contains("title")
        layout.items = shown.filter { !hidden.contains($0.id) || ($0.id == "title" && layout.followsList) }
        return layout
    }

    static func card(_ id: String, _ fields: [String: Any]) -> WaqarOwnerCard? {
        let title = text(fields["title"], max: 60)
        let body = text(fields["body"], max: 400)
        guard title != nil || body != nil else { return nil }
        // A field over its limit drops the card, as D240 does with the announcement.
        if fields["title"] != nil && title == nil && !blank(fields["title"]) { return nil }
        if fields["body"] != nil && body == nil && !blank(fields["body"]) { return nil }
        return WaqarOwnerCard(id: id, title: title ?? "", body: body ?? "", image: WaqarPanelFiles.path(fields["image"]),
                              opens: WaqarOpens.parse(fields["opens"]))
    }

    /// An order or subset of the three shortcuts; nil keeps all three.
    static func shortcuts(_ value: Any?) -> [String]? {
        guard let list = value as? [Any] else { return nil }
        var items: [String] = []
        for entry in list {
            if let id = entry as? String, shortcutIDs.contains(id), !items.contains(id) { items.append(id) }
        }
        return items.isEmpty ? nil : items
    }

    /// Trimmed text of 1…max characters, or nil.
    static func text(_ value: Any?, max: Int) -> String? {
        guard let raw = value as? String else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || text.count > max ? nil : text
    }

    private static func blank(_ value: Any?) -> Bool {
        ((value as? String) ?? "x").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

extension WaqarAppConfig {
    /// D243: Home below the photo as the panel lists it; nil is Home as D240 has it.
    var homeLayout: WaqarHomeLayout? { WaqarPanelHome.layout(value("home_sections")) }
}
