import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords
import XCTest

/// D215: the words of every language but Arabic, as the app and its widgets load them.
final class LanguageTests: XCTestCase {
    private var bundle: Bundle { Bundle(for: LanguageTests.self) }

    override func tearDown() { WaqarWords.use(.arabic) }

    private func words(_ language: WaqarLanguage) throws -> [String: String] {
        let url = try XCTUnwrap(bundle.url(forResource: "waqar_words_\(language.code)", withExtension: "json"))
        return try JSONDecoder().decode([String: String].self, from: Data(contentsOf: url))
    }

    func testEveryLanguageHasItsFileAndAllSurahs() throws {
        for language in WaqarLanguage.allCases where language != .arabic {
            XCTAssertTrue(WaqarWords.use(language, from: bundle), language.code)
            for surah in 1...114 { XCTAssertNotNil(WaqarWords.surah(surah), "\(language.code) surah \(surah)") }
        }
    }

    func testATranslationKeepsTheSlotsOfItsArabic() throws {
        let slot = try NSRegularExpression(pattern: "\\{\\d*\\}")
        func slots(_ text: String) -> Int { slot.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text)) }
        for language in WaqarLanguage.allCases where language != .arabic {
            for (arabic, translated) in try words(language) {
                XCTAssertFalse(translated.trimmingCharacters(in: .whitespaces).isEmpty, arabic)
                XCTAssertEqual(slots(arabic), slots(translated), arabic)
            }
        }
    }

    /// D282: the half of the day is each language's own word, in the app and in the widgets.
    func testTheHalfOfTheDayIsTheLanguagesOwn() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "Asia/Riyadh"))
        // 2027-01-01, 03:07 and 15:07 in Riyadh.
        let morning = Date(timeIntervalSince1970: 1_798_762_020), afternoon = morning.addingTimeInterval(12 * 3600)
        WaqarWords.use(try XCTUnwrap(WaqarLanguage.of("tr")), from: bundle)
        XCTAssertEqual(WaqarArabic.time(morning, timeZone: zone), "3:07 ÖÖ")
        XCTAssertEqual(WaqarWidgetNumbers.time(afternoon, zone: zone, clock: .h12, digits: .en), "3:07 ÖS")
        WaqarWords.use(.english, from: bundle)
        XCTAssertEqual(WaqarArabic.time(afternoon, timeZone: zone), "3:07 PM")
        XCTAssertEqual(WaqarWidgetNumbers.time(morning, zone: zone, clock: .h12, digits: .en), "3:07 AM")
        WaqarWords.use(.arabic)
        XCTAssertEqual(WaqarWidgetNumbers.time(morning, zone: zone, clock: .h12, digits: .en), "3:07 ص")
    }

    func testRussianCountsInThreeForms() throws {
        WaqarWords.use(try XCTUnwrap(WaqarLanguage.of("ru")), from: bundle)
        XCTAssertEqual([1, 3, 7, 12, 286].map(WaqarArabic.ayahs), ["1 аят", "3 аята", "7 аятов", "12 аятов", "286 аятов"])
    }

    func testNamesFollowTheLanguageAndWhatIsStoredStaysArabic() {
        XCTAssertEqual(WaqarPrayer.fajr.title, "الفجر")
        WaqarWords.use(.english, from: bundle)
        XCTAssertEqual(WaqarPrayer.fajr.title, "Fajr")
        XCTAssertEqual(WaqarPrayer.fajr.arabicName, "الفجر")
        XCTAssertEqual(WaqarTab.home.arabicTitle, "Home")
        XCTAssertEqual(WaqarArabic.count(1, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق"), "1 minute")
        XCTAssertEqual(WaqarArabic.count(5, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق"), "5 minutes")
    }
}
