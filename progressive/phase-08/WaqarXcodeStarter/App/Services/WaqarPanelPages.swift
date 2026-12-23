import Foundation

/// D243: one block of an owner's page. A verse or dhikr carries only its reference: its words come from the bundled
/// mushaf and adhkar file, never from the panel.
enum WaqarPageBlock: Equatable {
    case heading(String)
    case paragraph(String)
    case image(String)
    case button(String, WaqarOpens)
    case verse(surah: Int, ayah: Int)
    case dhikr(String)
}

/// D243 `pages`: a plain page the owner writes, opened by `opens: "page:<id>"`.
struct WaqarPanelPage: Equatable, Identifiable {
    let id: String
    let title: String
    let blocks: [WaqarPageBlock]
}

enum WaqarPanelPages {
    static let maxPages = 20
    static let maxBlocks = 30

    static func isID(_ text: String) -> Bool { text.range(of: "^[a-z0-9-]{1,40}$", options: .regularExpression) != nil }

    /// The pages that can open, in order: a bad page is skipped, a hidden one left out.
    static func pages(_ value: Any?) -> [WaqarPanelPage] {
        guard let list = value as? [Any] else { return [] }
        var pages: [WaqarPanelPage] = []
        var seen = Set<String>()
        for entry in list.prefix(maxPages) {
            guard let fields = entry as? [String: Any], let id = fields["id"] as? String, isID(id), !seen.contains(id),
                  let title = WaqarPanelHome.text(fields["title"], max: 60) else { continue }
            seen.insert(id)
            guard WaqarRemoteConfig.flag(fields["hidden"]) != true else { continue }
            let blocks = ((fields["blocks"] as? [Any]) ?? []).prefix(maxBlocks).compactMap(block)
            pages.append(WaqarPanelPage(id: id, title: title, blocks: blocks))
        }
        return pages
    }

    static func block(_ value: Any) -> WaqarPageBlock? {
        guard let fields = value as? [String: Any] else { return nil }
        if let text = WaqarPanelHome.text(fields["h"], max: 60) { return .heading(text) }
        if let text = WaqarPanelHome.text(fields["p"], max: 1200) { return .paragraph(text) }
        if let path = WaqarPanelFiles.path(fields["image"]) { return .image(path) }
        if let label = WaqarPanelHome.text(fields["button"], max: 60) {
            let opens = WaqarOpens.parse(fields["opens"])
            return opens == .none ? nil : .button(label, opens)
        }
        if let key = verse(fields["verse"]) { return .verse(surah: key.surah, ayah: key.ayah) }
        if let id = (fields["dhikr"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
           id.range(of: "^[A-Za-z0-9_-]{1,60}$", options: .regularExpression) != nil { return .dhikr(id) }
        return nil
    }

    /// "2:255" → (2, 255); whether the verse exists is checked against the mushaf when the page is drawn.
    static func verse(_ value: Any?) -> (surah: Int, ayah: Int)? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              text.range(of: "^[0-9]{1,3}:[0-9]{1,3}$", options: .regularExpression) != nil else { return nil }
        let parts = text.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (1...114).contains(parts[0]), parts[1] >= 1 else { return nil }
        return (parts[0], parts[1])
    }
}

extension WaqarAppConfig {
    /// D243: the owner's pages that can open now.
    var panelPages: [WaqarPanelPage] { WaqarPanelPages.pages(value("pages")) }
}
