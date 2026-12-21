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
