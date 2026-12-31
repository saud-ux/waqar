import XCTest
@testable import WaqarPresentationCore

/// D289. The same days as Android's `DailyHadithTest`.
final class DailyHadithTests: XCTestCase {
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!

    private func list() throws -> WaqarDailyHadith {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../WaqarXcodeStarter/App/Resources/Hadith/waqar_hadiths.json")
        return try WaqarDailyHadith(data: Data(contentsOf: file))
    }

    private func on(_ text: String, _ hour: Int = 12) -> Date {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = riyadh
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: hour))!
    }

    func testDays() throws {
        let list = try list()
        func id(_ day: String, _ hour: Int = 12) -> Int { list.ofDay(on(day, hour), timeZone: riyadh).id }
        // Thursday, Friday, Saturday.
        XCTAssertEqual(id("2026-12-31"), list.general.last)
        XCTAssertEqual(id("2027-01-01"), list.friday[0])
        XCTAssertEqual(id("2027-01-08"), list.friday[1])
        XCTAssertEqual(id("2027-01-02"), list.general[1])
        XCTAssertEqual(id("2027-01-02", 0), id("2027-01-02", 23))
        // The first of Ramadan 1448 and the day of Arafah.
        XCTAssertEqual(id("2027-02-08"), list.days["9-1"])
        XCTAssertEqual(id("2027-05-15"), list.days["12-9"])
    }

    func testEveryTextIsWhole() throws {
        let list = try list()
        XCTAssertEqual(list.hadiths.count, 341)
        for item in list.hadiths {
            XCTAssertEqual(item.grade, "صحيح")
            XCTAssertFalse(item.quote.isEmpty || item.explanation.isEmpty || item.attribution.isEmpty, "\(item.id)")
            XCTAssertTrue(item.topics.allSatisfy(list.topics.indices.contains))
        }
        XCTAssertFalse(list.reviewed)
    }

    func testSearch() throws {
        let list = try list()
        XCTAssertTrue(list.search("يحب لأخيه", topic: nil).contains { $0.id == 4717 })
        XCTAssertEqual(list.search("", topic: nil).count, 341)
        XCTAssertTrue(list.search("", topic: 2).allSatisfy { $0.topics.contains(2) })
        XCTAssertTrue(list.search("ككككك", topic: nil).isEmpty)
    }

    func testABadFileIsRefused() {
        XCTAssertThrowsError(try WaqarDailyHadith(data: Data("{}".utf8)))
    }
}
