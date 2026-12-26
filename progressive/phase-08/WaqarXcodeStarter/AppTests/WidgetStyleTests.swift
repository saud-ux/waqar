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
        XCTAssertFalse(s.border)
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
        s.border = true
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
    }

    func testBadValuesReadAsTheirDefaults() throws {
        let json = ##"{"bg":"neon","op":500,"solid":"green","radius":1,"border":"yes","acc":"#12345","font":7,"size":50,"mk":"","h24":"24"}"##
        let s = try JSONDecoder().decode(S.self, from: Data(json.utf8))
        XCTAssertEqual(s.bg, .sky)
        XCTAssertEqual(s.op, 100, "clamped")
        XCTAssertEqual(s.solid, "#234F40")
        XCTAssertEqual(s.radius, 6, "clamped")
        XCTAssertFalse(s.border)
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
        XCTAssertTrue(s.borderAllowed)
        s.op = 5
        s.choose(background: .solid)
        XCTAssertEqual(s.parts, .fill)
        XCTAssertEqual(s.op, 60, "some ground comes back")
        XCTAssertFalse(s.borderAllowed)
        s.border = true
        XCTAssertFalse(s.drawsBorder)
        s.op = 30
        XCTAssertTrue(s.drawsBorder)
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

    func testOnlyThePrayerWidgetsAreStyledInPhaseOne() throws {
        try withDefaults { defaults in
            let khatma = try card("khatma")
            XCTAssertFalse(khatma.styled)
            var record = R.standard(for: khatma)
            record.style.font = .kufi
            WaqarWidgetStyles.save(record, for: khatma, to: defaults)
            XCTAssertNil(WaqarWidgetStyles.styledRecord(kind: khatma.kind, in: defaults), "phase 2 keeps today's look")
        }
    }

    // MARK: - The catalogue

    func testCatalogueHasTwentyOneWidgetsInTheirCategories() {
        let cards = WaqarWidgetCatalog.cards
        XCTAssertEqual(cards.count, 21)
        XCTAssertEqual(Set(cards.map(\.id)).count, 21)
        let counts = WaqarWidgetCard.Category.allCases.map { category in cards.filter { $0.category == category }.count }
        XCTAssertEqual(counts, [8, 4, 4, 2, 3])
        XCTAssertEqual(WaqarWidgetCard.Category.allCases.map(\.heading),
                       ["الصلاة", "القرآن", "الأذكار والدعاء", "الاستماع", "التقويم والقبلة"])
        XCTAssertEqual(cards.filter(\.styled).map(\.id), ["next", "ring", "approved", "times", "list", "tidy", "count", "summary"])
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
            XCTAssertTrue(shown.isSuperset(of: [.bg, .op, .txt, .tsh, .font, .size]), card.id)
            XCTAssertFalse(shown.contains(.solid), "\(card.id): «لون الخلفية» only with «لون»")
            XCTAssertFalse(shown.contains(.border), "\(card.id): «إطار رفيع» only on a faint ground")
        }
    }

    func testTimesWidget() throws {
        let shown = try controls("times")
        XCTAssertEqual(shown, [.bg, .op, .txt, .tsh, .font, .size, .dig, .h24, .parts, .radius, .mk, .mks, .cg],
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

    func testGroundControlsFollowTheBackground() throws {
        let solid = try controls("times") { $0.style.choose(background: .solid) }
        XCTAssertTrue(solid.contains(.solid))
        let faint = try controls("times") { $0.style.op = 20 }
        XCTAssertTrue(faint.contains(.border))
        let clear = try controls("times") { $0.style.choose(background: .clear) }
        XCTAssertFalse(clear.contains(.op))
        XCTAssertTrue(clear.contains(.border))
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
