import Foundation
import XCTest
@testable import WaqarAudioPlaybackCore

enum TestFault: Error { case network }

final class DownloadRecorder: WaqarAudioDownloading, @unchecked Sendable {
    let transport: DownloadedTransportFile?
    let failure: Error?
    init(_ transport: DownloadedTransportFile) { self.transport=transport; self.failure=nil }
    init(error: Error) {self.transport=nil;self.failure=error}
    func download(_ url: URL) async throws -> DownloadedTransportFile {
        if let failure {throw failure}
        let t=transport!
        let copy=t.temporaryURL.deletingLastPathComponent().appendingPathComponent("copy-"+UUID().uuidString)
        try FileManager.default.copyItem(at:t.temporaryURL,to:copy)
        return DownloadedTransportFile(temporaryURL:copy,finalURL:t.finalURL,status:t.status,mimeType:t.mimeType)
    }
}

final class AudioPlaybackCoreTests: XCTestCase {
    let sampleURL=URL(string:"https://server11.mp3quran.net/sample/001.mp3")!
    var track: WaqarAudioTrack { WaqarAudioTrack(reciterKey:"badr_alturki",mushafID:100,surahNumber:1,exactURL:sampleURL) }
    var grant: VerifiedAudioGrant {
        VerifiedAudioGrant(trackID:track.id, exactSourceURL:sampleURL.absoluteString,
                           grantEvidenceURL:"https://mp3quran.net/eng/contact-us",reviewedBy:"Test reviewer",
                           reviewedAt:Date(timeIntervalSince1970:100), expiresAt:nil,
                           scopes:[.streaming,.offlineDownload],approvedForRelease:true)
    }
    let testNow=Date(timeIntervalSince1970:200)
    func validate(_ grant:VerifiedAudioGrant?,scope: AudioRightsScope = .offlineDownload) throws {
        try WaqarAudioAuthorization.validate(track,grant:grant,scope:scope,now:testNow)
    }
    func testUserApprovedRecitersExactly() {
        XCTAssertEqual(WaqarAudioAuthorization.approvedReciterKeys.count,6)
        XCTAssertTrue(WaqarAudioAuthorization.approvedReciterKeys.contains("ali_jaber"), "D175")
        XCTAssertTrue(WaqarAudioAuthorization.approvedReciterKeys.contains("muhammad_alminshawi"), "D132")
        XCTAssertFalse(WaqarAudioAuthorization.approvedReciterKeys.contains("omar_bin_diya"), "removed in D132")
        XCTAssertTrue(WaqarAudioAuthorization.approvedReciterKeys.contains("badr_alturki"), "D207")
        XCTAssertFalse(WaqarAudioAuthorization.approvedReciterKeys.contains("hazza_albalushi"), "replaced in D207")
    }
    func testURLMustBeHTTPSCorrectDomainNoQuery() {
        XCTAssertTrue(WaqarAudioAuthorization.validURL(sampleURL))
        for raw in ["http://server11.mp3quran.net/a.mp3","https://mp3quran.net.attacker.io/a.mp3",
                    "https://example.com/a.mp3","https://mp3quran.net/a.mp3?u=secret",
                    "https://a:password@mp3quran.net/a.mp3", "https://mp3quran.net:444/a.mp3"] {
            XCTAssertFalse(WaqarAudioAuthorization.validURL(URL(string:raw)!))
        }
    }
    func testFailsClosedWithoutGrant() {
        XCTAssertThrowsError(try validate(nil)) { XCTAssertEqual($0 as? WaqarAudioError,.unreviewedRights) }
    }
    func testPendingGrantNotAccepted() {
        let g=VerifiedAudioGrant(trackID:track.id,exactSourceURL:sampleURL.absoluteString,
          grantEvidenceURL:"https://mp3quran.net/eng/contact-us",reviewedBy:"Test reviewer",
          reviewedAt:testNow,expiresAt:nil,scopes:[.offlineDownload],approvedForRelease:false)
        XCTAssertThrowsError(try validate(g))
    }
    func testRequiresIndividualPermissionPerScope() {
        let g=VerifiedAudioGrant(trackID:track.id,exactSourceURL:sampleURL.absoluteString,
          grantEvidenceURL:"https://mp3quran.net/eng/contact-us",reviewedBy:"Test reviewer",
          reviewedAt:testNow,expiresAt:nil,scopes:[.streaming],approvedForRelease:true)
        XCTAssertNoThrow(try validate(g,scope:.streaming))
        XCTAssertThrowsError(try validate(g)) {XCTAssertEqual($0 as? WaqarAudioError,.missingScope)}
    }
    func testExpiresFailClosed() {
        let g=VerifiedAudioGrant(trackID:track.id,exactSourceURL:sampleURL.absoluteString,
          grantEvidenceURL:"https://mp3quran.net/eng/contact-us",reviewedBy:"Test reviewer",
          reviewedAt:Date(timeIntervalSince1970:100),expiresAt:Date(timeIntervalSince1970:150),
          scopes:[.streaming,.offlineDownload],approvedForRelease:true)
        XCTAssertThrowsError(try validate(g)) {XCTAssertEqual($0 as? WaqarAudioError,.expiredLicense)}
    }
    func testGrantNotTransferableToDifferentTrack() {
        let g=VerifiedAudioGrant(trackID:"some-other-track",exactSourceURL:sampleURL.absoluteString,
          grantEvidenceURL:"https://mp3quran.net/eng/contact-us",reviewedBy:"Test reviewer",
          reviewedAt:Date(timeIntervalSince1970:100),expiresAt:nil,
          scopes:[.streaming,.offlineDownload],approvedForRelease:true)
        XCTAssertThrowsError(try validate(g)) {XCTAssertEqual($0 as? WaqarAudioError,.mismatchedLicense)}
    }
    func testOnlyValidTrack() {
        let bad=WaqarAudioTrack(reciterKey:"stranger",mushafID:1,surahNumber:1,exactURL:sampleURL)
        XCTAssertThrowsError(try WaqarAudioAuthorization.validate(bad,grant:grant,scope:.streaming,now:testNow))
        let badSurah=WaqarAudioTrack(reciterKey:"badr_alturki",mushafID:100,surahNumber:115,exactURL:sampleURL)
        XCTAssertThrowsError(try WaqarAudioAuthorization.validate(badSurah,grant:grant,scope:.streaming,now:testNow))
    }
    func tempDir() throws -> URL {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("waqar-audio-tests-"+UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        addTeardownBlock {try? FileManager.default.removeItem(at:root)}
        return root
    }
    func mp3File(at root:URL,valid:Bool=true, count:Int=256) throws -> URL {
        let url=root.appendingPathComponent("download-"+UUID().uuidString)
        let start:[UInt8]=valid ? [0x49,0x44,0x33,0x03,0x00,0x00] : [0x3c,0x68,0x74,0x6d,0x6c,0x3e]
        try Data(start+Array(repeating:0x20,count:max(0,count-start.count))).write(to:url)
        return url
    }
    func mock(_ root:URL,valid:Bool=true,bytes:Int=256,status:Int=200,mime:String?="audio/mpeg",
              finalURL:URL?=nil) throws -> DownloadRecorder {
        let file=try mp3File(at:root,valid:valid,count:bytes)
        return DownloadRecorder(DownloadedTransportFile(temporaryURL:file,finalURL:finalURL ?? sampleURL,status:status,mimeType:mime))
    }
    func testSuccessfulDownloadAndOfflineFilePersistsAfterRestart() async throws {
        let dir=try tempDir();let transport=try mock(dir)
        let store=try WaqarOfflineAudioLibrary(root:dir,downloader:transport)
        let recording=try await store.download(track:track,grant:grant,now:testNow)
        XCTAssertEqual(recording.trackID,track.id)
        XCTAssertEqual(awaitValue: await store.storageUsageBytes(),256)
        let playable=try await store.localPlaybackURL(track:track,grant:grant,now:testNow)
        XCTAssertTrue(FileManager.default.fileExists(atPath:try XCTUnwrap(playable).path))
        let reopened=try WaqarOfflineAudioLibrary(root:dir,downloader:DownloadRecorder(error:TestFault.network))
        XCTAssertEqual(awaitValue: await reopened.storageUsageBytes(),256)
        let playback=try await reopened.localPlaybackURL(track:track,grant:grant,now:testNow)
        XCTAssertNotNil(playback)
    }
    func testRejectsHTTPStatusAndDoesNotSaveFile() async throws {
        let root=try tempDir();let store=try WaqarOfflineAudioLibrary(root:root,downloader:try mock(root,status:404))
        do { _=try await store.download(track:track,grant:grant,now:testNow); XCTFail("expected error") }
        catch {XCTAssertEqual(error as? WaqarAudioError,.badHTTP(404))}
        let records=await store.savedRecordings();XCTAssertTrue(records.isEmpty)
    }
    func testRejectsRedirect() async throws {
        let root=try tempDir()
        let store=try WaqarOfflineAudioLibrary(root:root,downloader:try mock(root,finalURL:URL(string:"https://other.example/audio.mp3")!))
        do { _=try await store.download(track:track,grant:grant,now:testNow); XCTFail("expected error") }
        catch {XCTAssertEqual(error as? WaqarAudioError,.unexpectedRedirect)}
    }
    func testRejectsNonAudioPayload() async throws {
        let root=try tempDir();let store=try WaqarOfflineAudioLibrary(root:root,downloader:try mock(root,valid:false))
        do { _=try await store.download(track:track,grant:grant,now:testNow); XCTFail("expected error") }
        catch {XCTAssertEqual(error as? WaqarAudioError,.invalidAudio)}
    }
    func testRejectsWrongMimeType() async throws {
        let root=try tempDir();let store=try WaqarOfflineAudioLibrary(root:root,downloader:try mock(root,mime:"text/html"))
        do { _=try await store.download(track:track,grant:grant,now:testNow); XCTFail("expected error") }
        catch {XCTAssertEqual(error as? WaqarAudioError,.badContentType)}
    }
    func testRejectsTooSmall() async throws {
        let root=try tempDir();let store=try WaqarOfflineAudioLibrary(root:root,downloader:try mock(root,bytes:100))
        do { _=try await store.download(track:track,grant:grant,now:testNow); XCTFail("expected error") }
        catch {XCTAssertEqual(error as? WaqarAudioError,.emptyOrOversizedFile)}
    }
    func testRejectsOversizedFile() async throws {
        let root=try tempDir();let store=try WaqarOfflineAudioLibrary(root:root,downloader:try mock(root,bytes:1024),maxTrackBytes:500,maxTotalBytes:1000)
        do { _=try await store.download(track:track,grant:grant,now:testNow); XCTFail("expected error") }
        catch {XCTAssertEqual(error as? WaqarAudioError,.emptyOrOversizedFile)}
    }
    func testInsufficientOverallStorageQuota() async throws {
        let root=try tempDir();let store=try WaqarOfflineAudioLibrary(root:root,downloader:try mock(root,bytes:256),maxTrackBytes:300,maxTotalBytes:300)
        _=try await store.download(track:track,grant:grant,now:testNow)
        let next=WaqarAudioTrack(reciterKey:track.reciterKey,mushafID:101,surahNumber:2,exactURL:sampleURL)
        let nextGrant=VerifiedAudioGrant(trackID:next.id,exactSourceURL:sampleURL.absoluteString,
          grantEvidenceURL:"https://mp3quran.net/eng/contact-us",reviewedBy:"Test reviewer",
          reviewedAt:Date(timeIntervalSince1970:100),expiresAt:nil,scopes:[.offlineDownload],approvedForRelease:true)
        do { _=try await store.download(track:next,grant:nextGrant,now:testNow); XCTFail("expected error") }
        catch {XCTAssertEqual(error as? WaqarAudioError,.storageQuotaExceeded)}
    }
    func testDeletionFreesStorageAndRemovesPlayback() async throws {
        let root=try tempDir();let store=try WaqarOfflineAudioLibrary(root:root,downloader:try mock(root))
        _=try await store.download(track:track,grant:grant,now:testNow)
        try await store.delete(trackID:track.id)
        XCTAssertEqual(awaitValue:await store.storageUsageBytes(),0)
        let playable=try await store.localPlaybackURL(track:track,grant:grant,now:testNow)
        XCTAssertNil(playable)
    }
    func testExistingDownloadDoesNotNeedNetworkAgain() async throws {
        let root=try tempDir();let store=try WaqarOfflineAudioLibrary(root:root,downloader:try mock(root))
        let first=try await store.download(track:track,grant:grant,now:testNow)
        let second=try await store.download(track:track,grant:grant,now:testNow)
        XCTAssertEqual(first,second)
    }
    func testMalformedManifestRejected() throws {
        let root=try tempDir()
        try Data("{invalid".utf8).write(to:root.appendingPathComponent("waqar_audio_manifest.json"))
        XCTAssertThrowsError(try WaqarOfflineAudioLibrary(root:root)) {
           XCTAssertEqual($0 as? WaqarAudioError,.invalidManifest)
        }
    }
    func testOfflinePlaybackMustStillHaveGrant() async throws {
        let root=try tempDir();let store=try WaqarOfflineAudioLibrary(root:root,downloader:try mock(root))
        _=try await store.download(track:track,grant:grant,now:testNow)
        do {_ = try await store.localPlaybackURL(track:track,grant:nil,now:testNow);XCTFail("should block")}
        catch {XCTAssertEqual(error as? WaqarAudioError,.unreviewedRights)}
    }
    func testNetworkFailureIsReturned() async throws {
        let root=try tempDir();let store=try WaqarOfflineAudioLibrary(root:root,downloader:DownloadRecorder(error:TestFault.network))
        do { _=try await store.download(track:track,grant:grant,now:testNow); XCTFail("should block") }
        catch {XCTAssertTrue(error is TestFault)}
    }
}

// Avoid XCTest concurrency autoclosure restriction on actor-isolated methods.
private func XCTAssertEqual(awaitValue actual: Int64, _ expected:Int64, file:StaticString=#filePath,line:UInt=#line) {
   XCTAssertEqual(actual,expected,file:file,line:line)
}
