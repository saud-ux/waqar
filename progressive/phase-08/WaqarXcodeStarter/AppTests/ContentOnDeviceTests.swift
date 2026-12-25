import XCTest
import WaqarQuranCore
import WaqarAdhkarCore
import WaqarAudioCatalogCore
import WaqarLocalStateCore

/// Runs on the iOS Simulator against the SAME bundled resources the app ships:
/// the owner-approved KFGQPC Hafs v15.0 database and the MP3Quran metadata snapshot.
@MainActor
final class QuranLibraryOnDeviceTests: XCTestCase {
    /// The test bundle carries the same waqar_hafs.sqlite resource as the app.
    private var library: WaqarQuranLibrary { WaqarQuranLibrary(bundle: Bundle(for: QuranLibraryOnDeviceTests.self)) }

    func testBundledOfficialDatabaseOpensThroughThePublicationGate() {
        XCTAssertEqual(library.availability, .available)
        XCTAssertEqual(library.surahs.count, 114)
        XCTAssertEqual(library.surahs.reduce(0) { $0 + $1.ayahCount }, 6236)
        XCTAssertEqual(library.juzStarts.count, 30)
        XCTAssertEqual(library.surahs.last?.firstPage, 604)
    }

    func testOfficialJuzBoundariesAndPagesAreKept() {
        let juz4 = library.juzStarts[3]
        XCTAssertEqual([juz4.surah, juz4.ayah, juz4.page], [3, 92, 62], "Madinah Mushaf boundary from the official data")
        XCTAssertEqual(library.juz(forPage: 62), 4)
        XCTAssertEqual(library.page(1).map(\.ayah), Array(1...7), "al-Fatihah fills page 1")
        XCTAssertEqual(library.page(604).last?.surah, 114)
        XCTAssertEqual(library.page(605).count, 0)
    }

    func testVerseTextIsTheUnmodifiedOfficialString() throws {
        let fatiha2 = try XCTUnwrap(library.verse(WaqarVerseKey(surah: 1, ayah: 2)))
        XCTAssertTrue(fatiha2.uthmaniText.hasSuffix("\u{06DD}\u{0662}"), "official end-of-ayah mark and number kept")
        XCTAssertEqual(fatiha2.imlaeiText, "الحمد لله رب العالمين")
        // U+06DD is a grapheme "Prepend" mark that fuses with the following digit into one Character,
        // so Character-level String.contains cannot see it alone. Check Unicode scalars instead.
        let basmala = try XCTUnwrap(library.basmalaHeading)
        let fatiha1 = try XCTUnwrap(library.verse(WaqarVerseKey(surah: 1, ayah: 1)))
        XCTAssertFalse(basmala.unicodeScalars.contains("\u{06DD}"), "heading omits 1:1's verse-end mark")
        XCTAssertTrue(fatiha1.uthmaniText.unicodeScalars.contains("\u{06DD}"))
        XCTAssertTrue(fatiha1.uthmaniText.hasPrefix(basmala), "heading is the official 1:1 text, unmodified")
        XCTAssertEqual(fatiha1.imlaeiText, "بسم الله الرحمن الرحيم")
        // 19 letters: 16 in U+0621–064A plus three alef wasla (U+0671) in the Uthmani script.
        XCTAssertEqual(basmala.unicodeScalars.filter { (0x0621...0x064A).contains($0.value) || $0.value == 0x0671 }.count, 19,
                       "the Basmala's 19 letters")
        XCTAssertTrue(library.shouldShowBasmalaHeading(beforeSurah: 2))
        XCTAssertFalse(library.shouldShowBasmalaHeading(beforeSurah: 9))
        XCTAssertFalse(library.shouldShowBasmalaHeading(beforeSurah: 1))
    }

    func testOfflineSearchReturnsOriginalText() {
        let results = library.search("الحمد لله رب العالمين")
        XCTAssertTrue(results.contains { $0.surah == 1 && $0.ayah == 2 })
        XCTAssertTrue(results.allSatisfy { $0.uthmaniText.unicodeScalars.contains("\u{06DD}") }, "display text is not the normalized index")
        XCTAssertTrue(library.search("x").isEmpty)
    }

    func testMissingDatabaseKeepsTheReaderGated() {
        let empty = WaqarQuranLibrary(bundle: Bundle(for: XCTestCase.self))
        XCTAssertEqual(empty.availability, .missing)
        XCTAssertTrue(empty.page(1).isEmpty)
    }
}

