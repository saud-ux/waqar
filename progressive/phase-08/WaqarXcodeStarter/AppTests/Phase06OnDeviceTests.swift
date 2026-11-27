import XCTest
import UIKit
import CoreLocation
import UserNotifications
import WaqarPrayerCore

/// Phase 06 checks that need iOS itself: Adhan on the Simulator, iOS time zones and calendars,
/// the bundled city list, permission mappings, and the Quran UI corrections.
final class PrayerAdapterOnDeviceTests: XCTestCase {
    private func noon(_ day: String, _ zone: TimeZone) -> Date {
        let p = day.split(separator: "-").compactMap { Int($0) }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = zone
        return cal.date(from: DateComponents(timeZone: zone, year: p[0], month: p[1], day: p[2], hour: 12))!
    }

    private func calculate(_ lat: Double, _ lon: Double, _ day: String, zone: String,
                           method: WaqarCalculationMethod, settings: WaqarCalculationSettings = .init()) -> WaqarDayCalculation? {
        let tz = TimeZone(identifier: zone)!
        return WaqarAdhanSwiftAdapter().calculate(coordinates: WaqarCoordinates(latitude: lat, longitude: lon)!,
                                                  date: noon(day, tz), destinationTimeZone: tz, cityName: nil,
                                                  method: method, settings: settings)
    }

    func testEveryOfferedMethodComputesAnOrderedDay() throws {
        for method in WaqarCalculationMethod.allCases {
            let result = try XCTUnwrap(calculate(21.4225, 39.8262, "2026-11-10", zone: "Asia/Riyadh", method: method), method.rawValue)
            let ordered = WaqarPrayer.allCases.compactMap { result.day.times[$0] }
            XCTAssertEqual(ordered, ordered.sorted(), method.rawValue)
            XCTAssertEqual(result.method, method)
        }
    }

    /// D147: Rabat against the Ministry of Habous's own published table (habous.gov.ma,
    /// horaires-2026-11, in GMT). On 1 Nov 2026: Fajr 05:17, sunrise 06:44, Dhuhr 12:16, Asr 15:12,
    /// Maghrib 17:39, Isha 18:54. No prayer may be earlier than the table (sunrise not later); the
    /// rules allow 1 minute late (Maghrib 3, sunrise 3 early). Compared in UTC so the test does not
    /// depend on the simulator's tzdata for Morocco (GMT since 20 Sep 2026).
    func testMoroccoNeverEarlierThanTheMinistryTableInRabat() throws {
        let saved = WaqarAdhanSwiftAdapter.moroccoElevation
        WaqarAdhanSwiftAdapter.moroccoElevation = { _ in 46 }   // GeoNames height of Rabat
        defer { WaqarAdhanSwiftAdapter.moroccoElevation = saved }
        let result = try XCTUnwrap(calculate(34.0132, -6.8326, "2026-11-01", zone: "Africa/Casablanca", method: .morocco))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        func minutes(_ date: Date?) throws -> Int {
            let parts = utc.dateComponents([.hour, .minute], from: try XCTUnwrap(date))
            return parts.hour! * 60 + parts.minute!
        }
        func hm(_ h: Int, _ m: Int) -> Int { h * 60 + m }
        for (prayer, table) in [(WaqarPrayer.fajr, hm(5, 17)), (.dhuhr, hm(12, 16)), (.asr, hm(15, 12)), (.isha, hm(18, 54))] {
            let ours = try minutes(result.day.times[prayer])
            XCTAssertTrue((table...table + 1).contains(ours), "\(prayer): \(ours) vs table \(table)")
        }
        let maghrib = try minutes(result.day.times[.maghrib])
        XCTAssertTrue((hm(17, 39)...hm(17, 42)).contains(maghrib), "Maghrib never early: \(maghrib)")
        let sunrise = try minutes(result.day.sunrise)
        XCTAssertTrue((hm(6, 41)...hm(6, 44)).contains(sunrise), "sunrise never late: \(sunrise)")
    }

    func testHanafiAsrIsLaterThanStandard() throws {
        let standard = try XCTUnwrap(calculate(24.7136, 46.6753, "2026-11-10", zone: "Asia/Riyadh", method: .ummAlQura))
        let hanafi = try XCTUnwrap(calculate(24.7136, 46.6753, "2026-11-10", zone: "Asia/Riyadh", method: .ummAlQura,
                                             settings: WaqarCalculationSettings(asr: .hanafi)))
        XCTAssertGreaterThan(hanafi.day.times[.asr]!, standard.day.times[.asr]!)
        XCTAssertEqual(hanafi.day.times[.fajr], standard.day.times[.fajr])
    }

    func testSaudiCitiesAreNotHighLatitudeApproximations() throws {
        XCTAssertFalse(try XCTUnwrap(calculate(24.7136, 46.6753, "2026-06-21", zone: "Asia/Riyadh", method: .ummAlQura)).highLatitudeApproximation)
    }

