import XCTest
@testable import WaqarQuranCore

/// A page laid out with a made-up font: what is on it, not how it looks. The whole official mushaf is laid out with
/// its own font in AppTests/MushafLeafTests.
final class MushafPageTests: XCTestCase {
    private let font = WaqarMushaf.Font(space: 0.22) { Double($0.count) * 0.42 + 0.3 }

    private func verse(_ surah: Int, _ ayah: Int, words: Int, hasRub: Bool = false) -> WaqarVerse {
        let text = (hasRub ? "\u{06DE} " : "") + (1...words).map { "كلمة\($0)" }.joined(separator: " ") + " \u{06DD}\(ayah)"
        return WaqarVerse(surah: surah, ayah: ayah, page: 1, juz: 1, uthmaniText: text, imlaeiText: text)
    }

    private var page: [WaqarVerse] {
        (90...95).map { verse(8, $0, words: $0 % 7 + 9, hasRub: $0 == 92) } + [verse(9, 1, words: 8), verse(10, 1, words: 11), verse(10, 2, words: 20)]
    }

    func testThePageIsCompleteInsideItsScreens() {
        for (width, height, scale) in [(366.0, 519.0, 1.0), (286.0, 430.0, 1.0), (366.0, 519.0, 1.3), (800.0, 230.0, 1.0)] {
            let sheet = WaqarMushaf.sheet(page, font: font, hasBasmala: { $0 != 9 }, width: width, height: height, scale: scale)
            XCTAssertEqual(sheet.screens.flatMap(\.pieces).map(\.text).joined(separator: " "), page.map(\.uthmaniText).joined(separator: " "))
            XCTAssertEqual(sheet.screens.flatMap(\.headings).map(\.surah), [9, 10])
            XCTAssertEqual(sheet.screens.flatMap(\.basmalas).count, 1, "at-Tawbah has none")
            for screen in sheet.screens {
                for (piece, next) in zip(screen.pieces, screen.pieces.dropFirst()) where piece.middle == next.middle {
                    XCTAssertLessThan(next.right, piece.left, "words never touch")
                }
                XCTAssertTrue(screen.pieces.allSatisfy { $0.left > -0.1 && $0.right < width + 0.1 })
                XCTAssertTrue(screen.pieces.allSatisfy { $0.middle > 0 && $0.middle < height })
            }
        }
    }

    func testTheRubMarkStaysWithItsWordAndTheTextIsOnlyCutAtItsSpaces() {
        XCTAssertEqual(WaqarMushaf.parts(of: "\u{06DE} أَلَمۡ تَرَ \u{06DD}٣"), ["\u{06DE} أَلَمۡ", "تَرَ", "\u{06DD}٣"])
    }

    func testAVerseIsMarkedOnEveryLineItIsOn() throws {
        let screen = try XCTUnwrap(WaqarMushaf.sheet(page, font: font, hasBasmala: { _ in true }, width: 366, height: 519).screens.first)
        let key = WaqarMushaf.Key(surah: 8, ayah: 91)
        let lines = Set(screen.pieces.filter { $0.key == key }.map(\.middle))
        XCTAssertEqual(screen.boxes(for: key, height: 20).count, lines.count)
    }

    func testAVerseOpensOnTheScreenItIsOnAndAFingerFindsIt() throws {
        let sheet = WaqarMushaf.sheet(page, font: font, hasBasmala: { _ in true }, width: 286, height: 300, scale: 1.3)
        XCTAssertGreaterThan(sheet.screens.count, 1, "a large text takes more than one screen")
        let key = WaqarMushaf.Key(surah: 10, ayah: 2)
        let start = WaqarMushaf.start(of: key, in: page)
        XCTAssertEqual(start, page.prefix { $0.ayah != 2 || $0.surah != 10 }.reduce(0) { $0 + WaqarMushaf.parts(of: $1.uthmaniText).count - 1 })
        let screen = sheet.screens[sheet.screen(at: start)]
        XCTAssertTrue(screen.keys.contains(key))
        XCTAssertEqual(sheet.screen(at: 0), 0)
        let word = try XCTUnwrap(screen.pieces.first { $0.key == key && !$0.isMark })
        XCTAssertEqual(screen.verse(atX: (word.left + word.right) / 2, y: word.middle, reach: 10), key)
        XCTAssertNil(screen.verse(atX: word.left, y: word.middle + screen.pitch * 40, reach: 10), "nothing far below the words")
        XCTAssertEqual(sheet.screens.first?.firstVerse, WaqarMushaf.Key(surah: 8, ayah: 90))
    }
}
