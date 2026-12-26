import Foundation
import SQLite3

/// D261 (owner, 2026-12-26, «ابغا يكون فيه هذا المصحف والمصحف الي يتكبر الخط حقه»): «مصحف المدينة» is the King Fahd
/// Complex's 1421H Madinah print, as Tarteel shows it: 604 pages of 15 printed lines, each line holding exactly the
/// printed words, written with that page's own QPC V2 font. This reads the bundled waqar_madinah_1421.sqlite
/// (progressive/phase-05/tools/build_madinah_1421.py, from the Quranic Universal Library's files): the lines of a page
/// and, for each word, its verse and its code in the page's font. The fonts themselves are fetched (`WaqarPageFonts`).
/// Android's `Madinah1421` reads the same file. Read-only, and safe to read from any thread.
final class WaqarMadinah1421: @unchecked Sendable {
    /// The printed page's lines; the first two pages have eight, in the middle of the page.
    static let lines = 15
    static let pages = 604

    struct Word: Equatable {
        /// The word's number in the whole mushaf, 1 to 83,668, in reading order.
        let id: Int
        let key: WaqarVerseKey
        /// The word in its page's font: one code, or two or three when marks of its own are drawn with it. A verse's
        /// last word is its end mark.
        let glyphs: String
    }

    struct Line: Equatable {
        /// 1 to 15, from the top.
        let number: Int
        let kind: WaqarMadinahLayout.Kind
        /// Centred with natural spacing rather than reaching both edges.
        let isCentred: Bool
        let words: [Word]
    }

    static let shared = WaqarMadinah1421()

    private var db: OpaquePointer?
    private let lock = NSLock()
    private var kept: [Int: [Line]] = [:]

    init(bundle: Bundle = .main) {
        guard let url = bundle.url(forResource: "waqar_madinah_1421", withExtension: "sqlite") else { return }
        var handle: OpaquePointer?
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK,
              let handle else {
            if let handle { sqlite3_close(handle) }
            return
        }
        db = handle
        // Not the expected file: the reader keeps drawing the pages as before.
        if count("SELECT COUNT(DISTINCT page) FROM line") != Self.pages || count("SELECT COUNT(*) FROM word") != 83_668 {
            sqlite3_close(handle)
            db = nil
        }
    }

    deinit {
        if let db { sqlite3_close(db) }
    }

    var isAvailable: Bool { db != nil }

    /// The page's lines from the top, each with its words in reading order; empty when the file could not be read.
    func page(_ number: Int) -> [Line] {
        lock.lock()
        defer { lock.unlock() }
        if let lines = kept[number] { return lines }
        guard let db, (1...Self.pages).contains(number) else { return [] }
        var words: [Int: [Word]] = [:]
        query(db, "SELECT id, surah, ayah, line, glyph FROM word WHERE page = ? ORDER BY id", page: number) { row in
            let word = Word(id: Int(sqlite3_column_int(row, 0)),
                            key: WaqarVerseKey(surah: Int(sqlite3_column_int(row, 1)), ayah: Int(sqlite3_column_int(row, 2))),
                            glyphs: Self.text(row, 4))
            words[Int(sqlite3_column_int(row, 3)), default: []].append(word)
        }
        var lines: [Line] = []
        query(db, "SELECT line, kind, centered, surah FROM line WHERE page = ? ORDER BY line", page: number) { row in
            let number = Int(sqlite3_column_int(row, 0))
            let kind: WaqarMadinahLayout.Kind
            switch Self.text(row, 1) {
            case "surah_name": kind = .surahName(Int(sqlite3_column_int(row, 3)))
            case "basmallah": kind = .basmala
            default: kind = .ayah
            }
            lines.append(Line(number: number, kind: kind, isCentred: sqlite3_column_int(row, 2) != 0,
                              words: kind == .ayah ? words[number] ?? [] : []))
        }
        if kept.count > 24 { kept.removeAll() }
        kept[number] = lines
        return lines
    }

    // MARK: - SQLite

    private func count(_ sql: String) -> Int {
        guard let db else { return 0 }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, sqlite3_step(statement) == SQLITE_ROW else { return 0 }
        return Int(sqlite3_column_int(statement, 0))
    }

    private func query(_ db: OpaquePointer, _ sql: String, page: Int, row: (OpaquePointer) -> Void) {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else { return }
        sqlite3_bind_int(statement, 1, Int32(page))
        while sqlite3_step(statement) == SQLITE_ROW { row(statement) }
    }

    private static func text(_ row: OpaquePointer, _ column: Int32) -> String {
        sqlite3_column_text(row, column).map { String(cString: $0) } ?? ""
    }
}
