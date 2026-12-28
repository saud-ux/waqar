import XCTest
@testable import WaqarPresentationCore

final class NamesOfAllahTests: XCTestCase {
    private let zone = TimeZone(identifier: "Asia/Riyadh")!
    private let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("WaqarXcodeStarter/App/Resources/Names")

    private func file() throws -> WaqarNamesOfAllah {
        try WaqarNamesOfAllah(data: Data(contentsOf: folder.appendingPathComponent("waqar_names.json")))
    }

    private func day(_ offset: Int = 0, hour: Int = 9) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: 28 + offset, hour: hour))!
    }

    func testNinetyNineNamesEachWithItsOwnPhoto() throws {
        let names = try file().names
        XCTAssertEqual(names.count, 99)
        XCTAssertEqual(Set(names.map(\.name)).count, 99)
        XCTAssertEqual(names.filter { !$0.verses.isEmpty }.count, 81)
        XCTAssertEqual(Set(names.map(\.photo)).count, 99)
        for name in names {
            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent(name.photo + ".webp").path), name.name)
            XCTAssertNotNil(UInt32(name.tint.dropFirst(), radix: 16), name.name)
        }
    }

    /// Turn this around only with the scholar's written answer (D266).
    func testWaitsForTheScholar() throws { XCTAssertFalse(try file().reviewed) }

    func testOneNameADayAroundAndAround() throws {
        let names = try file()
        XCTAssertEqual(names.ofDay(day(), timeZone: zone).name, "اللطيف")
        XCTAssertEqual(names.ofDay(day(hour: 0), timeZone: zone).name, "اللطيف")
        XCTAssertEqual(names.ofDay(day(hour: 23), timeZone: zone).name, "اللطيف")
        XCTAssertEqual(names.ofDay(day(1, hour: 0), timeZone: zone).name, "المؤمن")
        XCTAssertEqual(names.ofDay(day(99), timeZone: zone).name, "اللطيف")
        XCTAssertEqual(names.ofDay(day(-99), timeZone: zone).name, "اللطيف")
        XCTAssertEqual(Set((0..<99).map { names.ofDay(day($0), timeZone: zone).id }).count, 99)
        XCTAssertEqual(names.fromToday(day(), timeZone: zone)[1].name, "المؤمن")
        XCTAssertEqual(Set(names.fromToday(day(), timeZone: zone)).count, 99)
    }

    func testSaysWhenANameComes() throws {
        let names = try file()
        func text(_ wanted: String) throws -> String {
            names.dayText(try XCTUnwrap(names.names.first { $0.name == wanted }), from: day(), timeZone: zone)
        }
        XCTAssertEqual(try text("اللطيف"), "اسم اليوم · الاثنين 19 رجب")
        XCTAssertEqual(try text("المؤمن"), "سيكون اسم اليوم غدًا، الثلاثاء 20 رجب")
        XCTAssertEqual(try text("المتعالي"), "سيكون اسم اليوم الأربعاء 21 رجب، بعد يومين")
        XCTAssertEqual(try text("الودود"), "سيكون اسم اليوم السبت 8 شعبان، بعد 19 يومًا")
    }

    func testSearchForgivesLetterForms() throws {
        let names = try file()
        XCTAssertEqual(names.search("الود").map(\.name), ["الودود"])
        XCTAssertEqual(names.search("المومن").map(\.name), ["المؤمن"])
        XCTAssertTrue(names.search("الاعلي").contains { $0.name == "الأعلى" })
        XCTAssertEqual(names.search(" ").count, 99)
        XCTAssertTrue(names.search("زززز").isEmpty)
    }

    func testANameWithNoVerseHasOnlyItself() throws {
        let names = try file().names
        XCTAssertEqual(WaqarNamesOfAllah.CardText.choices(for: try XCTUnwrap(names.first { $0.name == "الباسط" })), [.none])
        XCTAssertEqual(WaqarNamesOfAllah.CardText.choices(for: try XCTUnwrap(names.first { $0.name == "الودود" })).count, 4)
    }
}
