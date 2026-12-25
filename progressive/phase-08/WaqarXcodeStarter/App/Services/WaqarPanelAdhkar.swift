import Foundation
import WaqarAdhkarCore
import WaqarWords

/// D243: the panel's key `adhkar`: the order, names and hiding of the nine sections, an entry's count, hiding,
/// words and source line, the order inside a section, and entries the owner adds. `WaqarPanelAdhkar()` is the
/// app as it is. Same rules as Android.
struct WaqarPanelAdhkar: Equatable {
    struct Change: Equatable {
        var count: Int?
        var hidden = false
        var text: String?
        var source: String?
    }

    struct Added: Equatable {
        let id: String
        let section: WaqarAdhkarSection
        let text: String
        let count: Int
        let source: String
    }

    /// The sections shown, in order (at least one).
    var sections: [WaqarAdhkarSection] = WaqarAdhkarSection.allCases
    var titles: [WaqarAdhkarSection: String] = [:]
    var entries: [String: Change] = [:]
    var order: [WaqarAdhkarSection: [String]] = [:]
    var added: [Added] = []

    static let textLimit = 1500
    static let sourceLimit = 200

    /// The category an added entry is filed under, so the section shows it (one of the section's own).
    static func category(for section: WaqarAdhkarSection) -> String {
        switch section {
        case .morning: return "morning"
        case .evening: return "evening"
        case .afterPrayer: return "after_prayer"
        case .sleepAndWaking: return "sleep"
        case .mosque: return "mosque_entry"
        case .variousDuas: return "distress"
        case .hajjUmrah: return "hajj_talbiyah"
        case .ruqyah: return "ruqyah_sunnah"
        case .sickness: return "sick_wellbeing"
        }
    }

    static func decode(_ value: Any?) -> WaqarPanelAdhkar {
        var result = WaqarPanelAdhkar()
        guard let fields = value as? [String: Any] else { return result }

        if let list = fields["sections"] as? [Any] {
            var listed: [WaqarAdhkarSection] = []
            var hidden = Set<WaqarAdhkarSection>()
            for item in list {
                guard let one = item as? [String: Any], let id = one["id"] as? String,
                      let section = WaqarAdhkarSection(rawValue: id), !listed.contains(section) else { continue }
                listed.append(section)
                if let title = WaqarPanelContent.text(one["title"], limit: 60) { result.titles[section] = title }
                if WaqarRemoteConfig.flag(one["hidden"]) == true { hidden.insert(section) }
            }
            let all = listed + WaqarAdhkarSection.allCases.filter { !listed.contains($0) }
            let shown = all.filter { !hidden.contains($0) }
            result.sections = shown.isEmpty ? all : shown
        }

        if let list = fields["entries"] as? [String: Any] {
            for (id, item) in list {
                guard id.range(of: "^[A-Za-z0-9_-]{1,64}$", options: .regularExpression) != nil,
                      let one = item as? [String: Any] else { continue }
                let change = Change(count: WaqarPanelContent.number(one["count"], in: 1...100),
                                    hidden: WaqarRemoteConfig.flag(one["hidden"]) == true,
                                    text: WaqarPanelContent.text(one["text"], limit: textLimit),
                                    source: WaqarPanelContent.text(one["source"], limit: sourceLimit))
                if change != Change() { result.entries[id] = change }
            }
        }

        if let list = fields["added"] as? [Any] {
            for item in list {
                guard let one = item as? [String: Any], let id = one["id"] as? String,
                      id.range(of: "^x-[a-z0-9-]{1,40}$", options: .regularExpression) != nil,
                      !result.added.contains(where: { $0.id == id }),
                      let sectionID = one["section"] as? String, let section = WaqarAdhkarSection(rawValue: sectionID),
                      let text = WaqarPanelContent.text(one["text"], limit: textLimit),
                      let count = WaqarPanelContent.number(one["count"], in: 1...100),
                      let source = WaqarPanelContent.text(one["source"], limit: sourceLimit) else { continue }
                result.added.append(Added(id: id, section: section, text: text, count: count, source: source))
            }
        }

        if let list = fields["order"] as? [String: Any] {
            for (sectionID, ids) in list {
                guard let section = WaqarAdhkarSection(rawValue: sectionID), let ids = ids as? [Any] else { continue }
                var seen: [String] = []
                for id in ids.compactMap({ $0 as? String }) where !seen.contains(id) { seen.append(id) }
                if !seen.isEmpty { result.order[section] = seen }
            }
        }
        return result
    }

