import XCTest
import Foundation
@testable import WaqarAudioPlaybackCore

final class WaqarAudioPlaybackCoreTests: XCTestCase {
    let fixed=Date(timeIntervalSince1970:1_800_000_000)
    func track(_ num: Int=18, url:String="https://server11.mp3quran.net/hazza/018.mp3") -> WaqarAudioTrack {
        WaqarAudioTrack(reciterKey:"badr_alturki",mushafID:231,surahNumber:num,exactURL:URL(string:url)!)
    }
    func grant(_ track:WaqarAudioTrack, scopes:Set<AudioRightsScope>=[.streaming,.offlineDownload],
               expiresAt:Date?=nil,approved:Bool=true,evidence:String="https://www.mp3quran.net/eng/contact-us") -> VerifiedAudioGrant {
        VerifiedAudioGrant(trackID:track.id,exactSourceURL:track.exactURL.absoluteString,
          grantEvidenceURL:evidence,reviewedBy:"Manual review (test only)",reviewedAt:fixed.addingTimeInterval(-120),
          expiresAt:expiresAt,scopes:scopes,approvedForRelease:approved)
    }
    func fixture(_ valid:Bool=true,size:Int=512) throws -> URL {
        let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".mp3")
        var d=Data(valid ? [0x49,0x44,0x33,0x04,0x00,0x00,0x00,0x00] : [0x3C,0x68,0x74,0x6D,0x6C,0x3E])
        d.append(Data(repeating:0,count:max(0,size-d.count)))
        try d.write(to:temp)
        return temp
    }
    func root() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("waqar-phase6-tests-"+UUID().uuidString) }
    struct MockClient: WaqarAudioDownloading {
        let value: DownloadedTransportFile
        func download(_ url:URL) async throws -> DownloadedTransportFile {value}
    }
    struct GeneratedClient: WaqarAudioDownloading {
        func download(_ url:URL) async throws -> DownloadedTransportFile {
            let file=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".mp3")
            var bytes=Data([0x49,0x44,0x33,0x04,0,0,0,0])
            bytes.append(Data(repeating:0,count:692))
            try bytes.write(to:file)
            return DownloadedTransportFile(temporaryURL:file,finalURL:url,status:200,mimeType:"audio/mpeg")
        }
    }
    func library(_ url:URL,client:any WaqarAudioDownloading,quota:Int64=2_000) throws -> WaqarOfflineAudioLibrary {
        try WaqarOfflineAudioLibrary(root:url,downloader:client,maxTrackBytes:1_000,maxTotalBytes:quota)
    }
    func mock(_ track:WaqarAudioTrack,_ file:URL,status:Int=200,mime:String?="audio/mpeg",finalURL:URL?=nil) -> MockClient {
        MockClient(value:DownloadedTransportFile(temporaryURL:file,finalURL:finalURL ?? track.exactURL,status:status,mimeType:mime))
    }
    func assertAudioError(_ expected:WaqarAudioError,_ block:() throws -> Void,file:StaticString=#filePath,line:UInt=#line) {
        XCTAssertThrowsError(try block(),file:file,line:line) {error in XCTAssertEqual(error as? WaqarAudioError,expected,file:file,line:line)}
    }
    func testRejectsNoGrant() {
        assertAudioError(.unreviewedRights) {try WaqarAudioAuthorization.validate(track(),grant:nil,scope:.streaming,now:fixed)}
    }
    func testRejectsNotApproved() {
        let t=track();assertAudioError(.unreviewedRights) {try WaqarAudioAuthorization.validate(t,grant:grant(t,approved:false),scope:.streaming,now:fixed)}
    }
    func testRejectsMissingDownloadScope() {
        let t=track();assertAudioError(.missingScope) {try WaqarAudioAuthorization.validate(t,grant:grant(t,scopes:[.streaming]),scope:.offlineDownload,now:fixed)}
    }
    func testRejectsExpiredGrant() {
        let t=track();assertAudioError(.expiredLicense) {try WaqarAudioAuthorization.validate(t,grant:grant(t,expiresAt:fixed),scope:.streaming,now:fixed)}
    }
    func testRejectsWrongURLLicense() {
        let t=track();let t2=track(18,url:"https://server11.mp3quran.net/other/018.mp3")
        assertAudioError(.mismatchedLicense) {try WaqarAudioAuthorization.validate(t2,grant:grant(t),scope:.streaming,now:fixed)}
    }
    func testRejectsUnsafeHost() {
        let t=track(18,url:"https://server11.mp3quran.net.attacker.com/hazza/018.mp3")
        assertAudioError(.insecureURL) {try WaqarAudioAuthorization.validate(t,grant:grant(t),scope:.streaming,now:fixed)}
    }
    func testRejectsInsecureScheme() {
        let t=track(18,url:"http://server11.mp3quran.net/hazza/018.mp3")
        assertAudioError(.insecureURL) {try WaqarAudioAuthorization.validate(t,grant:grant(t),scope:.streaming,now:fixed)}
    }
    func testRejectsInvalidSurah() {
        let t=track(115);assertAudioError(.unsupportedTrack) {try WaqarAudioAuthorization.validate(t,grant:grant(t),scope:.streaming,now:fixed)}
    }
    func testRejectsUnsupportedReciter() {
        let t=WaqarAudioTrack(reciterKey:"fake_reciter",mushafID:231,surahNumber:18,exactURL:track().exactURL)
        assertAudioError(.unsupportedTrack) {try WaqarAudioAuthorization.validate(t,grant:grant(t),scope:.streaming,now:fixed)}
    }
    /// D243: a reciter added from the control panel ("r-…") plays from an mp3quran address like the others.
    func testPanelReciterKeyPassesOnlyWithASafeAddress() throws {
        XCTAssertTrue(WaqarAudioAuthorization.isPanelReciterKey("r-new-reciter"))
        XCTAssertFalse(WaqarAudioAuthorization.isPanelReciterKey("r-"))
        XCTAssertFalse(WaqarAudioAuthorization.isPanelReciterKey("fake_reciter"))
        let t=WaqarAudioTrack(reciterKey:"r-new-reciter",mushafID:1,surahNumber:18,exactURL:track().exactURL)
        XCTAssertNoThrow(try WaqarAudioAuthorization.validate(t,grant:grant(t),scope:.streaming,now:fixed))
        let bad=WaqarAudioTrack(reciterKey:"r-new-reciter",mushafID:1,surahNumber:18,exactURL:URL(string:"https://example.com/018.mp3")!)
        assertAudioError(.insecureURL) {try WaqarAudioAuthorization.validate(bad,grant:grant(bad),scope:.streaming,now:fixed)}
    }
    func testRejectsBadEvidenceURL() {
        let t=track();assertAudioError(.unreviewedRights) {try WaqarAudioAuthorization.validate(t,grant:grant(t,evidence:"http://foo.org"),scope:.streaming,now:fixed)}
    }
    func testValidStreaming() throws {
        let t=track();XCTAssertNoThrow(try WaqarAudioAuthorization.validate(t,grant:grant(t,scopes:[.streaming]),scope:.streaming,now:fixed))
    }
    func testValidDownloadToOfflineThenReopen() async throws {
        let t=track();let dir=root();let audio=try fixture();defer{try? FileManager.default.removeItem(at:dir)}
        let store=try library(dir,client:mock(t,audio))
        let record=try await store.download(track:t,grant:grant(t),now:fixed)
        XCTAssertEqual(record.storedBytes,512)
        let saved=await store.savedRecordings();XCTAssertEqual(saved.count,1)
        let bytes=await store.storageUsageBytes();XCTAssertEqual(bytes,512)
        let cached=try await store.localPlaybackURL(track:t,grant:grant(t),now:fixed)
        XCTAssertNotNil(cached)
        let reopened=try library(dir,client:mock(t,try fixture()))
        let playbackURL=try await reopened.localPlaybackURL(track:t,grant:grant(t),now:fixed)
        XCTAssertNotNil(playbackURL)
    }
    func testRejectsBadMIME() async throws {
        let t=track();let dir=root();defer{try? FileManager.default.removeItem(at:dir)}
        let store=try library(dir,client:mock(t,try fixture(),mime:"text/html"))
        do { _=try await store.download(track:t,grant:grant(t),now:fixed);XCTFail("accepted MIME") }
        catch {XCTAssertEqual(error as? WaqarAudioError,.badContentType)}
    }
    func testRejectsHTMLInsteadOfMP3() async throws {
        let t=track();let dir=root();defer{try? FileManager.default.removeItem(at:dir)}
        let store=try library(dir,client:mock(t,try fixture(false)))
        do {_=try await store.download(track:t,grant:grant(t),now:fixed);XCTFail("accepted HTML")}
        catch {XCTAssertEqual(error as? WaqarAudioError,.invalidAudio)}
    }
    func testRejectsRedirect() async throws {
        let t=track();let dir=root();defer{try? FileManager.default.removeItem(at:dir)}
        let store=try library(dir,client:mock(t,try fixture(),finalURL:URL(string:"https://malicious.example/track.mp3")!))
        do {_=try await store.download(track:t,grant:grant(t),now:fixed);XCTFail("accepted redirect")}
        catch {XCTAssertEqual(error as? WaqarAudioError,.unexpectedRedirect)}
    }
    func testRejectsBadHTTP() async throws {
        let t=track();let dir=root();defer{try? FileManager.default.removeItem(at:dir)}
        let store=try library(dir,client:mock(t,try fixture(),status:404))
        do {_=try await store.download(track:t,grant:grant(t),now:fixed);XCTFail("accepted 404")}
        catch {XCTAssertEqual(error as? WaqarAudioError,.badHTTP(404))}
    }
    func testDownloadCannotBypassRights() async throws {
        let t=track();let dir=root();defer{try? FileManager.default.removeItem(at:dir)}
        let store=try library(dir,client:mock(t,try fixture()))
        do {_=try await store.download(track:t,grant:nil,now:fixed);XCTFail("rights gate bypass")}
        catch {XCTAssertEqual(error as? WaqarAudioError,.unreviewedRights)}
    }
    func testQuotaExceeded() async throws {
        let t1=track();let t2=track(19,url:"https://server11.mp3quran.net/hazza/019.mp3")
        let dir=root();defer{try? FileManager.default.removeItem(at:dir)}
        let store=try library(dir,client:GeneratedClient(),quota:1100)
        _=try await store.download(track:t1,grant:grant(t1),now:fixed)
        do {_=try await store.download(track:t2,grant:grant(t2),now:fixed);XCTFail("exceeded quota")}
        catch {XCTAssertEqual(error as? WaqarAudioError,.storageQuotaExceeded)}
        let list=await store.savedRecordings();XCTAssertEqual(list.count,1)
    }
    func testDeletionPersists() async throws {
        let t=track();let dir=root();defer{try? FileManager.default.removeItem(at:dir)}
        let store=try library(dir,client:mock(t,try fixture()))
        _=try await store.download(track:t,grant:grant(t),now:fixed)
        try await store.delete(trackID:t.id)
        let reloaded=try library(dir,client:mock(t,try fixture()))
        let list=await reloaded.savedRecordings();XCTAssertTrue(list.isEmpty)
    }
    func testCorruptManifestRejected() throws {
        let dir=root();try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        try Data("broken json".utf8).write(to:dir.appendingPathComponent("waqar_audio_manifest.json"))
        defer{try? FileManager.default.removeItem(at:dir)}
        XCTAssertThrowsError(try library(dir,client:mock(track(),try fixture()))) {
            XCTAssertEqual($0 as? WaqarAudioError,.invalidManifest)
        }
    }
    func testOfflineFileRevokedWhenRightsExpire() async throws {
        let t=track();let dir=root();defer{try? FileManager.default.removeItem(at:dir)}
        let store=try library(dir,client:mock(t,try fixture()))
        _=try await store.download(track:t,grant:grant(t),now:fixed)
        do {_=try await store.localPlaybackURL(track:t,grant:grant(t,expiresAt:fixed.addingTimeInterval(1)),now:fixed.addingTimeInterval(2));XCTFail("expired playable")}
        catch {XCTAssertEqual(error as? WaqarAudioError,.expiredLicense)}
    }
    func testIdempotentDownloadFromCache() async throws {
        let t=track();let dir=root();defer{try? FileManager.default.removeItem(at:dir)}
        let store=try library(dir,client:mock(t,try fixture()))
        let r1=try await store.download(track:t,grant:grant(t),now:fixed)
        let r2=try await store.download(track:t,grant:grant(t),now:fixed)
        XCTAssertEqual(r1,r2)
        let list=await store.savedRecordings();XCTAssertEqual(list.count,1)
    }
}
