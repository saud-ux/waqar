import XCTest
import WaqarWords

/// D240: the control panel's settings, as the app reads them; anything unexpected keeps the app as it is.
/// The same cases as Android's AppConfigTest.
final class RemoteConfigTests: XCTestCase {
    override func tearDown() {
        WaqarWords.usePanelWords([:])
        WaqarWords.use(.arabic)
    }

    private func decode(_ text: String) -> WaqarAppConfig? { WaqarRemoteConfig.decode(Data(text.utf8)) }
    private func rows(_ key: String, _ value: String) -> WaqarAppConfig {
        decode("[{\"key\":\"\(key)\",\"value\":\(value)}]") ?? WaqarAppConfig(homeSections: [])
    }

    func testAnEmptyTableIsTheAppAsItIs() {
        XCTAssertEqual(decode("[]"), WaqarAppConfig())
        XCTAssertEqual(WaqarAppConfig().homeSections, ["friday", "reading", "progress", "verse"])
        XCTAssertNil(WaqarAppConfig().announcement)
        for feature in WaqarAppConfig.featureNames { XCTAssertTrue(WaqarAppConfig().isOn(feature)) }
    }

    func testAnAnswerThatIsNotTheRowsIsRefused() {
        for bad in ["", "<html>", "{\"message\":\"no\"}", "null", "42", "[1,2", "\"text\""] {
            XCTAssertNil(decode(bad), bad)
        }
        XCTAssertNil(WaqarRemoteConfig.decode(Data(count: WaqarRemoteConfig.maxBytes + 1)), "too big")
    }

    func testBadRowsAndBadValuesKeepTheirDefaults() {
        let config = decode("""
        [1, null, {"value":true}, {"key":7,"value":[]}, {"key":"home_sections","value":"verse"},
         {"key":"announcement","value":[1]}, {"key":"features","value":false}, {"key":"strings","value":null},
         {"key":"something_new","value":{"a":1}}]
        """)
        // D243: the rows stay in `raw` for the panel's own keys; the D240 fields keep their defaults.
        var fields = config
        fields?.raw = [:]
        XCTAssertEqual(fields, WaqarAppConfig())
    }

