import Foundation
public struct QuranPassage: Codable, Equatable {
    public let surah: Int; public let fromAyah: Int; public let toAyah: Int
    /// 1-based word of `fromAyah` where the recited passage starts (nil = the whole verse).
    public let fromWord: Int?
    public init(surah: Int, fromAyah: Int, toAyah: Int, fromWord: Int? = nil) {
        self.surah = surah; self.fromAyah = fromAyah; self.toAyah = toAyah; self.fromWord = fromWord
    }
}
/// One piece of a dhikr: the source's own words, or a Quran passage shown from the official text.
public struct DhikrSegment: Codable, Equatable {
    public let text: String?
    public let quran: QuranPassage?
    public init(text: String? = nil, quran: QuranPassage? = nil) { self.text = text; self.quran = quran }
}
public struct DhikrSource: Codable, Equatable {
    public let work: String; public let author: String; public let chapterNumber: Int
    public let governmentReference: String; public let secondaryGovernmentReference: String
    /// Where the text was taken from (hisnmuslim.com chapter page) and the item id there.
    public let onlineSource: String?; public let onlineItemId: Int?
}
public struct EditorialReview: Codable, Equatable { public var textStatus: String; public var repeatStatus: String; public var reviewer: String?; public var reviewDate: String? }
public struct ContentRights: Codable, Equatable { public var status: String; public var evidenceUrl: String? }
public struct AdhkarItem: Codable, Identifiable, Equatable {
    public let id: String
    public let categoryId: String
    public let titleAr: String
    public let bodyAr: String?
    public let quranRef: QuranPassage?
    /// Mixed text + Quran content (schema 2). Exactly one of bodyAr, quranRef, segments is set.
    public let segments: [DhikrSegment]?
    public let repeatCount: Int
    public let source: DhikrSource
    public var review: EditorialReview
    public var rights: ContentRights
    public let notes: String
    public var publishApproved: Bool
    // Do not show unreviewed text, unlicensed edition material, or unverified Quran verses.
    public func mayPublish(verifiedQuranCorpus: Bool = false) -> Bool {
        guard publishApproved, review.textStatus == "approved", review.repeatStatus == "approved",
              let reviewer = review.reviewer, !reviewer.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
              let reviewDate = review.reviewDate, !reviewDate.isEmpty,
              rights.status == "cleared_for_app_distribution", let evidence = rights.evidenceUrl,
              let url = URL(string:evidence), url.scheme == "https", url.host != nil,
              repeatCount > 0 && repeatCount <= 1000 else { return false }
        if let segments {
            guard bodyAr == nil, quranRef == nil, !segments.isEmpty else { return false }
            for segment in segments {
                switch (segment.text, segment.quran) {
                case let (text?, nil): if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
                case (nil, _?): if !verifiedQuranCorpus { return false }
                default: return false
                }
            }
            return true
        }
        if let text = bodyAr { return !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && quranRef == nil }
        return quranRef != nil && verifiedQuranCorpus
    }
}
public struct AdhkarCategory: Codable, Identifiable { public let id: String; public let titleAr: String; public let hisnChapterNumber: Int; public let resetBucket: String }
public struct AdhkarCatalog: Codable {
    public let schemaVersion: Int
    public let datasetId: String
    public let generatedOn: String
    public let language: String
    public let publicationStatus: String
    public let primaryGovernmentSource: String
    public let secondaryGovernmentSource: String
    public let limitations: String
    public let categories: [AdhkarCategory]
    public let entries: [AdhkarItem]
    public static func loadEditorialBundle() throws -> Self {
        guard let url = Bundle.module.url(forResource: "waqar_adhkar_candidates_ar", withExtension: "json") else { throw CatalogError.missingResource }
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf:url))
    }
    public func errors() -> [String] {
        var issues: [String] = []
        if !(1...2).contains(schemaVersion) || language != "ar" { issues.append("invalid_dataset_version_or_locale") }
        let ids=entries.map { $0.id }
        if Set(ids).count != ids.count { issues.append("duplicate_ids") }
        let categoriesById=Dictionary(uniqueKeysWithValues:categories.map { ($0.id,$0.hisnChapterNumber) })
        for item in entries {
            if item.repeatCount < 1 || item.repeatCount > 1000 { issues.append("bad_repeat_"+item.id) }
            if categoriesById[item.categoryId] != item.source.chapterNumber { issues.append("bad_chapter_"+item.id) }
            if [item.bodyAr != nil, item.quranRef != nil, item.segments != nil].filter({ $0 }).count != 1 { issues.append("bad_text_mode_"+item.id) }
            for segment in item.segments ?? [] where (segment.text == nil) == (segment.quran == nil) { issues.append("bad_segment_"+item.id) }
            let refs = [item.quranRef].compactMap { $0 } + (item.segments ?? []).compactMap(\.quran)
            for r in refs where r.surah < 1 || r.surah > 114 || r.fromAyah < 1 || r.toAyah < r.fromAyah || (r.fromWord ?? 1) < 1 { issues.append("bad_ayah_"+item.id) }
        }
        return issues
    }
    public enum CatalogError: Error { case missingResource }
}
