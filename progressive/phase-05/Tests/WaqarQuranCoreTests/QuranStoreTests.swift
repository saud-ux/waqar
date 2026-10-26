import XCTest
import Foundation
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif
@testable import WaqarQuranCore

final class QuranStoreTests: XCTestCase {
    private func fixture() throws -> URL {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".sqlite")
        var handle:OpaquePointer?
        guard sqlite3_open(url.path,&handle)==SQLITE_OK else{throw WaqarQuranError.cannotOpenDatabase}
        defer{sqlite3_close(handle)}
        let sql="""
        CREATE TABLE provenance(key TEXT PRIMARY KEY,value TEXT);
        INSERT INTO provenance VALUES('state','TEST_FIXTURE_NEVER_PUBLISH');
        CREATE TABLE verse(sura INTEGER,aya INTEGER,sura_name_ar TEXT,page INTEGER,juz INTEGER,line_start INTEGER,line_end INTEGER,uthmani TEXT,imlaei TEXT,normalized_search TEXT,PRIMARY KEY(sura,aya));
        INSERT INTO verse VALUES(1,1,'اختبار',1,1,1,1,'نَصٌّ اِخْتِبَارِيٌّ','نص اختباري','نص اختباري');
        INSERT INTO verse VALUES(1,2,'اختبار',1,1,2,2,'مِثَالٌ','مثال','مثال');
        """
        guard sqlite3_exec(handle,sql,nil,nil,nil)==SQLITE_OK else{throw WaqarQuranError.queryError}
        return url
    }
    func testPublicationGateBlocksFixture() throws {
        let url=try fixture();defer{try? FileManager.default.removeItem(at:url)}
        XCTAssertThrowsError(try WaqarQuranStore(url:url)){ XCTAssertEqual($0 as? WaqarQuranError,.notApprovedForPublication) }
    }
    func testVerseReadPreservesTextExactly() throws {
        let url=try fixture();defer{try? FileManager.default.removeItem(at:url)}
        let store=try WaqarQuranStore(url:url,requirePublicationApproval:false)
        XCTAssertEqual(try store.verse(surah:1,ayah:1)?.uthmaniText,"نَصٌّ اِخْتِبَارِيٌّ")
        XCTAssertNil(try store.verse(surah:2,ayah:1))
    }
    func testSurahIndexAndJuzStartsComeFromTheData() throws {
        let url=try fixture();defer{try? FileManager.default.removeItem(at:url)}
        let store=try WaqarQuranStore(url:url,requirePublicationApproval:false)
        XCTAssertEqual(try store.surahIndex(), [WaqarSurahInfo(number:1,nameArabic:"اختبار",firstPage:1,ayahCount:2)])
        XCTAssertEqual(try store.juzStarts(), [WaqarJuzStart(juz:1,page:1,surah:1,ayah:1)])
    }
    func testSearchNormalizationIgnoresBidiMarksOnly() {
        XCTAssertEqual(WaqarQuranStore.normalizedSearch("رب\u{200E} العالمين"), "رب العالمين")
        XCTAssertEqual(WaqarQuranStore.normalizedSearch("الْحَمْدُ"), "الحمد")
    }
    func testPageAndSurah() throws {
        let url=try fixture();defer{try? FileManager.default.removeItem(at:url)}
        let store=try WaqarQuranStore(url:url,requirePublicationApproval:false)
        XCTAssertEqual(try store.page(1).count,2)
        XCTAssertEqual(try store.surah(1).count,2)
        XCTAssertEqual(try store.page(605).count,0)
    }
    func testNormalizedSearchDoesNotAlterVerse() throws {
        let url=try fixture();defer{try? FileManager.default.removeItem(at:url)}
        let store=try WaqarQuranStore(url:url,requirePublicationApproval:false)
        XCTAssertEqual(try store.search("نَصّ اختباري").count,1)
        XCTAssertEqual(try store.search("غير موجود").count,0)
        XCTAssertEqual(WaqarQuranStore.normalizedSearch("إِلَى"),"الي")
    }
    func testForgedApprovedFixtureIsStillRejectedAsIncomplete() throws {
        let url=try fixture();defer{try? FileManager.default.removeItem(at:url)}
        var handle:OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path,&handle),SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(handle,"UPDATE provenance SET value='VERIFIED_IMPORT_RIGHTS_REVIEWED' WHERE key='state';",nil,nil,nil),SQLITE_OK)
        sqlite3_close(handle)
        XCTAssertThrowsError(try WaqarQuranStore(url:url)){XCTAssertEqual($0 as? WaqarQuranError,.incompatibleSchema)}
    }
    func testInvalidDatabaseThrows() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        XCTAssertThrowsError(try WaqarQuranStore(url:url))
    }
}
