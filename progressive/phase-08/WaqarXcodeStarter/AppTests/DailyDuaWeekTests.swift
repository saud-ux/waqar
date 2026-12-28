import XCTest
import WaqarAdhkarCore
import WaqarPresentationCore

/// D263: the seven days of the «دعاء اليوم» sheet, each with the dua the widget's rotation gave it.
@MainActor
final class DailyDuaWeekTests: XCTestCase {
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!
    private var library: WaqarQuranLibrary { WaqarQuranLibrary(bundle: Bundle(for: DailyDuaWeekTests.self)) }

    private func dua(_ text: String) -> WaqarDailyContent.Dua {
        WaqarDailyContent.Dua(text: text, reference: "ref \(text)", isQuran: false)
    }

    private func noon(_ day: Int, month: Int = 12, year: Int = 2026, in zone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    func testTheWeekEndsAtTheTappedDay() {
        let week = WaqarDailyContent.week(endingAt: "2026-12-24", now: noon(26, in: riyadh), timeZone: riyadh,
                                          duas: [dua("a"), dua("b")])
        XCTAssertEqual(week.map(\.localDay), ["2026-12-18", "2026-12-19", "2026-12-20", "2026-12-21",
                                              "2026-12-22", "2026-12-23", "2026-12-24"])
        // Across a month and a year end too.
        let turn = WaqarDailyContent.week(endingAt: "2027-01-02", now: noon(26, in: riyadh), timeZone: riyadh, duas: [])
        XCTAssertEqual(turn.first?.localDay, "2026-12-27")
        XCTAssertEqual(turn.last?.localDay, "2027-01-02")
    }

    func testAnUnreadableDayEndsTheWeekToday() {
        let now = noon(24, in: riyadh)
        for bad in ["", "today", "2026-02-31", "2026-13-01", "2026-12"] {
            let week = WaqarDailyContent.week(endingAt: bad, now: now, timeZone: riyadh, duas: [dua("a")])
            XCTAssertEqual(week.count, 7, bad)
            XCTAssertEqual(week.last?.localDay, "2026-12-24", bad)
        }
        XCTAssertEqual(WaqarDailyContent.week(endingAt: nil, now: now, timeZone: riyadh, duas: []).last?.localDay, "2026-12-24")
    }

    func testPastDaysStepBackThroughTheRotation() {
        let list = ["a", "b", "c", "d", "e"].map(dua)
        let week = WaqarDailyContent.week(endingAt: "2026-12-24", now: noon(24, in: riyadh), timeZone: riyadh, duas: list)
        for day in week {
            XCTAssertEqual(day.dua, list[WaqarDailyContent.dayIndex(day.date, timeZone: riyadh) % list.count], day.localDay)
        }
        for (earlier, later) in zip(week, week.dropFirst()) {
            let a = list.firstIndex(of: earlier.dua!)!, b = list.firstIndex(of: later.dua!)!
            XCTAssertEqual((a + 1) % list.count, b, later.localDay)
        }
    }

    func testNoRotationGivesDaysWithoutADua() {
        let week = WaqarDailyContent.week(endingAt: "2026-12-24", now: noon(24, in: riyadh), timeZone: riyadh, duas: [])
        XCTAssertEqual(week.count, 7)
        XCTAssertTrue(week.allSatisfy { $0.dua == nil })
    }

    /// Each day is noon in the prayer location's time zone, so its Hijri chip (Umm al-Qura there) is that day's.
    func testTheDaysReadAsTheirHijriDays() {
        for zone in [riyadh, TimeZone(identifier: "America/Los_Angeles")!, TimeZone(identifier: "Pacific/Auckland")!] {
            var hijri = Calendar(identifier: .islamicUmmAlQura)
            hijri.timeZone = zone
            let week = WaqarDailyContent.week(endingAt: "2026-12-24", now: Date(), timeZone: zone, duas: [])
            // 18–24 December 2026 are 9–15 Rajab 1448.
            XCTAssertEqual(week.map { hijri.component(.day, from: $0.date) }, Array(9...15), zone.identifier)
            XCTAssertTrue(week.allSatisfy { hijri.component(.month, from: $0.date) == 7 }, zone.identifier)
        }
    }

    /// The day turns at the zone's own midnight, not at GMT's (3 am in Riyadh).
    func testTheDayTurnsAtLocalMidnight() throws {
        for zone in [riyadh, TimeZone(identifier: "America/Los_Angeles")!, TimeZone(identifier: "Pacific/Auckland")!] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            let indexes = try [0, 2, 12, 23].map { hour in
                WaqarDailyContent.dayIndex(try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: hour, minute: 44))), timeZone: zone)
            }
            XCTAssertEqual(indexes, Array(repeating: 739_979, count: 4), zone.identifier)
        }
    }

    func testTodayIsTheWidgetsDua() throws {
        let library = self.library
        let names: (Int) -> String? = { library.surah($0)?.nameArabic }
        let adhkar = WaqarContentCatalogs.adhkar()
        let now = Date()
        let duas = WaqarDailyContent.duas(verse: { library.verse($0) }, surahName: names, adhkar: adhkar)
        let widget = try XCTUnwrap(WaqarDailyContent.widgetTexts(now: now, timeZone: riyadh, verse: { library.verse($0) },
                                                                 surahName: names, adhkar: adhkar).first)
        let today = try XCTUnwrap(WaqarDailyContent.week(endingAt: widget.localDay, now: now, timeZone: riyadh, duas: duas).last)
        XCTAssertEqual(today.localDay, widget.localDay)
        XCTAssertEqual(today.dua?.text, widget.dua)
        XCTAssertEqual(today.dua?.reference, widget.duaReference)
        XCTAssertEqual(today.dua?.isQuran, widget.duaIsQuran)
    }

    func testQuranDuasCarryTheirAyah() throws {
        let library = self.library
        let duas = WaqarDailyContent.duas(verse: { library.verse($0) }, surahName: { library.surah($0)?.nameArabic },
                                          adhkar: nil)
        XCTAssertFalse(duas.isEmpty)
        for dua in duas {
            let key = try XCTUnwrap(dua.verse, dua.text)
            XCTAssertTrue(WaqarDailyContent.quranDuas.contains(key))
            XCTAssertEqual(dua.text, WaqarQuranLibrary.displayText(try XCTUnwrap(library.verse(key)).uthmaniText))
        }
    }

    func testTheReferenceAndTheCopiedText() {
        let ayah = WaqarDailyContent.Dua(text: "رَبَّنَآ \u{2060}\u{06DD}٥٣", reference: "آل عمران 53", isQuran: true,
                                         verse: WaqarVerseKey(surah: 3, ayah: 53))
        let reference = WaqarDailyContent.sheetReference(ayah) { $0 == 3 ? "آل عمران" : nil }
        XCTAssertEqual(reference, "سورة آل عمران · 53")
        XCTAssertEqual(WaqarDailyContent.sheetShareText(ayah, reference: reference), "رَبَّنَآ \u{06DD}٥٣\nسورة آل عمران · 53")
        // Without the surah's name, the rotation's own reference.
        XCTAssertEqual(WaqarDailyContent.sheetReference(ayah) { _ in nil }, "آل عمران 53")
        let hisn = WaqarDailyContent.Dua(text: "اللهم", reference: "حصن المسلم", isQuran: false)
        XCTAssertEqual(WaqarDailyContent.sheetReference(hisn) { _ in "x" }, "حصن المسلم")
        XCTAssertEqual(WaqarDailyContent.sheetShareText(hisn, reference: "حصن المسلم"), "اللهم\nحصن المسلم")
    }
}
