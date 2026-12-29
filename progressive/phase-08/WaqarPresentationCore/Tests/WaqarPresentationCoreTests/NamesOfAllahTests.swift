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

    /// D282: the owner may replace the list, so nothing here knows how many names it has or which they are.
    func testEveryNameHasItsOwnPhotoAndEveryTextItsSource() throws {
        let names = try file().names
        XCTAssertGreaterThan(names.count, 80)
        XCTAssertEqual(Set(names.map(\.name)).count, names.count)
        XCTAssertEqual(Set(names.map(\.photo)).count, names.count)
        for name in names {
            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent(name.photo + ".webp").path), name.name)
            XCTAssertNotNil(UInt32(name.tint.dropFirst(), radix: 16), name.name)
            if name.explanation != nil { XCTAssertNotNil(name.link, name.name) }
            if name.hadith != nil { XCTAssertNotNil(name.hadithSource, name.name) }
        }
    }

    func testOneNameADayAroundAndAround() throws {
        let names = try file(), count = names.names.count
        let start = try XCTUnwrap(names.names.firstIndex { $0.id == names.firstName })
        func name(_ offset: Int, hour: Int = 9) -> WaqarNamesOfAllah.Name { names.ofDay(day(offset, hour: hour), timeZone: zone) }
        for hour in [0, 9, 23] { XCTAssertEqual(name(0, hour: hour), names.names[start]) }
        XCTAssertEqual(name(1, hour: 0), names.names[(start + 1) % count])
        XCTAssertEqual(name(count), name(0))
        XCTAssertEqual(name(-count), name(0))
        XCTAssertEqual(Set((0..<count).map { name($0).id }).count, count)
        XCTAssertEqual(names.fromToday(day(), timeZone: zone)[1], name(1))
        XCTAssertEqual(Set(names.fromToday(day(), timeZone: zone)).count, count)
    }

    func testSaysWhenANameComes() throws {
        let names = try file()
        func text(_ offset: Int) -> String { names.dayText(names.ofDay(day(offset), timeZone: zone), from: day(), timeZone: zone) }
        XCTAssertEqual(text(0), "اسم اليوم · الاثنين 19 رجب")
        XCTAssertEqual(text(1), "سيكون اسم اليوم غدًا، الثلاثاء 20 رجب")
        XCTAssertEqual(text(2), "سيكون اسم اليوم الأربعاء 21 رجب، بعد يومين")
        XCTAssertEqual(text(19), "سيكون اسم اليوم السبت 8 شعبان، بعد 19 يومًا")
        // A name that a new list no longer has: no crash, and nothing out of its bounds.
        let gone = try WaqarNamesOfAllah(data: Data(#"{"reviewed":true,"tafsirName":"ت","firstDay":"2026-12-28","firstName":900,"names":[{"id":900,"name":"أ"},{"id":901,"name":"ب"}]}"#.utf8)).names[0]
        XCTAssertTrue((0..<names.names.count).contains(names.daysUntil(gone, from: day(), timeZone: zone)))
    }

    func testSearchForgivesLetterForms() throws {
        let names = try file()
        XCTAssertEqual(WaqarNamesOfAllah.plain("الأعلى"), WaqarNamesOfAllah.plain("الاعلي"))
        XCTAssertEqual(WaqarNamesOfAllah.plain("المُؤْمِن"), WaqarNamesOfAllah.plain("المومن"))
        for name in names.names { XCTAssertTrue(names.search(WaqarNamesOfAllah.plain(name.name)).contains(name), name.name) }
        XCTAssertEqual(names.search(" ").count, names.names.count)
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
        let list = try WaqarNamesOfAllah(data: Data(#"{"reviewed":true,"tafsirName":"ت","firstDay":"2026-12-28","firstName":1,"names":[{"id":1,"name":"أ","meaning":"م","source":"S","verses":[{"surah":1,"ayah":1,"tafsir":"ت"}]},{"id":2,"name":"ب","verses":[{"surah":1,"ayah":1,"tafsir":"ت"}]}]}"#.utf8))
        XCTAssertEqual(look.cardTexts(for: list.names[0]), [.ayah, .none])
        XCTAssertEqual(look.firstCardText, WaqarNamesOfAllah.CardText.none)
        XCTAssertEqual(WaqarPanelNames().cardTexts(for: list.names[0]), [.ayah, .tafsir, .both, .meaning, .none])
        XCTAssertEqual(WaqarPanelNames().cardTexts(for: list.names[1]), [.ayah, .tafsir, .both, .none])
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

    /// D282: the second version of the file says where an explanation is from; the first one still reads as before.
    func testAPublishedExplanationComesWithItsSource() throws {
        let list = try WaqarNamesOfAllah(data: Data(#"{"reviewed":false,"tafsirName":"التفسير الميسر","firstDay":"2026-12-28","firstName":1,"names":[{"id":1,"name":"أ","meaning":"شرح","source":"TerminologyEnc.com","url":"https://terminologyenc.com/ar/1","hadith":"نص","hadithGrade":"صحيح","hadithSource":"HadeethEnc.com","meaningSharedWith":["ب"]},{"id":2,"name":"ب","meaning":"كلمات","meaningSurah":1,"meaningAyah":2,"url":"javascript:x"}]}"#.utf8))
        XCTAssertNil(list.names[0].meaning, "the long text is not for the title or Home")
        XCTAssertEqual([list.names[0].explanation, list.names[0].source, list.names[0].hadithGrade], ["شرح", "TerminologyEnc.com", "صحيح"])
        XCTAssertEqual(list.names[0].link?.host, "terminologyenc.com")
        XCTAssertEqual(list.names[1].meaning, "كلمات")
        XCTAssertNil(list.names[1].explanation)
        XCTAssertNil(list.names[1].link)
        XCTAssertEqual(list.tafsirCredit, "التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف")
        XCTAssertEqual(try file().tafsirCredit, list.tafsirCredit)
        XCTAssertEqual(list.names.map(\.meaningSharedWith), [["ب"], []])
        XCTAssertNil(list.listSource)
        let book = try XCTUnwrap(try file().listSource)
        XCTAssertFalse(book.title.isEmpty)
        XCTAssertNotNil(book.link)
        XCTAssertTrue(book.line.hasPrefix(book.title))
    }

    /// A hadith too long for a card is not offered there; its name has the explanation (D282).
    func testACardOffersOnlyWhatItCanShowWhole() throws {
        func choices(_ hadith: String) throws -> [WaqarNamesOfAllah.CardText] {
            let json = #"{"reviewed":true,"tafsirName":"ت","firstDay":"2026-12-28","firstName":1,"names":[{"id":1,"name":"أ","meaning":"م","source":"S","hadith":"\#(hadith)","hadithSource":"رواه"},{"id":2,"name":"ب"}]}"#
            return WaqarNamesOfAllah.CardText.choices(for: try WaqarNamesOfAllah(data: Data(json.utf8)).names[0])
        }
        XCTAssertEqual(try choices("نص"), [.tafsir, .meaning, .none])
        XCTAssertEqual(try choices(String(repeating: "ن", count: 1100)), [.meaning, .none])
        let bare = try WaqarNamesOfAllah(data: Data(#"{"reviewed":true,"tafsirName":"ت","firstDay":"2026-12-28","firstName":1,"names":[{"id":1,"name":"أ"},{"id":2,"name":"ب","hadith":"ح","hadithGrade":"صحيح","hadithSource":"رواه"}]}"#.utf8)).names
        XCTAssertEqual(WaqarNamesOfAllah.CardText.choices(for: bare[0]), [.none])
        XCTAssertEqual(bare[1].gradeToShow, "صحيح")
    }
}
