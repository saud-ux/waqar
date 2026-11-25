import XCTest
import WaqarAdhkarCore

/// D101: the share cards say only approved content, in the owner's form (2026-11-21): ayat from the
/// official mushaf with their reference, Hisn al-Muslim texts without harakat or source, and no headings.
@MainActor
final class ShareContentTests: XCTestCase {
    private var library: WaqarQuranLibrary { WaqarQuranLibrary(bundle: Bundle(for: ShareContentTests.self)) }
    private var adhkar: AdhkarCatalog? { WaqarContentCatalogs.adhkar() }

    private func items(_ kind: WaqarShareKind) -> [WaqarShareItem] {
        WaqarShareContent.items(for: kind, library: library, adhkar: adhkar)
    }

    private func hasHarakat(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x064B...0x0652).contains($0.value) || $0.value == 0x0670 }
    }

    func testEveryChosenTextIsAvailable() {
        XCTAssertEqual(items(.ayah).count, WaqarDailyContent.verses.count)
        XCTAssertEqual(items(.dua).count, WaqarDailyContent.quranDuas.count + WaqarShareContent.duaIDs.count)
        XCTAssertEqual(items(.friday).count, WaqarShareContent.fridayVerses.count)
        XCTAssertEqual(items(.friday).first?.id, "33:56", "al-Ahzab 56 is the first Friday card (D115)")
        XCTAssertTrue(items(.friday).contains { $0.id == "62:9" }, "al-Jumu'ah 9 is on the Friday cards")
        XCTAssertFalse(items(.friday).contains { $0.id == "37:100" }, "general duas stay out of Friday (D114)")
        XCTAssertEqual(items(.dhikr).count, WaqarShareContent.dhikrIDs.count)
    }

    func testHisnTextsHaveNoHarakatNoSourceAndNoRepeatNote() throws {
        for kind in WaqarShareKind.allCases {
            for item in items(kind) where !item.isQuran {
                XCTAssertFalse(hasHarakat(item.text), item.id)
                XCTAssertNil(item.reference, item.id)
                XCTAssertFalse(item.text.contains("("), item.id)
                XCTAssertFalse(item.text.contains("مرات") || item.text.contains("مرة"), item.id)
            }
        }
        let wake = try XCTUnwrap(items(.dhikr).first { $0.id == "WAKE_H1" })
        XCTAssertEqual(wake.text, "الحمد لله الذي أحيانا بعد ما أماتنا، وإليه النشور")
    }

    func testQuranTextIsTheOfficialStringWithItsReference() throws {
        for item in items(.ayah) + items(.dua).filter(\.isQuran) {
            XCTAssertTrue(item.isQuran)
            XCTAssertTrue(hasHarakat(item.text), item.id)
            XCTAssertTrue(item.text.unicodeScalars.contains("\u{06DD}"), item.id)
            XCTAssertNotNil(item.reference, item.id)
        }
        let kahf = try XCTUnwrap(items(.friday).first { $0.id == "18:10" })
        let verse = try XCTUnwrap(library.verse(WaqarShareContent.kahfDua))
        XCTAssertEqual(kahf.text, WaqarQuranLibrary.displayText(verse.uthmaniText))
    }

    func testFridayNoteIsTheApprovedReminder() throws {
        struct Template: Decodable { let id: String; let body: String }
        struct CopyFile: Decodable { let notifications: [Template] }
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "WAQAR_NOTIFICATION_COPY_AR", withExtension: "json"))
        let file = try JSONDecoder().decode(CopyFile.self, from: Data(contentsOf: url))
        XCTAssertEqual(file.notifications.first { $0.id == "friday" }?.body, WaqarShareContent.fridayNote)
    }

    func testAdhkarPageCardKeepsTheSectionWordingWithoutHarakat() throws {
        let entries = try XCTUnwrap(adhkar?.entries)
        let evening = try XCTUnwrap(entries.first { $0.id == "EVENING_H77" })
        let card = try XCTUnwrap(WaqarShareContent.item(for: evening, section: .evening))
        XCTAssertTrue(card.text.hasPrefix("أمسينا وأمسى الملك لله"), card.text)
        XCTAssertFalse(hasHarakat(card.text))
        XCTAssertFalse(card.isQuran)
        let kursi = try XCTUnwrap(entries.first { $0.id == "MORNING_H75" })
        XCTAssertNil(WaqarShareContent.item(for: kursi, section: .morning), "Quran passages are not shared as dhikr cards")
    }

    func testTextSizeShrinksForLongTextsWithinBounds() {
        let short = WaqarShareItem(id: "s", text: String(repeating: "ب", count: 10), reference: nil, isQuran: false)
        let long = WaqarShareItem(id: "l", text: String(repeating: "ب", count: 400), reference: nil, isQuran: false)
        XCTAssertEqual(WaqarShareContent.textSize(for: short, base: 5), 5 * 1.15 * 1.4 / 100, accuracy: 1e-9)
        XCTAssertEqual(WaqarShareContent.textSize(for: long, base: 5), 5 * 1.15 * 0.6 / 100, accuracy: 1e-9)
    }

    func testTodayIndexStaysInRange() {
        for count in [1, 7, 22] {
            let index = WaqarShareContent.todayIndex(count: count, now: .now, timeZone: TimeZone(identifier: "Asia/Riyadh")!)
            XCTAssertTrue((0..<count).contains(index))
        }
        XCTAssertEqual(WaqarShareContent.todayIndex(count: 0, now: .now, timeZone: .current), 0)
    }
}

final class RecentSharesTests: XCTestCase {
    private func share(_ n: Int) -> WaqarRecentShare {
        WaqarRecentShare(kind: "dua", itemID: "id\(n)", templateID: "20-wall-shadow", font: "amiri")
    }

    func testNewestFirstWithoutDuplicatesAndCapped() {
        var list: [WaqarRecentShare] = []
        for n in 0..<10 { list = WaqarRecentShares.adding(share(n), to: list) }
        XCTAssertEqual(list.count, WaqarRecentShares.limit)
        XCTAssertEqual(list.first, share(9))
        list = WaqarRecentShares.adding(share(5), to: list)
        XCTAssertEqual(list.first, share(5))
        XCTAssertEqual(list.filter { $0 == share(5) }.count, 1)
    }

    func testRoundTripsAndToleratesBadData() {
        let list = [share(1), share(2)]
        XCTAssertEqual(WaqarRecentShares.decode(WaqarRecentShares.encode(list)), list)
        XCTAssertEqual(WaqarRecentShares.decode("not json"), [])
        XCTAssertEqual(WaqarRecentShares.decode(""), [])
    }
}
