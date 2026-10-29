import XCTest
import WaqarPrayerCore

/// The authoritative Phase 06 timetable check: the app's REAL Adhan adapter against the OFFICIAL
/// Umm al-Qura tables (KACST), 8 Saudi cities × Jan/Mar/Jun/Sep 2026 = 976 city-days, including
/// Ramadan 1447. Reference values come only from AppTests/Fixtures/umq_kacst_reference_2026.csv,
/// derived from stored raw responses with SHA-256 (progressive/phase-07/reference/umq_kacst).
/// A comparison report is attached to the result bundle.
final class UmmAlQuraOfficialTimetableTests: XCTestCase {
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!
    private let names = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"]

    private struct Row {
        let city: String, date: String, hijriMonth: Int, latitude: Double, longitude: Double
        let official: [String: Int]   // minutes after local midnight
    }

    private func rows() throws -> [Row] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "umq_kacst_reference_2026", withExtension: "csv"))
        let lines = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }
        let header = lines[0].split(separator: ",").map(String.init)
        return try lines.dropFirst().map { line in
            let f = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            let field = { (name: String) -> String in f[header.firstIndex(of: name)!] }
            var official: [String: Int] = [:]
            for name in names {
                let hm = field(name).split(separator: ":").compactMap { Int($0) }
                official[name] = try XCTUnwrap(hm.count == 2 ? hm[0] * 60 + hm[1] : nil)
            }
            return Row(city: field("city"), date: field("date"),
                       hijriMonth: Int(field("hijri").split(separator: "-")[1]) ?? 0,
                       latitude: try XCTUnwrap(Double(field("lat"))), longitude: try XCTUnwrap(Double(field("lon"))),
                       official: official)
        }
    }

    private func noon(_ day: String) -> Date {
        let p = day.split(separator: "-").compactMap { Int($0) }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = riyadh
        return cal.date(from: DateComponents(timeZone: riyadh, year: p[0], month: p[1], day: p[2], hour: 12))!
    }

    private func minutes(_ date: Date, day: String) -> Int {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = riyadh
        let c = cal.dateComponents([.hour, .minute], from: date)
        let nextDay = WaqarPrayerDay.dayString(for: date, timeZone: riyadh) != day
        return (c.hour ?? 0) * 60 + (c.minute ?? 0) + (nextDay ? 24 * 60 : 0)
    }

    func testAdapterMatchesTheOfficialTablesWithinOneMinute() throws {
        let all = try rows()
        XCTAssertEqual(all.count, 976)
        var distribution: [String: [Int: Int]] = [:]
        var beyond: [String] = []
        var exact = 0, withinOne = 0
        for row in all {
            let coordinates = try XCTUnwrap(WaqarCoordinates(latitude: row.latitude, longitude: row.longitude))
            let result = try XCTUnwrap(WaqarAdhanSwiftAdapter().calculate(coordinates: coordinates, date: noon(row.date),
                                                                         destinationTimeZone: riyadh, cityName: nil,
                                                                         method: .ummAlQura), "\(row.city) \(row.date)")
            XCTAssertEqual(result.day.localDay, row.date)
            XCTAssertFalse(result.highLatitudeApproximation)
            XCTAssertEqual(result.ramadanIshaRule, row.hijriMonth == 9, "\(row.city) \(row.date) Ramadan rule")
            let sunrise = try XCTUnwrap(result.day.sunrise)
            let times: [String: Date] = ["fajr": result.day.times[.fajr]!, "sunrise": sunrise,
                                         "dhuhr": result.day.times[.dhuhr]!, "asr": result.day.times[.asr]!,
                                         "maghrib": result.day.times[.maghrib]!, "isha": result.day.times[.isha]!]
            for name in names {
                let diff = minutes(times[name]!, day: row.date) - row.official[name]!
                distribution[name, default: [:]][diff, default: 0] += 1
                if diff == 0 { exact += 1 }
                if abs(diff) <= 1 { withinOne += 1 } else { beyond.append("\(row.city) \(row.date) \(name) \(diff)") }
                XCTAssertLessThanOrEqual(abs(diff), 2, "\(row.city) \(row.date) \(name): \(diff) min")
            }
        }
        let total = all.count * names.count
        let report = (["Official Umm al-Qura (KACST) vs WaqarAdhanSwiftAdapter on iOS",
                       "comparisons \(total), exact \(exact), within ±1 min \(withinOne), beyond \(beyond.count)"]
                      + names.map { name in "\(name): " + (distribution[name] ?? [:]).sorted { $0.key < $1.key }
                          .map { "\($0.key >= 0 ? "+" : "")\($0.key): \($0.value)" }.joined(separator: ", ") }
                      + ["beyond ±1:"] + beyond).joined(separator: "\n")
        let attachment = XCTAttachment(string: report)
        attachment.name = "umm-al-qura-official-comparison"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertGreaterThanOrEqual(Double(withinOne) / Double(total), 0.99, report)
    }

    func testIOSUmmAlQuraCalendarAgreesWithTheOfficialRamadanDates() throws {
        var mismatches: [String] = []
        for row in try rows() where WaqarAdhanSwiftAdapter.isRamadanUmmAlQura(noon(row.date), timeZone: riyadh) != (row.hijriMonth == 9) {
            mismatches.append("\(row.city) \(row.date)")
        }
        XCTAssertEqual(mismatches, [], "iOS Calendar(.islamicUmmAlQura) must date Ramadan like the official table")
    }
}
