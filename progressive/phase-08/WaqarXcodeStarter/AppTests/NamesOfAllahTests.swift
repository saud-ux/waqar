import WaqarPresentationCore
import XCTest

/// D266: «أسماء الله الحسنى» as bundled in the app.
@MainActor
final class NamesOfAllahOnDeviceTests: XCTestCase {
    private var library: WaqarQuranLibrary { WaqarQuranLibrary(bundle: Bundle(for: NamesOfAllahOnDeviceTests.self)) }

    private func names() throws -> WaqarNamesOfAllah {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "waqar_names", withExtension: "json"))
        return try WaqarNamesOfAllah(data: Data(contentsOf: url))
    }

    func testEveryNameHasItsPhotoAndItsVersesAreInTheMushaf() async throws {
        for name in try names().names {
            XCTAssertNotNil(Bundle.main.path(forResource: name.photo, ofType: "webp"), name.name)
            for verse in name.verses {
                XCTAssertNotNil(library.verse(WaqarVerseKey(surah: verse.surah, ayah: verse.ayah)), name.name)
            }
        }
        let first = try XCTUnwrap(try names().names.first)
        let photo = await WaqarNames.photo(first)
        XCTAssertNotNil(photo)
    }

    /// The tafsir on a card with the verse is always that verse's own.
    func testTheCardWordsBelongTogether() throws {
        let file = try names()
        let name = try XCTUnwrap(file.names.first { $0.name == "اللطيف" })
        let both = WaqarNameCardWords(name: name, verseIndex: 0, choice: .both, tafsirName: file.tafsirName, library: library)
        XCTAssertEqual(both.place, "سورة الشورى، الآية 19")
        XCTAssertEqual(both.tafsir, name.verses[0].tafsir)
        XCTAssertEqual(both.source, "التفسير الميسر")
        let short = WaqarNameCardWords(name: name, verseIndex: 0, choice: .tafsir, tafsirName: file.tafsirName, library: library)
        XCTAssertEqual(short.tafsir, name.meaning)
        XCTAssertEqual(short.source, "التفسير الميسر، الأنعام 103")
        let none = WaqarNameCardWords(name: name, verseIndex: 0, choice: .none, tafsirName: file.tafsirName, library: library)
        XCTAssertEqual(none.length, 0)
    }

    func testAStoryCardIsAFullPicture() throws {
        let file = try names()
        let name = try XCTUnwrap(file.names.first { $0.name == "الودود" })
        let words = WaqarNameCardWords(name: name, verseIndex: 0, choice: .both, tafsirName: file.tafsirName, library: library)
        let image = try XCTUnwrap(WaqarNameCard(name: name, words: words, brand: WaqarShareBrand(logo: true, name: true), photo: nil, width: 360).storyImage())
        XCTAssertEqual(image.size.width * image.scale, 1080)
        XCTAssertEqual(image.size.height * image.scale, 1920)
    }
}
