import Foundation
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif

public struct WaqarVerse: Equatable, Sendable {
    public let surah: Int
    public let ayah: Int
    public let page: Int
    public let juz: Int
    public let uthmaniText: String
    public let imlaeiText: String
}

/// One surah as described by the official dataset (name string is the Complex's own).
public struct WaqarSurahInfo: Equatable, Sendable, Identifiable {
    public let number: Int
    public let nameArabic: String
    public let firstPage: Int
    public let ayahCount: Int
    public var id: Int { number }
}

/// Where a juz' begins in the official Madinah Mushaf metadata.
public struct WaqarJuzStart: Equatable, Sendable, Identifiable {
    public let juz: Int
    public let page: Int
    public let surah: Int
    public let ayah: Int
    public var id: Int { juz }
}

public enum WaqarQuranError: Error, Equatable {
    case cannotOpenDatabase
    case incompatibleSchema
    case notApprovedForPublication
    case queryError
}

/// The verified Quran text NEVER passes through the search normalizer.
/// The SQLite file should be copied into the iOS bundle as a READ-ONLY resource.
public final class WaqarQuranStore {
    private var db: OpaquePointer?
    private let lock = NSLock()
    public let publicationState: String

    public init(url: URL, requirePublicationApproval: Bool = true) throws {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK,
              handle != nil else {
            if let handle { sqlite3_close(handle) }
            throw WaqarQuranError.cannotOpenDatabase
        }
        db = handle
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, "SELECT value FROM provenance WHERE key='state'", -1, &statement, nil) == SQLITE_OK else {
            sqlite3_finalize(statement);sqlite3_close(handle);db=nil
            throw WaqarQuranError.incompatibleSchema
        }
        var state = ""
        if sqlite3_step(statement) == SQLITE_ROW, let value = sqlite3_column_text(statement,0) {
            state = String(cString:value)
        }
        sqlite3_finalize(statement)
        if requirePublicationApproval && state != "VERIFIED_IMPORT_RIGHTS_REVIEWED" {
            sqlite3_close(handle); db=nil
            throw WaqarQuranError.notApprovedForPublication
        }
        guard !state.isEmpty else {
            sqlite3_close(handle);db=nil
            throw WaqarQuranError.incompatibleSchema
        }
        if requirePublicationApproval {
            var check: OpaquePointer?
            let sql = "SELECT COUNT(*),COUNT(DISTINCT sura),COUNT(DISTINCT page),COUNT(DISTINCT juz) FROM verse"
            guard sqlite3_prepare_v2(handle, sql, -1, &check, nil) == SQLITE_OK else {
                sqlite3_finalize(check);sqlite3_close(handle);db=nil
                throw WaqarQuranError.incompatibleSchema
            }
            let valid = sqlite3_step(check) == SQLITE_ROW && sqlite3_column_int(check,0) == 6236 && sqlite3_column_int(check,1) == 114 && sqlite3_column_int(check,2) == 604 && sqlite3_column_int(check,3) == 30
            sqlite3_finalize(check)
            guard valid else {
                sqlite3_close(handle);db=nil
                throw WaqarQuranError.incompatibleSchema
            }
        }
        publicationState = state
    }

    deinit { if let db { sqlite3_close(db) } }

    private func rows(_ sql:String, integerArgs:[Int32] = [], textArgs:[String] = []) throws -> [WaqarVerse] {
        lock.lock();defer{lock.unlock()}
        guard let db else {throw WaqarQuranError.cannotOpenDatabase}
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw WaqarQuranError.queryError }
        defer{sqlite3_finalize(stmt)}
        for (i,x) in integerArgs.enumerated() {sqlite3_bind_int(stmt,Int32(i+1),x)}
        for (i,x) in textArgs.enumerated() {
            let index = Int32(integerArgs.count+i+1)
            _ = x.withCString { ptr in sqlite3_bind_text(stmt,index,ptr,-1,unsafeBitCast(-1,to:sqlite3_destructor_type.self)) }
        }
        var result:[WaqarVerse]=[]
        while true {
            let code=sqlite3_step(stmt)
            if code == SQLITE_DONE {break}
            guard code == SQLITE_ROW,let uth=sqlite3_column_text(stmt,4),let iml=sqlite3_column_text(stmt,5) else {throw WaqarQuranError.queryError}
            result.append(WaqarVerse(surah:Int(sqlite3_column_int(stmt,0)),ayah:Int(sqlite3_column_int(stmt,1)),page:Int(sqlite3_column_int(stmt,2)),juz:Int(sqlite3_column_int(stmt,3)),uthmaniText:String(cString:uth),imlaeiText:String(cString:iml)))
        }
        return result
    }

    private func integerRows(_ sql: String, columns: Int32) throws -> [[Int]] {
        lock.lock(); defer { lock.unlock() }
        guard let db else { throw WaqarQuranError.cannotOpenDatabase }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw WaqarQuranError.queryError }
        defer { sqlite3_finalize(stmt) }
        var result: [[Int]] = []
        while true {
            let code = sqlite3_step(stmt)
            if code == SQLITE_DONE { break }
            guard code == SQLITE_ROW else { throw WaqarQuranError.queryError }
            result.append((0..<columns).map { Int(sqlite3_column_int(stmt, $0)) })
        }
        return result
    }

    /// The 114 surahs with the official Arabic name, first page and ayah count (one indexed query).
    public func surahIndex() throws -> [WaqarSurahInfo] {
        lock.lock(); defer { lock.unlock() }
        guard let db else { throw WaqarQuranError.cannotOpenDatabase }
        var stmt: OpaquePointer?
        let sql = "SELECT sura, MIN(sura_name_ar), MIN(page), COUNT(*) FROM verse GROUP BY sura ORDER BY sura"
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw WaqarQuranError.queryError }
        defer { sqlite3_finalize(stmt) }
        var result: [WaqarSurahInfo] = []
        while true {
            let code = sqlite3_step(stmt)
            if code == SQLITE_DONE { break }
            guard code == SQLITE_ROW, let name = sqlite3_column_text(stmt, 1) else { throw WaqarQuranError.queryError }
            result.append(WaqarSurahInfo(number: Int(sqlite3_column_int(stmt, 0)), nameArabic: String(cString: name),
                                         firstPage: Int(sqlite3_column_int(stmt, 2)), ayahCount: Int(sqlite3_column_int(stmt, 3))))
        }
        return result
    }

    /// First verse of each juz' as published (Madinah Mushaf boundaries, not a recomputed list).
    public func juzStarts() throws -> [WaqarJuzStart] {
        let sql = "SELECT v.juz, v.page, v.sura, v.aya FROM verse v JOIN (SELECT juz, MIN(sura * 1000 + aya) AS k FROM verse GROUP BY juz) f ON v.juz = f.juz AND v.sura * 1000 + v.aya = f.k ORDER BY v.juz"
        return try integerRows(sql, columns: 4).map { WaqarJuzStart(juz: $0[0], page: $0[1], surah: $0[2], ayah: $0[3]) }
    }

    /// Exact preserved verse text, no normalization.
    public func verse(surah:Int,ayah:Int) throws -> WaqarVerse? {
        try rows("SELECT sura,aya,page,juz,uthmani,imlaei FROM verse WHERE sura=? AND aya=?",integerArgs:[Int32(surah),Int32(ayah)]).first
    }
    public func page(_ number:Int) throws -> [WaqarVerse] {
        guard 1...604 ~= number else{return []}
        return try rows("SELECT sura,aya,page,juz,uthmani,imlaei FROM verse WHERE page=? ORDER BY sura,aya",integerArgs:[Int32(number)])
    }
    public func surah(_ number:Int) throws -> [WaqarVerse] {
        guard 1...114 ~= number else{return []}
        return try rows("SELECT sura,aya,page,juz,uthmani,imlaei FROM verse WHERE sura=? ORDER BY aya",integerArgs:[Int32(number)])
    }
    /// Uses separately normalized searchable IMALAEI; display values are unchanged.
    public func search(_ text:String,limit:Int=30) throws -> [WaqarVerse] {
        let query=Self.normalizedSearch(text)
        if query.isEmpty{return []}
        // LIKE + bound parameter avoids FTS syntax errors, safe for arbitrary user search.
        let sql="SELECT sura,aya,page,juz,uthmani,imlaei FROM verse WHERE normalized_search LIKE ? ESCAPE '\\' ORDER BY sura,aya LIMIT ?"
        lock.lock();defer{lock.unlock()}
        guard let db else {throw WaqarQuranError.cannotOpenDatabase}
        var stmt:OpaquePointer?
        guard sqlite3_prepare_v2(db,sql,-1,&stmt,nil)==SQLITE_OK else {throw WaqarQuranError.queryError}
        defer {sqlite3_finalize(stmt)}
        let escaped=query.replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"%",with:"\\%").replacingOccurrences(of:"_",with:"\\_")
        let pattern="%\(escaped)%"
        _=pattern.withCString {sqlite3_bind_text(stmt,1,$0,-1,unsafeBitCast(-1,to:sqlite3_destructor_type.self))}
        sqlite3_bind_int(stmt,2,Int32(max(1,min(limit,100))))
        var result:[WaqarVerse]=[]
        while true {
            let code=sqlite3_step(stmt)
            if code==SQLITE_DONE{break}
            guard code==SQLITE_ROW,let a=sqlite3_column_text(stmt,4),let b=sqlite3_column_text(stmt,5) else {throw WaqarQuranError.queryError}
            result.append(WaqarVerse(surah:Int(sqlite3_column_int(stmt,0)),ayah:Int(sqlite3_column_int(stmt,1)),page:Int(sqlite3_column_int(stmt,2)),juz:Int(sqlite3_column_int(stmt,3)),uthmaniText:String(cString:a),imlaeiText:String(cString:b)))
        }
        return result
    }
    public static func normalizedSearch(_ text:String)->String {
        let stripped=text.decomposedStringWithCompatibilityMapping.unicodeScalars.filter{!CharacterSet.nonBaseCharacters.contains($0) && $0.value != 0x640 && ![0x200E, 0x200F, 0x061C].contains($0.value) && !(0x6D6...0x6ED).contains(Int($0.value))}
        let intermediate=String(String.UnicodeScalarView(stripped))
        let mapping:[Character:Character]=["أ":"ا","إ":"ا","آ":"ا","ٱ":"ا","ى":"ي","ؤ":"و","ئ":"ي"]
        return intermediate.map{mapping[$0] ?? $0}.reduce(into:""){$0.append($1)}.split(whereSeparator:{$0.isWhitespace}).joined(separator:" ")
    }
}
