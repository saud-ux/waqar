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

    /// D212: the reader turns screen by screen, a large text takes more than one screen of a page, and the mushaf ends
    /// at its first and last pages.
    func testTheReaderTurnsScreenByScreenAndStopsAtTheMushafsEnds() throws {
        try registerTheOfficialFont()
        let library = self.library
        XCTAssertTrue(library.isAvailable)
        let pages = WaqarMushafPages(library: library, width: 390, height: 640, scale: 1)
        XCTAssertNil(pages.beside(WaqarLeaf(page: 604), forward: true))
        XCTAssertNil(pages.beside(WaqarLeaf(page: 1), forward: false))
        XCTAssertEqual(pages.beside(WaqarLeaf(page: 2), forward: true), WaqarLeaf(page: 3))
        XCTAssertEqual(pages.label(WaqarLeaf(page: 2)), "2")
        XCTAssertEqual(pages.firstVerse(WaqarLeaf(page: 2)), WaqarVerseKey(surah: 2, ayah: 1))

        let large = WaqarMushafPages(library: library, width: 390, height: 640, scale: 2)
        let sheet = large.sheet(2)
        XCTAssertGreaterThan(sheet.screens.count, 1, "twice the size takes more than one screen")
        XCTAssertEqual(sheet.screens.flatMap(\.pieces).map(\.text).joined(separator: " "),
                       library.page(2).map(\.uthmaniText).joined(separator: " "), "every word is still there")
        var leaf = WaqarLeaf(page: 2)
        var screens = 1
        while let next = large.beside(leaf, forward: true), next.page == 2 {
            leaf = next
            screens += 1
        }
        XCTAssertEqual(screens, sheet.screens.count)
        XCTAssertEqual(large.beside(WaqarLeaf(page: 3), forward: false), leaf, "back to the last screen of page 2")
        XCTAssertTrue(large.label(leaf).hasPrefix("2 · "))
        let shown = try XCTUnwrap(large.screen(large.leaf(page: 2, showing: WaqarVerseKey(surah: 2, ayah: 5))))
        XCTAssertTrue(shown.keys.contains(WaqarMushaf.Key(surah: 2, ayah: 5)), "a verse opens on its own screen")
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
