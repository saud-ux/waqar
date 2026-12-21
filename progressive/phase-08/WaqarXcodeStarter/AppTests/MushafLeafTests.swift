import CoreText
import UIKit
import WaqarQuranCore
import XCTest

/// The small pages of the shelf and the khatma, with the official text and its own font.
@MainActor
final class MushafLeafTests: XCTestCase {
    // Computed, as in the other @MainActor test classes, and no setUp override: a stored default value or an
    // overridden setUp would be main-actor code in XCTestCase's nonisolated initializers and methods.
    private var library: WaqarQuranLibrary { WaqarQuranLibrary(bundle: Bundle(for: MushafLeafTests.self)) }

    /// Before the printer measures its first word: it reads the widths once, with the font that is there then.
    private func registerTheOfficialFont() throws {
        let url = try XCTUnwrap(Bundle(for: MushafLeafTests.self).url(forResource: "kfgqpc_hafs_v30", withExtension: "ttf"))
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

    func testEveryPageIsWholeAndItsTextIsUntouched() throws {
        try registerTheOfficialFont()
        let library = self.library
        XCTAssertTrue(library.isAvailable)
        XCTAssertNotNil(UIFont(name: WaqarQuranLibrary.fontName, size: 20), "the official font is registered")
        for page in 1...604 {
            let sheet = WaqarMushafPrinter.sheet(page: page, library: library)
            XCTAssertEqual(sheet.screens.count, 1, "page \(page)")
            XCTAssertEqual(sheet.screens.flatMap(\.pieces).map(\.text).joined(separator: " "),
                           library.page(page).map(\.uthmaniText).joined(separator: " "), "page \(page)")
        }
    }

    func testASurahIsNamedWithItsHamzaAndFoundWithoutIt() throws {
        let library = self.library
        XCTAssertTrue(library.isAvailable)
        for (number, name) in [(3, "آل عمران"), (17, "الإسراء"), (34, "سبأ"), (78, "النبأ")] {
            let stored = try XCTUnwrap(library.surah(number)).nameArabic
            XCTAssertEqual(library.surahShortName(number), name)
            XCTAssertTrue(WaqarSurahNames.searchable(stored).contains(WaqarSurahNames.searchable(name).dropLast()))
        }
        XCTAssertEqual(WaqarSurahNames.searchable("الاسراء"), WaqarSurahNames.searchable("الإسراء"))
    }
}