    /// The bundled catalog with these changes: hidden entries left out, counts and words changed, added entries
    /// in their section, each section's listed entries first. The release gate still decides what shows.
    func apply(to catalog: AdhkarCatalog, publishedOn: String = "2026-12-23") -> AdhkarCatalog {
        if entries.isEmpty && added.isEmpty && order.isEmpty { return catalog }
        var items: [AdhkarItem] = catalog.entries.compactMap { item -> AdhkarItem? in
            guard let change = entries[item.id] else { return item }
            if change.hidden { return nil }
            return change.count == nil && change.text == nil ? item : item.changed(count: change.count, text: change.text)
        }
        let known = Set(catalog.entries.map(\.id))
        for one in added where !known.contains(one.id) && entries[one.id]?.hidden != true {
            let category = Self.category(for: one.section)
            let chapter = catalog.categories.first { $0.id == category }?.hisnChapterNumber ?? 0
            items.append(.panelEntry(id: one.id, categoryId: category, chapterNumber: chapter, text: one.text,
                                     count: entries[one.id]?.count ?? one.count, source: one.source, publishedOn: publishedOn))
        }
        return catalog.with(entries: ordered(items))
    }

    /// Per section, the listed ids first in the listed order, then the others as they were.
    private func ordered(_ items: [AdhkarItem]) -> [AdhkarItem] {
        guard !order.isEmpty else { return items }
        var result: [AdhkarItem] = []
        var placed = Set<String>()
        for section in WaqarAdhkarSection.allCases {
            let inSection = items.filter { WaqarAdhkarSection.section(forSourceCategory: $0.categoryId) == section }
            for id in order[section] ?? [] {
                if let item = inSection.first(where: { $0.id == id }), placed.insert(id).inserted { result.append(item) }
            }
            for item in inSection where placed.insert(item.id).inserted { result.append(item) }
        }
        for item in items where placed.insert(item.id).inserted { result.append(item) }
        return result
    }

    /// The source line the panel gives this entry (its own, or an added entry's), as written.
    func sourceLine(_ id: String) -> String? {
        entries[id]?.source ?? added.first { $0.id == id }?.source
    }

    func title(_ section: WaqarAdhkarSection) -> String { titles[section] ?? section.title }

    // MARK: - What the app shows now

    private static let cache = WaqarPanelCache<WaqarPanelAdhkar>()
    private static let catalogCache = WaqarPanelCache<AdhkarCatalog?>()

    /// The panel's `adhkar` key now (the app's own off the main thread).
    static var current: WaqarPanelAdhkar {
        cache.value(for: WaqarPanelContent.raw("adhkar")) { decode(WaqarPanelContent.json($0)) }
    }

    /// The bundled catalog with the panel's changes now.
    static func catalog(from bundled: AdhkarCatalog?) -> AdhkarCatalog? {
        guard let bundled else { return nil }
        let data = WaqarPanelContent.raw("adhkar")
        guard data != nil else { return bundled }
        return catalogCache.value(for: data) { decode(WaqarPanelContent.json($0)).apply(to: bundled) }
    }
}

extension WaqarAdhkarSection {
    /// D243: the panel's name for the section, as written, or the app's own in the language on screen.
    var shownTitle: String { WaqarPanelAdhkar.current.title(self) }
}
