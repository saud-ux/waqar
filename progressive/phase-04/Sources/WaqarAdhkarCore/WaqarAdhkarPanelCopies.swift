import Foundation

// D243: the control panel changes counts, texts and the order, and adds entries. The app builds changed
// copies with these; the bundled file and the release gate (`mayPublish`) stay as they are.

public extension AdhkarItem {
    /// An entry the owner added from the control panel (id "x-…"): their own words, count and source line.
    /// The owner approves it by publishing it, so it passes the gate like an approved entry.
    static func panelEntry(id: String, categoryId: String, chapterNumber: Int, text: String, count: Int,
                           source: String, publishedOn: String) -> AdhkarItem {
        AdhkarItem(id: id, categoryId: categoryId, titleAr: String(text.prefix(40)), bodyAr: text, quranRef: nil,
                   segments: nil, repeatCount: count,
                   source: DhikrSource(work: source, author: "", chapterNumber: chapterNumber, governmentReference: "",
                                       secondaryGovernmentReference: "", onlineSource: nil, onlineItemId: nil),
                   review: EditorialReview(textStatus: "approved", repeatStatus: "approved",
                                           reviewer: "owner, control panel (D243)", reviewDate: publishedOn),
                   rights: ContentRights(status: "cleared_for_app_distribution", evidenceUrl: "https://waqarapp.com"),
                   notes: "D243: added from the control panel", publishApproved: true)
    }

    /// True when a Quran passage is part of it (its words are never typed by hand).
    var hasQuran: Bool { quranRef != nil || (segments ?? []).contains { $0.quran != nil } }

    /// The same entry with another count and/or its own words (only when it has no Quran passage).
    func changed(count: Int? = nil, text: String? = nil) -> AdhkarItem {
        let ownText = hasQuran ? nil : text
        return AdhkarItem(id: id, categoryId: categoryId, titleAr: titleAr,
                          bodyAr: ownText ?? bodyAr, quranRef: quranRef, segments: ownText == nil ? segments : nil,
                          repeatCount: count ?? repeatCount, source: source, review: review, rights: rights,
                          notes: notes, publishApproved: publishApproved)
    }
}

public extension AdhkarCatalog {
    /// The same catalog with other entries, in their order.
    func with(entries: [AdhkarItem]) -> AdhkarCatalog {
        AdhkarCatalog(schemaVersion: schemaVersion, datasetId: datasetId, generatedOn: generatedOn, language: language,
                      publicationStatus: publicationStatus, primaryGovernmentSource: primaryGovernmentSource,
                      secondaryGovernmentSource: secondaryGovernmentSource, limitations: limitations,
                      categories: categories, entries: entries)
    }
}
