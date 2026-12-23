import Foundation

/// D243: the panel's key `share_texts`: `{"dua": […], "dhikr": […], "friday": […]}`. Each list, when it holds at
/// least one good item, takes the place of that list on the share page, in order. An item is "surah:ayah" or an
/// adhkar entry id; whether the verse is in the mushaf, or the dhikr may be shown, is decided where it is read.
enum WaqarPanelShareText: Equatable {
    case verse(WaqarVerseKey)
    case dhikr(String)
}

enum WaqarPanelShareTexts {
    static let kinds = ["dua", "dhikr", "friday"]
    static let limit = 60

    static func decode(_ value: Any?) -> [String: [WaqarPanelShareText]] {
        guard let fields = value as? [String: Any] else { return [:] }
        var result: [String: [WaqarPanelShareText]] = [:]
        for kind in kinds {
            guard let list = fields[kind] as? [Any] else { continue }
            var items: [WaqarPanelShareText] = []
            for raw in list where items.count < limit {
                let item: WaqarPanelShareText
                if let key = WaqarPanelContent.verse(raw) {
                    item = .verse(WaqarVerseKey(surah: key.surah, ayah: key.ayah))
                } else if let id = raw as? String, id.range(of: "^[A-Za-z0-9_-]{1,64}$", options: .regularExpression) != nil {
                    item = .dhikr(id)
                } else {
                    continue
                }
                if !items.contains(item) { items.append(item) }
            }
            if !items.isEmpty { result[kind] = items }
        }
        return result
    }

    private static let cache = WaqarPanelCache<[String: [WaqarPanelShareText]]>()

    /// The panel's list for this kind of card now; nil keeps the app's own.
    static func list(_ kind: String) -> [WaqarPanelShareText]? {
        cache.value(for: WaqarPanelContent.raw("share_texts")) { decode(WaqarPanelContent.json($0)) }[kind]
    }
}
