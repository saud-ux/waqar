import CoreText
import CryptoKit
import UIKit
import XCTest

/// D261: «مصحف المدينة» as the 1421H print. The data in the app, the list of the page fonts, the layout's sums and
/// the way back to today's page while a font is not on the phone. No page font is in the repository: the test that
/// draws with real fonts runs only when `WAQAR_QPC_V2_FONTS` names a folder holding p1.ttf … p604.ttf.
@MainActor
final class Madinah1421Tests: XCTestCase {
    private var bundle: Bundle { Bundle(for: Madinah1421Tests.self) }
    private var library: WaqarQuranLibrary { WaqarQuranLibrary(bundle: bundle) }

    /// An empty folder of its own, removed afterwards.
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("waqar.tests.1421.\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    // MARK: - The data

    func testEveryPageHasItsFifteenLinesAndEveryWordIsOnOneOfThem() throws {
        let book = WaqarMadinah1421(bundle: bundle)
        XCTAssertTrue(book.isAvailable)
        var next = 1
        var names: [Int] = []
        var basmalas = 0
        for page in 1...604 {
            let lines = book.page(page)
            XCTAssertEqual(lines.count, page <= 2 ? 8 : 15, "page \(page)")
            XCTAssertEqual(lines.map(\.number), Array(1...lines.count), "page \(page)")
            for line in lines {
                switch line.kind {
                case .ayah:
                    XCTAssertFalse(line.words.isEmpty, "page \(page) line \(line.number)")
                case .surahName(let surah):
                    names.append(surah)
                    XCTAssertTrue(line.words.isEmpty)
                case .basmala:
                    basmalas += 1
                    XCTAssertTrue(line.words.isEmpty)
                }
                for word in line.words {
                    XCTAssertEqual(word.id, next, "every word once, in reading order (page \(page))")
                    XCTAssertTrue((1...3).contains(word.glyphs.unicodeScalars.count), "word \(word.id)")
                    next += 1
                }
            }
        }
        XCTAssertEqual(next - 1, 83_668)
        XCTAssertEqual(names, Array(1...114), "each surah's name once, in order")
        XCTAssertEqual(basmalas, 112, "above every surah but al-Fātiḥah and at-Tawbah")
    }

    /// The khatma, the bookmarks and the place kept are by page: both mushafs have the same verses on each page,
    /// and each verse has its words and then its end mark, as many as the Hafs text has.
    func testEveryVerseIsOnTheSamePageInBothMushafs() throws {
        let book = WaqarMadinah1421(bundle: bundle)
        let library = self.library
        XCTAssertTrue(library.isAvailable)
        var verses = 0
        for page in 1...604 {
            let words = book.page(page).flatMap(\.words)
            var printed: [WaqarVerseKey: Int] = [:]
            var order: [WaqarVerseKey] = []
            for word in words {
                if printed[word.key] == nil { order.append(word.key) }
                printed[word.key, default: 0] += 1
            }
            let hafs = library.page(page)
            XCTAssertEqual(order, hafs.map(\.key), "page \(page)")
            for verse in hafs {
                // «۞» is drawn with the word after it in the print.
                let parts = verse.uthmaniText.unicodeScalars.split(separator: " ").map { String(String.UnicodeScalarView($0)) }
                // The print cuts two verses otherwise: 15:7 has one word more, and «إِلۡ يَاسِينَ» (37:130) is one.
                let printedOtherwise = [WaqarVerseKey(surah: 15, ayah: 7): 1, WaqarVerseKey(surah: 37, ayah: 130): -1]
                XCTAssertEqual(printed[verse.key], parts.count - (parts.first == "۞" ? 1 : 0) + (printedOtherwise[verse.key] ?? 0),
                               "\(verse.surah):\(verse.ayah): its words and its end mark")
            }
            verses += hafs.count
        }
        XCTAssertEqual(verses, 6236)
    }

    // MARK: - The fonts

    func testTheFontListIsWellFormed() throws {
        let fonts = WaqarPageFonts(bundle: bundle, directory: try folder())
        let manifest = try XCTUnwrap(fonts.manifest)
        XCTAssertEqual(manifest.pages, 604)
        XCTAssertEqual(Set(manifest.files.keys), Set((1...604).map { "p\($0).ttf" }))
        for page in 1...604 {
            let entry = try XCTUnwrap(manifest.entry(page))
            XCTAssertTrue((100_000...1_000_000).contains(entry.bytes), "p\(page).ttf")
            XCTAssertEqual(entry.sha256.count, 64)
            XCTAssertTrue(entry.sha256.allSatisfy { "0123456789abcdef".contains($0) }, "p\(page).ttf")
        }
        XCTAssertEqual(fonts.totalMegabytes, 208)
        XCTAssertEqual(WaqarPageFonts.baseURL.absoluteString, "https://pub-b65956e3c4e0418b9abaa394bc1072b8.r2.dev/qpc-v2/")
        XCTAssertEqual(WaqarPageFonts.url(403).absoluteString,
                       "https://pub-b65956e3c4e0418b9abaa394bc1072b8.r2.dev/qpc-v2/p403.ttf")
    }

    func testOnlyTheListedFontIsKept() {
        let data = Data("not a font".utf8)
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        XCTAssertTrue(WaqarPageFonts.isGenuine(data, .init(bytes: data.count, sha256: digest)))
        XCTAssertTrue(WaqarPageFonts.isGenuine(data, .init(bytes: data.count, sha256: digest.uppercased())))
        XCTAssertFalse(WaqarPageFonts.isGenuine(data, .init(bytes: data.count + 1, sha256: digest)), "another size")
        XCTAssertFalse(WaqarPageFonts.isGenuine(data, .init(bytes: data.count, sha256: String(repeating: "0", count: 64))),
                       "another file of the same size, as an error page from a host that is not ready")
    }

    // MARK: - The layout

    private func word(_ ayah: Int, _ width: Double) -> WaqarMadinahLayout.Word {
        WaqarMadinahLayout.Word(key: WaqarVerseKey(surah: 2, ayah: ayah), width: width)
    }

    func testFifteenSlotsAndJustifiedLinesReachBothEdges() throws {
        let width = 359.0, height = 690.0
        let size = WaqarMadinahLayout.size(width: width, height: height)
        XCTAssertEqual(size, min(width / WaqarMadinahLayout.widestLine, height / 15 / WaqarMadinahLayout.lineHeight), accuracy: 1e-9)
        var lines = (0..<14).map { index in
            WaqarMadinahLayout.Line(kind: .ayah, isCentred: false,
                                    words: (0..<9).map { word(index + 1, 1.5 + Double($0 % 3) * 0.2) })
        }
        lines.insert(WaqarMadinahLayout.Line(kind: .surahName(2), isCentred: true, words: []), at: 0)
        let page = WaqarMadinahLayout.page(lines, width: width, height: height, size: size)
        XCTAssertEqual(page.rows.count, 15)
        XCTAssertEqual(page.slot, height / 15, accuracy: 1e-9)
        XCTAssertEqual(page.size, size, accuracy: 1e-9, "a page narrower than the widest line keeps the one size")
        for (index, row) in page.rows.enumerated() {
            XCTAssertEqual(row.middle, (Double(index) + 0.5) * height / 15, accuracy: 1e-9)
        }
        XCTAssertEqual(page.rows[0].kind, .surahName(2))
        for row in page.rows.dropFirst() {
            let first = try XCTUnwrap(row.words.first), last = try XCTUnwrap(row.words.last)
            XCTAssertEqual(first.right, width, accuracy: 1e-9, "the first word on the right edge")
            XCTAssertEqual(last.left, 0, accuracy: 1e-9, "the last word on the left edge")
            let gaps = zip(row.words, row.words.dropFirst()).map { $0.left - $1.right }
            for gap in gaps {
                XCTAssertGreaterThanOrEqual(gap, 0)
                XCTAssertEqual(gap, gaps[0], accuracy: 1e-9, "the room is shared evenly")
            }
        }
        // A finger on a word finds its verse; beside the text, nothing.
        let row = page.rows[3]
        let middle = (row.words[4].left + row.words[4].right) / 2
        XCTAssertEqual(page.verse(atX: middle, y: row.middle, reach: 10), WaqarVerseKey(surah: 2, ayah: 3))
        XCTAssertNil(page.verse(atX: middle, y: -40, reach: 10))
        XCTAssertEqual(page.boxes(for: WaqarVerseKey(surah: 2, ayah: 3)).count, 1)
        XCTAssertEqual(page.keys.count, 14)
    }

    func testACentredLineKeepsItsSpacingAndAShortPageStandsInTheMiddle() {
        let width = 300.0, height = 600.0
        let lines = (0..<8).map { index in
            WaqarMadinahLayout.Line(kind: .ayah, isCentred: true, words: [word(index + 1, 2), word(index + 1, 3)])
        }
        let size = 18.0
        let page = WaqarMadinahLayout.page(lines, width: width, height: height, size: size)
        let slot = height / 15
        XCTAssertEqual(page.rows.first?.middle ?? 0, (3.5 + 0.5) * slot, accuracy: 1e-9, "eight lines in the middle")
        XCTAssertEqual(page.rows.last?.middle ?? 0, (3.5 + 7.5) * slot, accuracy: 1e-9)
        let words = page.rows[0].words
        XCTAssertEqual(words[0].left - words[1].right, WaqarMadinahLayout.naturalGap * size, accuracy: 1e-9)
        XCTAssertEqual(width - words[0].right, words[1].left, accuracy: 1e-9, "as much room on each side")
    }

    func testAPageWiderThanExpectedIsMadeSmallerAlone() {
        let width = 320.0
        let wide = WaqarMadinahLayout.widestLine + 1
        let line = WaqarMadinahLayout.Line(kind: .ayah, isCentred: false, words: [word(1, wide / 2), word(1, wide / 2)])
        let size = WaqarMadinahLayout.size(width: width, height: 700)
        let page = WaqarMadinahLayout.page([line], width: width, height: 700, size: size)
        XCTAssertEqual(page.size, width / wide, accuracy: 1e-9)
        XCTAssertGreaterThanOrEqual(page.rows[0].words.last?.left ?? -1, -1e-9, "still inside the width")
    }

    // MARK: - Without the font

    /// No font on the phone (offline, or the hosting not ready): no print, so the reader draws today's page.
    func testAPageWithoutItsFontIsDrawnAsBefore() throws {
        let directory = try folder()
        // A font cut short by a lost connection is not taken for one.
        try Data(repeating: 0, count: 1000).write(to: directory.appendingPathComponent("p3.ttf"))
        let fonts = WaqarPageFonts(bundle: bundle, directory: directory)
        XCTAssertTrue(fonts.stored.isEmpty)
        XCTAssertNil(fonts.font(page: 3, size: 20))
        XCTAssertFalse(fonts.isComplete)
        let print = WaqarMadinahPrint(width: 393, height: 760, book: WaqarMadinah1421(bundle: bundle), fonts: fonts)
        for page in [1, 3, 403, 604] {
            XCTAssertNil(print.page(page), "page \(page)")
            XCTAssertNil(print.image(page, focus: nil, displayScale: 2, colours: .paper, library: library))
        }
    }

    // MARK: - With the real fonts, when they are given

    func testPagesDrawnWithTheirOwnFonts() throws {
        guard let source = ProcessInfo.processInfo.environment["WAQAR_QPC_V2_FONTS"] else {
            throw XCTSkip("WAQAR_QPC_V2_FONTS names no folder of page fonts")
        }
        let font = try XCTUnwrap(bundle.url(forResource: "kfgqpc_hafs_v30", withExtension: "ttf"))
        CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil)
        let directory = try folder()
        let pages = [1, 2, 3, 50, 254, 403, 604]
        for page in pages {
            try FileManager.default.copyItem(at: URL(fileURLWithPath: source).appendingPathComponent("p\(page).ttf"),
                                             to: directory.appendingPathComponent("p\(page).ttf"))
        }
        let fonts = WaqarPageFonts(bundle: bundle, directory: directory)
        XCTAssertEqual(fonts.stored, Set(pages))
        let print = WaqarMadinahPrint(width: 393, height: 760, book: WaqarMadinah1421(bundle: bundle), fonts: fonts)
        let expected = WaqarMadinahLayout.size(width: Double(print.inside), height: Double(print.tall))
        for page in pages {
            let laidOut = try XCTUnwrap(print.page(page), "page \(page)")
            XCTAssertEqual(laidOut.size, expected, accuracy: 0.01, "one size on every page (page \(page))")
            for row in laidOut.rows {
                for word in row.words {
                    XCTAssertGreaterThanOrEqual(word.left, -0.01, "page \(page)")
                    XCTAssertLessThanOrEqual(word.right, Double(print.inside) + 0.01, "page \(page)")
                }
            }
            XCTAssertNotNil(print.image(page, focus: laidOut.keys.first, displayScale: 2, colours: .charcoal, library: library))
        }
    }
}
