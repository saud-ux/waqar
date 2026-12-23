import Foundation

/// D243: the panel's key `daily`: `{"verses": ["13:28", …], "duas": ["37:100", …]}`, "surah:ayah" only. A list
/// with at least one good item takes the place of the one «آية اليوم» / «دعاء اليوم» pick from (the same day
/// rule); the widgets use the same lists. Verses not in the mushaf are left out where they are read.
struct WaqarPanelDaily: Equatable {
    var verses: [WaqarVerseKey]?
    var duas: [WaqarVerseKey]?

    static let limit = 400

    static func decode(_ value: Any?) -> WaqarPanelDaily {
        guard let fields = value as? [String: Any] else { return WaqarPanelDaily() }
        func keys(_ raw: Any?) -> [WaqarVerseKey]? {
            guard let list = raw as? [Any] else { return nil }
            var keys: [WaqarVerseKey] = []
            for item in list where keys.count < limit {
                guard let key = WaqarPanelContent.verse(item) else { continue }
                let verse = WaqarVerseKey(surah: key.surah, ayah: key.ayah)
                if !keys.contains(verse) { keys.append(verse) }
            }
            return keys.isEmpty ? nil : keys
        }
        return WaqarPanelDaily(verses: keys(fields["verses"]), duas: keys(fields["duas"]))
    }

    private static let cache = WaqarPanelCache<WaqarPanelDaily>()

    static var current: WaqarPanelDaily {
        cache.value(for: WaqarPanelContent.raw("daily")) { decode(WaqarPanelContent.json($0)) }
    }
}
