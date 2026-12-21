import XCTest
import WaqarAdhkarCore

/// D230: the message built from «خصّص الكلام» (design 52, way 3), as on Android.
@MainActor
final class DhikrMessageTests: XCTestCase {
    private var library: WaqarQuranLibrary { WaqarQuranLibrary(bundle: Bundle(for: DhikrMessageTests.self)) }

    private func entry(_ id: String) throws -> AdhkarItem {
        try XCTUnwrap(WaqarContentCatalogs.adhkar()?.entries.first { $0.id == id })
    }

    private func hasHarakat(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x064B...0x065F).contains($0.value) || $0.value == 0x0670 }
    }

    func testTheDefaultMessageHasTheWordsCountSectionAndLink() throws {
        let item = try entry("MORNING_H91")
        let words = try XCTUnwrap(WaqarDhikrMessage.words(for: item, section: .morning, library: library))
        XCTAssertEqual(words, [WaqarMessageWords(text: "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ")])
        let message = WaqarDhikrMessage.compose(id: item.id, words: words, choices: WaqarMessageChoices(), count: 100,
                                                sectionTitle: "أذكار الصباح", source: WaqarDhikrMessage.sourceLine(item))
        XCTAssertEqual(message.text, "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ\n\n100 مرة · أذكار الصباح\n\nافتح الذكر وعدّاده:\nhttps://waqarapp.com/d/MORNING_H91")
    }

    func testEveryChoiceChangesOnlyItsOwnPart() {
        let words = [WaqarMessageWords(text: "سُبْحَانَ اللَّهِ")]
        var choices = WaqarMessageChoices()
        choices.tashkeel = false
        choices.count = false
        choices.source = true
        choices.link = false
        choices.note = "  لا تنساني\nمن دعائك "
        choices.decoration = "🌿"
        let message = WaqarDhikrMessage.compose(id: "MORNING_H91", words: words, choices: choices, count: 3,
                                                sectionTitle: "أذكار الصباح", source: "من حصن المسلم")
        XCTAssertEqual(message.text, "لا تنساني من دعائك\n\n🌿 سبحان الله 🌿\n\nأذكار الصباح\n\nمن حصن المسلم")
        XCTAssertNil(message.link)
        XCTAssertEqual(WaqarDhikrMessage.cleanNote(String(repeating: "ب", count: 80)).count, WaqarDhikrMessage.noteLimit)
    }

    func testTimesWording() {
        XCTAssertEqual(WaqarDhikrMessage.times(1), "مرة واحدة")
        XCTAssertEqual(WaqarDhikrMessage.times(2), "مرتين")
        XCTAssertEqual(WaqarDhikrMessage.times(3), "3 مرات")
        XCTAssertEqual(WaqarDhikrMessage.times(10), "10 مرات")
        XCTAssertEqual(WaqarDhikrMessage.times(33), "33 مرة")
    }

    func testVersesKeepTheirHarakatWhenTheSourcesWordsLoseThem() throws {
        let kursi = try entry("MORNING_H75")
        let words = try XCTUnwrap(WaqarDhikrMessage.words(for: kursi, section: .morning, library: library))
        XCTAssertTrue(words.contains { $0.isQuran })
        var choices = WaqarMessageChoices()
        choices.tashkeel = false
        let message = WaqarDhikrMessage.compose(id: kursi.id, words: words, choices: choices, count: 1,
                                                sectionTitle: "أذكار الصباح", source: nil)
        let verse = try XCTUnwrap(library.verse(WaqarVerseKey(surah: 2, ayah: 255)))
        XCTAssertTrue(message.words.contains(WaqarQuranLibrary.displayText(verse.uthmaniText)), "the verse is as printed")
        XCTAssertTrue(message.words.hasPrefix("أعوذ بالله"), message.words)
    }

    func testChoicesRoundTripAndReadOldValues() {
        var choices = WaqarMessageChoices()
        choices.source = true
        choices.note = "تذكير لي ولك"
        XCTAssertEqual(WaqarMessageChoices.decode(choices.encoded), choices)
        XCTAssertEqual(WaqarMessageChoices.decode("{\"link\":false}").link, false)
        XCTAssertEqual(WaqarMessageChoices.decode("{\"link\":false}").tashkeel, true)
        XCTAssertEqual(WaqarMessageChoices.decode("not json"), WaqarMessageChoices())
        XCTAssertFalse(hasHarakat(WaqarDhikrMessage.bare("سُبْحَانَ اللَّهِ")))
    }
}
