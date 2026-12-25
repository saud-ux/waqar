import CoreText
import UIKit
import WaqarQuranCore
import XCTest

/// D253: the reader's two mushafs. «مصحف المدينة» has one size and one screen a page; «مصحف بخط متغيّر» is the
/// reader as it was.
@MainActor
final class ReaderMushafTests: XCTestCase {
    private var library: WaqarQuranLibrary { WaqarQuranLibrary(bundle: Bundle(for: ReaderMushafTests.self)) }

    /// A store of its own, emptied before and after.
    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let name = "waqar.tests.readerMushaf"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }
        try body(defaults)
    }

    func testTheMadinahMushafHasOneSizeWhateverIsKeptOrSetOnThePhone() {
        for fontScale in [0.88, 1.0, 1.15, 1.3] {
            for systemScale in [1.0, 1.5, 2.0] {
                XCTAssertEqual(WaqarReaderMushaf.madinah.scale(fontScale: fontScale, systemScale: systemScale), 1)
                XCTAssertEqual(WaqarReaderMushaf.adjustable.scale(fontScale: fontScale, systemScale: systemScale),
                               fontScale * systemScale, "the adjustable mushaf is the reader as it was")
            }
        }
    }

    func testTheNamesKeptOnThePhone() {
        XCTAssertEqual(WaqarReaderMushaf.storageKey, "waqar.reader.mushaf")
        XCTAssertEqual(WaqarReaderMushaf.fontScaleKey, "waqar.reader.fontScale")
        XCTAssertEqual(WaqarReaderMushaf.madinah.rawValue, "madinah")
        XCTAssertEqual(WaqarReaderMushaf.adjustable.rawValue, "adjustable")
        XCTAssertEqual(WaqarReaderMushaf.allCases, [.madinah, .adjustable], "the Madinah mushaf is first in the menu")
    }

    func testWhoeverChoseATextSizeBeforeKeepsTheAdjustableMushaf() {
        XCTAssertEqual(WaqarReaderMushaf.initial(storedFontScale: nil), .madinah)
        XCTAssertEqual(WaqarReaderMushaf.initial(storedFontScale: 1), .madinah)
        XCTAssertEqual(WaqarReaderMushaf.initial(storedFontScale: 0.88), .adjustable)
        XCTAssertEqual(WaqarReaderMushaf.initial(storedFontScale: 1.15), .adjustable)
        XCTAssertEqual(WaqarReaderMushaf.initial(storedFontScale: 1.3), .adjustable)
    }

    func testTheFirstChoiceIsMadeOnceAndKept() throws {
        try withDefaults { defaults in
            WaqarReaderMushaf.settle(in: defaults)
            XCTAssertEqual(defaults.string(forKey: WaqarReaderMushaf.storageKey), "madinah", "a new reader")
        }
        try withDefaults { defaults in
            defaults.set(1.3, forKey: WaqarReaderMushaf.fontScaleKey)
            WaqarReaderMushaf.settle(in: defaults)
            XCTAssertEqual(defaults.string(forKey: WaqarReaderMushaf.storageKey), "adjustable", "a reader with a size of their own")
            // Back to the usual size later: still the adjustable mushaf, and the size is not touched.
            defaults.set(1.0, forKey: WaqarReaderMushaf.fontScaleKey)
            WaqarReaderMushaf.settle(in: defaults)
            XCTAssertEqual(defaults.string(forKey: WaqarReaderMushaf.storageKey), "adjustable")
        }
        try withDefaults { defaults in
            defaults.set(1.3, forKey: WaqarReaderMushaf.fontScaleKey)
            defaults.set("madinah", forKey: WaqarReaderMushaf.storageKey)
            WaqarReaderMushaf.settle(in: defaults)
            XCTAssertEqual(defaults.string(forKey: WaqarReaderMushaf.storageKey), "madinah", "a choice already made stays")
            XCTAssertEqual(defaults.double(forKey: WaqarReaderMushaf.fontScaleKey), 1.3, "the size waits for the adjustable mushaf")
        }
    }

    /// The same leaf in both mushafs: a page of several screens becomes one whole page that ends where its last verse
    /// ends, and going back shows the screen the reader was on.
    func testChangingTheMushafKeepsThePlace() throws {
        let url = try XCTUnwrap(Bundle(for: ReaderMushafTests.self).url(forResource: "kfgqpc_hafs_v30", withExtension: "ttf"))
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        let library = self.library
        XCTAssertTrue(library.isAvailable)
        let large = WaqarMushafPages(library: library, width: 390, height: 640,
                                     scale: WaqarReaderMushaf.adjustable.scale(fontScale: 1.3, systemScale: 2))
        let fixed = WaqarMushafPages(library: library, width: 390, height: 640,
                                     scale: WaqarReaderMushaf.madinah.scale(fontScale: 1.3, systemScale: 2))
        XCTAssertGreaterThan(large.sheet(2).screens.count, 1)
        let leaf = try XCTUnwrap(large.beside(WaqarLeaf(page: 2), forward: true))
        XCTAssertEqual(leaf.page, 2)
        XCTAssertTrue(large.label(leaf).hasPrefix("2 · "))

        XCTAssertEqual(fixed.sheet(2).screens.count, 1)
        XCTAssertEqual(fixed.label(leaf), "2")
        let whole = try XCTUnwrap(fixed.screen(leaf))
        XCTAssertEqual(whole.pieces.map(\.text).joined(separator: " "),
                       library.page(2).map(\.uthmaniText).joined(separator: " "), "the whole page, to the end of its last verse")
        XCTAssertEqual(fixed.beside(leaf, forward: true), WaqarLeaf(page: 3))
        XCTAssertEqual(large.screen(leaf)?.start, leaf.start, "back in the adjustable mushaf, the same screen")
    }
}
