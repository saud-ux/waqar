import XCTest
import Foundation
@testable import WaqarPrayerCore

/// Phase 06: calculation-method policy, offline cities and search, time-zone resolution, iqama,
/// notification authorization defaults, the last third of the night, and the local-day timeline.
/// All prayer times here are SYNTHETIC fixtures that drive the logic; none is a timetable.
final class Phase06CoreTests: XCTestCase {
    private func zone(_ id: String) -> TimeZone { TimeZone(identifier: id)! }
    private func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
    private func clock(_ day: String, _ hour: Int, _ minute: Int, _ tz: TimeZone) -> Date {
        let p = day.split(separator: "-").compactMap { Int($0) }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        return cal.date(from: DateComponents(timeZone: tz, year: p[0], month: p[1], day: p[2], hour: hour, minute: minute))!
    }
    private func fixtureDay(_ day: String, tz: TimeZone, city: String? = "مدينة الاختبار",
                            fajr: (Int, Int) = (5, 0), maghrib: (Int, Int) = (18, 0)) -> WaqarPrayerDay {
        WaqarPrayerDay(localDay: day, timeZoneIdentifier: tz.identifier, cityName: city, times: [
            .fajr: clock(day, fajr.0, fajr.1, tz), .dhuhr: clock(day, 12, 0, tz), .asr: clock(day, 15, 15, tz),
            .maghrib: clock(day, maghrib.0, maghrib.1, tz), .isha: clock(day, 19, 30, tz)
        ], sunrise: clock(day, 6, 20, tz))!
    }
    private func city(_ id: Int, _ ar: String, _ en: String, cc: String = "SA", region: String = "",
                      lat: Double, lon: Double, tz: String = "Asia/Riyadh", population: Int = 0) -> WaqarCity {
        WaqarCity(id: id, nameArabic: ar, nameEnglish: en, countryCode: cc, countryArabic: "", countryEnglish: cc,
                  regionArabic: region, regionEnglish: "", latitude: lat, longitude: lon,
                  timeZoneIdentifier: tz, population: population)
    }

    // MARK: Calculation method policy

