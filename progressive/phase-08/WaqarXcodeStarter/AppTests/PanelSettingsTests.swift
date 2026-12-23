import XCTest
import WaqarPrayerCore
import WaqarWords

/// D243 (C): reminders, the panel's own reminders, prayer offsets, Umrah points, cities, colours and the «من وقار»
/// widget, as the app reads them (docs/backend/app-config/D243-apps.md). Anything unexpected keeps the app as it is.
final class PanelSettingsTests: XCTestCase {
    private func json(_ text: String) -> Any? {
        try? JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])
    }

    // MARK: reminders

    func testRemindersKeepTheirTextsMinutesAndTimes() {
        let panel = WaqarPanelReminders.decode(json("""
        {"adhan": {"title": "قم لصلاة {}", "body": "  "},
         "before_prayer": {"minutes": 15}, "morning_adhkar": {"minutes": 200}, "last_third": {"minutes": 5.5},
         "daily_quran": {"time": "07:30"}, "friday": {"time": "25:00"}, "iqama": {"minutes": true},
         "something": {"title": "x"}}
        """))
        XCTAssertEqual(panel.texts[.adhan], WaqarReminderText(title: "قم لصلاة {}", body: nil))
        XCTAssertEqual(panel.minutes, [.beforePrayer: 15])
        XCTAssertEqual(panel.times, [.dailyQuran: WaqarClockTime(hour: 7, minute: 30)])
        XCTAssertEqual(panel.defaultTime(.friday, else: 11, 0), WaqarClockTime(hour: 11, minute: 0))
        XCTAssertEqual(panel.defaultMinutes(.beforePrayer, in: 1...60, else: 10), 15)
        XCTAssertEqual(panel.defaultMinutes(.lastThird, in: 0...120, else: 0), 0)
    }

    func testBadRemindersAreTheAppsOwn() {
        for bad in ["null", "[]", "\"adhan\"", "{\"adhan\": 3}"] {
            XCTAssertEqual(WaqarPanelReminders.decode(json(bad)), WaqarPanelReminders(), bad)
        }
        let long = String(repeating: "ا", count: 61)
        XCTAssertNil(WaqarPanelReminders.decode(json("{\"adhan\":{\"title\":\"\(long)\"}}")).texts[.adhan])
    }

    func testClockTimes() {
        XCTAssertEqual(WaqarClockTime.parse("7:05"), WaqarClockTime(hour: 7, minute: 5))
        let bad: [Any] = ["24:00", "07:60", "7", "07:3", "", 730]
        for value in bad { XCTAssertNil(WaqarClockTime.parse(value), "\(value)") }
    }

    // MARK: custom_reminders

    func testCustomRemindersSkipBadItems() {
        let list = WaqarCustomReminders.decode(json("""
        [{"id":"c-water","title":"اشرب ماء","body":"كوب ماء","time":"10:00","days":[0,4,4,9]},
         {"id":"c-water","title":"مكرر","body":"x","time":"11:00"},
         {"id":"bad id","title":"t","body":"b","time":"10:00"},
         {"id":"c-off","title":"t","body":"b","time":"10:00","active":false},
         {"id":"c-every","title":"كل يوم","body":"b","time":"21:15","days":[0,1,2,3,4,5,6]},
         {"id":"c-notime","title":"t","body":"b"}, 5, null]
        """))
        XCTAssertEqual(list.map(\.id), ["c-water", "c-every"])
        XCTAssertEqual(list[0].days, [0, 4])
        XCTAssertEqual(list[1].days, [], "every day of the week is every day")
        XCTAssertEqual(WaqarCustomReminders.decode(json("{\"id\":\"c-a\"}")), [])
    }

    func testCustomRemindersAtMostTenAndTheirNotices() {
        let many = (0..<12).map { "{\"id\":\"c-r\($0)\",\"title\":\"t\",\"body\":\"b\",\"time\":\"08:00\",\"days\":[1,2,3]}" }
        let list = WaqarCustomReminders.decode(json("[" + many.joined(separator: ",") + "]"))
        XCTAssertEqual(list.count, 10)
        let triggers = WaqarCustomReminders.triggers(list, off: ["c-r0"])
        XCTAssertEqual(triggers.count, 12, "four reminders of three days fit in fourteen")
        XCTAssertEqual(triggers.first?.identifier, "waqar.custom.c-r1.2")
        XCTAssertEqual(triggers.first?.weekday, 2, "Monday (1) is Calendar's weekday 2")
    }

    // MARK: prayer_offsets

    private func day() -> WaqarPrayerDay {
        let zone = TimeZone(identifier: "Asia/Riyadh")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = zone
        func at(_ h: Int, _ m: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 10, day: 26, hour: h, minute: m))! }
        return WaqarPrayerDay(localDay: "2026-10-26", timeZoneIdentifier: zone.identifier, cityName: nil,
                              times: [.fajr: at(5, 0), .dhuhr: at(12, 0), .asr: at(15, 15), .maghrib: at(18, 0), .isha: at(19, 30)],
                              sunrise: at(6, 20))!
    }

    func testOffsetsAreWholeMinutesWithinThree() {
        let offsets = WaqarPrayerOffsets.decode(json("{\"fajr\":2,\"dhuhr\":-3,\"asr\":4,\"maghrib\":1.5,\"isha\":true,\"sunrise\":-1}"))
        XCTAssertEqual(offsets.minutes, [.fajr: 2, .dhuhr: -3])
        XCTAssertEqual(offsets.sunrise, -1)
        XCTAssertTrue(WaqarPrayerOffsets.decode(json("[1,2]")).isEmpty)
        let base = day(), moved = offsets.apply(base)
        XCTAssertEqual(moved.times[.fajr], base.times[.fajr]?.addingTimeInterval(120))
        XCTAssertEqual(moved.times[.dhuhr], base.times[.dhuhr]?.addingTimeInterval(-180))
        XCTAssertEqual(moved.times[.asr], base.times[.asr])
        XCTAssertEqual(moved.sunrise, base.sunrise?.addingTimeInterval(-60))
    }

    // MARK: umrah_points

    func testUmrahPointsMoveAtMostFiveMetres() {
        let own = WaqarHaram.ownPoints
        let near = own.safa.lat + 0.00003       // about 3 m north
        let far = own.marwa.lat + 0.0001         // about 11 m north
        let points = WaqarUmrahPoints.decode(json("""
        {"safa":{"lat":\(near),"lon":\(own.safa.lon)},"marwa":{"lat":\(far),"lon":\(own.marwa.lon)},"black_stone":{"lat":"x"}}
        """), own: own)
        XCTAssertEqual(points.safa.lat, near, accuracy: 1e-9)
        XCTAssertEqual(points.marwa, own.marwa)
        XCTAssertEqual(points.blackStone, own.blackStone)
        XCTAssertEqual(WaqarUmrahPoints.decode(json("null"), own: own), own)
    }

    // MARK: quick_cities and extra_cities

    func testExtraCitiesAndQuickCities() {
        let extra = WaqarPanelCities.extra(json("""
        [{"id":"x-camp","name_ar":"المخيم","name_en":"Camp","country":"SA","lat":21.4,"lon":39.9,"zone":"Asia/Riyadh"},
         {"id":"x-bad-zone","name_en":"B","country":"SA","lat":21,"lon":39,"zone":"Mars/West"},
         {"id":"x-no-name","country":"SA","lat":21,"lon":39,"zone":"Asia/Riyadh"},
         {"id":"camp","name_en":"C","country":"SA","lat":21,"lon":39,"zone":"Asia/Riyadh"}]
        """)) { $0 == "SA" ? ("السعودية", "Saudi Arabia") : nil }
        XCTAssertEqual(extra.map(\.nameEnglish), ["Camp"])
        XCTAssertEqual(extra.first?.id, WaqarPanelCities.number(for: "x-camp"))
        XCTAssertLessThan(WaqarPanelCities.number(for: "x-camp"), 0)
        XCTAssertEqual(extra.first?.countryEnglish, "Saudi Arabia")

        let known = Set([108410, 104515, WaqarPanelCities.number(for: "x-camp")])
        let quick = WaqarPanelCities.quick(json("[104515, \"x-camp\", 999, 104515, true]")) { known.contains($0) }
        XCTAssertEqual(quick, [104515, WaqarPanelCities.number(for: "x-camp")])
        XCTAssertEqual(WaqarPanelCities.quick(json("[104515]")) { known.contains($0) }, WaqarPanelCities.ownQuick, "fewer than two")
        XCTAssertEqual(WaqarPanelCities.quick(json("[104515, 999]")) { known.contains($0) }, WaqarPanelCities.ownQuick, "one known")
        XCTAssertEqual(WaqarPanelCities.quick(nil) { _ in true }, WaqarPanelCities.ownQuick)
    }

    // MARK: colors

    func testColorsKeepAReadablePairOnly() {
        let colors = WaqarPanelColors.decode(json("""
        {"light":{"accent":"#123456","page":"#FFFFFF","ink":"#000000","gold":"red"},
         "dark":{"page":"#121110","ink":"#222222"}}
        """))
        XCTAssertEqual(colors.light.accent, 0x123456)
        XCTAssertNil(colors.light.gold)
        XCTAssertTrue(colors.dark.isEmpty, "dark ink on a dark page is ignored")
        XCTAssertEqual(colors.lightValue(0x254D32), 0x123456)
        XCTAssertEqual(colors.lightValue(0xF5F0E8), 0xFFFFFF)
        XCTAssertEqual(colors.lightValue(0x111111), 0x111111)
        XCTAssertEqual(colors.fixedValue(0x25372B), 0x000000)
        XCTAssertTrue(WaqarPanelColors.decode(json("\"#FFFFFF\"")).isEmpty)
        XCTAssertGreaterThan(WaqarPanelColors.contrast(0xFFFFFF, 0x000000), 20.9)
        XCTAssertEqual(WaqarPanelColors.contrast(0x777777, 0x777777), 1, accuracy: 0.001)
    }

    func testTheDarkGoldIsTheAccentOnlyBesideTheLightAccent() {
        let colors = WaqarPanelColors(dark: .init(accent: 0xAAAAAA, gold: 0xBBBBBB))
        XCTAssertEqual(colors.darkValue(0xD9B56E, light: 0x254D32), 0xAAAAAA)
        XCTAssertEqual(colors.darkValue(0xD9B56E, light: 0xB5873F), 0xBBBBBB)
        XCTAssertEqual(colors.fixedValue(0xD9B56E), 0xBBBBBB)
    }

    // MARK: panel_widget

    func testPanelWidgetContent() {
        let content = WaqarPanelWidgetContent.decode(json("""
        {"style":"number_title","title":"يوم عرفة","body":"باقي","number":3,"image":"w/eid.png","opens":"calendar"}
        """))
        XCTAssertEqual(content?.style, .numberTitle)
        XCTAssertEqual(content?.number, "3")
        XCTAssertEqual(content?.image, "w/eid.png")
        XCTAssertEqual(content?.opens, "calendar")
        XCTAssertEqual(WaqarPanelWidgetContent.decode(json("{\"style\":\"big_text\",\"body\":\"ذكر\",\"image\":\"../x\",\"opens\":\"ftp://x\"}"))?.image, nil)
        XCTAssertNil(WaqarPanelWidgetContent.decode(json("{\"style\":\"big_text\",\"body\":\"ذكر\",\"opens\":\"ftp://x\"}"))?.opens)
        for bad in ["null", "{\"style\":\"poster\",\"title\":\"t\"}", "{\"style\":\"big_text\"}", "[]"] {
            XCTAssertNil(WaqarPanelWidgetContent.decode(json(bad)), bad)
        }
    }
}
