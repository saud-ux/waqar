import CoreText
import UIKit
import WaqarPresentationCore
import WaqarQuranCore
import XCTest

/// D273: the tajweed colours lie on the app's own text, and the drawn page shows them.
@MainActor
final class TajweedTests: XCTestCase {
    private func library() throws -> WaqarQuranLibrary {
        // Before the printer measures its first word, as in MushafLeafTests.
        let font = try XCTUnwrap(Bundle(for: TajweedTests.self).url(forResource: "kfgqpc_hafs_v30", withExtension: "ttf"))
        CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil)
        let library = WaqarQuranLibrary(bundle: Bundle(for: TajweedTests.self))
        XCTAssertTrue(library.isAvailable)
        return library
    }

    func testEveryColouredWordIsTheReadersOwn() throws {
        let library = try library()
        XCTAssertFalse(WaqarTajweedColours.isEmpty)
        let pages = WaqarMushafPages(library: library, width: 390, height: 700, scale: 1)
        var total = 0
        for page in 1...604 {
            var found: [String: Int] = [:]
            for screen in pages.sheet(page).screens {
                WaqarTajweedColours.each(screen, page: library.page(page)) { piece, word in
                    if word != nil { found["\(piece.key.surah):\(piece.key.ayah)", default: 0] += 1; total += 1 }
                }
            }
            for verse in library.page(page) {
                XCTAssertEqual(found["\(verse.surah):\(verse.ayah)"] ?? 0, WaqarTajweedColours.words(surah: verse.surah, ayah: verse.ayah).count,
                               "\(verse.surah):\(verse.ayah)")
            }
        }
        // The whole mushaf, as in the source: a part of it must never ship.
        XCTAssertGreaterThan(total, 30_000)
        XCTAssertEqual(WaqarTajweedColours.count, 6140)
    }

    /// No glyph is drawn for letters of two colours: the Name of Allah is taken apart, everything else is letter by letter.
    func testEachGlyphHasOneColour() throws {
        let library = try library()
        let pages = WaqarMushafPages(library: library, width: 390, height: 700, scale: 1)
        for page in [1, 3, 562, 604] {
            for screen in pages.sheet(page).screens {
                WaqarTajweedColours.each(screen, page: library.page(page)) { piece, word in
                    guard let word else { return }
                    let starts = Set(WaqarMushafPrinter.glyphs(piece.text, apart: word.apart, size: 24).map(\.letter))
                    let units = Array(piece.text.utf16)
                    // A letter; a mark without a glyph of its own goes with its letter.
                    func isLetter(_ unit: UInt16) -> Bool { (0x0621...0x064A).contains(unit) || unit == 0x0671 }
                    for (index, code) in word.letters.enumerated() where isLetter(units[index]) && !starts.contains(index) {
                        let owner = starts.filter { $0 < index }.max() ?? 0
                        XCTAssertEqual(word.letters[owner], code, "\(piece.text) at \(index)")
                    }
                }
            }
        }
    }

    /// D299: with the colours each line holds the print's own words, at the print's size, and stays between the edges.
    func testTheColouredPageKeepsThePrintsLines() throws {
        let library = try library()
        let book = WaqarMadinah1421(bundle: Bundle(for: TajweedTests.self))
        XCTAssertTrue(book.isAvailable)
        let pages = WaqarMushafPages(library: library, width: 390, height: 700, scale: 1, book: book)
        let inside = Double(390 - 2 * WaqarMushafPages.margin), tall = Double(700 - 2 * WaqarMushafPages.band)
        for page in 1...604 {
            let sheet = pages.sheet(page)
            XCTAssertTrue(sheet.isPrinted, "page \(page)")
            XCTAssertEqual(sheet.size, WaqarMadinahLayout.size(width: inside, height: tall), accuracy: 0.001)
            let screen = try XCTUnwrap(sheet.screens.first)
            XCTAssertEqual(screen.pieces.map(\.text).joined(separator: " "), library.page(page).map(\.uthmaniText).joined(separator: " "), "page \(page)")
            let lines = Dictionary(grouping: screen.pieces, by: \.middle).sorted { $0.key < $1.key }.map(\.value)
            let printed = book.page(page).filter { $0.kind == .ayah }
            XCTAssertEqual(lines.count, printed.count, "page \(page)")
            for (line, paper) in zip(lines, printed) {
                XCTAssertEqual(Set(line.map { "\($0.key.surah):\($0.key.ayah)" }), Set(paper.words.map { "\($0.key.surah):\($0.key.ayah)" }), "page \(page)")
                XCTAssertLessThanOrEqual(line[0].right, inside + 0.01)
                XCTAssertGreaterThanOrEqual(line[line.count - 1].left, -0.01)
                XCTAssertTrue(zip(line, line.dropFirst()).allSatisfy { $1.right < $0.left }, "page \(page)")
                XCTAssertTrue(line.allSatisfy { (0.75...1).contains($0.squeeze) }, "page \(page)")
            }
        }
        for page in [3, 50, 565] {
            let shot = XCTAttachment(image: pages.image(WaqarLeaf(page: page), focus: nil, displayScale: 2, tajweed: true))
            shot.name = "tajweed-print-lines-\(page)"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    func testThePageIsDrawnInColour() throws {
        let library = try library()
        let pages = WaqarMushafPages(library: library, width: 390, height: 700, scale: 1)
        let leaf = WaqarLeaf(page: 1)
        for colours in [WaqarReaderInk.paper, .charcoal, .olive] {
            let plain = pages.image(leaf, focus: nil, displayScale: 2, colours: colours)
            let coloured = pages.image(leaf, focus: nil, displayScale: 2, colours: colours, tajweed: true)
            XCTAssertNotEqual(plain.pngData(), coloured.pngData())
            let shot = XCTAttachment(image: coloured)
            shot.name = "tajweed-\(colours.look.rawValue)"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }
}