    func testAChosenRuleThatMovesSaudiSummerFajrIsDisclosed() throws {
        // Riyadh midsummer: Fajr at 18.5° is ~90 min before sunrise, later than the seventh-of-the-night limit allows.
        let automatic = try XCTUnwrap(calculate(24.7136, 46.6753, "2026-06-21", zone: "Asia/Riyadh", method: .ummAlQura))
        let seventh = try XCTUnwrap(calculate(24.7136, 46.6753, "2026-06-21", zone: "Asia/Riyadh", method: .ummAlQura,
                                              settings: WaqarCalculationSettings(highLatitude: .seventhOfTheNight)))
        XCTAssertFalse(automatic.highLatitudeApproximation)
        XCTAssertGreaterThan(seventh.day.times[.fajr]!, automatic.day.times[.fajr]!)
        XCTAssertTrue(seventh.highLatitudeApproximation)
    }

    func testLondonInJuneIsFlaggedAsDependingOnTheHighLatitudeRule() throws {
        let result = try XCTUnwrap(calculate(51.5074, -0.1278, "2026-06-21", zone: "Europe/London", method: .muslimWorldLeague))
        XCTAssertTrue(result.highLatitudeApproximation, "18° twilight is not reached in London at midsummer")
        XCTAssertEqual(result.day.timeZoneIdentifier, "Europe/London")
    }

    func testPolarDayProducesNoTimesInsteadOfInventedOnes() {
        XCTAssertNil(calculate(69.6496, 18.9560, "2026-06-21", zone: "Europe/Oslo", method: .muslimWorldLeague),
                     "Tromsø midnight sun: no sunset, so no fabricated schedule")
    }

    func testUmmAlQuraRamadanIshaFollowsTheUmmAlQuraCalendar() throws {
        let ramadan = try XCTUnwrap(calculate(24.67, 46.69, "2026-03-01", zone: "Asia/Riyadh", method: .ummAlQura))
        XCTAssertTrue(ramadan.ramadanIshaRule)
        XCTAssertEqual(ramadan.day.times[.isha]!.timeIntervalSince(ramadan.day.times[.maghrib]!), 120 * 60)
        let shawwal = try XCTUnwrap(calculate(24.67, 46.69, "2026-03-20", zone: "Asia/Riyadh", method: .ummAlQura))
        XCTAssertFalse(shawwal.ramadanIshaRule)
        XCTAssertEqual(shawwal.day.times[.isha]!.timeIntervalSince(shawwal.day.times[.maghrib]!), 90 * 60)
        let otherMethod = try XCTUnwrap(calculate(24.67, 46.69, "2026-03-01", zone: "Asia/Riyadh", method: .muslimWorldLeague))
        XCTAssertFalse(otherMethod.ramadanIshaRule, "the Ramadan rule belongs to Umm al-Qura only")
    }

    func testUmmAlQuraTimesAreWholeMinutes() throws {
        let day = try XCTUnwrap(calculate(26.4207, 50.0888, "2026-09-15", zone: "Asia/Riyadh", method: .ummAlQura)).day
        for time in Array(day.times.values) + [day.sunrise!] {
            XCTAssertEqual(time.timeIntervalSince1970.truncatingRemainder(dividingBy: 60), 0)
        }
    }

    func testThePrayerLocationsZoneIsUsedNotTheDevices() throws {
        // Tokyo is computed in Asia/Tokyo whatever zone the Simulator runs in.
        let result = try XCTUnwrap(calculate(35.6895, 139.6917, "2026-11-10", zone: "Asia/Tokyo", method: .muslimWorldLeague))
        XCTAssertEqual(result.day.localDay, "2026-11-10")
        XCTAssertEqual(result.day.timeZoneIdentifier, "Asia/Tokyo")
        let tokyo = TimeZone(identifier: "Asia/Tokyo")!
        XCTAssertTrue(result.day.times.values.allSatisfy { WaqarPrayerDay.dayString(for: $0, timeZone: tokyo) == "2026-11-10" })
    }

    func testDaylightSavingDayInNewYork() throws {
        // 2026-11-01: clocks fall back at 02:00; every time still lands on that local day, in order.
        let result = try XCTUnwrap(calculate(40.7128, -74.0060, "2026-11-01", zone: "America/New_York", method: .northAmerica))
        let ordered = WaqarPrayer.allCases.compactMap { result.day.times[$0] }
        XCTAssertEqual(ordered.count, 5)
        XCTAssertEqual(ordered, ordered.sorted())
    }
}

