import XCTest
import WaqarPrayerCore

/// Exercises the app's Adhan adapter (App/Services/WaqarAdhanSwiftAdapter.swift, compiled into
/// this test bundle) on the iOS Simulator. Assertions are structural or follow from the
/// Umm al-Qura method definition (Isha = Maghrib + 90 minutes; +30 minutes on verified Ramadan
/// days). This does NOT validate against official published timetables (Phase 06).
final class PrayerCalculationOnDeviceTests: XCTestCase {
    private let zone = TimeZone(identifier: "Asia/Riyadh")!

    private func date(_ text: String) -> Date {
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: text)!
    }

    private func calculate(lat: Double, lon: Double, ramadan: Bool = false) throws -> WaqarPrayerDay {
        let coordinates = try XCTUnwrap(WaqarCoordinates(latitude: lat, longitude: lon))
        return try XCTUnwrap(WaqarAdhanSwiftAdapter().calculate(coordinates: coordinates,
                                                                date: date("2026-11-10T09:00:00Z"),
                                                                destinationTimeZone: zone, cityName: nil,
                                                                verifiedRamadanDay: ramadan))
    }

    func testProducesFiveOrderedPrayersOnTheRequestedLocalDay() throws {
        let day = try calculate(lat: 21.4225, lon: 39.8262)
        XCTAssertEqual(day.localDay, "2026-11-10")
        XCTAssertEqual(day.timeZoneIdentifier, "Asia/Riyadh")
        let ordered = WaqarPrayer.allCases.compactMap { day.times[$0] }
        XCTAssertEqual(ordered.count, 5)
        XCTAssertEqual(ordered, ordered.sorted())
        XCTAssertTrue(ordered.allSatisfy { WaqarPrayerDay.dayString(for: $0, timeZone: zone) == "2026-11-10" })
        let sunrise = try XCTUnwrap(day.sunrise)
        XCTAssertTrue(day.times[.fajr]! < sunrise && sunrise < day.times[.dhuhr]!)
    }

    func testUmmAlQuraIshaIntervalAndVerifiedRamadanAdjustment() throws {
        let regular = try calculate(lat: 24.7136, lon: 46.6753)
        XCTAssertEqual(regular.times[.isha]!.timeIntervalSince(regular.times[.maghrib]!), 90 * 60, accuracy: 60)
        let ramadan = try calculate(lat: 24.7136, lon: 46.6753, ramadan: true)
        XCTAssertEqual(ramadan.times[.isha]!.timeIntervalSince(ramadan.times[.maghrib]!), 120 * 60, accuracy: 60)
    }

    func testInvalidCoordinatesAreRejected() {
        XCTAssertNil(WaqarCoordinates(latitude: 91, longitude: 0))
        XCTAssertNil(WaqarCoordinates(latitude: .nan, longitude: 10))
    }
}
