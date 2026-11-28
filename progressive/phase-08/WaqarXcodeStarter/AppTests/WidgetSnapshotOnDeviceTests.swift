import XCTest
import WaqarLocalStateCore
import WaqarPrayerCore
import WaqarPresentationCore

/// Phase 07: the snapshot the app writes for its ten widgets, built from SYNTHETIC prayer days
/// (fixtures, not a timetable), and its round trip through shared UserDefaults on iOS.
final class WidgetSnapshotOnDeviceTests: XCTestCase {
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!

    private func clock(_ day: String, _ hour: Int, _ minute: Int) -> Date {
        let p = day.split(separator: "-").compactMap { Int($0) }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = riyadh
        return cal.date(from: DateComponents(timeZone: riyadh, year: p[0], month: p[1], day: p[2], hour: hour, minute: minute))!
    }

    private func fixtureDay(_ day: String) -> WaqarPrayerDay {
        WaqarPrayerDay(localDay: day, timeZoneIdentifier: riyadh.identifier, cityName: "الرياض", times: [
            .fajr: clock(day, 4, 45), .dhuhr: clock(day, 11, 40), .asr: clock(day, 14, 55),
            .maghrib: clock(day, 17, 25), .isha: clock(day, 18, 55)
        ], sunrise: clock(day, 6, 0))!
    }

    private func position(page: Int = 50, surah: Int = 3, ayah: Int = 1) -> WaqarQuranReadingPosition {
        WaqarQuranReadingPosition(surahNumber: surah, ayahNumber: ayah, pageNumber: page, scrollAnchor: 0, updatedAt: Date())
    }

    func testSnapshotCarriesTheComputedScheduleInThePlacesZone() throws {
        let now = clock("2026-10-26", 12, 0)
        let snapshot = WaqarWidgetSnapshotBuilder.build(now: now, days: [fixtureDay("2026-10-27"), fixtureDay("2026-10-26")],
                                                        timeZone: riyadh, city: "الرياض", performedToday: [.isha, .fajr],
                                                        readingPosition: position(), surahName: "آلِ عِمۡرَانَ",
                                                        khatmaPagesConfirmed: 49, adhkarReleased: false,
                                                        ayahText: "الٓمٓ \u{06DD}١")
        let days = try XCTUnwrap(snapshot.days)
        XCTAssertEqual(days.map(\.localDay), ["2026-10-26", "2026-10-27"], "sorted by local day")
        XCTAssertEqual(days[0].prayers.map(\.name), ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"])
        XCTAssertEqual(days[0].sunrise, clock("2026-10-26", 6, 0))
        XCTAssertEqual(snapshot.nextPrayerArabicName, "العصر")
        XCTAssertEqual(snapshot.nextPrayerDate, clock("2026-10-26", 14, 55))
        XCTAssertEqual(snapshot.prayerTimes.count, 5, "today's five prayers")
        XCTAssertEqual(snapshot.timeZoneIdentifier, "Asia/Riyadh")
        XCTAssertEqual(snapshot.performedLocalDay, "2026-10-26")
        XCTAssertEqual(snapshot.performedPrayerNames, ["الفجر", "العشاء"], "prayer order, not insertion order")
        XCTAssertEqual(snapshot.quranPage, 50)
        XCTAssertEqual(snapshot.quranAyah, 1)
        XCTAssertEqual(snapshot.quranSurahName, "آلِ عِمۡرَانَ")
        XCTAssertEqual(snapshot.quranAyahText, "الٓمٓ \u{06DD}١", "D159: the saved ayah's text for «متابعة القرآن»")
        XCTAssertEqual(snapshot.khatmaPagesConfirmed, 49)
        XCTAssertEqual(snapshot.adhkarReleased, false)
        XCTAssertEqual(WaqarWidgetTimeline.nextPrayer(in: snapshot, at: clock("2026-10-26", 23, 0))?.time, clock("2026-10-27", 4, 45),
                       "the widget reaches tomorrow's Fajr without the app")
    }

    func testWithoutAPlaceOrPositionNothingIsInvented() {
        let snapshot = WaqarWidgetSnapshotBuilder.build(now: Date(), days: [], timeZone: riyadh, city: nil, performedToday: [],
                                                        readingPosition: nil, surahName: "البقرة",
                                                        khatmaPagesConfirmed: 0, adhkarReleased: false,
                                                        ayahText: "الٓمٓ \u{06DD}١")
        XCTAssertNil(snapshot.days)
        XCTAssertNil(snapshot.nextPrayerDate)
        XCTAssertTrue(snapshot.prayerTimes.isEmpty)
        XCTAssertNil(snapshot.quranPage)
        XCTAssertNil(snapshot.quranSurahName, "no surah name without a saved position")
        XCTAssertNil(snapshot.quranAyahText, "no ayah text without a saved position")
        XCTAssertNil(WaqarWidgetTimeline.nextPrayer(in: snapshot, at: Date()))
    }

    func testUnchangedContentDoesNotTriggerAReload() {
        let a = WaqarWidgetSnapshotBuilder.build(now: clock("2026-10-26", 12, 0), days: [fixtureDay("2026-10-26")], timeZone: riyadh,
                                                 city: "الرياض", performedToday: [], readingPosition: nil, surahName: nil,
                                                 khatmaPagesConfirmed: 3, adhkarReleased: false)
        var b = a
        b.savedAt = a.savedAt.addingTimeInterval(120)
        XCTAssertTrue(WaqarWidgetSnapshotBuilder.sameContent(a, b))
        b.khatmaPagesConfirmed = 4
        XCTAssertFalse(WaqarWidgetSnapshotBuilder.sameContent(a, b))
        XCTAssertFalse(WaqarWidgetSnapshotBuilder.sameContent(nil, a))
    }

    func testSnapshotRoundTripsThroughSharedDefaultsOnIOS() throws {
        let suite = "waqar.tests.widget.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let snapshot = WaqarWidgetSnapshotBuilder.build(now: clock("2026-10-26", 12, 0), days: [fixtureDay("2026-10-26")],
                                                        timeZone: riyadh, city: "الرياض", performedToday: [.fajr],
                                                        readingPosition: position(page: 2, surah: 2, ayah: 1), surahName: "البقرة",
                                                        khatmaPagesConfirmed: 1, adhkarReleased: false)
        XCTAssertTrue(WaqarWidgetStorage.save(snapshot, to: defaults))
        XCTAssertEqual(WaqarWidgetStorage.load(from: defaults), snapshot)
    }
}
