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
        let name = try XCTUnwrap(file.names.first { $0.verses.count > 1 && $0.explanation != nil && $0.meaning == nil })
        let entry = name.verses[1], surah = WaqarSurahNames.plain(library.surah(entry.surah)?.nameArabic ?? "")
        let both = WaqarNameCardWords(name: name, verseIndex: 1, choice: .both, tafsirName: file.tafsirCredit, library: library)
        XCTAssertEqual(both.place, "سورة \(surah)، الآية \(entry.ayah)")
        XCTAssertEqual(both.tafsir, entry.tafsir)
        XCTAssertEqual(both.source, "التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف")
        let short = WaqarNameCardWords(name: name, verseIndex: 1, choice: .tafsir, tafsirName: file.tafsirCredit, library: library)
        XCTAssertEqual(short.tafsir, entry.tafsir)
        XCTAssertEqual(short.source, "التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف، \(surah) \(entry.ayah)")
        let meaning = WaqarNameCardWords(name: name, verseIndex: 1, choice: .meaning, tafsirName: file.tafsirCredit, library: library)
        XCTAssertEqual(meaning.tafsir, name.explanation)
        XCTAssertEqual(meaning.source, "المصدر: " + (name.source ?? ""))
        XCTAssertNil(meaning.ayah)
        for sunnah in file.names where sunnah.verses.isEmpty && sunnah.hadith != nil {
            let hadith = WaqarNameCardWords(name: sunnah, verseIndex: 0, choice: .tafsir, tafsirName: file.tafsirCredit, library: library)
            XCTAssertEqual(hadith.tafsir, sunnah.hadith)
            XCTAssertEqual(hadith.source, sunnah.hadithSource)
        }
        let none = WaqarNameCardWords(name: name, verseIndex: 0, choice: .none, tafsirName: file.tafsirName, library: library)
        XCTAssertEqual(none.length, 0)
    }
}
