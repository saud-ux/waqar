import Foundation
import WaqarWords

/// D243: the panel's key `occasions`: `[{"id","title"?,"month":1–12,"day":1–30,"hidden"?}]`. The six built-in
/// occasions can be renamed, moved or hidden; new ones ("o-<a-z0-9->", with title, month and day) are added.
/// Shown in the Hijri calendar like the app's own. A missing or bad key keeps the app's own six.
struct WaqarPanelOccasions: Equatable {
    struct Occasion: Equatable {
        let id: String
        let month: Int
        let day: Int
        /// The app's own Arabic name (shown through tr()), or nil for the panel's title.
        let ownName: String?
        /// The panel's title, as written.
        let title: String?

        var key: Int { month * 100 + day }
        /// Its name in the language on screen, or the panel's as written.
        var shownTitle: String { title ?? ownName.map { tr($0) } ?? "" }
    }

    static let builtIns: [(id: String, month: Int, day: Int, name: String)] = [
        ("hijri_new_year", 1, 1, "رأس السنة الهجرية"),
        ("ashura", 1, 10, "يوم عاشوراء"),
        ("ramadan_start", 9, 1, "بداية شهر رمضان"),
        ("eid_al_fitr", 10, 1, "عيد الفطر"),
        ("arafah", 12, 9, "يوم عرفة"),
        ("eid_al_adha", 12, 10, "عيد الأضحى"),
    ]
    static let limit = 60

    /// In the panel's order, then the built-ins it does not list.
    var occasions: [Occasion] = WaqarPanelOccasions.builtIns.map {
        Occasion(id: $0.id, month: $0.month, day: $0.day, ownName: $0.name, title: nil)
    }

    static func decode(_ value: Any?) -> WaqarPanelOccasions {
        guard let list = value as? [Any] else { return WaqarPanelOccasions() }
        var shown: [Occasion] = []
        var seen = Set<String>()
        for item in list where shown.count < limit {
            guard let fields = item as? [String: Any], let id = fields["id"] as? String, !seen.contains(id) else { continue }
            let title = WaqarPanelContent.text(fields["title"], limit: 60)
            let month = WaqarPanelContent.number(fields["month"], in: 1...12)
            let day = WaqarPanelContent.number(fields["day"], in: 1...30)
            let hidden = WaqarRemoteConfig.flag(fields["hidden"]) == true
            if let own = builtIns.first(where: { $0.id == id }) {
                seen.insert(id)
                guard !hidden else { continue }
                let moved = month != nil && day != nil
                shown.append(Occasion(id: id, month: moved ? month! : own.month, day: moved ? day! : own.day,
                                      ownName: own.name, title: title))
            } else if id.range(of: "^o-[a-z0-9-]{1,40}$", options: .regularExpression) != nil,
                      let title, let month, let day {
                seen.insert(id)
                if !hidden { shown.append(Occasion(id: id, month: month, day: day, ownName: nil, title: title)) }
            }
        }
        for own in builtIns where !seen.contains(own.id) {
            shown.append(Occasion(id: own.id, month: own.month, day: own.day, ownName: own.name, title: nil))
        }
        return WaqarPanelOccasions(occasions: shown)
    }

    /// The occasions on this Hijri day, in order (month × 100 + day).
    func on(_ key: Int) -> [Occasion] { occasions.filter { $0.key == key } }

    /// What the calendar writes on the day: the names joined, or nil.
    func title(_ key: Int) -> String? {
        let names = on(key).map(\.shownTitle).filter { !$0.isEmpty }
        return names.isEmpty ? nil : names.joined(separator: " · ")
    }

    private static let cache = WaqarPanelCache<WaqarPanelOccasions>()

    static var current: WaqarPanelOccasions {
        cache.value(for: WaqarPanelContent.raw("occasions")) { decode(WaqarPanelContent.json($0)) }
    }
}
