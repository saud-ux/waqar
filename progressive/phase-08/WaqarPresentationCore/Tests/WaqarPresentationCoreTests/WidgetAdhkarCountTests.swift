import XCTest
@testable import WaqarPresentationCore

/// D238: the counting widget's own count and its section. Prayer times here are SYNTHETIC fixtures.
final class WidgetAdhkarCountTests: XCTestCase {
    private func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    /// Riyadh (UTC+3), 26 Oct 2026: Fajr 04:45, Dhuhr 11:40, Asr 14:55, Maghrib 17:25, Isha 18:55.
    private var snapshot: WaqarWidgetSnapshot {
        let names = ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]
        let times = ["2026-10-26T01:45:00Z", "2026-10-26T08:40:00Z", "2026-10-26T11:55:00Z",
                     "2026-10-26T14:25:00Z", "2026-10-26T15:55:00Z"]
        let day = WaqarWidgetPrayerDay(localDay: "2026-10-26",
                                       prayers: zip(names, times).map { WaqarPrayerWidgetTime(name: $0.0, time: date($0.1)) },
                                       sunrise: date("2026-10-26T03:00:00Z"))
        return WaqarWidgetSnapshot(savedAt: date("2026-10-26T00:00:00Z"), timeZoneIdentifier: "Asia/Riyadh", days: [day])
    }

    func testTheSectionFollowsFajrAndAsr() {
        let morning = WaqarWidgetAdhkarCount.section(at: date("2026-10-26T05:00:00Z"), snapshot: snapshot)
        XCTAssertEqual(morning.section, .morning)
        XCTAssertEqual(morning.period, "morning/2026-10-26")
        let evening = WaqarWidgetAdhkarCount.section(at: date("2026-10-26T12:30:00Z"), snapshot: snapshot)
        XCTAssertEqual(evening.section, .evening)
        XCTAssertEqual(evening.period, "evening/2026-10-26")
        // 04:00 in Riyadh, before Fajr: still the evening of the day before.
        let night = WaqarWidgetAdhkarCount.section(at: date("2026-10-26T01:00:00Z"), snapshot: snapshot)
        XCTAssertEqual(night.section, .evening)
        XCTAssertEqual(night.period, "evening/2026-10-25")
    }

    func testCountingMovesOnAndTheArrowsStartAFinishedOneAgain() {
        let list = WaqarWidgetAdhkarList(items: [WaqarWidgetDhikr(id: "A", text: "أ", count: 1),
                                                WaqarWidgetDhikr(id: "B", text: "ب", count: 2)], total: 7)
        XCTAssertEqual(list.rest, 5)
        var count = WaqarWidgetAdhkarCount.current(stored: nil, period: "morning/2026-10-26", list: list)
        XCTAssertEqual(count.left, [1, 2])
        count = count.counted()
        XCTAssertEqual(count.left, [0, 2])
        XCTAssertEqual(count.at, 1, "at zero it moves on to the next one")
        count = count.counted().counted()
        XCTAssertTrue(count.done)
        XCTAssertEqual(count.counted(), count, "nothing is left to count")
        count = count.moved(-1, counts: [1, 2])
        XCTAssertEqual(count.at, 0)
        XCTAssertEqual(count.left, [1, 0], "a finished one reached by the arrows starts again")
        let other = WaqarWidgetAdhkarCount.current(stored: count, period: "evening/2026-10-26", list: list)
        XCTAssertEqual(other.left, [1, 2], "a new period starts from the first")
    }

    func testTheSnapshotKeepsTheWidgetAdhkarAndOldOnesStillDecode() throws {
        let list = WaqarWidgetAdhkarList(items: [WaqarWidgetDhikr(id: "MORNING_H91", text: "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ", count: 100)], total: 20)
        let saved = WaqarWidgetSnapshot(savedAt: date("2026-10-26T00:00:00Z"), widgetAdhkar: ["morning": list, "nothing": list])
        let decoded = try JSONDecoder().decode(WaqarWidgetSnapshot.self, from: JSONEncoder().encode(saved))
        XCTAssertEqual(decoded.countedAdhkar(.morning), list)
        XCTAssertNil(decoded.countedAdhkar(.evening))
        XCTAssertNil(decoded.widgetAdhkar?["nothing"], "only the two sections are kept")
        let old = try JSONDecoder().decode(WaqarWidgetSnapshot.self, from: Data(#"{"savedAt":0,"prayerTimes":[],"khatmaPagesConfirmed":0,"morningDhikrCompleted":0,"eveningDhikrCompleted":0}"#.utf8))
        XCTAssertNil(old.widgetAdhkar)
    }

    func testTheListeningStateMovesOnWhilePlaying() {
        let start = date("2026-10-26T10:00:00Z")
        let state = WaqarWidgetListening(reciterKey: "yasser_aldossary", reciterName: "ياسر الدوسري", surah: 18, surahName: "الكهف",
                                         playing: true, started: true, position: 60, duration: 600, measuredAt: start,
                                         favorites: [], reciterNames: [:])
        XCTAssertEqual(state.position(at: start.addingTimeInterval(30)), 90, accuracy: 0.001)
        XCTAssertEqual(state.endsAt, start.addingTimeInterval(540))
        XCTAssertEqual(state.fraction(at: start.addingTimeInterval(10_000)), 1, accuracy: 0.001)
    }
}
