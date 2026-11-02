import XCTest
@testable import WaqarAdhkarCore

/// Bundled dataset: Hisn al-Muslim from the hisnmuslim.com API snapshot, approved by the owner (D16).
/// The gate itself is still tested on modified copies: nothing shows without every recorded field.
final class AdhkarCatalogTests: XCTestCase {
    private func catalog() throws -> AdhkarCatalog { try AdhkarCatalog.loadEditorialBundle() }
    private func firstText() throws -> AdhkarItem {
        try XCTUnwrap(catalog().entries.first { $0.segments?.allSatisfy { $0.quran == nil } == true })
    }
    private func firstWithQuran() throws -> AdhkarItem {
        try XCTUnwrap(catalog().entries.first { $0.segments?.contains { $0.quran != nil } == true })
    }

    func testReadBundledArabicUTF8() throws {
        let x = try catalog()
        XCTAssertEqual(x.language, "ar")
        XCTAssertEqual(x.schemaVersion, 2)
        XCTAssertTrue(x.entries.contains { $0.titleAr == "آية الكرسي" })
    }
    func testSchemaValid() throws { XCTAssertEqual(try catalog().errors(), []) }
    func testUniqueIDs() throws { let items = try catalog().entries; XCTAssertEqual(items.count, Set(items.map(\.id)).count) }

    func testCountsPerSection() throws {
        let c = try catalog()
        XCTAssertEqual(c.entries.count, 94)
        XCTAssertEqual(c.categories.count, 19)
        let counts = Dictionary(uniqueKeysWithValues: WaqarAdhkarSection.allCases.map { ($0, c.candidates(in: $0).count) })
        XCTAssertEqual(counts[.morning], 23, "chapter 27 without the evening-only item")
        XCTAssertEqual(counts[.evening], 24)
        XCTAssertEqual(counts[.afterPrayer], 8)
        XCTAssertEqual(counts[.sleepAndWaking], 17)
        XCTAssertEqual(counts[.mosque], 3)
        XCTAssertEqual(counts[.variousDuas], 19)
    }
    func testEverythingBundledIsReleasedWithAVerifiedQuranCorpus() throws {
        let c = try catalog()
        for section in WaqarAdhkarSection.allCases {
            XCTAssertEqual(c.releasedItems(in: section, verifiedQuranCorpus: true).count, c.candidates(in: section).count, "\(section)")
        }
        XCTAssertTrue(c.entries.allSatisfy { $0.reviewStatus == .approvedForRelease })
    }
    func testQuranPassagesNeedTheOfficialCorpus() throws {
        let c = try catalog()
        let withQuran = c.entries.filter { $0.segments?.contains { $0.quran != nil } == true }
        XCTAssertEqual(withQuran.count, 11)
        XCTAssertTrue(withQuran.allSatisfy { !$0.mayPublish(verifiedQuranCorpus: false) }, "never the site's spelling instead")
        XCTAssertEqual(c.releasedItems(in: .morning, verifiedQuranCorpus: false).count, 21)
    }
    func testKnownPassagesAndCounts() throws {
        let a = try catalog().entries
        let kursi = try XCTUnwrap(a.first { $0.id == "MORNING_H75" })
        XCTAssertEqual(kursi.segments?.compactMap(\.quran), [QuranPassage(surah: 2, fromAyah: 255, toAyah: 255)])
        XCTAssertEqual(kursi.repeatCount, 1)
        let quls = try XCTUnwrap(a.first { $0.id == "EVENING_H76" })
        XCTAssertEqual(quls.segments?.compactMap(\.quran).map(\.surah), [112, 113, 114])
        XCTAssertEqual(quls.repeatCount, 3)
        XCTAssertEqual(a.first { $0.id == "MORNING_H91" }?.repeatCount, 100)
        XCTAssertEqual(a.first { $0.id == "SLEEP_H101" }?.segments?.compactMap(\.quran), [QuranPassage(surah: 2, fromAyah: 285, toAyah: 286)])
        let travel = try XCTUnwrap(a.first { $0.id == "TRAVEL_H207" }?.segments?.compactMap(\.quran).first)
        XCTAssertEqual(travel, QuranPassage(surah: 43, fromAyah: 13, toAyah: 14, fromWord: 12), "starts at «سبحان الذي سخر»")
    }
    func testMorningAndEveningHaveDistinctKeysAndEveningOnlyItemStaysInTheEvening() throws {
        let a = try catalog().entries
        let m = Set(a.filter { $0.categoryId == "morning" }.map(\.id)), e = Set(a.filter { $0.categoryId == "evening" }.map(\.id))
        XCTAssertTrue(m.isDisjoint(with: e))
        XCTAssertFalse(m.contains("MORNING_H97"))
        XCTAssertTrue(e.contains("EVENING_H97"))
    }
    func testMorningAndEveningCountersIndependent() throws {
        let x = try catalog().categories
        XCTAssertEqual(x.first { $0.id == "morning" }?.resetBucket, "morning")
        XCTAssertEqual(x.first { $0.id == "evening" }?.resetBucket, "evening")
    }
    func testSourceRecordedForEveryEntry() throws {
        for item in try catalog().entries {
            XCTAssertEqual(item.source.onlineSource, "https://hisnmuslim.com/i/ar/\(item.source.chapterNumber)")
            XCTAssertNotNil(item.source.onlineItemId)
            XCTAssertEqual(item.review.reviewDate, "2026-11-02")
            XCTAssertEqual(item.rights.evidenceUrl, "https://hisnmuslim.com/api/husn.json")
        }
    }
    func testEverySourceCategoryMapsToExactlyOneOfTheSixSections() throws {
        let c = try catalog()
        XCTAssertEqual(c.unmappedCategoryIDs(), [])
        XCTAssertEqual(WaqarAdhkarSection.allCases.map(\.titleArabic),
                       ["أذكار الصباح", "أذكار المساء", "أذكار بعد الصلاة", "أذكار النوم والاستيقاظ", "أذكار المسجد", "أدعية متنوعة"])
        let all = WaqarAdhkarSection.allCases.flatMap { Array($0.sourceCategoryIDs) }
        XCTAssertEqual(all.count, Set(all).count, "no source category in two sections")
        XCTAssertEqual(WaqarAdhkarSection.allCases.reduce(0) { $0 + c.candidates(in: $1).count }, 94)
    }

