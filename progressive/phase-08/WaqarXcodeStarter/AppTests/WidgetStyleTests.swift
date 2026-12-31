import XCTest

/// D260: «الويدجت» — the look of each widget kind, its store, which controls change which widget, and «تراجع».
final class WidgetStyleTests: XCTestCase {
    private typealias S = WaqarWidgetStyle
    private typealias R = WaqarWidgetStyleRecord
    private typealias C = WaqarWidgetControl

    private func card(_ id: String) throws -> WaqarWidgetCard { try XCTUnwrap(WaqarWidgetCatalog.card(id)) }

    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let name = "waqar.tests.widgetStyles"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }
        try body(defaults)
    }

    // MARK: - The look

    func testDefaultsAreTheApprovedBase() {
        let s = S()
        XCTAssertEqual(s.bg, .sky)
        XCTAssertEqual(s.op, 92)
        XCTAssertEqual(s.solid, "#234F40")
        XCTAssertEqual(s.radius, 24)
        XCTAssertEqual(s.bw, 0, "no line along the edge, as today")
        XCTAssertFalse(s.drawsBorder)
        XCTAssertEqual(s.acc, "#D7C49E")
        XCTAssertEqual(s.txt, .auto)
        XCTAssertEqual(s.font, .waqar)
        XCTAssertEqual(s.size, 100)
        XCTAssertEqual(s.dig, .en, "123, as today (D46)")
        XCTAssertEqual(s.h24, .h12, "12-hour, as today (D46)")
        XCTAssertEqual(s.cd, .sec)
        XCTAssertEqual(s.mk, "", "like the accent")
        XCTAssertEqual(s.mks, .line)
        XCTAssertEqual(s.cg, .plain)
        XCTAssertEqual(s.parts, .fill)
        XCTAssertEqual(s.tsh, .auto)
        XCTAssertEqual(s.markerColour, s.acc)
    }

    func testLookRoundTripsThroughJSON() throws {
        var s = S()
        s.bg = .solid
        s.op = 40
        s.solid = "#10161F"
        s.radius = 12
        s.bw = 3
        s.acc = "#7FB8F0"
        s.txt = .d
        s.font = .kufi
        s.size = 110
        s.dig = .ar
        s.h24 = .h24
        s.mk = "#F5C451"
        s.mks = .thick
        s.cg = .sky
        s.parts = .line
        s.tsh = .off
        let record = R(style: s, content: ["title": false, "hijri": true])
        let data = try JSONEncoder().encode(record)
        XCTAssertEqual(try JSONDecoder().decode(R.self, from: data), record)
        let text = String(decoding: try JSONEncoder().encode(S()), as: UTF8.self)
        XCTAssertTrue(text.contains("\"h24\":\"12\""), "the clock is stored as the design's \"12\" / \"24\"")
        XCTAssertTrue(text.contains("\"bw\":0"), "«سمك الإطار» is stored as bw")
        XCTAssertFalse(text.contains("\"border\""), "the old «إطار رفيع» key is no longer written")
        var thick = S()
        thick.bw = 5
        let written = String(decoding: try JSONEncoder().encode(thick), as: UTF8.self)
        XCTAssertTrue(written.contains("\"bw\":5"))
        XCTAssertEqual(try JSONDecoder().decode(S.self, from: Data(written.utf8)).bw, 5)
    }

    func testOldThinBorderReadsAsOnePoint() throws {
        func bw(_ json: String) throws -> Int { try JSONDecoder().decode(S.self, from: Data(json.utf8)).bw }
        XCTAssertEqual(try bw(#"{"border":true}"#), 1, "an old look with «إطار رفيع» on draws a 1 pt line")
        XCTAssertEqual(try bw(#"{"border":false}"#), 0)
        XCTAssertEqual(try bw(#"{}"#), 0)
        XCTAssertEqual(try bw(#"{"border":true,"bw":4}"#), 4, "bw wins when both are there")
        XCTAssertEqual(try bw(#"{"border":true,"bw":0}"#), 0)
        XCTAssertEqual(try bw(#"{"bw":9}"#), 6, "clamped")
        XCTAssertEqual(try bw(#"{"bw":-2}"#), 0, "clamped")
        XCTAssertEqual(try bw(#"{"bw":"wide"}"#), 0, "a bad value reads as none")
        XCTAssertEqual(try bw(#"{"border":true,"bw":"wide"}"#), 1)
        let upgraded = try JSONDecoder().decode(S.self, from: Data(#"{"border":true}"#.utf8))
        let text = String(decoding: try JSONEncoder().encode(upgraded), as: UTF8.self)
        XCTAssertTrue(text.contains("\"bw\":1"))
        XCTAssertFalse(text.contains("\"border\""))
    }

    func testBadValuesReadAsTheirDefaults() throws {
        let json = ##"{"bg":"neon","op":500,"solid":"green","radius":1,"border":"yes","acc":"#12345","font":7,"size":50,"mk":"","h24":"24"}"##
        let s = try JSONDecoder().decode(S.self, from: Data(json.utf8))
        XCTAssertEqual(s.bg, .sky)
        XCTAssertEqual(s.op, 100, "clamped")
        XCTAssertEqual(s.solid, "#234F40")
        XCTAssertEqual(s.radius, 6, "clamped")
        XCTAssertEqual(s.bw, 0, "the old «إطار رفيع» key with a bad value reads as none")
        XCTAssertEqual(s.acc, "#D7C49E")
        XCTAssertEqual(s.font, .waqar)
        XCTAssertEqual(s.size, 85, "clamped")
        XCTAssertEqual(s.mk, "")
        XCTAssertEqual(s.h24, .h24, "good values are kept")
        XCTAssertEqual(try JSONDecoder().decode(S.self, from: Data("{}".utf8)), S())
    }

    func testBackgroundCouplingFollowsTheDesign() {
        var s = S()
        s.choose(background: .clear)
        XCTAssertEqual(s.parts, .none, "clear has text only")
        s.op = 5
        s.choose(background: .solid)
        XCTAssertEqual(s.parts, .fill)
        XCTAssertEqual(s.op, 60, "some ground comes back")
        XCTAssertFalse(s.drawsBorder)
        s.bw = 2
        XCTAssertTrue(s.drawsBorder, "«سمك الإطار» draws on every ground")
        s.choose(background: .sky)
        XCTAssertTrue(s.drawsBorder)
        XCTAssertEqual(s.bw, 2, "changing the ground keeps the line")
    }

    func testTextColourFollowsTheGround() {
        var s = S()
        XCTAssertFalse(s.darkText(lightSurroundings: true), "the dark sky has white text")
        s.bg = .solid
        s.solid = "#F8F6EF"
        XCTAssertTrue(s.darkText(lightSurroundings: false), "a light colour has dark text")
        s.txt = .w
        XCTAssertFalse(s.darkText(lightSurroundings: true))
    }

    // MARK: - The store

    func testNothingSavedDrawsEveryWidgetAsToday() throws {
        try withDefaults { defaults in
            XCTAssertTrue(WaqarWidgetStyles.load(from: defaults).isEmpty)
            for card in WaqarWidgetCatalog.cards {
                XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: card.kind, in: defaults), card.id)
            }
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: "waqar.widget.prayerTimes", in: nil))
        }
    }

    func testSavingOneKindKeepsTheOthersAndReadsBack() throws {
        try withDefaults { defaults in
            let times = try card("times")
            var record = R.standard(for: times)
            record.style.font = .plex
            record.content["city"] = false
            XCTAssertTrue(WaqarWidgetStyles.save(record, for: times, to: defaults))
            XCTAssertFalse(WaqarWidgetStyles.save(record, for: times, to: defaults), "nothing changed")
            let found = try XCTUnwrap(WaqarWidgetStyles.styledRecord(kind: times.kind, in: defaults))
            XCTAssertEqual(found.0.id, "times")
            XCTAssertEqual(found.1.style.font, .plex)
            XCTAssertFalse(found.1.isOn("city", in: times))
            XCTAssertEqual(Set(found.1.content.keys), Set(times.parts.map(\.id)), "every part written out")
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: "waqar.widget.prayerList", in: defaults), "other kinds stay as today")

            let list = try card("list")
            XCTAssertTrue(WaqarWidgetStyles.save(R.standard(for: list), for: list, to: defaults))
            XCTAssertEqual(Set(WaqarWidgetStyles.load(from: defaults).keys), [times.kind, list.kind])
            XCTAssertNotNil(WaqarWidgetStyles.styledRecord(kind: list.kind, in: defaults),
                            "once the editor changed something, the widget draws as the editor shows it, defaults too")
            XCTAssertTrue(try XCTUnwrap(WaqarWidgetStyles.record(for: list.kind, in: defaults)).isDefault(for: list))

            XCTAssertTrue(WaqarWidgetStyles.remove(kind: list.kind, from: defaults))
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: list.kind, in: defaults))
            XCTAssertTrue(WaqarWidgetStyles.remove(kind: times.kind, from: defaults))
            XCTAssertNil(defaults.data(forKey: WaqarWidgetStyles.storageKey), "an empty map leaves nothing behind")
        }
    }

    func testBadJSONReadsAsNothingSaved() throws {
        try withDefaults { defaults in
            defaults.set(Data("not json".utf8), forKey: WaqarWidgetStyles.storageKey)
            XCTAssertTrue(WaqarWidgetStyles.load(from: defaults).isEmpty)
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: "waqar.widget.prayerTimes", in: defaults))
            defaults.set(Data(#"["a"]"#.utf8), forKey: WaqarWidgetStyles.storageKey)
            XCTAssertTrue(WaqarWidgetStyles.load(from: defaults).isEmpty)
        }
        let mixed = #"{"waqar.widget.prayerTimes":{"style":{"bg":"solid","op":"x"},"content":{"city":false}},"waqar.widget.nextPrayer":7}"#
        let all = WaqarWidgetStyles.decode(Data(mixed.utf8))
        XCTAssertEqual(Set(all.keys), ["waqar.widget.prayerTimes"], "a bad entry is skipped, the good one kept")
        let times = try XCTUnwrap(all["waqar.widget.prayerTimes"])
        XCTAssertEqual(times.style.bg, .solid)
        XCTAssertEqual(times.style.op, 92, "a bad value is its default")
        XCTAssertEqual(times.content["city"], false)
        let empty = try JSONDecoder().decode(R.self, from: Data(#"{"style":3}"#.utf8))
        XCTAssertEqual(empty, R(), "a bad look reads as the defaults")
    }

    func testEveryWidgetIsStyledInPhaseTwo() throws {
        XCTAssertTrue(WaqarWidgetCatalog.cards.allSatisfy(\.styled), "phase 2: all twenty-one follow a saved look")
        try withDefaults { defaults in
            let khatma = try card("khatma")
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: khatma.kind, in: defaults), "nothing saved: today's drawing")
            var record = R.standard(for: khatma)
            record.style.font = .kufi
            XCTAssertTrue(WaqarWidgetStyles.save(record, for: khatma, to: defaults))
            let found = try XCTUnwrap(WaqarWidgetStyles.styledRecord(kind: khatma.kind, in: defaults))
            XCTAssertEqual(found.0.id, "khatma")
            XCTAssertEqual(found.1.style.font, .kufi)
        }
    }

    func testNothingSavedDrawsThePhaseTwoWidgetsAsTodayInEverySize() throws {
        let ids = ["resume", "khatma", "verse", "wird", "adhkar", "acount", "acountm", "dua", "listen", "listens",
                   "hijri", "qibla", "panel"]
        try withDefaults { defaults in
            for id in ids {
                let card = try card(id)
                for size: WaqarWidgetCard.Size? in [nil, .small, .medium, .large] {
                    XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: card.kind, size: size, in: defaults), "\(id) \(String(describing: size))")
                }
            }
            // A look saved for another widget leaves these as they are.
            let times = try card("times")
            XCTAssertTrue(WaqarWidgetStyles.save(R.standard(for: times), for: times, to: defaults))
            for id in ids {
                XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: try card(id).kind, size: try card(id).size, in: defaults), id)
            }
        }
    }

    func testEachSizeOfTheCounterAndTheListeningKeepsItsOwnLook() throws {
        let acount = try card("acount"), acountm = try card("acountm")
        let listen = try card("listen"), listens = try card("listens")
        XCTAssertEqual(acount.storeKey, "waqar.widget.adhkarCounter|large")
        XCTAssertEqual(acountm.storeKey, "waqar.widget.adhkarCounter|medium")
        XCTAssertEqual(listen.storeKey, "waqar.widget.listening|large")
        XCTAssertEqual(listens.storeKey, "waqar.widget.listening|small")
        XCTAssertEqual(try card("khatma").storeKey, "waqar.widget.khatma", "one card: keyed by its kind, as phase 1 saved it")
        XCTAssertEqual(Set(WaqarWidgetCatalog.cards.map(\.storeKey)).count, 23)

        XCTAssertEqual(WaqarWidgetCatalog.styledCard(kind: acount.kind, size: .large)?.id, "acount")
        XCTAssertEqual(WaqarWidgetCatalog.styledCard(kind: acount.kind, size: .medium)?.id, "acountm")
        XCTAssertEqual(WaqarWidgetCatalog.styledCard(kind: listen.kind, size: .large)?.id, "listen")
        XCTAssertEqual(WaqarWidgetCatalog.styledCard(kind: listen.kind, size: .small)?.id, "listens")
        XCTAssertEqual(WaqarWidgetCatalog.styledCard(kind: "waqar.widget.dailyDua", size: .medium)?.id, "dua",
                       "a medium «دعاء اليوم» takes its card's look")
        XCTAssertEqual(WaqarWidgetCatalog.styledCard(kind: "waqar.widget.fromWaqar", size: .medium)?.id, "panel")
        XCTAssertNil(WaqarWidgetCatalog.styledCard(kind: "waqar.widget.lockPrayer", size: .small), "the Lock Screen is not on the page")

        try withDefaults { defaults in
            var medium = R.standard(for: acountm)
            medium.style.font = .plex
            medium.content["text"] = false
            XCTAssertTrue(WaqarWidgetStyles.save(medium, for: acountm, to: defaults))
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: acount.kind, size: .large, in: defaults), "the large one stays as today")
            let found = try XCTUnwrap(WaqarWidgetStyles.styledRecord(kind: acount.kind, size: .medium, in: defaults))
            XCTAssertEqual(found.0.id, "acountm")
            XCTAssertFalse(found.1.isOn("text", in: acountm))

            var large = R.standard(for: acount)
            large.style.font = .kufi
            XCTAssertTrue(WaqarWidgetStyles.save(large, for: acount, to: defaults))
            XCTAssertEqual(try XCTUnwrap(WaqarWidgetStyles.styledRecord(kind: acount.kind, size: .large, in: defaults)).1.style.font, .kufi)
            XCTAssertEqual(try XCTUnwrap(WaqarWidgetStyles.styledRecord(kind: acount.kind, size: .medium, in: defaults)).1.style.font, .plex)

            XCTAssertTrue(WaqarWidgetStyles.save(R.standard(for: listens), for: listens, to: defaults))
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: listen.kind, size: .large, in: defaults))
            XCTAssertNotNil(WaqarWidgetStyles.styledRecord(kind: listen.kind, size: .small, in: defaults))

            XCTAssertTrue(WaqarWidgetStyles.remove(kind: acountm.storeKey, from: defaults))
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: acount.kind, size: .medium, in: defaults))
            XCTAssertNotNil(WaqarWidgetStyles.styledRecord(kind: acount.kind, size: .large, in: defaults))
        }
    }

    func testQiblaBearingIsKeptInWholeDegrees() throws {
        try withDefaults { defaults in
            XCTAssertNil(WaqarWidgetQibla.load(from: defaults))
            XCTAssertTrue(WaqarWidgetQibla.save(244.6, to: defaults))
            XCTAssertEqual(WaqarWidgetQibla.load(from: defaults), 245)
            XCTAssertFalse(WaqarWidgetQibla.save(245.2, to: defaults), "the same degree does not redraw the widget")
            XCTAssertTrue(WaqarWidgetQibla.save(359.7, to: defaults))
            XCTAssertEqual(WaqarWidgetQibla.load(from: defaults), 0, "360 is north")
            XCTAssertTrue(WaqarWidgetQibla.save(-90, to: defaults))
            XCTAssertEqual(WaqarWidgetQibla.load(from: defaults), 270)
            XCTAssertTrue(WaqarWidgetQibla.save(nil, to: defaults))
            XCTAssertNil(WaqarWidgetQibla.load(from: defaults), "no place: no direction")
            XCTAssertFalse(WaqarWidgetQibla.save(.nan, to: defaults))
            defaults.set(400.0, forKey: WaqarWidgetQibla.key)
            XCTAssertNil(WaqarWidgetQibla.load(from: defaults), "a bad value reads as none")
            XCTAssertFalse(WaqarWidgetQibla.save(10, to: nil))
        }
    }

    // MARK: - The catalogue

    func testCatalogueHasTwentyThreeWidgetsInTheirCategories() {
        let cards = WaqarWidgetCatalog.cards
        XCTAssertEqual(cards.count, 23)
        XCTAssertEqual(Set(cards.map(\.id)).count, 23)
        let counts = WaqarWidgetCard.Category.allCases.map { category in cards.filter { $0.category == category }.count }
        XCTAssertEqual(counts, [8, 4, 6, 2, 3])
        XCTAssertEqual(cards.prefix(3).map(\.id), ["summary", "list", "ring"], "the owner's main three")
        XCTAssertEqual(WaqarWidgetCard.Category.allCases.map(\.heading),
                       ["الصلاة", "القرآن", "الأذكار والدعاء", "الاستماع", "التقويم والقبلة"])
        XCTAssertEqual(cards.filter(\.styled).count, 23)
        XCTAssertEqual(WaqarWidgetCatalog.kindsWithSizes, ["waqar.widget.adhkarCounter", "waqar.widget.listening"])
        for card in cards {
            XCTAssertEqual(Set(card.parts.map(\.id)).count, card.parts.count, "\(card.id): unique parts")
            for part in card.parts {
                if let needs = part.needs { XCTAssertNotNil(card.part(needs), "\(card.id).\(part.id)") }
            }
        }
    }

    func testPartsFollowThePartTheyLiveIn() throws {
        let tidy = try card("tidy")
        var record = R.standard(for: tidy)
        XCTAssertTrue(record.isOn("pnames", in: tidy))
        XCTAssertFalse(record.isOn("hijri", in: tidy), "hijri is off by default")
        record.content["others"] = false
        XCTAssertFalse(record.isOn("pnames", in: tidy))
        XCTAssertTrue(record.isChosen("pnames", in: tidy), "it comes back with its parent")
        XCTAssertFalse(WaqarWidgetRelevance.tiles(tidy, record).contains { $0.id == "pnames" }, "no tile while it cannot show")
        XCTAssertTrue(WaqarWidgetRelevance.tiles(tidy, record).contains { $0.id == "others" })
        XCTAssertFalse(record.isDefault(for: tidy))
    }

    // MARK: - Which controls change which widget (iOS)

    private func controls(_ id: String, _ change: (inout R) -> Void = { _ in }) throws -> Set<C> {
        let card = try card(id)
        var record = R.standard(for: card)
        change(&record)
        return WaqarWidgetRelevance.controls(card, record)
    }

    func testEveryWidgetHasTheCommonControls() throws {
        for card in WaqarWidgetCatalog.cards where card.styled {
            let shown = WaqarWidgetRelevance.controls(card, .standard(for: card))
            XCTAssertTrue(shown.isSuperset(of: [.txt, .tsh, .font, .size]), card.id)
            XCTAssertEqual(shown.isSuperset(of: [.bg, .op]), !WaqarWidgetCatalog.onPhoto.contains(card.id), "\(card.id): a photo is over its ground")
            XCTAssertFalse(shown.contains(.solid), "\(card.id): «لون الخلفية» only with «لون»")
            XCTAssertTrue(shown.contains(.bw), "\(card.id): «سمك الإطار» on every widget")
            let lined = WaqarWidgetRelevance.controls(card, { var r = R.standard(for: card); r.style.bw = 1; return r }())
            // On iOS the line follows the system's corners, so it does not bring «الزوايا» by itself.
            XCTAssertEqual(lined.contains(.radius), shown.contains(.radius), "\(card.id): «الزوايا» is not about the line")
            XCTAssertTrue(lined.contains(.bw))
        }
    }

    func testTimesWidget() throws {
        let shown = try controls("times")
        XCTAssertEqual(shown, [.bg, .op, .txt, .tsh, .font, .size, .bw, .dig, .h24, .parts, .radius, .mk, .mks, .cg],
                       "the design's relevance for «مواقيت الصلاة»: no accent")
        XCTAssertFalse(try controls("times") { $0.style.parts = .line }.contains(.cg), "cell colour only when filled")
        let none = try controls("times") { $0.style.parts = .none }
        XCTAssertFalse(none.contains(.mks))
        XCTAssertFalse(none.contains(.radius))
        XCTAssertFalse(try controls("times") { $0.content["mark"] = false }.contains(.mk))
        XCTAssertFalse(try controls("times") { $0.content["ptimes"] = false }.contains(.h24))
        XCTAssertTrue(try controls("times") { $0.content["ptimes"] = false }.contains(.dig), "the countdown follows «الأرقام»")
    }

    func testNextWidget() throws {
        let shown = try controls("next")
        XCTAssertTrue(shown.isSuperset(of: [.dig, .h24, .parts]))
        XCTAssertFalse(shown.contains(.acc))
        XCTAssertFalse(shown.contains(.radius))
        let noTime = try controls("next") { $0.content["time"] = false }
        XCTAssertFalse(noTime.contains(.h24))
        XCTAssertTrue(noTime.contains(.dig))
        let quiet = try controls("next") { $0.content["time"] = false; $0.content["cd"] = false }
        XCTAssertFalse(quiet.contains(.dig))
        XCTAssertFalse(quiet.contains(.parts))
    }

    func testRingWidget() throws {
        let shown = try controls("ring")
        XCTAssertTrue(shown.contains(.acc), "the ring is drawn in the accent")
        XCTAssertTrue(shown.contains(.dig), "the countdown follows «الأرقام»")
        XCTAssertFalse(shown.contains(.h24), "no clock time")
        XCTAssertFalse(shown.contains(.parts))
        XCTAssertFalse(try controls("ring") { $0.content["ring"] = false }.contains(.acc))
    }

    func testApprovedWidget() throws {
        XCTAssertTrue(try controls("approved").isSuperset(of: [.dig, .h24, .parts, .radius]))
        let alone = try controls("approved") { $0.content["rest"] = false }
        XCTAssertFalse(alone.contains(.parts))
        XCTAssertFalse(alone.contains(.radius))
    }

    func testListWidget() throws {
        XCTAssertTrue(try controls("list").isSuperset(of: [.dig, .h24, .mk, .mks, .radius]))
        XCTAssertFalse(try controls("list").contains(.cg))
        XCTAssertFalse(try controls("list") { $0.content["mark"] = false }.contains(.mk))
    }

    func testTidyWidget() throws {
        let shown = try controls("tidy")
        XCTAssertTrue(shown.isSuperset(of: [.dig, .h24, .acc, .parts, .radius, .cg]))
        XCTAssertFalse(shown.contains(.mk))
        XCTAssertFalse(try controls("tidy") { $0.content["bar"] = false }.contains(.acc))
        XCTAssertFalse(try controls("tidy") { $0.content["others"] = false }.contains(.cg))
    }

    func testCountWidget() throws {
        XCTAssertTrue(try controls("count").isSuperset(of: [.dig, .h24, .parts, .radius, .mk, .mks]))
        let noTable = try controls("count") { $0.content["table"] = false }
        XCTAssertFalse(noTable.contains(.h24))
        XCTAssertFalse(noTable.contains(.mk), "the marker lives in the table")
        XCTAssertTrue(noTable.contains(.dig))
    }

    func testSummaryWidget() throws {
        XCTAssertTrue(try controls("summary").isSuperset(of: [.dig, .h24, .acc, .parts, .radius, .mk]))
        let bare = try controls("summary") { record in
            for part in ["bar", "btn", "dhikr"] { record.content[part] = false }
        }
        XCTAssertFalse(bare.contains(.acc))
    }

    // MARK: Phase 2: the other thirteen (SPEC-ALL §4.8 as iOS draws them)

    func testResumeWidget() throws {
        XCTAssertEqual(try controls("resume"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .dig, .acc, .parts])
        XCTAssertFalse(try controls("resume") { $0.content["page"] = false }.contains(.dig))
        let bare = try controls("resume") { $0.content["bar"] = false; $0.content["btn"] = false }
        XCTAssertFalse(bare.contains(.acc))
        XCTAssertFalse(bare.contains(.parts))
        XCTAssertFalse(try controls("resume").contains(.h24), "no clock time")
    }

    func testKhatmaWidget() throws {
        XCTAssertEqual(try controls("khatma"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .dig, .acc, .parts])
        let noJuz = try controls("khatma") { $0.content["juz"] = false }
        XCTAssertFalse(noJuz.contains(.acc), "the juz dots are drawn in the accent")
        XCTAssertFalse(noJuz.contains(.parts))
        XCTAssertFalse(try controls("khatma") { $0.content["pct"] = false; $0.content["left"] = false }.contains(.dig))
    }

    func testVerseWidget() throws {
        let card = try card("verse")
        XCTAssertFalse(R.standard(for: card).isOn("share", in: card), "the share button is off by default")
        XCTAssertEqual(try controls("verse"), [.txt, .tsh, .font, .size, .bw, .dig])
        XCTAssertEqual(try controls("verse") { $0.content["photo"] = false }, [.bg, .op, .txt, .tsh, .font, .size, .bw, .dig])
        XCTAssertEqual(try controls("hadith"), [.txt, .tsh, .font, .size, .bw])
        XCTAssertEqual(try controls("hadith") { $0.content["photo"] = false; $0.style.bg = .frame }, [.bg, .txt, .tsh, .font, .size, .bw])
        let shared = try controls("verse") { $0.content["share"] = true }
        XCTAssertTrue(shared.isSuperset(of: [.acc, .parts]))
        XCTAssertFalse(try controls("verse") { $0.content["ref"] = false }.contains(.dig))
    }

    func testWirdWidget() throws {
        XCTAssertEqual(try controls("wird"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .dig, .acc, .parts, .radius])
        XCTAssertFalse(try controls("wird") { $0.style.parts = .none }.contains(.radius))
        let noAdhkar = try controls("wird") { $0.content["adhkar"] = false }
        XCTAssertFalse(noAdhkar.contains(.acc), "«ابدأ» lives in the adhkar box")
        let card = try card("wird")
        var record = R.standard(for: card)
        record.content["adhkar"] = false
        XCTAssertFalse(record.isOn("btn", in: card))
        XCTAssertFalse(WaqarWidgetRelevance.tiles(card, record).contains { $0.id == "btn" })
        let empty = try controls("wird") { $0.content["quran"] = false; $0.content["adhkar"] = false; $0.content["date"] = false }
        XCTAssertFalse(empty.contains(.parts))
        XCTAssertFalse(empty.contains(.radius))
        XCTAssertFalse(empty.contains(.dig))
    }

    func testAdhkarWidget() throws {
        XCTAssertEqual(try controls("adhkar"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .acc, .parts])
        XCTAssertEqual(try controls("adhkar") { $0.content["btn"] = false }, [.bg, .op, .txt, .tsh, .font, .size, .bw])
    }

    func testAdhkarCounterWidgets() throws {
        XCTAssertEqual(try controls("acount"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .dig, .acc, .parts])
        let noCircle = try controls("acount") { $0.content["count"] = false }
        XCTAssertFalse(noCircle.contains(.acc))
        XCTAssertTrue(noCircle.contains(.parts), "the arrows still follow «الأشكال»")
        XCTAssertFalse(try controls("acount") { $0.content["count"] = false; $0.content["arrows"] = false }.contains(.parts))
        let card = try card("acount")
        var record = R.standard(for: card)
        record.content["count"] = false
        XCTAssertFalse(record.isOn("goal", in: card), "the goal lives in the circle")

        XCTAssertEqual(try controls("acountm"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .dig, .acc, .parts])
        let medium = try controls("acountm") { $0.content["count"] = false; $0.content["step"] = false }
        XCTAssertEqual(medium, [.bg, .op, .txt, .tsh, .font, .size, .bw])
    }

    func testDuaWidget() throws {
        XCTAssertEqual(try controls("dua"), [.bg, .op, .txt, .tsh, .font, .size, .bw], "words only")
    }

    func testListeningWidgets() throws {
        XCTAssertEqual(try controls("listen"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .dig, .acc, .parts, .radius])
        XCTAssertFalse(try controls("listen") { $0.content["times"] = false }.contains(.dig))
        XCTAssertFalse(try controls("listen") { $0.content["fav"] = false }.contains(.radius), "the favourites are the only boxes")
        let quiet = try controls("listen") { for part in ["bar", "controls", "fav"] { $0.content[part] = false } }
        XCTAssertFalse(quiet.contains(.acc))
        XCTAssertFalse(quiet.contains(.parts))

        XCTAssertEqual(try controls("listens"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .acc, .parts])
        XCTAssertEqual(try controls("listens") { $0.content["play"] = false; $0.content["bar"] = false },
                       [.bg, .op, .txt, .tsh, .font, .size, .bw])
    }

    func testHijriWidget() throws {
        XCTAssertEqual(try controls("hijri"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .dig, .acc, .parts])
        let noBand = try controls("hijri") { $0.content["band"] = false }
        XCTAssertFalse(noBand.contains(.acc))
        XCTAssertTrue(noBand.contains(.parts), "the occasion's pill")
        XCTAssertTrue(noBand.contains(.dig))
        let words = try controls("hijri") { for part in ["band", "day", "greg", "occ"] { $0.content[part] = false } }
        XCTAssertEqual(words, [.bg, .op, .txt, .tsh, .font, .size, .bw])
    }

    func testQiblaWidget() throws {
        XCTAssertEqual(try controls("qibla"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .acc, .parts])
        XCTAssertEqual(try controls("qibla") { $0.content["compass"] = false }, [.bg, .op, .txt, .tsh, .font, .size, .bw])
    }

    func testPanelWidget() throws {
        XCTAssertEqual(try controls("panel"), [.bg, .op, .txt, .tsh, .font, .size, .bw, .acc, .parts])
        let noButton = try controls("panel") { $0.content["btn"] = false }
        XCTAssertTrue(noButton.contains(.acc), "the logo is in the accent")
        XCTAssertFalse(noButton.contains(.parts))
        XCTAssertFalse(try controls("panel") { $0.content["btn"] = false; $0.content["logo"] = false }.contains(.acc))
    }

    /// D268: with its photo on, «اسم اليوم» has no ground to choose.
    func testTheNameHasAGroundOnlyWithoutItsPhoto() throws {
        XCTAssertEqual(try controls("name"), [.txt, .tsh, .font, .size, .bw])
        XCTAssertEqual(try controls("name") { $0.content["photo"] = false }, [.bg, .op, .txt, .tsh, .font, .size, .bw])
    }

    /// D270: «تعديل» on «تصميم وقار» starts from WAQAR's own drawing, with nothing changed and every part shown.
    func testEditingStartsFromWaqarsOwnDrawing() throws {
        for card in WaqarWidgetCatalog.cards {
            let start = R.waqar(for: card)
            XCTAssertNil(WaqarWidgetReady.of(start, in: card), card.id)
            guard let own = card.own else { XCTAssertTrue(WaqarWidgetCatalog.onPhoto.contains(card.id)); XCTAssertEqual(start, .standard(for: card)); continue }
            XCTAssertTrue(start.isOwn && start.style.bg == .waqar && start.style.size == 100, card.id)
            XCTAssertEqual(start.normalized(for: card), start, card.id)
            XCTAssertTrue(own.parts.allSatisfy { start.isOn($0.id, in: card) }, card.id)
            XCTAssertEqual(WaqarWidgetRelevance.tiles(card, start), own.parts, card.id)
            let shown = WaqarWidgetRelevance.controls(card, start)
            XCTAssertTrue(shown.isSubset(of: [.bg, .solid, .font, .size, .bw, .dig, .h24]), card.id)
        }
    }

    /// Its JSON is read back, and a value of the other drawing is put right.
    func testWaqarsOwnDrawingIsKept() throws {
        try withDefaults { defaults in
            let times = try card("times")
            var record = R.waqar(for: times)
            record.style.bg = .solid
            record.content["city"] = false
            XCTAssertTrue(WaqarWidgetStyles.save(record, for: times, to: defaults))
            XCTAssertEqual(WaqarWidgetStyles.record(for: times.storeKey, in: defaults), record)
            XCTAssertEqual(WaqarWidgetStyles.mine(for: times, in: defaults), record)
        }
        let odd = #"{"times":{"style":{"drawing":"waqar","bg":"glass","size":118},"content":{}},"list":{"style":{"bg":"waqar"},"content":{}}}"#
        let read = WaqarWidgetStyles.decode(Data(odd.utf8))
        XCTAssertEqual(read["times"]?.style.bg, .waqar)
        // D287: WAQAR's own drawing on the coming prayer's sky.
        let sky = WaqarWidgetStyles.decode(Data(#"{"times":{"style":{"drawing":"waqar","bg":"sky"},"content":{}}}"#.utf8))
        XCTAssertEqual(sky["times"]?.style.bg, .sky)
        XCTAssertEqual(read["times"]?.style.size, 104)
        XCTAssertEqual(read["list"]?.style.bg, .sky)
    }

    /// D269: a ready look never takes the place of one's own, and each is known again.
    func testReadyLooksKeepOnesOwn() throws {
        for card in WaqarWidgetCatalog.cards {
            XCTAssertEqual(WaqarWidgetReady.all(for: card).contains(.frame), WaqarWidgetCatalog.onPhoto.contains(card.id), card.id)
            for ready in WaqarWidgetReady.all(for: card) { XCTAssertEqual(WaqarWidgetReady.of(ready.record(for: card), in: card), ready, card.id) }
            XCTAssertNil(WaqarWidgetReady.of(.standard(for: card), in: card), card.id)
        }
        try withDefaults { defaults in
            let times = try card("times")
            var own = R.standard(for: times)
            own.style.font = .kufi
            XCTAssertNil(WaqarWidgetStyles.mine(for: times, in: defaults))
            XCTAssertTrue(WaqarWidgetStyles.save(own, for: times, to: defaults))
            XCTAssertTrue(WaqarWidgetStyles.save(WaqarWidgetReady.ivory.record(for: times), for: times, to: defaults))
            XCTAssertEqual(WaqarWidgetStyles.mine(for: times, in: defaults), own.normalized(for: times))
            WaqarWidgetStyles.remove(kind: times.storeKey, from: defaults)
            XCTAssertEqual(WaqarWidgetStyles.mine(for: times, in: defaults), own.normalized(for: times), "«تصميم وقار» keeps it too")
            WaqarWidgetStyles.keepMine(nil, for: times, in: defaults)
            XCTAssertNil(WaqarWidgetStyles.mine(for: times, in: defaults))
        }
    }

    /// D293: a look of «آية اليوم» from before its photo keeps its ground; what was changed of WAQAR's own is the frame.
    func testTheVerseSavedBeforeItsPhoto() throws {
        let verse = try card("verse")
        XCTAssertTrue(R.standard(for: verse).isOn("photo", in: verse), "the photo is what WAQAR draws")
        func saved(_ json: String) -> R? { WaqarWidgetStyles.decode(Data(#"{"\#(WaqarWidgetCatalog.verseKind)":\#(json)}"#.utf8))[WaqarWidgetCatalog.verseKind] }
        let solid = try XCTUnwrap(saved(#"{"style":{"bg":"solid"},"content":{"title":true}}"#))
        XCTAssertEqual(solid.style.bg, .solid)
        XCTAssertFalse(solid.isOn("photo", in: verse))
        let own = try XCTUnwrap(saved(#"{"style":{"drawing":"waqar","bg":"waqar","font":"kufi"},"content":{"ref":false}}"#))
        XCTAssertFalse(own.isOwn)
        XCTAssertEqual(own.style.bg, .frame)
        XCTAssertEqual(own.style.font, .kufi)
        XCTAssertFalse(own.isOn("photo", in: verse) || own.isOn("ref", in: verse))
        try withDefaults { defaults in
            var record = R.standard(for: verse)
            record.style.size = 110
            XCTAssertTrue(WaqarWidgetStyles.save(record, for: verse, to: defaults))
            XCTAssertEqual(WaqarWidgetStyles.styledRecord(kind: verse.kind, in: defaults)?.1.isOn("photo", in: verse), true, "a photo look saved now stays one")
        }
    }

    func testNoPhaseTwoWidgetShowsClockOrMarkerControls() {
        for id in ["resume", "khatma", "verse", "wird", "adhkar", "acount", "acountm", "dua", "listen", "listens", "hijri", "qibla", "panel"] {
            guard let card = WaqarWidgetCatalog.card(id) else { return XCTFail(id) }
            let shown = WaqarWidgetRelevance.controls(card, .standard(for: card))
            XCTAssertFalse(shown.contains(.h24), "\(id): no prayer time shown")
            XCTAssertFalse(shown.contains(.mk), "\(id): no coming prayer to mark")
            XCTAssertFalse(shown.contains(.mks), id)
            XCTAssertFalse(shown.contains(.cg), "\(id): «تدرّج وقت كل صلاة» is for the prayer boxes")
        }
    }

    func testGroundControlsFollowTheBackground() throws {
        let solid = try controls("times") { $0.style.choose(background: .solid) }
        XCTAssertTrue(solid.contains(.solid))
        let faint = try controls("times") { $0.style.op = 20 }
        XCTAssertTrue(faint.contains(.bw))
        let clear = try controls("times") { $0.style.choose(background: .clear) }
        XCTAssertFalse(clear.contains(.op))
        XCTAssertTrue(clear.contains(.bw), "«سمك الإطار» with every background")
        XCTAssertTrue(solid.contains(.bw))
        let words = try controls("dua")
        XCTAssertFalse(words.contains(.radius))
        XCTAssertFalse(try controls("dua") { $0.style.bw = 3 }.contains(.radius), "on iOS the line follows the system's corners")
        XCTAssertFalse(try controls("dua") { $0.style.bw = 0 }.contains(.radius))
        XCTAssertEqual(WaqarWidgetRelevance.iOSBackgrounds, [.sky, .solid], "iOS: transparency comes from the phone")
    }

    // MARK: - «تراجع»

    func testUndoKeepsFiftyStepsAndNoEmptyOnes() {
        var history = WaqarWidgetStyleHistory()
        XCTAssertFalse(history.canUndo)
        var record = R()
        history.changed(from: record, to: record)
        XCTAssertFalse(history.canUndo, "nothing changed, nothing kept")
        for size in 86...118 {
            let before = record
            record.style.size = size
            history.changed(from: before, to: record)
        }
        for radius in 6...30 {
            let before = record
            record.style.radius = radius
            history.changed(from: before, to: record)
        }
        XCTAssertEqual(history.steps.count, WaqarWidgetStyleHistory.depth)
        XCTAssertEqual(history.undo()?.style.radius, 29)
        var undone = 1
        while history.undo() != nil { undone += 1 }
        XCTAssertEqual(undone, 50)
        XCTAssertFalse(history.canUndo)
    }

    func testUndoBringsBackHiddenParts() throws {
        let times = try card("times")
        var history = WaqarWidgetStyleHistory()
        let before = R.standard(for: times)
        var after = before
        after.content["city"] = false
        history.changed(from: before, to: after)
        let back = try XCTUnwrap(history.undo())
        XCTAssertTrue(back.isOn("city", in: times))
    }

    func testRestoreOriginalForgetsTheLookAndUndoSavesItAgain() throws {
        try withDefaults { defaults in
            let times = try card("times")
            var history = WaqarWidgetStyleHistory()
            let first = R.standard(for: times)
            var changed = first
            changed.style.font = .kufi
            changed.content["city"] = false
            history.changed(from: first, to: changed, saved: false)
            XCTAssertTrue(WaqarWidgetStyles.save(changed, for: times, to: defaults))
            XCTAssertNotNil(WaqarWidgetStyles.styledRecord(kind: times.kind, in: defaults))

            XCTAssertTrue(WaqarWidgetStyles.restoreOriginal(changed, for: times, in: defaults, history: &history))
            XCTAssertNil(WaqarWidgetStyles.record(for: times.kind, in: defaults), "nothing saved for the kind")
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: times.kind, in: defaults), "drawn exactly as before the page")
            XCTAssertNil(defaults.data(forKey: WaqarWidgetStyles.storageKey))
            XCTAssertFalse(WaqarWidgetStyles.restoreOriginal(R.standard(for: times), for: times, in: defaults, history: &history),
                           "nothing saved, nothing to forget")
            XCTAssertEqual(history.steps.count, 2, "the second, empty reset keeps nothing")

            // «تراجع» brings the look back and saves it again.
            let back = try XCTUnwrap(history.undoStep())
            XCTAssertEqual(back, WaqarWidgetStyleHistory.Step(record: changed, saved: true))
            XCTAssertTrue(WaqarWidgetStyles.save(back.record, for: times, to: defaults))
            let found = try XCTUnwrap(WaqarWidgetStyles.styledRecord(kind: times.kind, in: defaults))
            XCTAssertEqual(found.1, changed.normalized(for: times))
            // One more goes back to before anything was saved.
            XCTAssertEqual(history.undoStep(), WaqarWidgetStyleHistory.Step(record: first, saved: false))
            XCTAssertFalse(history.canUndo)
        }
    }

    func testRestoreOriginalKeepsSavedDefaultsInUndo() throws {
        try withDefaults { defaults in
            let list = try card("list")
            let standard = R.standard(for: list)
            XCTAssertTrue(WaqarWidgetStyles.save(standard, for: list, to: defaults))
            var history = WaqarWidgetStyleHistory()
            XCTAssertTrue(WaqarWidgetStyles.restoreOriginal(standard, for: list, in: defaults, history: &history))
            XCTAssertTrue(history.canUndo, "kept even though the saved look was the defaults")
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: list.kind, in: defaults))
            XCTAssertEqual(history.undo(), standard)
        }
    }

    // MARK: - «الأرقام» and «الساعة»

    func testNumbersFollowTheChoice() throws {
        XCTAssertEqual(WaqarWidgetNumbers.shown("15:27 · 1:26:03", digits: .en), "15:27 · 1:26:03")
        XCTAssertEqual(WaqarWidgetNumbers.shown("15:27", digits: .ar), "١٥:٢٧")
        let zone = try XCTUnwrap(TimeZone(identifier: "Asia/Riyadh"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 15, minute: 7)))
        XCTAssertEqual(WaqarWidgetNumbers.time(date, zone: zone, clock: .h24, digits: .en), "15:07")
        XCTAssertEqual(WaqarWidgetNumbers.time(date, zone: zone, clock: .h24, digits: .ar), "١٥:٠٧")
        XCTAssertTrue(WaqarWidgetNumbers.time(date, zone: zone, clock: .h12, digits: .en).hasPrefix("3:07 "))
        XCTAssertEqual(WaqarWidgetNumbers.countdownLocaleIdentifier(.en, appLocale: "ar"), "ar")
        XCTAssertEqual(WaqarWidgetNumbers.countdownLocaleIdentifier(.ar, appLocale: "ar@numbers=latn"), "ar@numbers=arab")
    }
}
