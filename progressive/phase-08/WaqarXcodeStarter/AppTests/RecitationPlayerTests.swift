import XCTest
import WaqarAudioPlaybackCore

/// Records transport calls; emits events on demand. No network, no real audio.
@MainActor
private final class FakeTransport: WaqarAudioTransport {
    var onEvent: ((WaqarTransportEvent) -> Void)?
    var calls: [String] = []
    func load(_ url: URL) { calls.append("load:\(url.lastPathComponent)") }
    func play() { calls.append("play") }
    func pause() { calls.append("pause") }
    func stop() { calls.append("stop") }
    func seek(to seconds: Double) { calls.append("seek:\(Int(seconds))") }
    func emit(_ event: WaqarTransportEvent) { onEvent?(event) }
}

@MainActor
final class RecitationPlayerTests: XCTestCase {
    // SYNTHETIC track and grant used only to exercise the state machine. The track is not a verified
    // recording, so the production registry (D28) has no grant for it.
    private let track = WaqarAudioTrack(reciterKey: "yasser_aldossary", mushafID: 92, surahNumber: 1,
                                        exactURL: URL(string: "https://server.mp3quran.net/synthetic-test/001.mp3")!)
    private func grant(for track: WaqarAudioTrack, scopes: Set<AudioRightsScope> = [.streaming]) -> VerifiedAudioGrant {
        VerifiedAudioGrant(trackID: track.id, exactSourceURL: track.exactURL.absoluteString,
                           grantEvidenceURL: "https://example.org/synthetic-test-evidence", reviewedBy: "SYNTHETIC TEST",
                           reviewedAt: Date(timeIntervalSince1970: 0), expiresAt: nil, scopes: scopes,
                           approvedForRelease: true)
    }

    func testUnverifiedTrackHasNoGrantSoNothingPlays() {
        let transport = FakeTransport()
        let player = WaqarRecitationPlayer(transport: transport, grantProvider: WaqarAudioGrantRegistry.grant)
        player.play(track)
        XCTAssertEqual(player.state, .unavailable("بانتظار إذن البث المكتوب من المصدر"))
        XCTAssertTrue(transport.calls.isEmpty, "the transport is never touched without a grant")
    }

    /// D28: one stream + download grant per verified MP3Quran track, and nothing else.
    func testProductionRegistryGrantsOnlyTheVerifiedTracks() throws {
        let grants = WaqarAudioGrantRegistry.grants
        XCTAssertEqual(grants.count, 684, "six reciters × 114 verified surahs (D132 المنشاوي, D175 علي جابر, D207 بدر التركي)")
        for grant in grants {
            XCTAssertEqual(grant.scopes, [.streaming, .offlineDownload])
            XCTAssertEqual(grant.grantEvidenceURL, "https://www.mp3quran.net/ar/privacy")
            XCTAssertTrue(grant.exactSourceURL.hasPrefix("https://cdn.mp3quran.net/audio/"))
        }
        XCTAssertNil(WaqarAudioGrantRegistry.track(reciterKey: "badr_alturki", surah: 115), "no surah past 114")
        XCTAssertNil(WaqarAudioGrantRegistry.track(reciterKey: "hazza_albalushi", surah: 1), "removed in D207")
        let badr = try XCTUnwrap(WaqarAudioGrantRegistry.track(reciterKey: "badr_alturki", surah: 2))
        XCTAssertEqual(badr.exactURL.absoluteString, "https://cdn.mp3quran.net/audio/badr-turki/r1/002.mp3")
        XCTAssertEqual(badr.mushafID, 254, "Hafs murattal (D207)")
        XCTAssertNil(WaqarAudioGrantRegistry.track(reciterKey: "omar_bin_diya", surah: 1), "removed in D132")
        let minshawi = try XCTUnwrap(WaqarAudioGrantRegistry.track(reciterKey: "muhammad_alminshawi", surah: 1))
        XCTAssertEqual(minshawi.exactURL.absoluteString, "https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/001.mp3")
        XCTAssertEqual(minshawi.mushafID, 112, "Hafs murattal")
        let jaber = try XCTUnwrap(WaqarAudioGrantRegistry.track(reciterKey: "ali_jaber", surah: 114))
        XCTAssertEqual(jaber.exactURL.absoluteString, "https://cdn.mp3quran.net/audio/ali-jaber/r1/114.mp3")
        XCTAssertEqual(jaber.mushafID, 76, "Hafs murattal (D175)")
        // Every verified reciter must pass the playback authorization (build 21.1 blocked المنشاوي
        // because the package still listed عمر بن ضياء's key).
        for key in Set(WaqarAudioGrantRegistry.verified?.tracks.map(\.reciter) ?? []) {
            let surah = try XCTUnwrap(WaqarAudioGrantRegistry.verified?.tracks.first { $0.reciter == key }?.surah)
            let track = try XCTUnwrap(WaqarAudioGrantRegistry.track(reciterKey: key, surah: surah))
            XCTAssertNoThrow(try WaqarAudioAuthorization.validate(track, grant: WaqarAudioGrantRegistry.grant(for: track),
                                                                 scope: .streaming), "\(key) streams")
        }
        let fatiha = try XCTUnwrap(WaqarAudioGrantRegistry.track(reciterKey: "yasser_aldossary", surah: 1))
        XCTAssertEqual(fatiha.exactURL.absoluteString, "https://cdn.mp3quran.net/audio/yasser-dosari/r1/001.mp3")
        let transport = FakeTransport()
        let player = WaqarRecitationPlayer(transport: transport, grantProvider: WaqarAudioGrantRegistry.grant)
        player.play(fatiha)
        XCTAssertEqual(transport.calls, ["stop", "load:001.mp3", "play"])
    }

