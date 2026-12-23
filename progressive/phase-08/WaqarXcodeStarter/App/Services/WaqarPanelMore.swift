import Foundation

/// D243: one row of More (`more_rows`): one of the app's own, maybe with the owner's words, or the owner's link row.
struct WaqarMoreRow: Equatable, Identifiable {
    let id: String
    var title: String? = nil
    var subtitle: String? = nil
    /// Set only for the owner's rows ("link-…").
    var opens: WaqarOpens? = nil
}

/// What More draws, in order: a group's heading, a card of its own, or rows in one card.
enum WaqarMoreBlock: Equatable, Identifiable {
    case heading(String)
    case card(String)
    case rows([WaqarMoreRow])

    var id: String {
        switch self {
        case .heading(let group): return "heading-" + group
        case .card(let id): return id
        case .rows(let rows): return "rows-" + (rows.first?.id ?? "")
        }
    }
}

enum WaqarPanelMore {
    /// The app's own order.
    static let ids = ["calendar", "prayer_times", "location", "notifications", "adhan_sound", "ramadan", "umrah",
                      "share_cards", "wallet_cards", "language", "appearance", "lock_widget_text", "feedback", "licenses"]
    static let alwaysShown: Set<String> = ["location", "notifications", "licenses"]
    /// These are cards of their own; the others are rows.
    static let cards: Set<String> = ["calendar", "language", "appearance", "lock_widget_text", "feedback"]
    /// Each row's group heading (the Arabic key of tr()); the calendar has none.
    static let groups: [String: String] = [
        "prayer_times": "الصلاة", "location": "الصلاة", "notifications": "الصلاة", "adhan_sound": "الصلاة",
        "ramadan": "المواسم والأماكن", "umrah": "المواسم والأماكن",
        "share_cards": "التطبيق", "wallet_cards": "التطبيق", "language": "التطبيق", "appearance": "التطبيق",
        "lock_widget_text": "التطبيق", "feedback": "التطبيق", "licenses": "التطبيق",
    ]

    /// The listed rows first, then the others in the app's order, minus the hidden; a missing or bad key is the app's own.
    static func rows(_ value: Any?) -> [WaqarMoreRow] {
        guard let list = value as? [Any] else { return ids.map { WaqarMoreRow(id: $0) } }
        var listed: [WaqarMoreRow] = []
        var seen = Set<String>()
        for entry in list {
            guard let fields = entry as? [String: Any], let id = fields["id"] as? String, !seen.contains(id) else { continue }
            let hidden = WaqarRemoteConfig.flag(fields["hidden"]) == true
            let title = WaqarPanelHome.text(fields["title"], max: 60)
            let subtitle = WaqarPanelHome.text(fields["subtitle"], max: 80)
            if ids.contains(id) {
                seen.insert(id)
                if hidden && !alwaysShown.contains(id) { continue }
                listed.append(WaqarMoreRow(id: id, title: title, subtitle: subtitle))
            } else if id.range(of: "^link-[a-z0-9-]{1,40}$", options: .regularExpression) != nil {
                seen.insert(id)
                guard !hidden, let title else { continue }
                listed.append(WaqarMoreRow(id: id, title: title, subtitle: subtitle, opens: WaqarOpens.parse(fields["opens"])))
            }
        }
        return listed + ids.filter { !seen.contains($0) }.map { WaqarMoreRow(id: $0) }
    }

    /// The rows as More draws them: a heading where a group starts (once per group), the cards alone, and the rows
    /// next to each other in one card. An owner's row belongs to the group before it. With the app's own order this is
    /// More as it was.
    static func blocks(_ rows: [WaqarMoreRow]) -> [WaqarMoreBlock] {
        var blocks: [WaqarMoreBlock] = []
        var run: [WaqarMoreRow] = []
        var group: String?
        var headed = Set<String>()
        func close() {
            if !run.isEmpty { blocks.append(.rows(run)) }
            run = []
        }
        for row in rows {
            let rowGroup = row.opens == nil ? groups[row.id] : group
            if rowGroup != group {
                close()
                group = rowGroup
                if let rowGroup, !headed.contains(rowGroup) {
                    headed.insert(rowGroup)
                    blocks.append(.heading(rowGroup))
                }
            }
            if cards.contains(row.id) {
                close()
                blocks.append(.card(row.id))
            } else {
                run.append(row)
            }
        }
        close()
        return blocks
    }
}

extension WaqarAppConfig {
    /// D243: More's rows in the panel's order (the app's own without the key); feature switches are applied by More.
    var moreRows: [WaqarMoreRow] { WaqarPanelMore.rows(value("more_rows")) }
}
