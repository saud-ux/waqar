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
    // SYNTHETIC track and grant used only to exercise the state machine. They are not real
    // recordings and not a real permission; the app's grant registry is empty.
    private let track = WaqarAudioTrack(reciterKey: "yasser_aldossary", mushafID: 92, surahNumber: 1,
                                        exactURL: URL(string: "https://server.mp3quran.net/synthetic-test/001.mp3")!)
    private func grant(for track: WaqarAudioTrack, scopes: Set<AudioRightsScope> = [.streaming]) -> VerifiedAudioGrant {
        VerifiedAudioGrant(trackID: track.id, exactSourceURL: track.exactURL.absoluteString,
                           grantEvidenceURL: "https://example.org/synthetic-test-evidence", reviewedBy: "SYNTHETIC TEST",
                           reviewedAt: Date(timeIntervalSince1970: 0), expiresAt: nil, scopes: scopes,
                           approvedForRelease: true)
    }

    func testProductionRegistryHasNoGrantsSoNothingPlays() {
        XCTAssertTrue(WaqarAudioGrantRegistry.grants.isEmpty)
        let transport = FakeTransport()
        let player = WaqarRecitationPlayer(transport: transport, grantProvider: WaqarAudioGrantRegistry.grant)
        player.play(track)
        XCTAssertEqual(player.state, .unavailable("بانتظار إذن البث المكتوب من المصدر"))
        XCTAssertTrue(transport.calls.isEmpty, "the transport is never touched without a grant")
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
