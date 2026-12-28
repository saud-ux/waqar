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

    private func row(_ text: String) throws -> WaqarPanelNames {
        WaqarPanelNames(json: try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]))
    }

    /// The same cases as Android's `NamesOfAllahTest`.
    func testThePanelsRowIsReadFieldByField() throws {
        XCTAssertEqual(WaqarPanelNames(json: nil), WaqarPanelNames())
        XCTAssertEqual(try row("[1]"), WaqarPanelNames())
        let full = try row(#"{"file":"names/a1.json","visible":true,"home":false,"reminder":{"title":"اسم","body":"نص","time":"21:30"},"words":{"الشرح":"المعنى"}}"#)
        XCTAssertEqual(full.file, "names/a1.json")
        XCTAssertEqual(full.visible, true)
        XCTAssertFalse(full.onHome)
        XCTAssertEqual([full.reminderTitle, full.reminderBody], ["اسم", "نص"])
        XCTAssertEqual([full.reminderHour, full.reminderMinute], [21, 30])
        XCTAssertEqual(full.words, ["الشرح": "المعنى"])
        XCTAssertEqual(try row(#"{"file":"../x","visible":"yes","home":1,"reminder":{"time":"25:00"}}"#), WaqarPanelNames())
        let look = try row(#"{"show":{"strip":false,"date":true},"font":"amiri","name_size":1.2,"text_size":9,"card":{"texts":["none","ayah","y"],"first":"none"}}"#)
        XCTAssertFalse(look.shows(.strip))
        XCTAssertEqual(WaqarPanelNames.Part.allCases.filter(look.shows).count, WaqarPanelNames.Part.allCases.count - 1)
        XCTAssertEqual([look.nameSize, look.textSize], [1.2, 1])
        let wadud = try XCTUnwrap(try file().names.first { $0.name == "الودود" })
        XCTAssertEqual(look.cardTexts(for: wadud), [.ayah, .none])
        XCTAssertEqual(look.firstCardText, WaqarNamesOfAllah.CardText.none)
        XCTAssertEqual(WaqarPanelNames().cardTexts(for: wadud).count, 4)
    }

    func testAListFromThePanelIsCheckedBeforeItIsUsed() throws {
        func list(_ names: String) throws -> WaqarNamesOfAllah {
            try WaqarNamesOfAllah(data: Data(#"{"reviewed":true,"tafsirName":"ت","firstDay":"2026-12-28","firstName":1,"names":[\#(names)]}"#.utf8))
        }
        let good = try list(#"{"id":1,"name":"أ","hidden":true},{"id":2,"name":"ب","image":"names/p.jpg","hadith":"نص","veil":7},{"id":3,"name":"ج","image":"../x","tint":"bad","verses":[{"surah":115,"ayah":1,"tafsir":""}]}"#)
        XCTAssertEqual(good.names.map(\.id), [2, 3])
        XCTAssertEqual(good.firstName, 2)
        XCTAssertEqual(good.names[0].image, "names/p.jpg")
        XCTAssertEqual(good.names[0].veil, 0.9)
        XCTAssertEqual(WaqarNamesOfAllah.CardText.choices(for: good.names[0]), [.tafsir, .none])
        XCTAssertNil(good.names[1].image)
        XCTAssertTrue(good.names[1].verses.isEmpty)
        XCTAssertEqual(good.names[1].tintRGB, 0x0D1A15)
        XCTAssertThrowsError(try list(""))
        XCTAssertThrowsError(try list(#"{"id":1,"name":"أ"},{"id":1,"name":"ب"}"#))
    }

    func testANameWithNoVerseHasOnlyItself() throws {
        let names = try file().names
        XCTAssertEqual(WaqarNamesOfAllah.CardText.choices(for: try XCTUnwrap(names.first { $0.name == "الباسط" })), [.none])
        XCTAssertEqual(WaqarNamesOfAllah.CardText.choices(for: try XCTUnwrap(names.first { $0.name == "الودود" })).count, 4)
    }
}