    func testSaudiArabiaDefaultsToUmmAlQura() {
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "SA", settings: .init()), .resolved(.ummAlQura, source: .saudiDefault))
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "sa", settings: .init()), .resolved(.ummAlQura, source: .saudiDefault))
    }

    func testOutsideSaudiArabiaNoMethodIsAppliedWithoutTheUsersChoice() {
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "AE", settings: .init()), .needsUserChoice(suggested: .dubai))
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "US", settings: .init()), .needsUserChoice(suggested: .moonsightingCommittee))
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: nil, settings: .init()), .needsUserChoice(suggested: nil))
        // D147: Morocco gets the Ministry of Habous method automatically, like Saudi Arabia's Umm al-Qura.
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "MA", settings: .init()), .resolved(.morocco, source: .moroccoDefault))
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "ma", settings: .init()), .resolved(.morocco, source: .moroccoDefault))
        // D179: the United Kingdom gets the Moonsighting Committee method automatically.
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "GB", settings: .init()),
                       .resolved(.moonsightingCommittee, source: .ukDefault))
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "gb", settings: .init()),
                       .resolved(.moonsightingCommittee, source: .ukDefault))
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "GB", settings: .init(method: .muslimWorldLeague)),
                       .resolved(.muslimWorldLeague, source: .userChoice), "the user's own choice still wins")
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "IE", settings: .init()),
                       .needsUserChoice(suggested: .muslimWorldLeague), "Ireland is not the UK")
    }

    func testUserChoiceWinsEverywhereIncludingSaudiArabia() {
        let settings = WaqarCalculationSettings(method: .muslimWorldLeague)
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "SA", settings: settings), .resolved(.muslimWorldLeague, source: .userChoice))
        XCTAssertEqual(WaqarMethodPolicy.resolve(countryCode: "FR", settings: settings), .resolved(.muslimWorldLeague, source: .userChoice))
    }

    func testCalculationSettingsRoundTripAsJSON() throws {
        let settings = WaqarCalculationSettings(method: .egyptian, asr: .hanafi, highLatitude: .seventhOfTheNight)
        let decoded = try JSONDecoder().decode(WaqarCalculationSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(decoded, settings)
        XCTAssertTrue(WaqarCalculationMethod.allCases.allSatisfy { !$0.arabicName.isEmpty })
    }

    // MARK: Arabic search normalization (search keys only)

    func testArabicSearchFoldingRules() {
        let key = WaqarSearchNormalizer.key
        XCTAssertEqual(key("أبها"), key("ابها"))
        XCTAssertEqual(key("إربد"), key("اربد"))
        XCTAssertEqual(key("آل"), key("ال"))
        XCTAssertEqual(key("جدة"), key("جده"))
        XCTAssertEqual(key("مكة المكرمة"), "مكه المكرمه")
        XCTAssertEqual(key("ينبع البحر"), key("ينبع  البحر"))
        XCTAssertEqual(key("بُرَيدَة"), "بريده", "harakat ignored")
        XCTAssertEqual(key("الرياـــض"), "الرياض", "tatweel ignored")
        XCTAssertEqual(key("مصطفى"), key("مصطفي"), "alef maqsura folds to ya")
        XCTAssertEqual(key("ٱلمدينة"), key("المدينة"), "alef wasla")
        XCTAssertEqual(key("Abhā"), "abha")
        XCTAssertEqual(key("Ar Rayyān"), "ar rayyan")
        XCTAssertEqual(key("حفر الباطن\u{200E}"), "حفر الباطن", "invisible bidi marks ignored")
    }

    // MARK: Offline city catalog (synthetic)

    private var syntheticCatalog: WaqarCityCatalog {
        WaqarCityCatalog(cities: [
            city(1, "الرياض", "Riyadh", lat: 24.69, lon: 46.72, population: 4_000_000),
            city(2, "الرس", "Ar Rass", lat: 25.87, lon: 43.50, population: 100_000),
            city(3, "تربة", "Turabah", region: "مكة المكرمة", lat: 21.21, lon: 41.63, population: 23_000),
            city(4, "تربة", "Turubah", region: "حائل", lat: 28.26, lon: 42.92, population: 28_000),
            city(5, "", "Springfield", cc: "US", lat: 39.8, lon: -89.6, tz: "America/Chicago", population: 110_000),
            city(6, "دبي", "Dubai", cc: "AE", lat: 25.07, lon: 55.30, tz: "Asia/Dubai", population: 3_000_000),
        ])
    }

    func testSearchMatchesArabicAndEnglishWithExactBeforePrefixBeforeSubstring() {
        let catalog = syntheticCatalog
        XCTAssertEqual(catalog.search("الرياض").first?.id, 1)
        XCTAssertEqual(catalog.search("رياض").first?.id, 1, "article-less spelling still ranks as a prefix")
        XCTAssertEqual(catalog.search("riyadh").map(\.id), [1])
        XCTAssertEqual(catalog.search("RIYADH").map(\.id), [1])
        XCTAssertEqual(catalog.search("الر").map(\.id), [1, 2], "prefix matches, larger population first")
        XCTAssertEqual(catalog.search("spring").map(\.id), [5], "English-only entries are searchable")
        XCTAssertEqual(catalog.search("field").map(\.id), [5], "substring")
        XCTAssertTrue(catalog.search("").isEmpty)
        XCTAssertTrue(catalog.search("   ").isEmpty)
        XCTAssertTrue(catalog.search("zzz").isEmpty)
        XCTAssertEqual(catalog.search("ر", limit: 1).count, 1)
    }

    func testRegionNameListsItsPlacesAfterAPopulatedExactMatch() {
        let catalog = WaqarCityCatalog(cities: [
            city(1, "الجوف", "Al Jawf", region: "عسير", lat: 18.2, lon: 43.2, population: 0),
            city(2, "سكاكا", "Sakakah", region: "الجوف", lat: 29.97, lon: 40.2, population: 128_000),
            city(3, "دومة الجندل", "Dawmat al Jandal", region: "الجوف", lat: 29.81, lon: 39.86, population: 0),
            city(4, "قرية", "Village", region: "الجوف", lat: 29.9, lon: 40.0, population: 0),
        ], reviewed: [3])
        XCTAssertEqual(catalog.search("الجوف").map(\.id), [2, 3, 1, 4],
                       "populated first, then reviewed, then by Arabic name and ID")
        XCTAssertEqual(catalog.search("سكاكا").map(\.id), [2])
        XCTAssertTrue(catalog.search("جو").allSatisfy { $0.id == 1 }, "a short query never matches a region")
    }

    func testDuplicateCityNamesAreBothReturnedAndDistinguishable() {
        let results = syntheticCatalog.search("تربه")
        XCTAssertEqual(Set(results.map(\.id)), [3, 4])
        XCTAssertNotEqual(results[0].regionDisplayName, results[1].regionDisplayName)
        XCTAssertEqual(syntheticCatalog.city(id: 4)?.nameEnglish, "Turubah")
        XCTAssertNil(syntheticCatalog.city(id: 999))
    }

    func testDisplayNameFallsBackToEnglishOnlyWhenNoArabicName() {
        XCTAssertEqual(syntheticCatalog.city(id: 5)?.displayName, "Springfield")
        XCTAssertEqual(syntheticCatalog.city(id: 6)?.displayName, "دبي")
    }

    func testNearestCity() throws {
        let near = try XCTUnwrap(syntheticCatalog.nearest(to: WaqarCoordinates(latitude: 24.75, longitude: 46.70)!))
        XCTAssertEqual(near.city.id, 1)
        XCTAssertLessThan(near.distanceKm, 10)
    }

    func testCatalogRejectsRowsWithInvalidTimeZoneOrCoordinates() throws {
        let json = """
        {"attribution":"test","zones":["Asia/Riyadh","Mars/Olympus"],"countries":{"SA":["السعودية","Saudi Arabia"]},
         "regions":{},"cities":[[1,"الرياض","Riyadh","SA","",24.69,46.72,0,1,"g"],
                                [2,"خطأ","Bad zone","SA","",24.0,46.0,1,1,"g"],
                                [3,"خطأ","Bad latitude","SA","",95.0,46.0,0,1,"g"],
                                [4,"خطأ","Zone index","SA","",24.0,46.0,7,1,"g"]]}
        """
        let catalog = try WaqarCityCatalog(data: Data(json.utf8))
        XCTAssertEqual(catalog.cities.map(\.id), [1])
        XCTAssertEqual(catalog.rejectedCount, 3)
        XCTAssertEqual(catalog.cities.first?.countryDisplayName, "السعودية")
        XCTAssertThrowsError(try WaqarCityCatalog(data: Data("{}".utf8)))
    }

    // MARK: The real bundled dataset (read from the repository)

    private func bundledCatalog() throws -> WaqarCityCatalog {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("phase-08/WaqarXcodeStarter/App/Resources/Cities/waqar_cities.json")
        return try WaqarCityCatalog(data: Data(contentsOf: url))
    }

    /// D67: Saudi Arabia only, every populated place GeoNames lists there (towns and villages).
    func testBundledDatasetIsEverySaudiPlaceAndNothingElse() throws {
        let catalog = try bundledCatalog()
        XCTAssertGreaterThanOrEqual(catalog.cities.count, 3000)
        XCTAssertEqual(catalog.rejectedCount, 0, "every time zone and coordinate is valid on this platform")
        XCTAssertEqual(Set(catalog.cities.map(\.countryCode)), ["SA"])
        XCTAssertTrue(catalog.cities.allSatisfy { $0.timeZoneIdentifier == "Asia/Riyadh" })
        XCTAssertFalse(catalog.attribution.isEmpty)
    }

    func testBundledDatasetKnownCitiesAndOfflineSearch() throws {
        let catalog = try bundledCatalog()
        let riyadh = try XCTUnwrap(catalog.city(id: 108410))
        XCTAssertEqual(riyadh.nameArabic, "الرياض")
        XCTAssertEqual(riyadh.timeZoneIdentifier, "Asia/Riyadh")
        XCTAssertEqual(catalog.search("الرياض").first?.id, 108410)
        XCTAssertEqual(catalog.search("جده").first?.id, 105343, "ة/ه folding")
        XCTAssertEqual(catalog.search("مكه").first?.id, 104515)
        XCTAssertEqual(catalog.search("Riyadh").first?.id, 108410)
        XCTAssertTrue(catalog.search("دبي").allSatisfy { $0.countryCode == "SA" }, "no other country is listed")
        XCTAssertTrue(catalog.search("لندن").isEmpty)
        let jubail = catalog.search("الجبيل").filter { $0.nameArabic == "الجبيل" }
        XCTAssertEqual(jubail.count, 2, "duplicate names are kept")
        XCTAssertEqual(jubail.first?.id, 109435, "the larger city first")
    }

    /// D94: owner review of the picker. «سلطانة» is gone; these places show their Arabic names.
    func testBundledDatasetOwnerReview() throws {
        let catalog = try bundledCatalog()
        XCTAssertNil(catalog.city(id: 101760), "«سلطانة» is not listed")
        XCTAssertTrue(catalog.search("سلطانة").allSatisfy { $0.id != 101760 })
        XCTAssertEqual(catalog.search("المدينة المنورة").first?.id, 109223)
        for name in ["حريملاء", "حوطة بني تميم", "ضرماء", "رفحاء", "ضباء", "الخرمة", "البدائع"] {
            XCTAssertEqual(catalog.search(name).first?.nameArabic, name, name)
        }
    }

    /// D95: typing a region lists its places, populated towns first, then the reviewed towns.
    func testBundledDatasetRegionSearchAlJouf() throws {
        let catalog = try bundledCatalog()
        let jouf = catalog.search("الجوف", limit: 60)
        XCTAssertEqual(jouf.first?.id, 102527, "سكاكا first")
        let top = Array(jouf.prefix(20).map(\.id))
        for id in [108648, 101631, 400461] { XCTAssertTrue(top.contains(id), "\(id) among the first results") }
        XCTAssertEqual(catalog.search("Al Jawf").first?.id, 102527)
        XCTAssertEqual(catalog.city(id: 400461)?.nameArabic, "دومة الجندل")
        XCTAssertEqual(catalog.search("مكة المكرمة").first?.id, 104515, "the city before the rest of its region")
        XCTAssertEqual(catalog.search("المدينة المنورة").first?.id, 109223)
    }

    // MARK: Time-zone resolution (never the device's zone)

    private func resolve(_ lat: Double, _ lon: Double, zone: String? = nil, nearby: [(city: WaqarCity, distanceKm: Double)],
                         device: String? = nil, now: Date = Date()) -> WaqarPlaceResolution {
        WaqarTimeZoneResolver.resolve(latitude: lat, longitude: lon, geocodedTimeZone: zone, geocodedCountry: nil,
                                      geocodedName: nil, nearbyCities: nearby,
                                      deviceTimeZone: device.flatMap { TimeZone(identifier: $0) }, now: now)
    }

    func testGeocoderTimeZoneWins() {
        let result = WaqarTimeZoneResolver.resolve(latitude: 51.5, longitude: -0.12, geocodedTimeZone: "Europe/London",
                                                   geocodedCountry: "gb", geocodedName: "لندن", nearbyCities: [],
                                                   deviceTimeZone: TimeZone(identifier: "Asia/Riyadh"), now: Date())
        guard case .resolved(let place) = result else { return XCTFail("expected a place") }
        XCTAssertEqual(place.timeZoneIdentifier, "Europe/London", "online, the geocoder is authoritative")
        XCTAssertEqual(place.countryCode, "GB")
        XCTAssertEqual(place.cityName, "لندن")
        XCTAssertEqual(place.source, .geocoder)
    }

    func testOfflineNearestCityLendsItsZoneAndNameOnlyWhenClose() {
        let dubai = city(6, "دبي", "Dubai", cc: "AE", lat: 25.07, lon: 55.30, tz: "Asia/Dubai")
        guard case .resolved(let p1) = resolve(25.1, 55.3, nearby: [(dubai, 4)]) else { return XCTFail("close") }
        XCTAssertEqual(p1.timeZoneIdentifier, "Asia/Dubai")
        XCTAssertEqual(p1.countryCode, "AE")
        XCTAssertEqual(p1.cityName, "دبي")
        XCTAssertEqual(p1.source, .nearestCity)
        guard case .resolved(let p2) = resolve(25.4, 55.6, zone: "Not/AZone", nearby: [(dubai, 50)]) else { return XCTFail("farther") }
        XCTAssertEqual(p2.timeZoneIdentifier, "Asia/Dubai", "an invalid geocoder zone is ignored")
        XCTAssertNil(p2.cityName, "50 km away: name unknown, notifications use the approved fallback")
        XCTAssertEqual(resolve(30, 60, nearby: [(dubai, 600)]), .unavailable(.timeZoneUnknown), "never the device's time zone")
        XCTAssertEqual(resolve(30, 60, nearby: [], device: "Asia/Dubai"), .unavailable(.timeZoneUnknown))
        XCTAssertEqual(WaqarTimeZoneResolver.resolve(latitude: 99, longitude: 0, geocodedTimeZone: "Asia/Riyadh", geocodedCountry: nil,
                                                     geocodedName: nil, nearbyCities: [], deviceTimeZone: nil, now: Date()),
                       .unavailable(.invalidCoordinates))
    }

    func testOfflineNearATimeZoneBorderTheZoneIsNotGuessed() {
        // Saudi (UTC+3) town 60 km away, an Emirati (UTC+4) one 120 km away: either could be right.
        let saudi = city(1, "شيبة", "Shaybah", lat: 22.51, lon: 54.0)
        let emirati = city(2, "مدينة زايد", "Madinat Zayed", cc: "AE", lat: 23.69, lon: 53.70, tz: "Asia/Dubai")
        XCTAssertEqual(resolve(22.9, 54.3, nearby: [(saudi, 60), (emirati, 120)]), .unavailable(.timeZoneAmbiguous))
        // Far enough from the other clock (beyond the margin): accepted.
        guard case .resolved(let place) = resolve(22.6, 54.0, nearby: [(saudi, 10), (emirati, 140)]) else { return XCTFail("inside") }
        XCTAssertEqual(place.timeZoneIdentifier, "Asia/Riyadh")
    }

    func testSameClockAcrossAGCCBorderIsAcceptedButTheCountryIsLeftUnknown() {
        let saudi = city(1, "الخفجي", "Al Khafji", lat: 28.44, lon: 48.49)
        let kuwaiti = city(2, "الوفرة", "Al Wafrah", cc: "KW", lat: 28.64, lon: 48.0, tz: "Asia/Kuwait")
        guard case .resolved(let between) = resolve(28.6, 48.3, nearby: [(saudi, 25), (kuwaiti, 40)]) else { return XCTFail("between") }
        XCTAssertEqual(between.timeZoneIdentifier, "Asia/Riyadh", "Asia/Riyadh and Asia/Kuwait keep the same clock")
        XCTAssertNil(between.countryCode, "not sure which country, so no country default method is applied")
        guard case .resolved(let inTown) = resolve(28.45, 48.49, nearby: [(saudi, 2), (kuwaiti, 50)]) else { return XCTFail("in town") }
        XCTAssertEqual(inTown.countryCode, "SA", "within the town itself the country is known")
        XCTAssertEqual(inTown.cityName, "الخفجي")
    }

    func testTheDeviceZoneCanOnlyVetoAnOfflineGuess() {
        let riyadh = city(1, "الرياض", "Riyadh", lat: 24.69, lon: 46.72)
        XCTAssertEqual(resolve(24.7, 46.7, nearby: [(riyadh, 3)], device: "Asia/Dubai"), .unavailable(.timeZoneAmbiguous))
        guard case .resolved(let place) = resolve(24.7, 46.7, nearby: [(riyadh, 3)], device: "Asia/Kuwait") else { return XCTFail("same clock") }
        XCTAssertEqual(place.timeZoneIdentifier, "Asia/Riyadh", "the answer is the city's zone, not the device's")
    }

    func testZonesWithTheSameOffsetButDifferentDaylightSavingAreNotTheSameClock() {
        // 15 January: Phoenix and Denver are both UTC-7, but Denver changes in March and Phoenix never does.
        let winter = date("2026-01-15T12:00:00Z")
        let phoenix = TimeZone(identifier: "America/Phoenix")!, denver = TimeZone(identifier: "America/Denver")!
        XCTAssertFalse(WaqarTimeZoneResolver.sameClock(phoenix, denver, at: winter))
        XCTAssertTrue(WaqarTimeZoneResolver.sameClock(zone("Asia/Riyadh"), zone("Asia/Kuwait"), at: winter))
        let a = city(1, "", "Phoenix", cc: "US", lat: 33.45, lon: -112.07, tz: "America/Phoenix")
        let b = city(2, "", "Flagstaff area", cc: "US", lat: 35.2, lon: -111.65, tz: "America/Denver")
        XCTAssertEqual(resolve(34.0, -111.9, nearby: [(a, 70), (b, 130)], now: winter), .unavailable(.timeZoneAmbiguous))
    }

    func testCatalogNearbyIsSortedAndBounded() throws {
        let found = syntheticCatalog.nearby(to: try XCTUnwrap(WaqarCoordinates(latitude: 24.7, longitude: 46.7)), withinKm: 400)
        XCTAssertEqual(found.first?.city.id, 1)
        XCTAssertEqual(found.map { $0.distanceKm }, found.map { $0.distanceKm }.sorted())
        XCTAssertTrue(found.allSatisfy { $0.distanceKm <= 400 })
        XCTAssertFalse(found.contains { $0.city.id == 6 }, "Dubai is ~850 km away")
    }

    func testStoredGPSPlaceIsRoundedButManualCityIsExact() {
        let gps = WaqarResolvedPlace(latitude: 24.713_612, longitude: 46.675_296, timeZoneIdentifier: "Asia/Riyadh",
                                     countryCode: "SA", cityName: nil, source: .geocoder, resolvedAt: Date())
        let stored = gps.roundedForStorage()
        XCTAssertEqual(stored.latitude, 24.71, accuracy: 0.000_001)
        XCTAssertEqual(stored.longitude, 46.68, accuracy: 0.000_001)
        let manual = WaqarResolvedPlace.manual(city(1, "الرياض", "Riyadh", lat: 24.6877, lon: 46.7219), at: Date())
        XCTAssertEqual(manual.roundedForStorage(), manual)
        XCTAssertEqual(manual.cityName, "الرياض")
        XCTAssertEqual(manual.source, .manualCity)
    }

    func testLocationModeRoundTrips() throws {
        for mode in [WaqarLocationMode.automatic, .manualCity(id: 108410)] {
            XCTAssertEqual(try JSONDecoder().decode(WaqarLocationMode.self, from: JSONEncoder().encode(mode)), mode)
        }
    }

    // MARK: Iqama (user-entered only)

    func testIqamaOffsetAndFixedTimeRules() {
        let riyadh = zone("Asia/Riyadh")
        let adhan = clock("2026-10-26", 12, 0, riyadh)
        XCTAssertEqual(WaqarIqamaRule.minutesAfterAdhan(20).time(adhan: adhan, timeZone: riyadh), clock("2026-10-26", 12, 20, riyadh))
        XCTAssertEqual(WaqarIqamaRule.fixedTime(hour: 12, minute: 25).time(adhan: adhan, timeZone: riyadh), clock("2026-10-26", 12, 25, riyadh))
        XCTAssertNil(WaqarIqamaRule.fixedTime(hour: 11, minute: 50).time(adhan: adhan, timeZone: riyadh), "before the adhan")
        XCTAssertNil(WaqarIqamaRule.fixedTime(hour: 12, minute: 0).time(adhan: adhan, timeZone: riyadh), "same minute as the adhan")
        XCTAssertNil(WaqarIqamaRule.fixedTime(hour: 15, minute: 30).time(adhan: adhan, timeZone: riyadh), "more than three hours later")
        XCTAssertNil(WaqarIqamaRule.fixedTime(hour: 24, minute: 0).time(adhan: adhan, timeZone: riyadh))
        XCTAssertNil(WaqarIqamaRule.minutesAfterAdhan(0).time(adhan: adhan, timeZone: riyadh))
        XCTAssertNil(WaqarIqamaRule.minutesAfterAdhan(181).time(adhan: adhan, timeZone: riyadh))
    }

    func testFixedIqamaUsesThePrayerLocationsZoneAcrossDaylightSaving() {
        let newYork = zone("America/New_York")  // DST starts 2026-03-08 at 02:00
        let adhan = clock("2026-03-08", 13, 10, newYork)
        XCTAssertEqual(WaqarIqamaRule.fixedTime(hour: 13, minute: 30).time(adhan: adhan, timeZone: newYork), clock("2026-03-08", 13, 30, newYork))
    }

    func testPlannerUsesIqamaRulesBeforeLegacyOffsetsWithExactCopy() throws {
        let riyadh = zone("Asia/Riyadh")
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = [.iqama]
        prefs.iqamaOffsetsMinutes = [.dhuhr: 10]
        prefs.iqamaRules = [.dhuhr: .fixedTime(hour: 12, minute: 25), .asr: .minutesAfterAdhan(15)]
        let notices = WaqarNoticePlanner().plan(days: [fixtureDay("2026-10-26", tz: riyadh)], preferences: prefs,
                                                notificationsAuthorized: true, now: clock("2026-10-26", 0, 0, riyadh))
        XCTAssertEqual(notices.map(\.date), [clock("2026-10-26", 12, 25, riyadh), clock("2026-10-26", 15, 30, riyadh)])
        XCTAssertEqual(notices.map(\.title), ["إقامة صلاة الظهر", "إقامة صلاة العصر"])
        XCTAssertTrue(notices.allSatisfy { $0.body == "حان موعد إقامة الصلاة" && !$0.body.contains("حسب إعداداتك") })
    }

    // MARK: Notification authorization and the adhan-only default (F1, F2)

    func testAuthorizationStatesThatAllowScheduling() {
        XCTAssertTrue(WaqarNotificationAuthorization.authorized.allowsScheduling)
        XCTAssertTrue(WaqarNotificationAuthorization.provisional.allowsScheduling)
        XCTAssertTrue(WaqarNotificationAuthorization.ephemeral.allowsScheduling)
        XCTAssertFalse(WaqarNotificationAuthorization.denied.allowsScheduling)
        XCTAssertFalse(WaqarNotificationAuthorization.notDetermined.allowsScheduling)
    }

    func testOnlyAdhanIsEnabledAfterTheFirstGrantAndUserChoicesAreKept() {
        XCTAssertEqual(WaqarReminderDefaults.kindsAfterAuthorizationCheck(saved: nil, authorization: .authorized),
                       [.beforePrayer, .adhan, .iqama], "D26: before, adhan and iqama; nothing else")
        XCTAssertFalse(WaqarReminderDefaults.afterFirstGrant.contains(.afterPrayer))
        XCTAssertNil(WaqarReminderDefaults.kindsAfterAuthorizationCheck(saved: [], authorization: .authorized), "user turned everything off")
        XCTAssertNil(WaqarReminderDefaults.kindsAfterAuthorizationCheck(saved: [.friday], authorization: .authorized))
        XCTAssertNil(WaqarReminderDefaults.kindsAfterAuthorizationCheck(saved: nil, authorization: .denied))
        XCTAssertNil(WaqarReminderDefaults.kindsAfterAuthorizationCheck(saved: nil, authorization: .notDetermined))
        XCTAssertFalse(WaqarReminderDefaults.afterFirstGrant.contains(.iftar))
    }

    func testRevokedPermissionPlansNothing() {
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = Set(WaqarNoticeKind.allCases)
        let day = fixtureDay("2026-10-26", tz: zone("Asia/Riyadh"))
        XCTAssertTrue(WaqarNoticePlanner().plan(days: [day], preferences: prefs, notificationsAuthorized: false,
                                                now: date("2026-10-25T00:00:00Z")).isEmpty)
        XCTAssertTrue(WaqarNoticePlanner().plan(days: [], preferences: prefs, notificationsAuthorized: true,
                                                now: date("2026-10-25T00:00:00Z")).isEmpty, "no verified schedule, nothing planned")
    }

    // MARK: Notification copy details

    func testDynamicValuesUseArabicIndicDigitsWithoutTouchingIdentifiers() {
        XCTAssertEqual(WaqarNoticePlanner.arabicDigits(2026), "2026")
        XCTAssertEqual(WaqarNoticePlanner.arabicDigits(0), "0")
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = [.beforePrayer]
        prefs.preAdhanMinutes = 15
        let notices = WaqarNoticePlanner().plan(days: [fixtureDay("2026-10-26", tz: zone("Asia/Riyadh"))], preferences: prefs,
                                                notificationsAuthorized: true, now: date("2026-10-25T00:00:00Z"))
        XCTAssertEqual(notices.first?.body, "تبقّى 15 دقيقة على الأذان.")
        XCTAssertTrue(notices.allSatisfy { $0.id.unicodeScalars.allSatisfy(\.isASCII) }, "identifiers stay ASCII")
    }

    /// D188 (owner, 2026-12-06): each prayer's reminder can have its own time; one that is not set
    /// follows the shared time.
    func testEachPrayerReminderCanHaveItsOwnTime() {
        let day = fixtureDay("2026-10-26", tz: zone("Asia/Riyadh"))
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = [.beforePrayer]
        prefs.preAdhanMinutes = 10
        func before(_ prayer: WaqarPrayer, _ prefs: WaqarReminderPreferences) -> WaqarPlannedNotice? {
            WaqarNoticePlanner().plan(days: [day], preferences: prefs, notificationsAuthorized: true,
                                      now: date("2026-10-25T00:00:00Z")).first { $0.prayer == prayer }
        }
        for prayer in WaqarPrayer.allCases {
            XCTAssertEqual(before(prayer, prefs)?.date, day.times[prayer]?.addingTimeInterval(-600), "unset follows the shared time")
        }
        prefs.preAdhanMinutesByPrayer = [.fajr: 6, .asr: 20]
        XCTAssertEqual(before(.fajr, prefs)?.date, day.times[.fajr]?.addingTimeInterval(-360))
        XCTAssertEqual(before(.fajr, prefs)?.body, "تبقّى 6 دقائق على الأذان.")
        XCTAssertEqual(before(.asr, prefs)?.date, day.times[.asr]?.addingTimeInterval(-1200))
        XCTAssertEqual(before(.asr, prefs)?.body, "تبقّى 20 دقيقة على الأذان.")
        for prayer in [WaqarPrayer.dhuhr, .maghrib, .isha] {
            XCTAssertEqual(before(prayer, prefs)?.date, day.times[prayer]?.addingTimeInterval(-600), "\(prayer)")
        }
    }

    /// D191: the adhkar and last-third reminders come when the owner chose.
    func testAdhkarAndLastThirdTimesCanBeChosen() {
        let riyadh = zone("Asia/Riyadh")
        let days = [fixtureDay("2026-10-26", tz: riyadh), fixtureDay("2026-10-27", tz: riyadh)]
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = [.morningAdhkar, .eveningAdhkar, .lastThird]
        func first(_ kind: WaqarNoticeKind) -> WaqarPlannedNotice? {
            WaqarNoticePlanner().plan(days: days, preferences: prefs, notificationsAuthorized: true,
                                      now: date("2026-10-25T00:00:00Z")).first { $0.kind == kind }
        }
        let start = WaqarNight.lastThirdStart(maghrib: days[0].times[.maghrib]!, nextFajr: days[1].times[.fajr]!)!
        XCTAssertEqual(first(.morningAdhkar)?.date, days[0].times[.fajr]?.addingTimeInterval(15 * 60), "default")
        XCTAssertEqual(first(.lastThird)?.date, start, "default")
        prefs.morningAdhkarMinutesAfterFajr = 40
        prefs.eveningAdhkarMinutesAfterAsr = 0
        prefs.lastThirdMinutesAfterStart = 30
        XCTAssertEqual(first(.morningAdhkar)?.date, days[0].times[.fajr]?.addingTimeInterval(40 * 60))
        XCTAssertEqual(first(.eveningAdhkar)?.date, days[0].times[.asr])
        XCTAssertEqual(first(.lastThird)?.date, start.addingTimeInterval(30 * 60))
    }

    /// D32: with the city turned off, a known city still gets the approved D5 wording.
    func testCityCanBeLeftOutOfAdhanAndIftar() {
        let riyadh = zone("Asia/Riyadh")
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = [.adhan, .iftar]
        prefs.iftarEligibleLocalDays = ["2026-10-26"]
        prefs.includeCityName = false
        let notices = WaqarNoticePlanner().plan(days: [fixtureDay("2026-10-26", tz: riyadh, city: "الزلفي")], preferences: prefs,
                                                notificationsAuthorized: true, now: date("2026-10-25T00:00:00Z"))
        let adhan = notices.first { $0.kind == .adhan }
        XCTAssertEqual(adhan?.body, "دخل وقت صلاة الفجر. تقبّل الله طاعتك.")
        XCTAssertEqual(notices.first { $0.kind == .iftar }?.body, "دخل وقت المغرب. تقبّل الله صيامك.")
        XCTAssertFalse(notices.contains { $0.body.contains("الزلفي") })
    }

    func testIftarUnknownCityFallbackAndOnlyOnChosenFastingDays() {
        let riyadh = zone("Asia/Riyadh")
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = [.iftar]
        prefs.iftarEligibleLocalDays = ["2026-10-27"]
        let days = [fixtureDay("2026-10-26", tz: riyadh, city: nil), fixtureDay("2026-10-27", tz: riyadh, city: nil)]
        let notices = WaqarNoticePlanner().plan(days: days, preferences: prefs, notificationsAuthorized: true,
                                                now: date("2026-10-25T00:00:00Z"))
        XCTAssertEqual(notices.count, 1, "never every day of the year")
        XCTAssertEqual(notices.first?.body, "دخل وقت المغرب. تقبّل الله صيامك.")
        XCTAssertEqual(notices.first?.title, "حان وقت الإفطار")
    }

    func testChangingCityReplacesNoticesUnderTheSameIdentifiers() {
        let riyadh = zone("Asia/Riyadh")
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = [.adhan]
        let now = date("2026-10-25T00:00:00Z")
        let a = WaqarNoticePlanner().plan(days: [fixtureDay("2026-10-26", tz: riyadh, city: "الرياض")], preferences: prefs,
                                          notificationsAuthorized: true, now: now)
        let b = WaqarNoticePlanner().plan(days: [fixtureDay("2026-10-26", tz: riyadh, city: "جدة")], preferences: prefs,
                                          notificationsAuthorized: true, now: now)
        XCTAssertEqual(a.map(\.id), b.map(\.id), "a replan overwrites the same pending requests")
        XCTAssertTrue(b.allSatisfy { $0.body.contains("جدة") })
    }

    // MARK: Last third of the night

    func testLastThirdUsesMaghribToTheNextDaysFajr() {
        let riyadh = zone("Asia/Riyadh")
        let start = WaqarNight.lastThirdStart(maghrib: clock("2026-10-26", 18, 0, riyadh), nextFajr: clock("2026-10-27", 5, 0, riyadh))
        XCTAssertEqual(start, clock("2026-10-27", 1, 20, riyadh))
    }

    func testLastThirdAcrossTheDaylightSavingEnd() {
        // New York leaves DST at 02:00 on 2026-11-01: the night is 13 real hours, not 12.
        let maghrib = date("2026-10-31T22:00:00Z")   // 18:00 EDT
        let fajr = date("2026-11-01T11:00:00Z")      // 06:00 EST
        XCTAssertEqual(WaqarNight.lastThirdStart(maghrib: maghrib, nextFajr: fajr), date("2026-11-01T06:40:00Z"))
    }

    func testImplausibleOrMissingNightIsNotScheduled() {
        let m = date("2026-10-26T15:00:00Z")
        XCTAssertNil(WaqarNight.lastThirdStart(maghrib: m, nextFajr: m.addingTimeInterval(2 * 3600)))
        XCTAssertNil(WaqarNight.lastThirdStart(maghrib: m, nextFajr: m.addingTimeInterval(21 * 3600)))
        XCTAssertNil(WaqarNight.lastThirdStart(maghrib: m, nextFajr: m.addingTimeInterval(-3600)))
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = [.lastThird]
        let riyadh = zone("Asia/Riyadh")
        let gap = WaqarNoticePlanner().plan(days: [fixtureDay("2026-10-26", tz: riyadh), fixtureDay("2026-10-28", tz: riyadh)],
                                            preferences: prefs, notificationsAuthorized: true, now: date("2026-10-25T00:00:00Z"))
        XCTAssertTrue(gap.isEmpty, "a missing next day means no verified night")
        let travel = WaqarNoticePlanner().plan(days: [fixtureDay("2026-10-26", tz: riyadh), fixtureDay("2026-10-27", tz: zone("Asia/Dubai"))],
                                               preferences: prefs, notificationsAuthorized: true, now: date("2026-10-25T00:00:00Z"))
        XCTAssertTrue(travel.isEmpty, "days from two different places are never combined into one night")
    }

    // MARK: Local day, midnight, next prayer, travel

    func testTodayIsJudgedInThePrayerLocationsZoneNotTheDevices() {
        let riyadh = zone("Asia/Riyadh")
        let days = [fixtureDay("2026-10-26", tz: riyadh), fixtureDay("2026-10-27", tz: riyadh)]
        // 21:30 UTC on the 26th is already 00:30 on the 27th in Riyadh.
        XCTAssertEqual(WaqarPrayerTimeline.today(in: days, now: date("2026-10-26T21:30:00Z"))?.localDay, "2026-10-27")
        XCTAssertEqual(WaqarPrayerTimeline.today(in: days, now: date("2026-10-26T20:59:00Z"))?.localDay, "2026-10-26")
        XCTAssertNil(WaqarPrayerTimeline.today(in: days, now: date("2026-10-28T12:00:00Z")))
    }

    func testNextPrayerCrossesMidnightToTomorrowsFajr() {
        let riyadh = zone("Asia/Riyadh")
        let days = [fixtureDay("2026-10-26", tz: riyadh), fixtureDay("2026-10-27", tz: riyadh)]
        let afterIsha = WaqarPrayerTimeline.next(in: days, now: clock("2026-10-26", 23, 0, riyadh))
        XCTAssertEqual(afterIsha?.prayer, .fajr)
        XCTAssertEqual(afterIsha?.time, clock("2026-10-27", 5, 0, riyadh))
        XCTAssertEqual(WaqarPrayerTimeline.next(in: days, now: clock("2026-10-26", 12, 0, riyadh))?.prayer, .asr, "strictly after now")
        XCTAssertNil(WaqarPrayerTimeline.next(in: days, now: clock("2026-10-28", 0, 0, riyadh)), "stale schedule: nothing invented")
    }

    func testLocalDaysAcrossTheDateLineAndDaylightSaving() {
        let now = date("2026-10-26T23:30:00Z")
        let kiritimati = zone("Pacific/Kiritimati")  // UTC+14: already 27 Oct, 13:30
        let pagoPago = zone("Pacific/Pago_Pago")      // UTC-11: still 26 Oct, 12:30
        XCTAssertEqual(WaqarPrayerTimeline.localDays(from: now, count: 2, timeZone: kiritimati)
                        .map { WaqarPrayerDay.dayString(for: $0, timeZone: kiritimati) }, ["2026-10-27", "2026-10-28"])
        XCTAssertEqual(WaqarPrayerTimeline.localDays(from: now, count: 2, timeZone: pagoPago)
                        .map { WaqarPrayerDay.dayString(for: $0, timeZone: pagoPago) }, ["2026-10-26", "2026-10-27"])
        let newYork = zone("America/New_York")
        XCTAssertEqual(WaqarPrayerTimeline.localDays(from: date("2026-03-08T05:30:00Z"), count: 3, timeZone: newYork)
                        .map { WaqarPrayerDay.dayString(for: $0, timeZone: newYork) }, ["2026-03-08", "2026-03-09", "2026-03-10"])
    }

    func testDayTimesMustBelongToTheirOwnLocalDay() {
        // Asia/Tokyo times built for a Riyadh day are rejected: no mixed-zone schedules.
        let tokyo = zone("Asia/Tokyo")
        let tokyoDay = fixtureDay("2026-10-26", tz: tokyo)
        XCTAssertNil(WaqarPrayerDay(localDay: "2026-10-26", timeZoneIdentifier: "America/Los_Angeles", cityName: nil,
                                    times: tokyoDay.times, sunrise: tokyoDay.sunrise))
    }
}
