import XCTest
import WaqarWords

/// D243 section A: Home, More, pages, the new switches, the Wallet list, `opens` and panel-files paths, as the app reads
/// them (docs/backend/app-config/D243-apps.md). A missing key or a bad value keeps the app as it is.
final class PanelScreensTests: XCTestCase {
    private func config(_ rows: [String: String]) -> WaqarAppConfig {
        let body = rows.map { "{\"key\":\"\($0.key)\",\"value\":\($0.value)}" }.joined(separator: ",")
        return WaqarRemoteConfig.decode(Data("[\(body)]".utf8)) ?? WaqarAppConfig()
    }
    private func json(_ text: String) -> Any? {
        try? JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])
    }

    // MARK: - opens

    func testOpensKnowsItsPlacesAndRefusesTheRest() {
        XCTAssertEqual(WaqarOpens.parse("quran"), .quran)
        XCTAssertEqual(WaqarOpens.parse(" prayer_times "), .prayerTimes)
        XCTAssertEqual(WaqarOpens.parse("page:eid-2027"), .page("eid-2027"))
        XCTAssertEqual(WaqarOpens.parse("https://waqarapp.com/eid"), .link(URL(string: "https://waqarapp.com/eid")!))
        for bad: Any? in [nil, 7, "mars", "page:", "page:Eid", "page:a/b", "http://waqarapp.com", "javascript:alert(1)", "none"] {
            XCTAssertEqual(WaqarOpens.parse(bad), .none, "\(String(describing: bad))")
        }
    }

    func testOpensFollowsTheSwitchesAndThePages() {
        let plain = WaqarAppConfig()
        XCTAssertTrue(WaqarOpens.umrah.opens(in: plain))
        XCTAssertFalse(WaqarOpens.none.opens(in: plain))
        XCTAssertFalse(WaqarOpens.page("eid").opens(in: plain), "no such page")
        let off = config(["features": #"{"umrah":false}"#,
                          "pages": #"[{"id":"eid","title":"العيد"},{"id":"old","title":"قديمة","hidden":true}]"#])
        XCTAssertFalse(WaqarOpens.umrah.opens(in: off))
        XCTAssertTrue(WaqarOpens.page("eid").opens(in: off))
        XCTAssertFalse(WaqarOpens.page("old").opens(in: off), "a hidden page does not open")
    }

    func testTheAnnouncementsOpensWinsOnlyWhenGiven() {
        let base = #"{"id":"a","active":true,"title":"t","link":"https://waqarapp.com""#
        XCTAssertNil(config(["announcement": base + "}"]).announcementOpens)
        XCTAssertEqual(config(["announcement": base + #","opens":"page:eid"}"#]).announcementOpens, .page("eid"))
        XCTAssertEqual(config(["announcement": base + #","opens":"mars"}"#]).announcementOpens, WaqarOpens.none)
        XCTAssertNil(config(["announcement": #"{"id":"a","active":false,"title":"t","opens":"quran"}"#]).announcementOpens)
    }

    // MARK: - features

    func testNewSwitchesAreOnUnlessFalse() {
        let plain = WaqarAppConfig()
        for name in WaqarPanelSwitches.names { XCTAssertTrue(plain.allows(name), name) }
        let set = config(["features": #"{"umrah":false,"feedback":0,"recitations":"no","dhikr_share":true,"verse_share":false}"#])
        XCTAssertFalse(set.allows(WaqarPanelSwitches.umrah))
        XCTAssertTrue(set.allows(WaqarPanelSwitches.feedback), "only a JSON false turns one off")
        XCTAssertTrue(set.allows(WaqarPanelSwitches.recitations))
        XCTAssertTrue(set.allows(WaqarPanelSwitches.dhikrShare))
        XCTAssertFalse(set.allows(WaqarAppConfig.verseShare), "D240's names keep working")
    }

    func testTheAdhkarShareButtonStaysWhileItLeadsSomewhere() {
        XCTAssertTrue(config(["features": #"{"dhikr_share":false}"#]).showsDhikrShare)
        XCTAssertTrue(config(["features": #"{"share_cards":false}"#]).showsDhikrShare)
        XCTAssertFalse(config(["features": #"{"dhikr_share":false,"share_cards":false}"#]).showsDhikrShare)
    }

    // MARK: - home_sections

    func testWithoutTheTopIdsHomeIsAsD240ReadsIt() {
        XCTAssertNil(WaqarAppConfig().homeLayout)
        XCTAssertNil(WaqarPanelHome.layout(json("7")))
        let layout = WaqarPanelHome.layout(json(#"[{"id":"verse"},{"id":"progress","hidden":true}]"#))
        XCTAssertEqual(layout?.followsList, false)
        XCTAssertEqual(layout?.items.map(\.id), ["verse", "friday", "reading"])
        XCTAssertEqual(layout?.items.map(\.id), config(["home_sections": #"[{"id":"verse"},{"id":"progress","hidden":true}]"#]).homeSections)
    }

    func testTheFullListOrdersAllOfHome() {
        let layout = WaqarPanelHome.layout(json(#"""
        [{"id":"shortcuts","items":["qibla","quran","qibla","mars"]},{"id":"prayer_times"},
         {"id":"card-eid","title":" عيدكم مبارك ","image":"home/eid.webp","opens":"page:eid"},
         {"id":"title","hidden":true},{"id":"reading","hidden":true}]
        """#))
        XCTAssertEqual(layout?.followsList, true)
        XCTAssertEqual(layout?.items.map(\.id), ["shortcuts", "prayer_times", "card-eid", "title", "ramadan", "friday", "progress", "verse"])
        XCTAssertEqual(layout?.titleHidden, true, "the title's place stays for the announcement")
        XCTAssertEqual(layout?.shortcuts, ["qibla", "quran"])
        XCTAssertEqual(layout?.items[2], .card(WaqarOwnerCard(id: "card-eid", title: "عيدكم مبارك", body: "", image: "home/eid.webp",
                                                              opens: .page("eid"))))
    }

    func testOwnerCardsNeedWordsWithinTheirLimits() {
        func ids(_ text: String) -> [String] { WaqarPanelHome.layout(json(text))?.items.map(\.id) ?? [] }
        XCTAssertEqual(ids(#"[{"id":"card-a"}]"#), ["friday", "reading", "progress", "verse"], "no title and no body")
        XCTAssertEqual(ids(#"[{"id":"card-a","body":"ب","image":"../x.png"},{"id":"card-B","title":"t"}]"#),
                       ["card-a", "friday", "reading", "progress", "verse"])
        let long = String(repeating: "ك", count: 61)
        XCTAssertEqual(ids("[{\"id\":\"card-a\",\"title\":\"\(long)\",\"body\":\"ب\"}]"), ["friday", "reading", "progress", "verse"])
        XCTAssertEqual(WaqarPanelHome.layout(json(#"[{"id":"card-a","body":"ب","image":"../x.png"}]"#))?.items.first,
                       .card(WaqarOwnerCard(id: "card-a", title: "", body: "ب", image: nil, opens: .none)))
        XCTAssertNil(WaqarPanelHome.shortcuts(json(#"["mars"]"#)), "at least one shortcut, else all three")
    }

    // MARK: - more_rows

    func testMoreWithoutTheKeyIsAsItWas() {
        let blocks = WaqarPanelMore.blocks(WaqarAppConfig().moreRows)
        XCTAssertEqual(blocks.map(\.id), ["calendar", "heading-الصلاة", "rows-prayer_times", "heading-المواسم والأماكن",
                                          "rows-ramadan", "heading-التطبيق", "rows-share_cards", "language", "appearance",
                                          "feedback", "rows-licenses"])
        guard case .rows(let app) = blocks[6] else { return XCTFail("rows") }
        XCTAssertEqual(app.map(\.id), ["share_cards", "wallet_cards", "widgets"], "D260: «الويدجت» is the last row of «التطبيق»")
        guard case .rows(let prayer) = blocks[2] else { return XCTFail("rows") }
        XCTAssertEqual(prayer.map(\.id), ["prayer_times", "location", "notifications", "adhan_sound"])
    }

    func testMoreRowsFollowTheListAndKeepTheFixedOnes() {
        let rows = WaqarPanelMore.rows(json(#"""
        [{"id":"umrah","title":"عمرتي"},{"id":"link-site","title":"موقعنا","opens":"https://waqarapp.com"},
         {"id":"location","hidden":true},{"id":"ramadan","hidden":true},{"id":"link-x","opens":"quran"},
         {"id":"mars"},{"id":"umrah","hidden":true}]
        """#))
        XCTAssertEqual(rows.prefix(3).map(\.id), ["umrah", "link-site", "location"], "location cannot be hidden; a link needs a title")
        XCTAssertFalse(rows.contains { $0.id == "ramadan" })
        XCTAssertEqual(rows.first?.title, "عمرتي")
        XCTAssertEqual(rows[1].opens, .link(URL(string: "https://waqarapp.com")!))
        XCTAssertEqual(rows.count, WaqarPanelMore.ids.count - 1 + 1)
        let blocks = WaqarPanelMore.blocks(Array(rows.prefix(3)))
        XCTAssertEqual(blocks.map(\.id), ["heading-المواسم والأماكن", "rows-umrah", "heading-الصلاة", "rows-location"],
                       "an owner's row joins the group before it")
    }

    // MARK: - pages

    func testPagesKeepTheirGoodBlocks() {
        let pages = WaqarPanelPages.pages(json(#"""
        [{"id":"eid","title":"العيد","blocks":[{"h":"تكبيرات العيد"},{"p":"نص"},{"image":"pages/eid.jpg"},
          {"button":"اقرأ","opens":"quran"},{"button":"لا شيء","opens":"mars"},{"verse":"2:255"},{"verse":"115:1"},
          {"dhikr":"MORNING_H83"},{"x":1},7]},
         {"id":"eid","title":"مكررة"},{"id":"Bad","title":"x"},{"id":"no-title"},{"id":"gone","title":"x","hidden":true}]
        """#))
        XCTAssertEqual(pages.map(\.id), ["eid"])
        XCTAssertEqual(pages.first?.blocks, [.heading("تكبيرات العيد"), .paragraph("نص"), .image("pages/eid.jpg"),
                                             .button("اقرأ", .quran), .verse(surah: 2, ayah: 255), .dhikr("MORNING_H83")])
        let many = "[" + (0..<25).map { "{\"id\":\"p\($0)\",\"title\":\"t\"}" }.joined(separator: ",") + "]"
        XCTAssertEqual(WaqarPanelPages.pages(json(many)).count, 20)
    }

    // MARK: - wallet_cards

    func testTheWalletListFollowsThePanel() {
        XCTAssertEqual(WaqarAppConfig().walletCards, WaqarWalletPasses.cards)
        let cards = WaqarPanelWallet.cards(json(#"""
        [{"id":"sleep","name":"قبل النوم","color":"#123ABC"},{"id":"kursi","when":"","color":"red"},
         {"id":"qadr","hidden":true},{"id":"mars"}]
        """#))
        XCTAssertEqual(cards.map(\.id), ["sleep", "kursi", "morning", "evening", "travel", "home"])
        XCTAssertEqual(cards[0].name, "قبل النوم")
        XCTAssertTrue(cards[0].ownersName)
        XCTAssertEqual(cards[0].shownName, "قبل النوم")
        XCTAssertEqual(cards[0].color, 0x123ABC)
        XCTAssertEqual(cards[1], WaqarWalletPasses.cards[0], "bad fields keep the app's own")
        let none = WaqarPanelWallet.cards(json(WaqarWalletPasses.cards.map { "{\"id\":\"\($0.id)\",\"hidden\":true}" }
            .joined(separator: ",").wrappedInBrackets))
        XCTAssertEqual(none, WaqarWalletPasses.cards, "never an empty page")
    }

    // MARK: - panel-files

    func testFilePathsAndPictures() {
        XCTAssertTrue(WaqarPanelFiles.isPath("home/eid-2027_v2.webp"))
        for bad in ["", "/a.png", "a/../b.png", "a//b.png", "a b.png", "a/", String(repeating: "a", count: 121)] {
            XCTAssertFalse(WaqarPanelFiles.isPath(bad), bad)
        }
        XCTAssertEqual(WaqarPanelFiles.url("home/eid.webp")?.absoluteString,
                       "https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/panel-files/home/eid.webp")
        XCTAssertTrue(WaqarPanelFiles.isImage(Data([0xFF, 0xD8, 0xFF, 0xE0])))
        XCTAssertTrue(WaqarPanelFiles.isImage(Data([0x89, 0x50, 0x4E, 0x47, 0x0D])))
        XCTAssertTrue(WaqarPanelFiles.isImage(Data("RIFF\u{0}\u{0}\u{0}\u{0}WEBP".utf8)))
        XCTAssertFalse(WaqarPanelFiles.isImage(Data("RIFF\u{0}\u{0}\u{0}\u{0}WAVE".utf8)))
        XCTAssertFalse(WaqarPanelFiles.isImage(Data("<html>".utf8)))
    }
}

private extension String {
    var wrappedInBrackets: String { "[" + self + "]" }
}