    func testDownloadOnlyGrantDoesNotAllowStreaming() {
        let transport = FakeTransport()
        let player = WaqarRecitationPlayer(transport: transport) { [self] t in grant(for: t, scopes: [.offlineDownload]) }
        player.play(track)
        XCTAssertEqual(player.state, .unavailable("بانتظار إذن البث المكتوب من المصدر"))
        XCTAssertTrue(transport.calls.isEmpty)
    }

    func testInsecureURLIsRejected() {
        let insecure = WaqarAudioTrack(reciterKey: "yasser_aldossary", mushafID: 92, surahNumber: 1,
                                       exactURL: URL(string: "http://server.mp3quran.net/synthetic-test/001.mp3")!)
        let transport = FakeTransport()
        let player = WaqarRecitationPlayer(transport: transport) { [self] t in grant(for: t) }
        player.play(insecure)
        XCTAssertEqual(player.state, .unavailable("رابط التسجيل غير موثوق"))
        XCTAssertTrue(transport.calls.isEmpty)
    }

    func testAuthorizedLifecyclePlayPauseResumeSeekFinishStop() {
        let transport = FakeTransport()
        let player = WaqarRecitationPlayer(transport: transport) { [self] t in grant(for: t) }
        player.play(track)
        XCTAssertEqual(player.state, .loading)
        transport.emit(.ready(duration: 120))
        transport.emit(.buffering)
        XCTAssertEqual(player.state, .buffering)
        transport.emit(.playing)
        XCTAssertEqual(player.state, .playing)
        player.pause()
        XCTAssertEqual(player.state, .paused)
        player.resume()
        transport.emit(.playing)
        XCTAssertEqual(player.state, .playing)
        player.seek(to: 500)
        XCTAssertEqual(player.position, 120, "seek is clamped to the duration")
        transport.emit(.finished)
        XCTAssertEqual(player.state, .finished)
        player.stop()
        XCTAssertEqual(player.state, .idle)
        XCTAssertNil(player.currentTrackID)
        XCTAssertEqual(transport.calls, ["stop", "load:001.mp3", "play", "pause", "play", "seek:120", "stop"])
    }

    func testSwitchingTrackCancelsThePreviousOneAndFailureCanRetry() {
        let other = WaqarAudioTrack(reciterKey: "yasser_aldossary", mushafID: 92, surahNumber: 2,
                                    exactURL: URL(string: "https://server.mp3quran.net/synthetic-test/002.mp3")!)
        let transport = FakeTransport()
        let player = WaqarRecitationPlayer(transport: transport) { [self] t in grant(for: t) }
        player.play(track)
        player.play(other)
        XCTAssertEqual(player.currentTrackID, other.id)
        XCTAssertEqual(transport.calls.filter { $0 == "stop" }.count, 2, "previous recording stopped before the next loads")
        transport.emit(.failed("network"))
        XCTAssertEqual(player.state, .failed("network"))
        player.retry()
        XCTAssertEqual(player.state, .loading)
        XCTAssertEqual(transport.calls.last, "play")
    }
}
