import XCTest
import Foundation
@testable import WaqarPrayerCore

/// D243: the control panel's texts of the notices, used only where their places match the app's own, and the
/// panel's extra places added to the city list.
final class PanelTextsTests: XCTestCase {
    let zone = TimeZone(identifier: "Asia/Riyadh")!
    func time(_ day: String, _ hour: Int, _ minute: Int = 0) -> Date {
        let ds = day.split(separator: "-").compactMap { Int($0) }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = zone
        return cal.date(from: DateComponents(timeZone: zone, year: ds[0], month: ds[1], day: ds[2], hour: hour, minute: minute))!
    }
    func day(_ name: String = "2026-10-26") -> WaqarPrayerDay {
        WaqarPrayerDay(localDay: name, timeZoneIdentifier: zone.identifier, cityName: "الرياض", times: [
            .fajr: time(name, 5), .dhuhr: time(name, 12), .asr: time(name, 15, 15), .maghrib: time(name, 18), .isha: time(name, 19, 30)
        ], sunrise: time(name, 6, 20))!
    }

    func testSlotsAndFillAreTheWordsRules() {
        XCTAssertEqual(WaqarReminderText.slots("حان وقت {}"), 1)
        XCTAssertEqual(WaqarReminderText.slots("{2} ثم {1}"), 2)
        XCTAssertEqual(WaqarReminderText.slots("بلا مكان {x}"), 0)
        XCTAssertEqual(WaqarReminderText.fill("صلاة {} في {}", ["الفجر", "الرياض"]), "صلاة الفجر في الرياض")
        XCTAssertEqual(WaqarReminderText.fill("{2} — {1}", ["أ", "ب"]), "ب — أ")
    }

    func testThePanelTextNeedsTheSamePlaces() {
        XCTAssertEqual(WaqarReminderText.say("قم لصلاة {}", "حان وقت صلاة {}", ["الفجر"]), "قم لصلاة الفجر")
        XCTAssertEqual(WaqarReminderText.say("قم للصلاة", "حان وقت صلاة {}", ["الفجر"]), "حان وقت صلاة الفجر")
        XCTAssertEqual(WaqarReminderText.say(nil, "حان وقت صلاة {}", ["الفجر"]), "حان وقت صلاة الفجر")
    }

    func testThePlannerUsesThePanelTexts() {
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = [.adhan, .morningAdhkar]
        prefs.includeCityName = false
        prefs.panelTexts = [.adhan: WaqarReminderText(title: "أذان {}", body: "بلا مكان")]
        let plan = WaqarNoticePlanner().plan(days: [day()], preferences: prefs, notificationsAuthorized: true, now: time("2026-10-25", 0))
        let fajr = plan.first { $0.kind == .adhan && $0.prayer == .fajr }
        XCTAssertEqual(fajr?.title, "أذان الفجر")
        XCTAssertEqual(fajr?.body, "دخل وقت صلاة الفجر. تقبّل الله طاعتك.", "a body without the place keeps the app's own")
        XCTAssertEqual(plan.first { $0.kind == .morningAdhkar }?.title, "أذكار الصباح")
    }

    func testExtraPlacesJoinTheListAndAreFound() {
        let riyadh = WaqarCity(id: 108410, nameArabic: "الرياض", nameEnglish: "Riyadh", countryCode: "SA", countryArabic: "السعودية",
                               countryEnglish: "Saudi Arabia", regionArabic: "", regionEnglish: "", latitude: 24.69, longitude: 46.72,
                               timeZoneIdentifier: "Asia/Riyadh", population: 4_000_000)
        let extra = WaqarCity(id: -5, nameArabic: "مخيم", nameEnglish: "Camp", countryCode: "SA", countryArabic: "", countryEnglish: "SA",
                              regionArabic: "", regionEnglish: "", latitude: 21.4, longitude: 39.9, timeZoneIdentifier: "Asia/Riyadh", population: 0)
        let catalog = WaqarCityCatalog(cities: [riyadh]).adding([extra, riyadh])
        XCTAssertEqual(catalog.cities.count, 2)
        XCTAssertEqual(catalog.city(id: -5)?.nameEnglish, "Camp")
        XCTAssertEqual(catalog.search("مخيم").first?.id, -5)
    }
}
