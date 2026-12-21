import XCTest
@testable import WaqarWords

final class WaqarWordsTests: XCTestCase {
    override func tearDown() { WaqarWords.use(.arabic) }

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

    func testPhoneLanguages() {
        XCTAssertEqual(WaqarLanguage.of("en-GB"), .english)
        XCTAssertEqual(WaqarLanguage.of("ar_SA"), .arabic)
        XCTAssertNil(WaqarLanguage.of("fr-FR"))
        XCTAssertNil(WaqarLanguage.of(nil))
    }

    func testAMissingFileKeepsArabic() {
        XCTAssertFalse(WaqarWords.use(.english, from: Bundle(for: Self.self)))
        XCTAssertTrue(WaqarWords.isArabic)
    }
}
