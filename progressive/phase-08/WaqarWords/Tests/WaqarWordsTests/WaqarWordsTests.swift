import XCTest
@testable import WaqarWords

final class WaqarWordsTests: XCTestCase {
    override func tearDown() {
        WaqarWords.usePanelWords([:])
        WaqarWords.use(.arabic)
    }

    func testArabicIsTheSourceItself() {
        XCTAssertEqual(tr("الرئيسية"), "الرئيسية")
        XCTAssertEqual(tr("ساعة|عدّاد"), "ساعة")
        XCTAssertEqual(tr("الصفحة {} من {}", 3, 604), "الصفحة 3 من 604")
    }

    func testAnotherLanguage() {
        WaqarWords.use(.english, table: ["الرئيسية": "Home", "{} من {}": "{2} has {1}", "surah.67": "Al-Mulk"])
        XCTAssertEqual(tr("الرئيسية"), "Home")
        XCTAssertEqual(tr("{} من {}", 1, 2), "2 has 1")
        XCTAssertEqual(tr("كلمة بلا ترجمة"), "كلمة بلا ترجمة")
        XCTAssertEqual(WaqarWords.surah(67), "Al-Mulk")
        XCTAssertFalse(WaqarWords.isRightToLeft)
    }

    func testAnArgumentIsNeverReadAsAPattern() {
        XCTAssertEqual(tr("بعد {}، {}", "{}", "أ"), "بعد {}، أ")
        XCTAssertEqual(tr("{س}", 1), "{س}")
    }

    /// D240: the control panel's words come first, but never a surah name or a word that loses a `{}`.
    func testThePanelsWordsComeFirst() {
        WaqarWords.usePanelWords([
            "ar": ["يومك": "يومك اليوم", "الصفحة {} من {}": "صفحة {}", "الصفحة {} من 604": "صفحة {}", "surah.1": "x", "فارغ": " "],
            "en": ["يومك": "Your day"],
        ])
        XCTAssertEqual(tr("يومك"), "يومك اليوم")
        XCTAssertEqual(tr("الصفحة {} من {}", 3, 604), "الصفحة 3 من 604", "a word with fewer places keeps the app's own")
        XCTAssertEqual(tr("الصفحة {} من 604", 12), "صفحة 12")
        XCTAssertEqual(tr("فارغ"), "فارغ")
        WaqarWords.use(.english, table: ["يومك": "Today", "الرئيسية": "Home", "surah.1": "Al-Fatihah"])
        XCTAssertEqual(tr("يومك"), "Your day")
        XCTAssertEqual(tr("الرئيسية"), "Home")
        XCTAssertEqual(WaqarWords.surah(1), "Al-Fatihah", "surah names are never the panel's")
        WaqarWords.usePanelWords([:])
        XCTAssertEqual(tr("يومك"), "Today")
    }

    func testAPanelWordKeepsItsPlaces() {
        XCTAssertTrue(WaqarWords.accepts(key: "{} من {}", word: "{2} has {1}"))
        XCTAssertFalse(WaqarWords.accepts(key: "{} من {}", word: "{} فقط"))
        XCTAssertFalse(WaqarWords.accepts(key: "surah.2", word: "Al-Baqarah"))
        XCTAssertFalse(WaqarWords.accepts(key: "يومك", word: String(repeating: "ا", count: 301)))
        XCTAssertEqual(WaqarWords.slotCount("بعد {}، {س} {2}"), 2)
    }

    func testPhoneLanguages() {
        XCTAssertEqual(WaqarLanguage.of("en-GB"), .english)
        XCTAssertEqual(WaqarLanguage.of("ar_SA"), .arabic)
        XCTAssertNil(WaqarLanguage.of("fr-FR"))
        XCTAssertNil(WaqarLanguage.of(nil))
    }

    /// D243: the panel's languages become choices once registered; Arabic and English stay built in.
    func testDownloadedLanguagesAreChoicesOnceRegistered() {
        defer { WaqarWords.register([]) }
        let french = WaqarLanguage(code: "fr", ownName: "Français", isRightToLeft: false)
        WaqarWords.register([french, WaqarLanguage(code: "en", ownName: "Other", isRightToLeft: true), french])
        XCTAssertEqual(WaqarLanguage.allCases.map(\.code), ["ar", "en", "fr"])
        XCTAssertEqual(WaqarLanguage.of("fr-FR"), french)
        XCTAssertEqual(WaqarLanguage.of("fr")?.title, "Français")
        WaqarWords.use(french, table: ["الرئيسية": "Accueil"])
        XCTAssertEqual(tr("الرئيسية"), "Accueil")
        XCTAssertEqual(tr("كلمة بلا ترجمة"), "كلمة بلا ترجمة")
        XCTAssertFalse(WaqarWords.isRightToLeft)
        WaqarWords.register([])
        XCTAssertNil(WaqarLanguage.of("fr"))
    }

    func testAMissingFileKeepsArabic() {
        XCTAssertFalse(WaqarWords.use(.english, from: Bundle(for: Self.self)))
        XCTAssertTrue(WaqarWords.isArabic)
    }
}
