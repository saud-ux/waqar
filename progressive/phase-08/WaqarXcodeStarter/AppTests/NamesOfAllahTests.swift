import UIKit
import WaqarPresentationCore
import XCTest

/// D266: «أسماء الله الحسنى» as bundled in the app.
@MainActor
final class NamesOfAllahOnDeviceTests: XCTestCase {
    /// These tests have no host app: the files are in their own bundle.
    private var bundle: Bundle { Bundle(for: NamesOfAllahOnDeviceTests.self) }
    private var library: WaqarQuranLibrary { WaqarQuranLibrary(bundle: bundle) }

    private func names() throws -> WaqarNamesOfAllah {
        let url = try XCTUnwrap(bundle.url(forResource: "waqar_names", withExtension: "json"))
        return try WaqarNamesOfAllah(data: Data(contentsOf: url))
    }

    func testEveryNameHasItsPhotoAndItsVersesAreInTheMushaf() throws {
        let library = library
        for name in try names().names {
            let file = try XCTUnwrap(bundle.path(forResource: name.photo, ofType: "webp"), name.name)
            XCTAssertEqual(UIImage(contentsOfFile: file)?.size, CGSize(width: 1290, height: 2027), name.name)
            for verse in name.verses {
                XCTAssertNotNil(library.verse(WaqarVerseKey(surah: verse.surah, ayah: verse.ayah)), name.name)
            }
        }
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
}