final class ContentCatalogsOnDeviceTests: XCTestCase {
    func testFiveApprovedRecitersResolveFromTheRealSnapshot() throws {
        let result = try XCTUnwrap(WaqarContentCatalogs.reciters(bundle: Bundle(for: ContentCatalogsOnDeviceTests.self)))
        let byKey = Dictionary(uniqueKeysWithValues: result.reciters.map { ($0.ownerKey, $0) })
        XCTAssertEqual(result.reciters.map(\.nameArabic),
                       ["ياسر الدوسري", "محمد صديق المنشاوي", "بدر التركي", "ماهر المعيقلي", "عبدالله البعيجان", "علي جابر"])
        XCTAssertEqual(byKey["yasser_aldossary"]?.availableSurahs.count, 114)
        XCTAssertEqual(byKey["muhammad_alminshawi"]?.availableSurahs.count, 114)
        XCTAssertEqual(byKey["muhammad_alminshawi"]?.providerMoshafID, 112, "Hafs murattal recording (D132)")
        XCTAssertEqual(byKey["badr_alturki"]?.availableSurahs.count, 114)
        XCTAssertEqual(byKey["badr_alturki"]?.providerMoshafID, 254, "Hafs murattal recording (D207)")
        XCTAssertNil(byKey["hazza_albalushi"], "replaced by بدر التركي in D207")
        XCTAssertEqual(byKey["maher_almuaiqly"]?.providerMoshafID, 102, "Hafs murattal recording")
        XCTAssertEqual(byKey["abdullah_albuayjan"]?.availableSurahs.count, 114)
        XCTAssertEqual(byKey["ali_jaber"]?.availableSurahs.count, 114)
        XCTAssertEqual(byKey["ali_jaber"]?.providerMoshafID, 76, "Hafs murattal recording (D175)")
        XCTAssertTrue(result.reciters.allSatisfy { !$0.canStreamWithoutSeparateRightsReview })
    }

    /// Owner decision D16: Hisn al-Muslim (hisnmuslim.com) is released in every section; Quran
    /// passages inside adhkar resolve against the bundled official text.
    @MainActor
    func testApprovedAdhkarAreReleasedAndTheirQuranPassagesResolve() throws {
        let catalog = try XCTUnwrap(WaqarContentCatalogs.adhkar())
        XCTAssertEqual(catalog.entries.count, 162, "103 since D16, plus ruqyah and sickness (D193, D195, D196), the market and Hajj and Umrah (D254, D255)")
        for section in WaqarAdhkarSection.allCases {
            // Editorial approval is necessary but not sufficient: the presentation
            // policy excludes three documented morning-only items mirrored in the
            // evening source category. Never display them as evening adhkar.
            let candidates = catalog.candidates(in: section)
            let suitable = candidates.filter { WaqarDhikrPresentation.isSuitable($0, in: section) }
            XCTAssertTrue(suitable.allSatisfy { $0.mayPublish(verifiedQuranCorpus: true) },
                          "approved religious content gate for \(section)")
            XCTAssertEqual(catalog.releasedItems(in: section, verifiedQuranCorpus: true).count,
                           suitable.count, "\(section)")
            if section == .evening {
                XCTAssertEqual(suitable.count, 23, "26 candidates include three morning-only entries")
                XCTAssertEqual(Set(candidates.map(\.id)).subtracting(suitable.map(\.id)),
                               Set(["EVENING_H93", "EVENING_H94", "EVENING_H95"]))
            }
        }
        let library = WaqarQuranLibrary(bundle: Bundle(for: QuranLibraryOnDeviceTests.self))
        XCTAssertTrue(library.isAvailable)
        for item in catalog.entries {
            for ref in (item.segments ?? []).compactMap(\.quran) {
                for ayah in ref.fromAyah...ref.toAyah {
                    XCTAssertNotNil(library.verse(WaqarVerseKey(surah: ref.surah, ayah: ayah)), "\(item.id) \(ref.surah):\(ayah)")
                }
            }
        }
        XCTAssertTrue(WaqarContentCatalogs.hasReleasedAdhkar)
    }

    func testAdhkarCounterCapsAtTargetAndResetsNextLocalDay() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("waqar-adhkar-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try WaqarLocalStateStore(directory: directory)
        let riyadh = TimeZone(identifier: "Asia/Riyadh")!
        let evening = ISO8601DateFormatter().date(from: "2026-11-10T20:59:00Z")!   // 23:59 Riyadh
        // SYNTHETIC test identifier — not a real dhikr.
        for _ in 0..<5 {
            try await store.incrementAdhkar(id: "SYNTHETIC_TEST_ITEM", period: .morning, targetRepetitions: 3,
                                            at: evening, timeZone: riyadh)
        }
        let today = await store.adhkarCount(id: "SYNTHETIC_TEST_ITEM", period: .morning, at: evening, timeZone: riyadh)
        let tomorrow = await store.adhkarCount(id: "SYNTHETIC_TEST_ITEM", period: .morning,
                                               at: evening.addingTimeInterval(120), timeZone: riyadh)
        let otherPeriod = await store.adhkarCount(id: "SYNTHETIC_TEST_ITEM", period: .evening, at: evening, timeZone: riyadh)
        XCTAssertEqual(today, 3, "never exceeds the approved count")
        XCTAssertEqual(tomorrow, 0, "new local day starts at zero")
        XCTAssertEqual(otherPeriod, 0, "morning and evening are separate")
        let reopened = try WaqarLocalStateStore(directory: directory)
        let kept = await reopened.adhkarCount(id: "SYNTHETIC_TEST_ITEM", period: .morning, at: evening, timeZone: riyadh)
        XCTAssertEqual(kept, 3, "history survives relaunch")
    }
}
