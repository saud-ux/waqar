import XCTest
@testable import WaqarPresentationCore

/// D185: the Lock Screen adhkar circle, card and control. Prayer times are SYNTHETIC fixtures in
/// Riyadh (UTC+3), never a timetable: Fajr 04:45, Dhuhr 11:40, Asr 14:55, Maghrib 17:25, Isha 18:55.
final class LockAdhkarTests: XCTestCase {
    private func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    private func day(_ key: String, _ times: [String]) -> WaqarWidgetPrayerDay {
        let names = ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]
        return WaqarWidgetPrayerDay(localDay: key,
                                    prayers: zip(names, times).map { WaqarPrayerWidgetTime(name: $0.0, time: date($0.1)) },
                                    sunrise: nil)
    }

    private var snapshot: WaqarWidgetSnapshot {
        WaqarWidgetSnapshot(savedAt: date("2026-10-26T00:00:00Z"), timeZoneIdentifier: "Asia/Riyadh",
                            days: [day("2026-10-26", ["2026-10-26T01:45:00Z", "2026-10-26T08:40:00Z", "2026-10-26T11:55:00Z",
                                                      "2026-10-26T14:25:00Z", "2026-10-26T15:55:00Z"]),
                                   day("2026-10-27", ["2026-10-27T01:46:00Z", "2026-10-27T08:40:00Z", "2026-10-27T11:54:00Z",
                                                      "2026-10-27T14:24:00Z", "2026-10-27T15:54:00Z"])])
    }

    private func section(_ iso: String, _ snapshot: WaqarWidgetSnapshot? = nil) -> WaqarLockAdhkarSection? {
        WaqarLockAdhkar.section(snapshot: snapshot ?? self.snapshot, at: date(iso))
    }

    func testTheApprovedDay() {
        XCTAssertEqual(section("2026-10-26T01:30:00Z"), .sleep, "04:30, before Fajr")
        XCTAssertEqual(section("2026-10-26T01:45:00Z"), .afterPrayer, "the Fajr adhan itself")
        XCTAssertEqual(section("2026-10-26T02:14:00Z"), .afterPrayer, "29 minutes after Fajr")
        XCTAssertEqual(section("2026-10-26T02:15:00Z"), .morning, "30 minutes after Fajr")
        XCTAssertEqual(section("2026-10-26T08:39:00Z"), .morning, "11:39, just before Dhuhr")
        XCTAssertEqual(section("2026-10-26T08:45:00Z"), .afterPrayer, "after Dhuhr")
        XCTAssertNil(section("2026-10-26T09:30:00Z"), "12:30: the adhkar page without a section")
        XCTAssertEqual(section("2026-10-26T12:10:00Z"), .afterPrayer, "after Asr")
        XCTAssertEqual(section("2026-10-26T12:30:00Z"), .evening, "15:30")
        XCTAssertEqual(section("2026-10-26T14:40:00Z"), .afterPrayer, "after Maghrib")
        XCTAssertEqual(section("2026-10-26T15:00:00Z"), .evening, "18:00, between Maghrib and Isha")
        XCTAssertEqual(section("2026-10-26T16:00:00Z"), .afterPrayer, "after Isha")
        XCTAssertEqual(section("2026-10-26T19:59:00Z"), .evening, "22:59")
        XCTAssertEqual(section("2026-10-26T20:00:00Z"), .sleep, "23:00")
        XCTAssertEqual(section("2026-10-26T21:30:00Z"), .sleep, "00:30 the next day, before its Fajr")
    }

    func testWithoutStoredTimesTheClockDecides() {
        let bare = WaqarWidgetSnapshot(savedAt: date("2026-10-26T00:00:00Z"), timeZoneIdentifier: "Asia/Riyadh")
        XCTAssertEqual(section("2026-10-25T23:00:00Z", bare), .sleep, "02:00")
        XCTAssertEqual(section("2026-10-26T06:00:00Z", bare), .morning, "09:00")
        XCTAssertNil(section("2026-10-26T10:00:00Z", bare), "13:00")
        XCTAssertEqual(section("2026-10-26T13:00:00Z", bare), .evening, "16:00")
        XCTAssertEqual(section("2026-10-26T20:30:00Z", bare), .sleep, "23:30")
    }

    func testCircleWords() {
        XCTAssertEqual(WaqarLockAdhkarSection.afterPrayer.lead, "أذكار بعد")
        XCTAssertEqual(WaqarLockAdhkarSection.afterPrayer.name, "الصلاة")
        XCTAssertEqual(WaqarLockAdhkarSection.evening.title, "أذكار المساء")
        XCTAssertEqual(WaqarLockAdhkarSection.morning.title, "أذكار الصباح")
        XCTAssertEqual(WaqarLockAdhkarSection.sleep.title, "أذكار النوم")
        let general = WaqarLockAdhkarMoment(section: nil)
        XCTAssertEqual(general.title, "أذكار اليوم")
        XCTAssertEqual(general.deepLink, .tab(.adhkar))
        XCTAssertEqual(WaqarLockAdhkarMoment(section: .evening).deepLink, .adhkarSection(.evening))
    }

    func testSectionLinks() {
        let parse = { (s: String) in WaqarDeepLink.parse(URL(string: s)!) }
        for section in WaqarLockAdhkarSection.allCases {
            let link = WaqarDeepLink.adhkarSection(section)
            XCTAssertEqual(parse(link.url.absoluteString), link)
            XCTAssertEqual(link.tab, .adhkar)
        }
        XCTAssertEqual(parse("waqar://adhkar/afterPrayer"), .adhkarSection(.afterPrayer))
        XCTAssertEqual(parse("waqar://adhkar"), .tab(.adhkar))
        XCTAssertEqual(parse("waqar://adhkar/noon"), .tab(.adhkar), "unknown sections open the page, never a guess")
        XCTAssertEqual(parse("waqar://adhkar/evening/extra"), .tab(.adhkar))
    }

    func testChangeDates() {
        let now = date("2026-10-26T00:00:00Z")   // 03:00 in Riyadh
        let dates = WaqarLockAdhkar.changeDates(snapshot: snapshot, now: now)
        XCTAssertEqual(dates, dates.sorted())
        XCTAssertTrue(dates.allSatisfy { $0 > now })
        XCTAssertTrue(dates.contains(date("2026-10-26T01:45:00Z")), "Fajr")
        XCTAssertTrue(dates.contains(date("2026-10-26T02:15:00Z")), "30 minutes after Fajr")
        XCTAssertTrue(dates.contains(date("2026-10-26T20:00:00Z")), "23:00 in Riyadh")
        XCTAssertTrue(dates.contains(date("2026-10-26T21:00:00Z")), "midnight in Riyadh")
        XCTAssertEqual(Set(dates).count, dates.count)
    }

    func testOpenersAreKeptOnlyForKnownSections() throws {
        let stored = WaqarWidgetSnapshot(savedAt: date("2026-10-26T00:00:00Z"),
                                         adhkarOpeners: ["evening": "نص تجريبي", "noon": "x", "morning": "  "])
        XCTAssertEqual(stored.adhkarOpeners, ["evening": "نص تجريبي"])
        XCTAssertEqual(stored.adhkarOpener(.evening), "نص تجريبي")
        XCTAssertNil(stored.adhkarOpener(.morning))
        let decoded = try JSONDecoder().decode(WaqarWidgetSnapshot.self, from: JSONEncoder().encode(stored))
        XCTAssertEqual(decoded, stored)
        XCTAssertNil(WaqarWidgetSnapshot(savedAt: date("2026-10-26T00:00:00Z"), adhkarOpeners: [:]).adhkarOpeners)
    }

    func testOlderSnapshotsHaveNoOpeners() throws {
        let json = #"{"savedAt":0,"prayerTimes":[],"khatmaPagesConfirmed":0,"morningDhikrCompleted":0,"eveningDhikrCompleted":0}"#
        let decoded = try JSONDecoder().decode(WaqarWidgetSnapshot.self, from: Data(json.utf8))
        XCTAssertNil(decoded.adhkarOpeners)
    }
}
