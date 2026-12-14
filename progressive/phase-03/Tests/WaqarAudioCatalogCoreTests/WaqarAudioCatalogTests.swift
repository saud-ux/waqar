import Foundation
import XCTest
@testable import WaqarAudioCatalogCore

final class WaqarAudioCatalogTests: XCTestCase {
    let names = ["ياسر الدوسري", "محمد صديق المنشاوي", "بدر التركي", "ماهر المعيقلي", "عبدالله البعيجان", "علي جابر"]
    private func moshaf(_ id: Int = 1, _ name: String = "حفص عن عاصم - مرتل", _ surahs: String? = "1,2,18", _ server: String? = "https://server11.mp3quran.net/hazza/", total: Int? = 3) -> ProviderMoshaf {
        ProviderMoshaf(id: id, name: name, server: server, surah_total: total, surah_list: surahs, moshaf_type: 11)
    }
    private func reciter(_ id: Int, _ name: String, _ moshafs: [ProviderMoshaf]?) -> ProviderReciter {
        ProviderReciter(id: id, name: name, moshaf: moshafs)
    }
    private func result(_ source: [ProviderReciter], _ idx: Int = 0) -> ResolvedReciter {
        WaqarReciterResolver.resolve(ProviderCatalog(reciters: source))[idx]
    }
    func testApprovedFiveNamesAndOrder() {
        XCTAssertEqual(WaqarApprovedAudio.reciters.map(\.nameArabic), names)
        XCTAssertEqual(Set(WaqarApprovedAudio.reciters.map(\.key)).count, 6, "D175 added علي جابر; D207 بدر التركي replaced هزاع البلوشي")
    }
    func testAdhanVoicesSeparateFromQuranReciters() {
        XCTAssertEqual(WaqarApprovedAudio.adhanVoicesArabic, ["ناصر القطامي", "ياسر الدوسري"])
        XCTAssertFalse(WaqarApprovedAudio.reciters.map(\.nameArabic).contains("ناصر القطامي"))
    }
    func testArabicNameNormalizationForCatalogOnly() {
        XCTAssertEqual(normalizedArabicName("يَاسِرُ   الدَّوْسَرِي"), "ياسر الدوسري")
        XCTAssertEqual(normalizedArabicName("مَاهِر المعيقلى"), "ماهر المعيقلي")
    }
    func testOfficialAPIDocumentationExampleHasOnly83Surahs() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/OFFICIAL_DOC_EXAMPLE_HAZZA_NOT_LIVE.json")
        let fixture = try JSONDecoder().decode(ProviderCatalog.self, from: Data(contentsOf: url))
        XCTAssertEqual(fixture.reciters.count, 1)
        let hazza = try XCTUnwrap(fixture.reciters.first?.moshaf?.first)
        XCTAssertEqual(hazza.validatedSurahs?.count, 83, "a partial list stays partial")
        XCTAssertEqual(hazza.validatedSurahs?.contains(2), false)
        // D207: هزاع البلوشي is no longer approved, so his catalog entry matches no approved reciter.
        let resolved = WaqarReciterResolver.resolve(fixture)
        XCTAssertEqual(resolved.count, names.count, "every approved reciter is listed, found or not (six)")
        XCTAssertEqual(resolved.map(\.status), Array(repeating: .missingFromCatalog, count: names.count))
        XCTAssertTrue(resolved.allSatisfy { $0.providerReciterID == nil })
    }
    func testExplicitlyPreserveMissingApprovedReciters() {
        let selections = WaqarReciterResolver.resolve(ProviderCatalog(reciters: []))
        XCTAssertEqual(selections.map(\.nameArabic), names)
        XCTAssertEqual(selections.map(\.status), Array(repeating: .missingFromCatalog, count: names.count))
    }
    func testAllFiveResolveOnlyWhenActuallyPresent() {
        let source = ProviderCatalog(reciters: names.enumerated().map { index, name in
            reciter(index + 10, name, [moshaf()])
        })
        let result = WaqarReciterResolver.resolve(source)
        XCTAssertEqual(result.map(\.status), Array(repeating: .listed, count: names.count))
        XCTAssertEqual(result.map(\.providerReciterID), Array(10..<(10 + names.count)))
        XCTAssertEqual(result[0].availableSurahs, [1,2,18])
    }
    func testMissingSurahListNeverAssumes114() {
        XCTAssertEqual(result([reciter(1,names[0],[moshaf(1,"حفص عن عاصم",nil)])]).status, .invalidSurahList)
    }
    func testCorruptedSurahListInvalidatesSelection() {
        for list in ["1,2,115", "0,1", "1,,2", "1,NaN,2", " "] {
            XCTAssertEqual(result([reciter(1,names[0],[moshaf(1,"حفص عن عاصم",list)])]).status, .invalidSurahList, list)
        }
    }
    func testPartialSurahsOnlyEnableThoseListed() {
        let chosen = result([reciter(1,names[0],[moshaf(1,"حفص عن عاصم","18,20",total:2)])])
        XCTAssertTrue(chosen.offersSurah(18))
        XCTAssertFalse(chosen.offersSurah(19))
        XCTAssertFalse(chosen.offersSurah(115))
        XCTAssertEqual(chosen.availableSurahs, [18,20])
    }
    func testNonHafsRecordingRejected() {
        XCTAssertEqual(result([reciter(1,names[0],[moshaf(1,"ورش عن نافع")])]).status, .noHafsRecording)
    }
    func testBestAvailableHafsSelectedWithoutGuessing() {
        let short = moshaf(42,"حفص عن عاصم","1",total:1)
        let long = moshaf(11,"حفص عن عاصم","1,2,3,18",total:4)
        let chosen = result([reciter(1,names[0],[short,long])])
        XCTAssertEqual(chosen.providerMoshafID, 11)
        XCTAssertEqual(chosen.availableSurahs.count, 4)
    }
    func testTieBreakOnMoshafIDIsDeterministic() {
        let chosen = result([reciter(1,names[0],[moshaf(31),moshaf(23)])])
        XCTAssertEqual(chosen.providerMoshafID, 23)
    }
    func testMissingAndUntrustedServerIsUnavailable() {
        for url in ["http://server11.mp3quran.net/", "https://evil.test/", "https://mp3quran.net.evil.test/", nil, "https://foo:pass@server11.mp3quran.net/", "https://server11.mp3quran.net/?a=1"] {
            XCTAssertEqual(result([reciter(1,names[0],[moshaf(1,"حفص عن عاصم","1,2",url)])]).status, .unsafeServer, url ?? "nil")
        }
    }
    func testNoAmbiguousReciterMapping() {
        let duplicated = [reciter(5,names[0],[moshaf()]),reciter(6,names[0],[moshaf()])]
        let chosen = result(duplicated)
        XCTAssertEqual(chosen.status, .ambiguousName)
        XCTAssertNil(chosen.providerReciterID)
    }
    func testDisagreementOnSurahTotalIsFlagged() {
        let chosen = result([reciter(1,names[0],[moshaf(1,"حفص عن عاصم","1,2",total:114)])])
        XCTAssertEqual(chosen.availableSurahs.count, 2)
        XCTAssertEqual(chosen.metadataWarning,"provider_surah_total_mismatch_use_surah_list")
    }
    func testOptionalNullMoshafSchemaDoesNotCrash() throws {
        let json = #"{"reciters":[{"id":13,"name":"ياسر الدوسري","moshaf":null}]}"#
        let source=try JSONDecoder().decode(ProviderCatalog.self,from: Data(json.utf8))
        XCTAssertEqual(result(source.reciters).status,.noHafsRecording)
    }
    func testUnexpectedSchemaFailsDecode() {
        XCTAssertThrowsError(try JSONDecoder().decode(ProviderCatalog.self,from: Data(#"{"reciters":"bad"}"#.utf8)))
    }
}

private struct StubClient: CatalogHTTPClient {
    let response: CatalogFetchResponse?
    let failure: Error?
    func fetch(_ url: URL) async throws -> CatalogFetchResponse {
        if let failure { throw failure }
        return response!
    }
}

final class WaqarCatalogRepositoryTests: XCTestCase {
    private func tempCache() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("waqar_phase03_"+UUID().uuidString, isDirectory:true)
            .appendingPathComponent("catalog.json")
    }
    private let demo = #"{"reciters":[{"id":254,"name":"بدر التركي","moshaf":[{"id":254,"name":"حفص عن عاصم","server":"https://server11.mp3quran.net/hazza/","surah_total":1,"surah_list":"18"}]}]}"#
    private func repo(_ cache: URL, _ data: String? = nil, status: Int = 200, mime: String? = "application/json", failure: Error? = nil) -> WaqarAudioCatalogRepository {
        WaqarAudioCatalogRepository(cacheURL: cache, client: StubClient(response: data.map { CatalogFetchResponse(data:Data($0.utf8),statusCode:status,contentType:mime) }, failure: failure))
    }
    func testFirstFetchWritesCacheAndOfflineFallbackWorks() async throws {
        let cache=tempCache(); defer { try? FileManager.default.removeItem(at:cache.deletingLastPathComponent()) }
        let online=repo(cache,demo)
        let t=Date(timeIntervalSince1970:1_800_000_000)
        let first=try await online.refresh(at:t)
        XCTAssertEqual(first.source,.network)
        XCTAssertEqual(first.ownerReciters[2].status,.listed)
        let offline=repo(cache,failure:WaqarCatalogError.badPayload)
        let second=try await offline.refresh()
        XCTAssertEqual(second.source,.localCache)
        XCTAssertEqual(second.fetchedAt,t)
        XCTAssertEqual(second.ownerReciters[2].providerReciterID,254)
    }
    func testCorruptResponseDoesNotDestroyValidCache() async throws {
        let cache=tempCache(); defer { try? FileManager.default.removeItem(at:cache.deletingLastPathComponent()) }
        _ = try await repo(cache,demo).refresh()
        let before=try Data(contentsOf:cache)
        let fetched=try await repo(cache,#"{"reciters":"incorrect"}"#).refresh()
        XCTAssertEqual(fetched.source,.localCache)
        XCTAssertEqual(try Data(contentsOf:cache), before)
    }
    func testServerErrorFallsBackWithoutLosingReciters() async throws {
        let cache=tempCache(); defer { try? FileManager.default.removeItem(at:cache.deletingLastPathComponent()) }
        _=try await repo(cache,demo).refresh()
        let fallback = try await repo(cache,"server error",status:502,mime:"text/plain").refresh()
        XCTAssertEqual(fallback.source,.localCache)
    }
    func testInvalidContentTypeWithoutCacheFails() async {
        do { _=try await repo(tempCache(),"<html>no</html>",mime:"text/html").refresh(); XCTFail("should reject") }
        catch { XCTAssertEqual(error as? WaqarCatalogError,.badContentType) }
    }
    func testOversizeRejectedWithoutCache() async {
        let blob=" ".padding(toLength:8_000_001,withPad:" ",startingAt:0)
        do { _=try await repo(tempCache(),blob).refresh(); XCTFail("should reject") }
        catch { XCTAssertEqual(error as? WaqarCatalogError,.tooLarge) }
    }
    func testBadStatusWithoutCacheFails() async {
        do { _=try await repo(tempCache(),"{}",status:401).refresh(); XCTFail("should reject") }
        catch { XCTAssertEqual(error as? WaqarCatalogError,.badHTTPStatus(401)) }
    }
    func testCorruptCacheCannotBeUsedAsFallback() async throws {
        let cache=tempCache(); defer { try? FileManager.default.removeItem(at:cache.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at:cache.deletingLastPathComponent(),withIntermediateDirectories:true)
        try Data("bad json".utf8).write(to:cache)
        do { _=try await repo(cache,failure:WaqarCatalogError.badPayload).refresh(); XCTFail("should reject") }
        catch { XCTAssertEqual(error as? WaqarCatalogError,.badPayload) }
        XCTAssertEqual(try Data(contentsOf:cache),Data("bad json".utf8))
    }
    func testNoCacheIsExplicitlyReported() async {
        let r=repo(tempCache(),demo)
        do { _=try await r.loadCached(); XCTFail("expected no cache") }
        catch { XCTAssertEqual(error as? WaqarCatalogError,.missingCache) }
    }
}

final class WaqarRightsGateTests: XCTestCase {
    func testPendingOrMissingRightsBlockStreaming() {
        let gate=WaqarAudioRightsGate(records: [.init(assetID:"track1",sourceURL:"https://server11.mp3quran.net/hazza/018.mp3", status:.pending,allowedUses:[.streaming],permissionBasis:nil,evidenceReference:nil)])
        XCTAssertThrowsError(try gate.authorize(assetID:"track1",for:.streaming))
        XCTAssertThrowsError(try gate.authorize(assetID:"not-listed",for:.streaming))
    }
    func testClearedStreamingDoesNotImplyPermissionToDownloadOrBundle() throws {
        let gate=WaqarAudioRightsGate(records: [.init(assetID:"reviewed",sourceURL:"https://server11.mp3quran.net/hazza/018.mp3",status:.cleared,allowedUses:[.streaming],permissionBasis:"documented permission",evidenceReference:"internal-permission-id")])
        XCTAssertNotNil(try gate.authorize(assetID:"reviewed",for:.streaming))
        XCTAssertThrowsError(try gate.authorize(assetID:"reviewed",for:.download))
        XCTAssertThrowsError(try gate.authorize(assetID:"reviewed",for:.bundled))
        XCTAssertThrowsError(try gate.authorize(assetID:"reviewed",for:.notificationSound))
    }
    func testClearanceNeedsRecordedEvidence() {
        let gate=WaqarAudioRightsGate(records:[.init(assetID:"bad",sourceURL:"https://server11.mp3quran.net/hazza/018.mp3",status:.cleared,allowedUses:[.streaming],permissionBasis:" ",evidenceReference:" ")])
        XCTAssertThrowsError(try gate.authorize(assetID:"bad",for:.streaming))
    }
}