final class CityCatalogOnDeviceTests: XCTestCase {
    func testBundledCityListLoadsAndEveryZoneIsKnownToIOS() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "waqar_cities", withExtension: "json"))
        let catalog = try WaqarCityCatalog(data: Data(contentsOf: url))
        XCTAssertGreaterThanOrEqual(catalog.cities.count, 3000, "every Saudi town and village (D67)")
        XCTAssertEqual(catalog.rejectedCount, 0)
        XCTAssertTrue(catalog.cities.allSatisfy { $0.countryCode == "SA" })
        XCTAssertTrue(catalog.cities.allSatisfy { TimeZone(identifier: $0.timeZoneIdentifier) != nil })
        XCTAssertEqual(catalog.search("الرياض").first?.timeZoneIdentifier, "Asia/Riyadh")
        XCTAssertEqual(catalog.search("ابها").first?.countryCode, "SA", "hamza folding finds أبها")
        XCTAssertTrue(catalog.search("Rabat").isEmpty, "the picker never lists Moroccan places (D147)")
    }

    /// D147: Moroccan places only help find the time zone offline from the device's own location.
    func testLocationOnlyMoroccoListCoversTheCountry() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "waqar_location_only_cities", withExtension: "json"))
        let catalog = try WaqarCityCatalog(data: Data(contentsOf: url))
        XCTAssertEqual(catalog.rejectedCount, 0)
        XCTAssertTrue(catalog.cities.allSatisfy { $0.countryCode == "MA" && $0.timeZoneIdentifier == "Africa/Casablanca" })
        let rabat = try XCTUnwrap(WaqarCoordinates(latitude: 34.0209, longitude: -6.8416))
        let nearby = catalog.nearby(to: rabat, withinKm: WaqarTimeZoneResolver.searchRadiusKm)
        guard case .resolved(let place) = WaqarTimeZoneResolver.resolve(
            latitude: 34.0209, longitude: -6.8416, geocodedTimeZone: nil, geocodedCountry: nil, geocodedName: nil,
            nearbyCities: nearby, deviceTimeZone: nil, now: Date()) else { return XCTFail("Rabat offline") }
        XCTAssertEqual(place.timeZoneIdentifier, "Africa/Casablanca")
        XCTAssertEqual(place.countryCode, "MA")
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: place.countryCode, settings: .init()),
                       .resolved(.morocco, source: .moroccoDefault))
    }
}

final class PermissionMappingTests: XCTestCase {
    func testNotificationStatusesMapToTheRealPermission() {
        XCTAssertEqual(WaqarLocalNotificationAdapter.map(.notDetermined), .notDetermined)
        XCTAssertEqual(WaqarLocalNotificationAdapter.map(.denied), .denied)
        XCTAssertEqual(WaqarLocalNotificationAdapter.map(.authorized), .authorized)
        XCTAssertEqual(WaqarLocalNotificationAdapter.map(.provisional), .provisional)
        XCTAssertEqual(WaqarLocalNotificationAdapter.map(.ephemeral), .ephemeral)
    }

    func testLocationStatusesMap() {
        XCTAssertEqual(WaqarLocationDriver.map(.notDetermined), .notDetermined)
        XCTAssertEqual(WaqarLocationDriver.map(.authorizedWhenInUse), .whenInUse)
        XCTAssertEqual(WaqarLocationDriver.map(.authorizedAlways), .always)
        XCTAssertEqual(WaqarLocationDriver.map(.denied), .denied)
        XCTAssertEqual(WaqarLocationDriver.map(.restricted), .restricted)
    }
}

@MainActor
final class QuranUIFixTests: XCTestCase {
    func testSearchFieldIsRightAlignedAndRightToLeftWhateverTheKeyboard() {
        let field = UITextField()
        WaqarRTLTextField.configure(field)
        XCTAssertEqual(field.textAlignment, .right)
        XCTAssertEqual(field.semanticContentAttribute, .forceRightToLeft)
        field.text = "الحمد لله Quran"
        XCTAssertEqual(field.text, "الحمد لله Quran", "text is never rewritten")
    }

    func testEndOfAyahJoinerKeepsEveryOfficialScalarForAll6236Verses() {
        let library = WaqarQuranLibrary(bundle: Bundle(for: QuranUIFixTests.self))
        XCTAssertEqual(library.availability, .available)
        var verses = 0
        for page in 1...604 {
            for verse in library.page(page) {
                verses += 1
                let original = Array(verse.uthmaniText.unicodeScalars)
                let shown = Array(WaqarQuranLibrary.displayText(verse.uthmaniText).unicodeScalars)
                XCTAssertEqual(shown.filter { $0 != "\u{2060}" }, original, "\(verse.surah):\(verse.ayah)")
                XCTAssertEqual(shown.count, original.count + 1)
                if let mark = shown.firstIndex(of: "\u{06DD}") {
                    XCTAssertEqual(shown[mark - 1], "\u{2060}")
                    XCTAssertEqual(shown[mark - 2], " ")
                } else {
                    XCTFail("no end-of-ayah mark in \(verse.surah):\(verse.ayah)")
                }
            }
        }
        XCTAssertEqual(verses, 6236)
    }
}