    // MARK: - The gate still refuses anything incomplete

    func testNotPublishedWithoutReleaseFlag() throws {
        var x = try firstText(); x.publishApproved = false
        XCTAssertFalse(x.mayPublish(verifiedQuranCorpus: true))
        XCTAssertEqual(x.reviewStatus, .scholarReviewed)
    }
    func testNotPublishedWithoutReviewer() throws {
        var x = try firstText(); x.review.reviewer = "  "
        XCTAssertFalse(x.mayPublish(verifiedQuranCorpus: true))
    }
    func testNotPublishedWithoutPermissionProof() throws {
        var x = try firstText(); x.rights = ContentRights(status: "cleared_for_app_distribution", evidenceUrl: nil)
        XCTAssertFalse(x.mayPublish())
        x.rights = ContentRights(status: "cleared_for_app_distribution", evidenceUrl: "http://insecure.example")
        XCTAssertFalse(x.mayPublish())
    }
    func testQuranSegmentNeedsCorpusEvenWhenApproved() throws {
        let x = try firstWithQuran()
        XCTAssertFalse(x.mayPublish())
        XCTAssertTrue(x.mayPublish(verifiedQuranCorpus: true))
    }
    func testReviewStatusFollowsRecordedFieldsOnly() throws {
        var x = try firstText()
        x.publishApproved = false
        x.review = EditorialReview(textStatus: "pending", repeatStatus: "pending", reviewer: nil, reviewDate: nil)
        XCTAssertEqual(x.reviewStatus, .rightsCleared)
        x.rights = ContentRights(status: "pending_written_permission", evidenceUrl: nil)
        XCTAssertEqual(x.reviewStatus, .candidate)
        x.review.textStatus = "rejected"
        XCTAssertEqual(x.reviewStatus, .rejected)
    }
}
