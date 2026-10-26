import XCTest
@testable import WaqarAdhkarCore
final class AdhkarCatalogTests: XCTestCase {
    func testReadBundledArabicUTF8() throws { let x=try AdhkarCatalog.loadEditorialBundle(); XCTAssertEqual(x.language,"ar"); XCTAssertTrue(x.entries.contains { $0.titleAr.contains("آية") }) }
    func testSchemaValid() throws { XCTAssertTrue(try AdhkarCatalog.loadEditorialBundle().errors().isEmpty) }
    func testAllItemsPending() throws { XCTAssertTrue(try AdhkarCatalog.loadEditorialBundle().entries.allSatisfy { !$0.mayPublish() }) }
    func testRightsNotImplicit() throws { XCTAssertTrue(try AdhkarCatalog.loadEditorialBundle().entries.allSatisfy {$0.rights.status == "pending_written_permission"}) }
    func testUniqueIDs() throws { let items=try AdhkarCatalog.loadEditorialBundle().entries; XCTAssertEqual(items.count,Set(items.map { $0.id }).count) }
    func testMorningAndEveningHaveDistinctKeys() throws { let a=try AdhkarCatalog.loadEditorialBundle().entries; let m=Set(a.filter {$0.categoryId == "morning"}.map {$0.id}); let e=Set(a.filter {$0.categoryId == "evening"}.map {$0.id}); XCTAssertTrue(m.isDisjoint(with:e)) }
    func testMorningAndEveningCountersIndependent() throws { let x=try AdhkarCatalog.loadEditorialBundle().categories; XCTAssertEqual(x.first {$0.id == "morning"}?.resetBucket,"morning"); XCTAssertEqual(x.first {$0.id == "evening"}?.resetBucket,"evening") }
    func testQuranReferencesNoFakeBody() throws { XCTAssertTrue(try AdhkarCatalog.loadEditorialBundle().entries.filter {$0.quranRef != nil}.allSatisfy {$0.bodyAr == nil}) }
    func testAyahCannotPublishWithoutCorpus() throws { var x=try XCTUnwrap(AdhkarCatalog.loadEditorialBundle().entries.first {$0.quranRef != nil}); x.publishApproved=true; x.review=EditorialReview(textStatus:"approved",repeatStatus:"approved",reviewer:"Reviewer",reviewDate:"2026-10-26"); x.rights=ContentRights(status:"cleared_for_app_distribution",evidenceUrl:"https://example.org/proof"); XCTAssertFalse(x.mayPublish()) ; XCTAssertTrue(x.mayPublish(verifiedQuranCorpus:true)) }
    func testRegularCannotPublishWithoutReviewer() throws { var x=try XCTUnwrap(AdhkarCatalog.loadEditorialBundle().entries.first {$0.bodyAr != nil}); x.publishApproved=true; x.review=EditorialReview(textStatus:"approved",repeatStatus:"approved",reviewer:nil,reviewDate:"2026-10-26"); x.rights=ContentRights(status:"cleared_for_app_distribution",evidenceUrl:"https://example.org/proof"); XCTAssertFalse(x.mayPublish()) }
    func testRegularRequiresPermissionProof() throws { var x=try XCTUnwrap(AdhkarCatalog.loadEditorialBundle().entries.first {$0.bodyAr != nil}); x.publishApproved=true; x.review=EditorialReview(textStatus:"approved",repeatStatus:"approved",reviewer:"Reviewer",reviewDate:"2026-10-26"); x.rights=ContentRights(status:"cleared_for_app_distribution",evidenceUrl:nil); XCTAssertFalse(x.mayPublish()) }
    func testReviewedAndLicensedRegularMayPublish() throws { var x=try XCTUnwrap(AdhkarCatalog.loadEditorialBundle().entries.first {$0.bodyAr != nil}); x.publishApproved=true; x.review=EditorialReview(textStatus:"approved",repeatStatus:"approved",reviewer:"Reviewer",reviewDate:"2026-10-26"); x.rights=ContentRights(status:"cleared_for_app_distribution",evidenceUrl:"https://example.org/proof"); XCTAssertTrue(x.mayPublish()) }
    func testAfterPrayerAndPerformedPrayersNotConfused() throws { let a=try AdhkarCatalog.loadEditorialBundle().entries; XCTAssertTrue(a.filter {$0.categoryId == "after_prayer"}.allSatisfy { !$0.id.contains("PERFORMED") }) }
    func testSleepRepeatSequenceDistinctFromAfterPrayer() throws { let a=try AdhkarCatalog.loadEditorialBundle().entries; XCTAssertEqual(a.first {$0.id == "SLEEP_TAKBIR"}?.repeatCount,34); XCTAssertEqual(a.first {$0.id == "POST_TAKBIR"}?.repeatCount,33) }
    func testCorpusCountsAreThirtyFourCandidatesInEighteenCategories() throws {
        let c = try AdhkarCatalog.loadEditorialBundle()
        XCTAssertEqual(c.entries.count, 34); XCTAssertEqual(c.categories.count, 18)
    }
    func testEverySourceCategoryMapsToExactlyOneOfTheSixSections() throws {
        let c = try AdhkarCatalog.loadEditorialBundle()
        XCTAssertEqual(c.unmappedCategoryIDs(), [])
        XCTAssertEqual(WaqarAdhkarSection.allCases.map(\.titleArabic),
                       ["أذكار الصباح", "أذكار المساء", "أذكار بعد الصلاة", "أذكار النوم والاستيقاظ", "أذكار المسجد", "أدعية متنوعة"])
        let all = WaqarAdhkarSection.allCases.flatMap { Array($0.sourceCategoryIDs) }
        XCTAssertEqual(all.count, Set(all).count, "no source category in two sections")
        XCTAssertEqual(WaqarAdhkarSection.allCases.reduce(0) { $0 + c.candidates(in: $1).count }, 34)
    }
    func testNothingIsReleasedAndEveryCandidateIsStillCandidate() throws {
        let c = try AdhkarCatalog.loadEditorialBundle()
        for section in WaqarAdhkarSection.allCases {
            XCTAssertTrue(c.releasedItems(in: section, verifiedQuranCorpus: true).isEmpty, "\(section) must stay gated")
        }
        XCTAssertTrue(c.entries.allSatisfy { $0.reviewStatus == .candidate })
    }
    func testReviewStatusFollowsRecordedFieldsOnly() throws {
        var x = try XCTUnwrap(AdhkarCatalog.loadEditorialBundle().entries.first { $0.bodyAr != nil })
        x.rights = ContentRights(status: "cleared_for_app_distribution", evidenceUrl: "https://example.org/proof")
        XCTAssertEqual(x.reviewStatus, .rightsCleared)
        x.review = EditorialReview(textStatus: "approved", repeatStatus: "approved", reviewer: "Reviewer", reviewDate: "2026-10-26")
        XCTAssertEqual(x.reviewStatus, .scholarReviewed, "human review recorded, not yet approved for release")
        x.publishApproved = true
        XCTAssertEqual(x.reviewStatus, .approvedForRelease)
        x.review.textStatus = "rejected"
        XCTAssertEqual(x.reviewStatus, .rejected)
    }
    func testGovernmentLinksInAllEntries() throws { XCTAssertTrue(try AdhkarCatalog.loadEditorialBundle().entries.allSatisfy {$0.source.governmentReference.contains("risala.prh.gov.sa") && $0.source.secondaryGovernmentReference.contains("moia.gov.sa")}) }
}
