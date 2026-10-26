import XCTest
import WaqarPrayerCore

/// Runs on the iOS Simulator. Renders every notification kind through the real planner and
/// compares the result with the protected, owner-approved templates in
/// config/WAQAR_NOTIFICATION_COPY_AR.json (bundled into this test target, never edited).
///
/// The prayer times below are a SYNTHETIC TEST FIXTURE used only to drive the planner. They are
/// not a timetable and are never shown to users.
final class NotificationCopyOnDeviceTests: XCTestCase {
    private let zone = TimeZone(identifier: "Asia/Riyadh")!
    private let city = "مدينة الاختبار"

    private struct Template: Decodable { let id: String; let title: String; let body: String }
    private struct CopyFile: Decodable { let notifications: [Template] }

    private func approvedTemplates() throws -> [String: Template] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "WAQAR_NOTIFICATION_COPY_AR", withExtension: "json"))
        let file = try JSONDecoder().decode(CopyFile.self, from: Data(contentsOf: url))
        return Dictionary(uniqueKeysWithValues: file.notifications.map { ($0.id, $0) })
    }

    private func fixtureDay(_ day: String, _ clock: [WaqarPrayer: String], sunrise: String) throws -> WaqarPrayerDay {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let times = clock.mapValues { formatter.date(from: "\(day) \($0)")! }
        return try XCTUnwrap(WaqarPrayerDay(localDay: day, timeZoneIdentifier: zone.identifier, cityName: city,
                                            times: times, sunrise: formatter.date(from: "\(day) \(sunrise)")))
    }

    private func plan() throws -> [WaqarPlannedNotice] {
        // 2026-10-30 is a Friday in Asia/Riyadh.
        let friday = try fixtureDay("2026-10-30", [.fajr: "04:45", .dhuhr: "11:40", .asr: "14:55",
                                                   .maghrib: "17:25", .isha: "18:55"], sunrise: "06:00")
        let saturday = try fixtureDay("2026-10-31", [.fajr: "04:46", .dhuhr: "11:40", .asr: "14:54",
                                                     .maghrib: "17:24", .isha: "18:54"], sunrise: "06:01")
        var preferences = WaqarReminderPreferences()
        preferences.enabledKinds = Set(WaqarNoticeKind.allCases)
        preferences.iqamaOffsetsMinutes = [.fajr: 20, .maghrib: 10]
        preferences.dailyQuranHour = 20
        preferences.dailyQuranMinute = 0
        preferences.fridayHour = 9
        preferences.fridayMinute = 0
        preferences.iftarEligibleLocalDays = ["2026-10-30"]
        preferences.quranResume = WaqarQuranResume(surah: "الكهف", page: 293)
        let now = friday.times[.fajr]!.addingTimeInterval(-3600)
        return WaqarNoticePlanner().plan(days: [friday, saturday], preferences: preferences,
                                         notificationsAuthorized: true, now: now)
    }

    func testEveryKindMatchesApprovedTemplateExactly() throws {
        let templates = try approvedTemplates()
        XCTAssertEqual(templates.count, 10)
        let notices = try plan()
        for kind in WaqarNoticeKind.allCases {
            let notice = try XCTUnwrap(notices.first { $0.kind == kind }, "no planned notice for \(kind.rawValue)")
            let template = try XCTUnwrap(templates[kind.rawValue], "no approved template for \(kind.rawValue)")
            let values = [
                "prayer_name": notice.prayer?.arabicName ?? "",
                "city_name": city,
                "time_remaining": "١٠ دقائق",          // default 10-minute reminder, D6 digits
                "surah_name": "الكهف",
                "page_num": "٢٩٣",                      // decision D6: Arabic-Indic digits
            ]
            func render(_ text: String) -> String {
                values.reduce(text) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
            }
            XCTAssertEqual(notice.title, render(template.title), "title of \(kind.rawValue)")
            XCTAssertEqual(notice.body, render(template.body), "body of \(kind.rawValue)")
        }
    }

    func testIqamaCopyIsExactAndHasNoSettingsWording() throws {
        let iqama = try XCTUnwrap(try plan().first { $0.kind == .iqama })
        XCTAssertEqual(iqama.body, "حان موعد الإقامة، الصلاة الصلاة.")
        XCTAssertTrue(iqama.title.hasPrefix("إقامة صلاة "))
        XCTAssertFalse(iqama.body.contains("إعداداتك"))
    }

    func testPlanStaysBelowPendingLimitWithUniqueOwnedIdentifiers() throws {
        let notices = try plan()
        XCTAssertLessThanOrEqual(notices.count, WaqarNoticePlanner.maximumPending)
        XCTAssertEqual(Set(notices.map(\.id)).count, notices.count)
        XCTAssertTrue(notices.allSatisfy { $0.id.hasPrefix(WaqarNoticePlanner.ownedPrefix) })
    }
}
