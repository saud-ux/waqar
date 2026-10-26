import Foundation
import AVFoundation
import WaqarAudioPlaybackCore

/// Recorded, evidence-backed audio grants. EMPTY by owner decision (2026-10-26): MP3Quran publishes a
/// developer API but no written license for third-party streaming, downloading or bundling.
/// Adding a grant requires the publisher's written permission (see docs/content/CONTENT_SOURCES_REPORT.md).
enum WaqarAudioGrantRegistry {
    static let grants: [VerifiedAudioGrant] = []
    static func grant(for track: WaqarAudioTrack) -> VerifiedAudioGrant? {
        grants.first { $0.trackID == track.id }
    }
}

/// Events reported by the audio transport (AVPlayer in the app, a fake in tests).
enum WaqarTransportEvent: Equatable {
    case ready(duration: Double)
    case buffering
    case playing
    case progressed(Double)
    case finished
    case failed(String)
}

@MainActor
protocol WaqarAudioTransport: AnyObject {
    var onEvent: ((WaqarTransportEvent) -> Void)? { get set }
    func load(_ url: URL)
    func play()
    func pause()
    func stop()
    func seek(to seconds: Double)
}

/// Observable playback state for SwiftUI. Playback starts ONLY after
/// `WaqarAudioAuthorization.validate` accepts an evidence-backed grant for the exact track and
/// scope; otherwise the state is `.unavailable` and the transport is never touched.
@MainActor
final class WaqarRecitationPlayer: ObservableObject {
    enum State: Equatable {
        case idle
        case unavailable(String)
        case loading
        case buffering
        case playing
        case paused
        case finished
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var currentTrackID: String?
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0

    private let transport: WaqarAudioTransport
    private let grantProvider: (WaqarAudioTrack) -> VerifiedAudioGrant?
    private var currentTrack: WaqarAudioTrack?

    init(transport: WaqarAudioTransport, grantProvider: @escaping (WaqarAudioTrack) -> VerifiedAudioGrant?) {
        self.transport = transport
        self.grantProvider = grantProvider
        transport.onEvent = { [weak self] event in self?.handle(event) }
    }

    /// Arabic reason shown when a track may not be streamed.
    static func reason(for error: Error) -> String {
        switch error as? WaqarAudioError {
        case .unreviewedRights?, .missingScope?, .mismatchedLicense?: return "بانتظار إذن البث المكتوب من المصدر"
        case .expiredLicense?: return "انتهت صلاحية إذن البث"
        case .insecureURL?: return "رابط التسجيل غير موثوق"
        case .unsupportedTrack?: return "تسجيل غير مدعوم"
        default: return "التشغيل غير متاح"
        }
    }

    /// Why a track cannot stream right now, or nil when it is authorized.
    func blockingReason(for track: WaqarAudioTrack, now: Date = Date()) -> String? {
        do {
            try WaqarAudioAuthorization.validate(track, grant: grantProvider(track), scope: .streaming, now: now)
            return nil
        } catch {
            return Self.reason(for: error)
        }
    }

    func play(_ track: WaqarAudioTrack, now: Date = Date()) {
        if let reason = blockingReason(for: track, now: now) {
            state = .unavailable(reason)
            return
        }
        if currentTrack != track {
            transport.stop()                 // safe cancellation of the previous recording
            currentTrack = track
            currentTrackID = track.id
            position = 0
            duration = 0
            state = .loading
            transport.load(track.exactURL)
        }
        transport.play()
    }

    func pause() {
        guard state == .playing || state == .buffering else { return }
        transport.pause()
        state = .paused
    }

    func resume() {
        guard state == .paused, let track = currentTrack else { return }
        play(track)
    }

    func stop() {
        transport.stop()
        currentTrack = nil
        currentTrackID = nil
        position = 0
        duration = 0
        state = .idle
    }

    func seek(to seconds: Double) {
        guard currentTrack != nil, duration > 0 else { return }
        let target = min(max(0, seconds), duration)
        transport.seek(to: target)
        position = target
    }

    func retry() {
        guard case .failed = state, let track = currentTrack else { return }
        currentTrack = nil
        play(track)
    }

    private func handle(_ event: WaqarTransportEvent) {
        switch event {
        case .ready(let total): duration = max(0, total)
        case .buffering: if state != .paused { state = .buffering }
        case .playing: state = .playing
        case .progressed(let seconds): position = seconds
        case .finished:
            state = .finished
            position = duration
        case .failed(let message): state = .failed(message)
        }
    }
}

/// AVPlayer-backed transport. Handles audio-session interruptions (calls, other apps) and
/// headphone removal by pausing; never resumes on its own. Background audio is NOT enabled.
@MainActor
final class WaqarAVPlayerTransport: WaqarAudioTransport {
    var onEvent: ((WaqarTransportEvent) -> Void)?
    private let player = AVPlayer()
    private var timeObserver: Any?
    private var observations: [NSKeyValueObservation] = []
    private var notificationTokens: [NSObjectProtocol] = []

    init() {
        let center = NotificationCenter.default
        notificationTokens.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil,
                                                     queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            MainActor.assumeIsolated { self?.player.pause() }
        })
        notificationTokens.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil,
                                                     queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
            MainActor.assumeIsolated { self?.player.pause() }
        })
        notificationTokens.append(center.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: nil,
                                                     queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onEvent?(.finished) }
        })
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
                                                      queue: .main) { [weak self] time in
            MainActor.assumeIsolated { self?.onEvent?(.progressed(time.seconds)) }
        }
        observations.append(player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let status = player.timeControlStatus
            Task { @MainActor in
                switch status {
                case .playing: self?.onEvent?(.playing)
                case .waitingToPlayAtSpecifiedRate: self?.onEvent?(.buffering)
                default: break
                }
            }
        })
    }

    func load(_ url: URL) {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            onEvent?(.failed("تعذّر تهيئة الصوت"))
            return
        }
        let item = AVPlayerItem(url: url)
        observations.append(item.observe(\.status, options: [.new]) { [weak self] item, _ in
            let status = item.status
            let seconds = item.duration.seconds
            Task { @MainActor in
                switch status {
                case .readyToPlay: self?.onEvent?(.ready(duration: seconds.isFinite ? seconds : 0))
                case .failed: self?.onEvent?(.failed("تعذّر تحميل التسجيل. تحقّق من الاتصال ثم أعد المحاولة."))
                default: break
                }
            }
        })
        player.replaceCurrentItem(with: item)
    }

    func play() { player.play() }
    func pause() { player.pause() }
    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
    }
    func seek(to seconds: Double) {
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
    }
}
