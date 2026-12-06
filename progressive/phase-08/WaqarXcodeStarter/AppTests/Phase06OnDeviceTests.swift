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

    /// D179: London against the London Unified Prayer Timetable (East London Mosque and the London
    /// Central Mosque, 2027 edition), the 1st and 15th of each month, in UTC so the test does not
    /// depend on the simulator's tzdata. Columns: Fajr, sunrise, Zuhr, Asr (one shadow), Maghrib,
    /// Isha. The table takes 3 minutes off sunrise for the whole M25, so ours is up to 5 later.
    /// Over the full year the method is within 7 minutes for Fajr and 11 for Isha.
    func testMoonsightingCommitteeFollowsTheLondonUnifiedTimetable() throws {
        let table: [(String, [Int])] = [
            ("2027-01-01", [6*60+26, 8*60+3, 12*60+9, 13*60+47, 16*60+5, 17*60+42]),
            ("2027-01-15", [6*60+20, 7*60+57, 12*60+15, 14*60+3, 16*60+23, 18*60+0]),
            ("2027-02-01", [5*60+59, 7*60+36, 12*60+19, 14*60+27, 16*60+52, 18*60+28]),
            ("2027-02-15", [5*60+35, 7*60+12, 12*60+20, 14*60+47, 17*60+18, 18*60+48]),
            ("2027-03-01", [5*60+6, 6*60+43, 12*60+18, 15*60+5, 17*60+43, 19*60+9]),
            ("2027-03-15", [4*60+35, 6*60+12, 12*60+14, 15*60+22, 18*60+7, 19*60+28]),
            ("2027-04-01", [4*60+1, 5*60+33, 12*60+9, 15*60+39, 18*60+36, 19*60+53]),
            ("2027-04-15", [3*60+30, 5*60+2, 12*60+6, 15*60+50, 18*60+59, 20*60+14]),
            ("2027-05-01", [2*60+51, 4*60+29, 12*60+3, 16*60+2, 19*60+26, 20*60+37]),
            ("2027-05-15", [2*60+21, 4*60+6, 12*60+2, 16*60+11, 19*60+48, 20*60+58]),
            ("2027-06-01", [1*60+52, 3*60+46, 12*60+3, 16*60+20, 20*60+11, 21*60+27]),
            ("2027-06-15", [1*60+39, 3*60+40, 12*60+6, 16*60+26, 20*60+22, 21*60+43]),
            ("2027-07-01", [1*60+49, 3*60+45, 12*60+9, 16*60+28, 20*60+24, 21*60+36]),
            ("2027-07-15", [2*60+8, 3*60+58, 12*60+12, 16*60+27, 20*60+15, 21*60+23]),
            ("2027-08-01", [2*60+39, 4*60+21, 12*60+12, 16*60+19, 19*60+53, 20*60+57]),
            ("2027-08-15", [3*60+6, 4*60+43, 12*60+10, 16*60+7, 19*60+27, 20*60+33]),
            ("2027-11-01", [5*60+14, 6*60+51, 11*60+49, 14*60+8, 16*60+37, 18*60+5]),
            ("2027-11-15", [5*60+34, 7*60+15, 11*60+50, 13*60+51, 16*60+15, 17*60+48]),
            ("2027-12-01", [5*60+59, 7*60+41, 11*60+54, 13*60+39, 15*60+58, 17*60+35]),
            ("2027-12-15", [6*60+15, 7*60+57, 12*60+1, 13*60+37, 15*60+54, 17*60+31])
        ]
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        func minutes(_ date: Date?) throws -> Int {
            let parts = utc.dateComponents([.hour, .minute], from: try XCTUnwrap(date))
            return parts.hour! * 60 + parts.minute!
        }
        var fajrGaps: [Int] = []
        for (day, expected) in table {
            let result = try XCTUnwrap(calculate(51.5296, -0.1626, day, zone: "Europe/London", method: .moonsightingCommittee), day)
            let fajr = try minutes(result.day.times[.fajr]) - expected[0]
            let sunrise = try minutes(result.day.sunrise) - expected[1]
            let dhuhr = try minutes(result.day.times[.dhuhr]) - expected[2]
            let asr = try minutes(result.day.times[.asr]) - expected[3]
            let maghrib = try minutes(result.day.times[.maghrib]) - expected[4]
            let isha = try minutes(result.day.times[.isha]) - expected[5]
            XCTAssertTrue((-8...8).contains(fajr), "\(day) Fajr \(fajr)")
            XCTAssertTrue((0...5).contains(sunrise), "\(day) sunrise \(sunrise)")
            XCTAssertTrue((-2...2).contains(dhuhr), "\(day) Zuhr \(dhuhr)")
            XCTAssertTrue((-3...3).contains(asr), "\(day) Asr \(asr)")
            XCTAssertTrue((-2...2).contains(maghrib), "\(day) Maghrib \(maghrib)")
            XCTAssertTrue((-11...11).contains(isha), "\(day) Isha \(isha)")
            fajrGaps.append(abs(fajr))
            XCTAssertFalse(result.highLatitudeApproximation, "\(day): London uses the seasonal model, not a fallback")
        }
        XCTAssertLessThanOrEqual(Double(fajrGaps.reduce(0, +)) / Double(fajrGaps.count), 4, "Fajr on average within 4 minutes")
    }

    /// D179: from 55° north (most of Scotland) the method takes one seventh of the night for Fajr and
    /// Isha, an approximation, so the page discloses it.
    func testScotlandDisclosesTheSeventhOfTheNight() throws {
        let aberdeen = try XCTUnwrap(calculate(57.1497, -2.0943, "2027-06-21", zone: "Europe/London", method: .moonsightingCommittee))
        XCTAssertTrue(aberdeen.highLatitudeApproximation)
        let london = try XCTUnwrap(calculate(51.5074, -0.1278, "2027-06-21", zone: "Europe/London", method: .moonsightingCommittee))
        XCTAssertFalse(london.highLatitudeApproximation)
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
        XCTAssertGreaterThanOrEqual(catalog.cities.count, 3000, "every Saudi town and village (D67) plus the Gulf (D186)")
        XCTAssertEqual(catalog.rejectedCount, 0)
        XCTAssertEqual(Set(catalog.cities.map(\.countryCode)), ["SA", "AE", "QA", "KW", "BH"], "Saudi Arabia and the Gulf (D186)")
        XCTAssertTrue(catalog.cities.allSatisfy { TimeZone(identifier: $0.timeZoneIdentifier) != nil })
        XCTAssertEqual(catalog.search("الرياض").first?.timeZoneIdentifier, "Asia/Riyadh")
        XCTAssertEqual(catalog.search("ابها").first?.countryCode, "SA", "hamza folding finds أبها")
        // D186: a city in each Gulf state loads with its own country's time zone.
        XCTAssertEqual(catalog.search("دبي").first?.timeZoneIdentifier, "Asia/Dubai", "Dubai (AE)")
        XCTAssertEqual(catalog.search("الدوحة").first?.timeZoneIdentifier, "Asia/Qatar", "Doha (QA)")
        XCTAssertEqual(catalog.search("المنامة").first?.timeZoneIdentifier, "Asia/Bahrain", "Manama (BH)")
        XCTAssertEqual(catalog.search("الكويت").first?.timeZoneIdentifier, "Asia/Kuwait", "Kuwait City (KW)")
        // D187: choosing a Kuwaiti or Emirati city applies that country's verified method automatically.
        let kuwaitCity = try XCTUnwrap(catalog.search("الكويت").first)
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: kuwaitCity.countryCode, settings: .init()),
                       .resolved(.kuwait, source: .kuwaitDefault))
        let dubai = try XCTUnwrap(catalog.search("دبي").first)
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: dubai.countryCode, settings: .init()),
                       .resolved(.dubai, source: .uaeDefault))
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

    /// D179: hidden United Kingdom places find the time zone offline, from Cornwall to Shetland, and
    /// give the UK default; Irish places keep Ireland from being taken for the UK.
    func testLocationOnlyUKListCoversTheCountryAndKeepsIrelandApart() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "waqar_location_only_uk_cities", withExtension: "json"))
        let catalog = try WaqarCityCatalog(data: Data(contentsOf: url))
        XCTAssertEqual(catalog.rejectedCount, 0)
        XCTAssertTrue(catalog.cities.allSatisfy {
            ($0.countryCode == "GB" && $0.timeZoneIdentifier == "Europe/London")
                || ($0.countryCode == "IE" && $0.timeZoneIdentifier == "Europe/Dublin")
        })
        func offline(_ lat: Double, _ lon: Double) throws -> WaqarResolvedPlace? {
            let point = try XCTUnwrap(WaqarCoordinates(latitude: lat, longitude: lon))
            let nearby = catalog.nearby(to: point, withinKm: WaqarTimeZoneResolver.searchRadiusKm)
            guard case .resolved(let place) = WaqarTimeZoneResolver.resolve(
                latitude: lat, longitude: lon, geocodedTimeZone: nil, geocodedCountry: nil, geocodedName: nil,
                nearbyCities: nearby, deviceTimeZone: nil, now: Date()) else { return nil }
            return place
        }
        let uk: [(String, Double, Double)] = [
            ("London", 51.5074, -0.1278), ("Birmingham", 52.4862, -1.8904), ("Manchester", 53.4808, -2.2426),
            ("Cardiff", 51.4816, -3.1791), ("Glasgow", 55.8642, -4.2518), ("Belfast", 54.5973, -5.9301),
            ("Penzance", 50.1186, -5.5371), ("Stornoway", 58.2093, -6.3865), ("Lerwick", 60.1546, -1.1494),
        ]
        for (name, lat, lon) in uk {
            let place = try XCTUnwrap(try offline(lat, lon), name)
            XCTAssertEqual(place.timeZoneIdentifier, "Europe/London", name)
            XCTAssertEqual(place.countryCode, "GB", name)
            XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: place.countryCode, settings: .init()),
                           .resolved(.moonsightingCommittee, source: .ukDefault), name)
        }
        let dublin = try XCTUnwrap(try offline(53.3498, -6.2603), "Dublin")
        XCTAssertEqual(dublin.countryCode, "IE")
        XCTAssertEqual(dublin.timeZoneIdentifier, "Europe/Dublin")
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: dublin.countryCode, settings: .init()),
                       .needsUserChoice(suggested: .muslimWorldLeague))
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
