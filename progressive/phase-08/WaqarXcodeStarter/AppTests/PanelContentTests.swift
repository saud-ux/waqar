import XCTest
import WaqarAdhkarCore
import WaqarAudioCatalogCore
import WaqarAudioPlaybackCore
import WaqarWords

/// D243 (section B): the panel's adhkar, share texts, daily lists, occasions, reciters and languages, as the app
/// reads them. Anything unexpected keeps the app as it is. The same cases as Android.
final class PanelContentTests: XCTestCase {
    private func json(_ text: String) -> Any? {
        try? JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])
    }

    // MARK: - Shared checks

    func testVersesMustBeInTheMushaf() {
        XCTAssertEqual(WaqarPanelContent.verse("2:255")?.ayah, 255)
        XCTAssertEqual(WaqarPanelContent.verse("114:6")?.surah, 114)
        let bads: [Any] = ["2:287", "1:8", "115:1", "0:1", "2:0", "2 :255", "2:255:1", "", 2255]
        for bad in bads {
            XCTAssertNil(WaqarPanelContent.verse(bad), "\(bad)")
        }
        XCTAssertEqual(WaqarPanelContent.ayahCounts.reduce(0, +), 6236)
    }

    func testFilePathsStayInTheBucket() {
        XCTAssertTrue(WaqarPanelContent.isSafePath("reciters/new-1.jpg"))
        for bad in ["", "../x.jpg", "a/../b.png", "/abs.png", "a b.png", "ق.png", String(repeating: "a", count: 121)] {
            XCTAssertFalse(WaqarPanelContent.isSafePath(bad), bad)
        }
        XCTAssertEqual(WaqarPanelContent.fileURL("a/b.png")?.absoluteString,
                       "https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/panel-files/a/b.png")
    }

    func testNumbersAreWholeAndNotBools() {
        XCTAssertEqual(WaqarPanelContent.number(json("3"), in: 1...100), 3)
        XCTAssertNil(WaqarPanelContent.number(json("true"), in: 1...100))
        XCTAssertNil(WaqarPanelContent.number(json("2.5"), in: 1...100))
        XCTAssertNil(WaqarPanelContent.number(json("101"), in: 1...100))
        XCTAssertNil(WaqarPanelContent.number("3", in: 1...100))
    }

    // MARK: - adhkar

    private var bundled: AdhkarCatalog { WaqarContentCatalogs.adhkar()! }

    func testAMissingOrBadAdhkarKeyIsTheAppAsItIs() {
        let bads: [Any?] = [nil, json("[]"), json("\"x\""), json("{\"sections\":7}")]
        for bad in bads {
            XCTAssertEqual(WaqarPanelAdhkar.decode(bad), WaqarPanelAdhkar())
        }
        XCTAssertEqual(WaqarPanelAdhkar().apply(to: bundled).entries.map(\.id), bundled.entries.map(\.id))
    }

    func testSectionsFollowTheListNamedAndHidden() {
        let panel = WaqarPanelAdhkar.decode(json("""
        {"sections":[{"id":"evening","title":"  المساء  "},{"id":"nope"},{"id":"ruqyah","hidden":true},{"id":"evening"}]}
        """))
        XCTAssertEqual(panel.sections.first, .evening)
        XCTAssertFalse(panel.sections.contains(.ruqyah))
        XCTAssertEqual(panel.sections.count, 8)
        XCTAssertEqual(panel.title(.evening), "المساء")
        XCTAssertEqual(panel.sections[1], .morning, "the rest in the app's order")
        let allHidden = WaqarPanelAdhkar.decode(json("{\"sections\":[" + WaqarAdhkarSection.allCases
            .map { "{\"id\":\"\($0.rawValue)\",\"hidden\":true}" }.joined(separator: ",") + "]}"))
        XCTAssertEqual(allHidden.sections.count, 9, "at least one section stays")
    }

    func testEntriesChangeCountWordsAndHide() throws {
        let panel = WaqarPanelAdhkar.decode(json("""
        {"entries":{"MORNING_H77":{"count":3,"text":"نص المالك","source":"من المالك"},
                    "MORNING_H75":{"text":"لا يكتب فوق القرآن","count":200},
                    "MORNING_H78":{"hidden":true}}}
        """))
        let catalog = panel.apply(to: bundled)
        let h77 = try XCTUnwrap(catalog.entries.first { $0.id == "MORNING_H77" })
        XCTAssertEqual(h77.repeatCount, 3)
        XCTAssertEqual(h77.bodyAr, "نص المالك")
        XCTAssertNil(h77.segments)
        XCTAssertEqual(panel.sourceLine("MORNING_H77"), "من المالك")
        let h75 = try XCTUnwrap(catalog.entries.first { $0.id == "MORNING_H75" })
        let own = try XCTUnwrap(bundled.entries.first { $0.id == "MORNING_H75" })
        XCTAssertEqual(h75, own, "a Quran passage is never typed by hand, and 200 is not a count")
        XCTAssertFalse(catalog.entries.contains { $0.id == "MORNING_H78" })
    }

    func testAddedEntriesShowInTheirSectionInTheListedOrder() throws {
        let panel = WaqarPanelAdhkar.decode(json("""
        {"added":[{"id":"x-one","section":"morning","text":"ذكر جديد","count":7,"source":"من المالك"},
                  {"id":"x-no-source","section":"morning","text":"ذكر","count":1},
                  {"id":"bad id","section":"morning","text":"ذكر","count":1,"source":"س"},
                  {"id":"x-two","section":"nowhere","text":"ذكر","count":1,"source":"س"}],
         "order":{"morning":["x-one","MORNING_H83"]}}
        """))
        XCTAssertEqual(panel.added.map(\.id), ["x-one"])
        let morning = panel.apply(to: bundled).releasedItems(in: .morning, verifiedQuranCorpus: true)
        XCTAssertEqual(morning.prefix(2).map(\.id), ["x-one", "MORNING_H83"])
        let added = try XCTUnwrap(morning.first)
        XCTAssertEqual(added.repeatCount, 7)
        XCTAssertTrue(added.mayPublish())
        XCTAssertEqual(panel.sourceLine("x-one"), "من المالك")
        let before = bundled.releasedItems(in: .morning, verifiedQuranCorpus: true)
        XCTAssertEqual(morning.count, before.count + 1)
        XCTAssertEqual(Array(morning.dropFirst(2)).map(\.id), before.map(\.id).filter { $0 != "MORNING_H83" })
    }

    // MARK: - share_texts and daily

    func testShareListsTakeVersesAndAdhkarIDs() {
        let lists = WaqarPanelShareTexts.decode(json("""
        {"dua":["2:201","WUDU_AFTER_H14","2:999","2:201",5],"dhikr":[],"friday":"18:10","other":["1:1"]}
        """))
        XCTAssertEqual(lists["dua"], [.verse(WaqarVerseKey(surah: 2, ayah: 201)), .dhikr("WUDU_AFTER_H14")])
        XCTAssertNil(lists["dhikr"], "an empty list keeps the app's own")
        XCTAssertNil(lists["friday"])
        XCTAssertNil(lists["other"])
        XCTAssertTrue(WaqarPanelShareTexts.decode(json("[]")).isEmpty)
    }

    func testDailyListsAreVersesOnly() {
        let daily = WaqarPanelDaily.decode(json("""
        {"verses":["13:28","MORNING_H83","94:5"],"duas":["x"]}
        """))
        XCTAssertEqual(daily.verses, [WaqarVerseKey(surah: 13, ayah: 28), WaqarVerseKey(surah: 94, ayah: 5)])
        XCTAssertNil(daily.duas)
        XCTAssertEqual(WaqarPanelDaily.decode(nil), WaqarPanelDaily())
    }

    // MARK: - occasions

    func testOccasionsRenameMoveHideAndAdd() {
        let panel = WaqarPanelOccasions.decode(json("""
        [{"id":"ashura","hidden":true},{"id":"arafah","title":"عرفة"},
         {"id":"o-mid-shaban","title":"منتصف شعبان","month":8,"day":15},
         {"id":"o-bad","month":8,"day":15},{"id":"o-late","title":"ت","month":8,"day":31},
         {"id":"eid_al_fitr","month":10,"day":2}]
        """))
        XCTAssertNil(panel.title(110))
        XCTAssertEqual(panel.title(1209), "عرفة")
        XCTAssertEqual(panel.title(815), "منتصف شعبان")
        XCTAssertNil(panel.title(1001))
        XCTAssertNotNil(panel.title(1002))
        XCTAssertNotNil(panel.title(101), "not listed: as in the app")
        XCTAssertEqual(WaqarPanelOccasions.decode(json("{}")).occasions.count, 6)
    }

    // MARK: - reciters

    private let builtIn: Set<String> = ["yasser_aldossary", "maher_almuaiqly", "ali_jaber"]

    func testRecitersFollowTheListAndNewOnesNeedAnMp3QuranAddress() {
        let panel = WaqarPanelReciters.decode(json("""
        [{"id":"ali_jaber","name":"الشيخ علي جابر"},{"id":"maher_almuaiqly","hidden":true},
         {"id":"r-new","name":"قارئ جديد","base":"https://server8.mp3quran.net/new/"},
         {"id":"r-evil","name":"ق","base":"https://example.com/x/"},
         {"id":"r-query","name":"ق","base":"https://server8.mp3quran.net/x/?a=1"},
         {"id":"r-noslash","name":"ق","base":"https://server8.mp3quran.net/x"},
         {"id":"someone","name":"ق"}]
        """), builtIn: builtIn)
        XCTAssertEqual(panel.listed.map(\.id), ["ali_jaber", "maher_almuaiqly", "r-new"])
        let track = panel.track(reciterKey: "r-new", surah: 2)
        XCTAssertEqual(track?.exactURL.absoluteString, "https://server8.mp3quran.net/new/002.mp3")
        XCTAssertNil(panel.track(reciterKey: "r-new", surah: 115))
        XCTAssertNil(panel.track(reciterKey: "ali_jaber", surah: 2), "the app's own keep their verified tracks")
        if let track {
            XCTAssertNoThrow(try WaqarAudioAuthorization.validate(track, grant: WaqarPanelReciters.grant(for: track),
                                                                   scope: .streaming))
        }
    }

    func testAtLeastOneReciterStaysShown() {
        let panel = WaqarPanelReciters.decode(json("""
        [{"id":"ali_jaber","hidden":true},{"id":"maher_almuaiqly","hidden":true},{"id":"yasser_aldossary","hidden":true}]
        """), builtIn: builtIn)
        XCTAssertTrue(panel.listed.allSatisfy { !$0.hidden })
        XCTAssertEqual(WaqarPanelReciters.decode(json("{}"), builtIn: builtIn), WaqarPanelReciters())
    }

    // MARK: - languages

    func testLanguagesNeedACodeANameAndAJSONFile() {
        let list = WaqarPanelLanguageList.decode(json("""
        [{"code":"SW","name":"Kiswahili","file":"lang/sw.json"},{"code":"ps","name":"پښتو","rtl":true,"file":"lang/ps.json"},
         {"code":"en","name":"English","file":"lang/en.json"},{"code":"it","name":"Italiano","file":"lang/it.txt"},
         {"code":"x","name":"X","file":"lang/x.json"},{"code":"sw","name":"Again","file":"lang/sw2.json"},
         {"code":"pt","file":"lang/pt.json"},{"code":"ur","name":"اردو","file":"lang/ur.json"}]
        """))
        XCTAssertEqual(list.map(\.code), ["sw", "ps"])
        XCTAssertEqual(list.last?.rtl, true)
        XCTAssertTrue(WaqarPanelLanguageList.decode(json("{}")).isEmpty)
    }

    func testALanguageFileKeepsOnlyWordsWithTheSameSlots() {
        let table = WaqarWords.table(fromFile: Data("""
        {"الرئيسية":"Accueil","{} من {}":"{} sur {}","الذكر {}/{}":"Dhikr","فارغ":"  "}
        """.utf8))
        XCTAssertEqual(table, ["الرئيسية": "Accueil", "{} من {}": "{} sur {}"])
        XCTAssertNil(WaqarWords.table(fromFile: Data("[1]".utf8)))
    }
}