    func testSectionsFollowTheListAndTheRestKeepTheirOrder() {
        XCTAssertEqual(rows("home_sections", #"[{"id":"verse"},{"id":"reading"}]"#).homeSections,
                       ["verse", "reading", "friday", "progress"])
        XCTAssertEqual(rows("home_sections", #"[{"id":"progress","hidden":true},{"id":"friday","hidden":true}]"#).homeSections,
                       ["reading", "verse"])
        XCTAssertEqual(rows("home_sections",
                            #"[{"id":"mars"},{"id":"progress"},{"id":"progress","hidden":true},7,{"id":3},{"id":"friday","hidden":1},{"id":"verse","hidden":"yes"}]"#).homeSections,
                       ["progress", "friday", "verse", "reading"],
                       "unknown ids and repeats are ignored; a hidden flag must be true itself")
        XCTAssertEqual(rows("home_sections",
                            #"[{"id":"friday","hidden":true},{"id":"reading","hidden":true},{"id":"progress","hidden":true},{"id":"verse","hidden":true}]"#).homeSections,
                       [])
    }

    func testAnAnnouncementShowsOnlyWhenActiveAndWhole() {
        func read(_ value: String) -> WaqarAnnouncement? { rows("announcement", value).announcement }
        XCTAssertEqual(read(#"{"id":"eid-2027","active":true,"title":" عيدكم مبارك ","body":"تقبّل الله منا ومنكم","link":"https://waqarapp.com/eid?x=1"}"#),
                       WaqarAnnouncement(id: "eid-2027", title: "عيدكم مبارك", body: "تقبّل الله منا ومنكم",
                                         link: URL(string: "https://waqarapp.com/eid?x=1")))
        XCTAssertNil(read(#"{"id":"a","active":false,"title":"t","body":"b"}"#))
        XCTAssertNil(read(#"{"id":"a","title":"t","body":"b"}"#), "active must be said")
        XCTAssertNil(read(#"{"id":"a","active":"true","title":"t"}"#))
        XCTAssertNil(read(#"{"id":"a","active":1,"title":"t"}"#), "1 is not true")
        XCTAssertNil(read(#"{"active":true,"title":"t"}"#), "no id")
        XCTAssertNil(read(#"{"id":"a b","active":true,"title":"t"}"#), "an id the phone cannot keep")
        XCTAssertNil(read(#"{"id":"a","active":true,"title":"  ","body":""}"#), "nothing to show")
        let longTitle = String(repeating: "ا", count: 81)
        let longBody = String(repeating: "ا", count: 401)
        let longLink = "https://x.com/" + String(repeating: "a", count: 500)
        XCTAssertNil(read(#"{"id":"a","active":true,"title":"\#(longTitle)"}"#))
        XCTAssertNil(read(#"{"id":"a","active":true,"body":"\#(longBody)"}"#))
        for link in ["http://waqarapp.com", "javascript:alert(1)", "https://", "https://a b.com", "waqar://quran", longLink] {
            XCTAssertNil(read(#"{"id":"a","active":true,"title":"t","link":"\#(link)"}"#)?.link, link)
            XCTAssertNotNil(read(#"{"id":"a","active":true,"title":"t","link":"\#(link)"}"#), "the card still shows, without its link")
        }
    }

    func testOnlyKnownSwitchesThatAreFalseTurnAnythingOff() {
        let config = rows("features", #"{"verse_share":false,"ramadan_home_card":true,"more_share_cards":"no","quran":false}"#)
        XCTAssertFalse(config.isOn(WaqarAppConfig.verseShare))
        XCTAssertTrue(config.isOn(WaqarAppConfig.ramadanHomeCard))
        XCTAssertTrue(config.isOn(WaqarAppConfig.moreShareCards), "a switch that is not a boolean is ignored")
        XCTAssertEqual(Set(config.features.keys), ["verse_share", "ramadan_home_card"])
        XCTAssertTrue(rows("features", #"{"verse_share":0}"#).isOn(WaqarAppConfig.verseShare), "0 is not false")
    }

    func testTheOwnersWordsComeFirstButNeverBreakAWord() {
        let config = rows("strings", """
        {"ar":{"يومك":"يومك اليوم","الصفحة {} من 604":"صفحة {}","{} من {}":"{} فقط","surah.1":"x","آية اليوم":"","فارغ":7},
         "en":{"يومك":"Your day"},"fr":{"يومك":"Ta journée"}}
        """)
        XCTAssertEqual(config.strings["ar"], ["يومك": "يومك اليوم", "الصفحة {} من 604": "صفحة {}"])
        XCTAssertEqual(Set(config.strings.keys), ["ar", "en"], "only the app's languages")

        WaqarWords.usePanelWords(config.strings)
        XCTAssertEqual(tr("يومك"), "يومك اليوم")
        XCTAssertEqual(tr("الصفحة {} من 604", 12), "صفحة 12")
        XCTAssertEqual(tr("{} من {}", 3, 5), "3 من 5", "a word with fewer places keeps the app's own")
        XCTAssertEqual(tr("الرئيسية"), "الرئيسية")
        WaqarWords.use(.english, table: ["يومك": "Today", "الرئيسية": "Home"])
        XCTAssertEqual(tr("يومك"), "Your day")
        XCTAssertEqual(tr("الرئيسية"), "Home")
    }

    func testAtMostTwoThousandWordsALanguage() {
        let many = (1...2100).map { "\"كلمة \($0)\":\"word \($0)\"" }.joined(separator: ",")
        XCTAssertEqual(rows("strings", "{\"en\":{\(many)}}").strings["en"]?.count, WaqarAppConfig.wordsPerLanguage)
    }

    @MainActor
    func testAClosedAnnouncementStaysClosedAndANewOneShows() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "waqar.tests.panel"))
        defaults.removePersistentDomain(forName: "waqar.tests.panel")
        defer { defaults.removePersistentDomain(forName: "waqar.tests.panel") }
        let eid = WaqarAnnouncement(id: "eid-2027", title: "عيدكم مبارك", body: "", link: nil)
        var config = WaqarAppConfig()
        config.announcement = eid

        let panel = WaqarPanel(defaults: defaults, config: config)
        XCTAssertEqual(panel.announcement, eid)
        panel.dismiss(eid)
        XCTAssertNil(panel.announcement)
        XCTAssertNil(WaqarPanel(defaults: defaults, config: config).announcement, "closed for good on this phone")

        config.announcement = WaqarAnnouncement(id: "ramadan-2027", title: "رمضان كريم", body: "", link: nil)
        XCTAssertTrue(panel.use(config))
        XCTAssertEqual(panel.announcement?.id, "ramadan-2027")
        XCTAssertFalse(panel.use(config), "the same settings change nothing")
        XCTAssertTrue(panel.use(WaqarAppConfig()), "the owner emptied the table: the app's own again")
        XCTAssertEqual(panel.config, WaqarAppConfig())
    }

    func testTheRequestReadsOnlyAndPointsAtTheTable() {
        XCTAssertEqual(WaqarRemoteConfig.url.absoluteString,
                       "https://oirphxkoynjmqwaloexa.supabase.co/rest/v1/app_config?select=key,value")
        XCTAssertEqual(WaqarRemoteConfig.file.lastPathComponent, "config.json")
        XCTAssertEqual(WaqarRemoteConfig.file.deletingLastPathComponent().lastPathComponent, "AppConfig")
    }
}
