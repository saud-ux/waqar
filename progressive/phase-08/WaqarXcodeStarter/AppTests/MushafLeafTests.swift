import CoreText
import UIKit
import WaqarQuranCore
import XCTest

/// The small pages of the shelf and the khatma, with the official text and its own font.
@MainActor
final class MushafLeafTests: XCTestCase {
    private let library = WaqarQuranLibrary(bundle: Bundle(for: MushafLeafTests.self))

    override func setUpWithError() throws {
        let url = try XCTUnwrap(Bundle(for: MushafLeafTests.self).url(forResource: "kfgqpc_hafs_v30", withExtension: "ttf"))
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

    func testEveryPageIsWholeAndItsTextIsUntouched() throws {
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
        XCTAssertTrue(library.isAvailable)
        for (number, name) in [(3, "آل عمران"), (17, "الإسراء"), (34, "سبأ"), (78, "النبأ")] {
            let stored = try XCTUnwrap(library.surah(number)).nameArabic
            XCTAssertEqual(library.surahShortName(number), name)
            XCTAssertTrue(WaqarSurahNames.searchable(stored).contains(WaqarSurahNames.searchable(name).dropLast()))
        }
        XCTAssertEqual(WaqarSurahNames.searchable("الاسراء"), WaqarSurahNames.searchable("الإسراء"))
    }
}
