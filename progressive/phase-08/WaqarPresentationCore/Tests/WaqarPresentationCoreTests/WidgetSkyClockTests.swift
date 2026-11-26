import XCTest
@testable import WaqarPresentationCore

/// D121: the ring widget's sky follows the clock, not the next prayer's name.
/// Times are SYNTHETIC fixtures (Riyadh, UTC+3), never a timetable.
final class WidgetSkyClockTests: XCTestCase {
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!
    private func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    /// Local: Fajr 04:45, sunrise 06:00, Dhuhr 11:40, Asr 14:55, Maghrib 17:25, Isha 18:55.
    private func day(sunrise: String? = "2026-10-26T03:00:00Z") -> WaqarWidgetPrayerDay {
        let names = ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]
        let times = ["2026-10-26T01:45:00Z", "2026-10-26T08:40:00Z", "2026-10-26T11:55:00Z",
                     "2026-10-26T14:25:00Z", "2026-10-26T15:55:00Z"]
        return WaqarWidgetPrayerDay(localDay: "2026-10-26",
                                    prayers: zip(names, times).map { WaqarPrayerWidgetTime(name: $0.0, time: date($0.1)) },
                                    sunrise: sunrise.map { date($0) })
    }

    private func sky(_ iso: String) -> WaqarWidgetSkyClock {
        WaqarWidgetSkyClock(at: date(iso), day: day(), timeZone: riyadh)!
    }

    func testRightAfterDhuhrTheRingCountsToAsrButTheSunIsOverhead() {
        let instant = date("2026-10-26T08:41:00Z")
        let snapshot = WaqarWidgetSnapshot(savedAt: instant, khatmaPagesConfirmed: 0,
                                           timeZoneIdentifier: riyadh.identifier, days: [day()])
        XCTAssertEqual(WaqarWidgetTimeline.nextPrayer(in: snapshot, at: instant)?.name, "العصر")
        let sun = sky("2026-10-26T08:41:00Z").sun
        XCTAssertNotNil(sun)
        XCTAssertGreaterThan(sun!.height, 0.98, "the sun is still at its highest")
    }

    func testTheSunSinksStepByStepFromDhuhrToMaghrib() {
        let heights = ["08:41", "09:40", "10:40", "11:40", "13:03", "13:55"]
            .map { sky("2026-10-26T\($0):00Z").sun!.height }
        XCTAssertEqual(heights, heights.sorted(by: >))
        XCTAssertEqual(Set(heights).count, heights.count)
    }

    func testAnHourAndAHalfBeforeMaghribTheSunIsAboutAThirdUp() {
        // 82 minutes before Maghrib: well above the horizon, well below noon (the owner's 3:42 pm case).
        let h = sky("2026-10-26T13:03:00Z").sun!.height
        XCTAssertGreaterThan(h, 0.25)
        XCTAssertLessThan(h, 0.5)
    }

    func testTheSunRisesAtTheLeftAndSetsAtTheRight() {
        let morning = sky("2026-10-26T04:00:00Z").sun!.x
        let noon = sky("2026-10-26T08:40:00Z").sun!.x
        let evening = sky("2026-10-26T14:15:00Z").sun!.x
        XCTAssertLessThan(morning, noon)
        XCTAssertLessThan(noon, evening)
    }

    func testTheAfternoonSunTurnsGoldAndTheRingTurnsCream() {
        let noon = sky("2026-10-26T08:41:00Z")
        let late = sky("2026-10-26T13:55:00Z")
        XCTAssertGreaterThan(noon.sun!.color.b, late.sun!.color.b, "white-yellow at noon, gold later")
        XCTAssertFalse(noon.creamRing)
        XCTAssertTrue(late.creamRing)
    }

    func testNoSunAndFullStarsAtNight() {
        for iso in ["2026-10-26T20:00:00Z", "2026-10-25T23:00:00Z"] {
            let s = sky(iso)
            XCTAssertNil(s.sun, iso)
            XCTAssertGreaterThan(s.stars, 0.9, iso)
        }
        XCTAssertEqual(sky("2026-10-26T09:00:00Z").stars, 0, accuracy: 0.001, "no stars by day")
    }

    func testWithoutTheDaysTimesTheWidgetKeepsItsEarlierSky() {
        XCTAssertNil(WaqarWidgetSkyClock(at: date("2026-10-26T08:41:00Z"), day: day(sunrise: nil), timeZone: riyadh))
        XCTAssertNil(WaqarWidgetSkyClock(at: date("2026-10-26T08:41:00Z"), day: nil, timeZone: riyadh))
    }

    func testTheTimelineStepsEveryTwentyMinutesSoTheSunMoves() {
        let now = date("2026-10-26T08:41:00Z")
        let snapshot = WaqarWidgetSnapshot(savedAt: now, khatmaPagesConfirmed: 0,
                                           timeZoneIdentifier: riyadh.identifier, days: [day()])
        let dates = WaqarWidgetTimeline.entryDates(for: snapshot, now: now)
        XCTAssertTrue(dates.contains(now.addingTimeInterval(20 * 60)))
        XCTAssertTrue(dates.contains(now.addingTimeInterval(6 * 3600)))
        XCTAssertLessThanOrEqual(dates.count, WaqarWidgetTimeline.maximumEntries)
    }
}
