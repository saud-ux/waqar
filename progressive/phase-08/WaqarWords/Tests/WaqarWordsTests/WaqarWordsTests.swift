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

    /// D282: each language's own forms beside a number.
    func testCountedWords() throws {
        func said(_ code: String, _ table: [String: String], _ values: [Int]) throws -> [String] {
            WaqarWords.use(try XCTUnwrap(WaqarLanguage.of(code)), table: table)
            return values.map { WaqarWords.counted($0, singular: "آية", plural: "آيات") }
        }
        let russian = ["آية": "аят", "آيات": "аятов", "آيات|few": "аята"]
        XCTAssertEqual(try said("ru", russian, [1, 21, 101]), ["аят", "аят", "аят"])
        XCTAssertEqual(try said("ru", russian, [2, 4, 23, 104]), ["аята", "аята", "аята", "аята"])
        XCTAssertEqual(try said("ru", russian, [0, 5, 11, 12, 14, 20, 111, 112, 286]), Array(repeating: "аятов", count: 9))
        XCTAssertEqual(try said("ru", ["آية": "мин", "آيات": "мин"], [2]), ["мин"], "no third form is written")
        XCTAssertEqual(try said("fr", ["آية": "verset", "آيات": "versets"], [0, 1, 2]), ["verset", "verset", "versets"])
        XCTAssertEqual(try said("en", ["آية": "verse", "آيات": "verses"], [0, 1, 2, 21]), ["verses", "verse", "verses", "verses"])
    }

    /// D282: a translation may turn its places around, wherever the words are filled: everything goes through `tr`.
    func testATranslationMayTurnItsPlacesAround() throws {
        WaqarWords.use(try XCTUnwrap(WaqarLanguage.of("tr")), table: ["بقيت {} أوراق في {}": "{2} ayında {1} gün kaldı", "بعد {} {}": "{2} sonra"])
        XCTAssertEqual(tr("بقيت {} أوراق في {}", "5", "Ramazan"), "Ramazan ayında 5 gün kaldı")
        XCTAssertEqual(tr("بعد {} {}", 1, "{1}"), "{1} sonra", "what is put in is not read again")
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
        XCTAssertEqual(WaqarLanguage.of("fr-FR")?.code, "fr")
        XCTAssertEqual(WaqarLanguage.of("id-ID")?.code, "id")
        XCTAssertNil(WaqarLanguage.of("sw-KE"))
        XCTAssertNil(WaqarLanguage.of(nil))
    }

    /// D282: the ten languages the owner added; Urdu and Persian are written from the right.
    func testTheLanguagesInsideTheApp() {
        XCTAssertEqual(WaqarLanguage.builtIn.map(\.code), ["ar", "en", "ur", "id", "tr", "fr", "bn", "hi", "fa", "ru", "es", "de"])
        XCTAssertEqual(WaqarLanguage.builtIn.filter(\.isRightToLeft).map(\.code), ["ar", "ur", "fa"])
        XCTAssertEqual(WaqarLanguage.of("ur")?.title, "الأردية")
        for language in WaqarLanguage.builtIn { XCTAssertNotEqual(language.title, "") }
    }

    /// D282: a word a language lacks shows in English, then in Arabic; the owner's English words come before the file's.
    func testAMissingWordFallsBackToEnglishThenArabic() throws {
        let turkish = try XCTUnwrap(WaqarLanguage.of("tr"))
        WaqarWords.use(turkish, table: ["الرئيسية": "Ana Sayfa"],
                       english: ["الرئيسية": "Home", "المزيد": "More", "يومك": "Today", "surah.2": "Al-Baqarah"])
        XCTAssertEqual(tr("الرئيسية"), "Ana Sayfa")
        XCTAssertEqual(tr("المزيد"), "More")
        XCTAssertEqual(tr("كلمة|معنى"), "كلمة")
        XCTAssertEqual(WaqarWords.surah(2), "Al-Baqarah")
        WaqarWords.usePanelWords(["en": ["يومك": "Your day"], "tr": ["المزيد": "Daha"]])
        XCTAssertEqual(tr("يومك"), "Your day")
        XCTAssertEqual(tr("المزيد"), "Daha")
        WaqarWords.use(.arabic)
        XCTAssertEqual(tr("المزيد"), "المزيد")
    }

    /// D243: the panel's languages become choices once registered; those inside the app stay as they are.
    func testDownloadedLanguagesAreChoicesOnceRegistered() {
        defer { WaqarWords.register([]) }
        let swahili = WaqarLanguage(code: "sw", ownName: "Kiswahili", isRightToLeft: false)
        WaqarWords.register([swahili, WaqarLanguage(code: "en", ownName: "Other", isRightToLeft: true), swahili])
        XCTAssertEqual(WaqarLanguage.allCases.map(\.code), WaqarLanguage.builtIn.map(\.code) + ["sw"])
        XCTAssertEqual(WaqarLanguage.of("sw-KE"), swahili)
        XCTAssertEqual(WaqarLanguage.of("sw")?.title, "Kiswahili")
        WaqarWords.use(swahili, table: ["الرئيسية": "Nyumbani"])
        XCTAssertEqual(tr("الرئيسية"), "Nyumbani")
        XCTAssertEqual(tr("كلمة بلا ترجمة"), "كلمة بلا ترجمة")
        XCTAssertFalse(WaqarWords.isRightToLeft)
        WaqarWords.register([])
        XCTAssertNil(WaqarLanguage.of("sw"))
    }

    func testAMissingFileKeepsArabic() {
        XCTAssertFalse(WaqarWords.use(.english, from: Bundle(for: Self.self)))
        XCTAssertTrue(WaqarWords.isArabic)
    }
}
