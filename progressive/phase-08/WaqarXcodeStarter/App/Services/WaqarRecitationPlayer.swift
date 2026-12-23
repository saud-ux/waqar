import Foundation
import AVFoundation
import WaqarAudioPlaybackCore
import WaqarWords

/// Recorded, evidence-backed audio grants (D28, 2026-11-03). MP3Quran.net states in writing on its
/// policy page that every visitor or developer may use any of its material or links
/// (https://www.mp3quran.net/ar/privacy; copy in docs/content/evidence/). The owner approved
/// streaming and in-app download for the six listed reciters on that basis.
///
/// Only the tracks in `mp3quran_verified_tracks.json` get a grant: every listed surah of the approved
/// moshaf, each checked on 2026-11-03 to answer 200 audio/mpeg with NO redirect. An unlisted surah
/// can redirect to another reciter, so nothing is ever built from a server path and a surah number.
/// محمد صديق المنشاوي (moshaf 112, murattal) replaced عمر بن ضياء, who was never in the catalog (D132).
/// علي جابر (moshaf 76, murattal) was added on 2026-11-30, checked the same way (D175).
/// بدر التركي (moshaf 254, murattal) replaced هزاع البلوشي on 2026-12-13, checked the same way (D207).
enum WaqarAudioGrantRegistry {
    struct Verified: Decodable {
        struct Track: Decodable {
            let reciter: String
            let moshaf: Int
            let surah: Int
            let url: String
        }
        let grantEvidenceURL: String
        let approvedBy: String
        let approvedOn: String
        let tracks: [Track]
        enum CodingKeys: String, CodingKey {
            case grantEvidenceURL = "grant_evidence_url", approvedBy = "approved_by", approvedOn = "approved_on", tracks
        }
    }

    static let verified: Verified? = {
        // The bundle this file is compiled into: the app, or the unit-test bundle (which is not hosted).
        guard let url = Bundle(for: BundleToken.self).url(forResource: "mp3quran_verified_tracks", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Verified.self, from: data)
    }()

    /// The exact verified track for a reciter and surah, or nil when it was not verified.
    static func track(reciterKey: String, surah: Int) -> WaqarAudioTrack? {
        // D243: a reciter added on the control panel plays `<base><nnn>.mp3` from its mp3quran address.
        if WaqarAudioAuthorization.isPanelReciterKey(reciterKey) {
            return WaqarPanelReciters.current.track(reciterKey: reciterKey, surah: surah)
        }
        guard let item = verified?.tracks.first(where: { $0.reciter == reciterKey && $0.surah == surah }),
              let url = URL(string: item.url) else { return nil }
        return WaqarAudioTrack(reciterKey: item.reciter, mushafID: item.moshaf, surahNumber: item.surah, exactURL: url)
    }

    static let grants: [VerifiedAudioGrant] = {
        guard let verified else { return [] }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        let reviewed = formatter.date(from: verified.approvedOn) ?? Date(timeIntervalSince1970: 0)
        return verified.tracks.compactMap { item in
            guard let url = URL(string: item.url) else { return nil }
            let track = WaqarAudioTrack(reciterKey: item.reciter, mushafID: item.moshaf, surahNumber: item.surah, exactURL: url)
            return VerifiedAudioGrant(trackID: track.id, exactSourceURL: item.url, grantEvidenceURL: verified.grantEvidenceURL,
                                      reviewedBy: verified.approvedBy, reviewedAt: reviewed, expiresAt: nil,
                                      scopes: [.streaming, .offlineDownload], approvedForRelease: true)
        }
    }()

    private static let byTrackID: [String: VerifiedAudioGrant] =
        Dictionary(grants.map { ($0.trackID, $0) }, uniquingKeysWith: { first, _ in first })

    static func grant(for track: WaqarAudioTrack) -> VerifiedAudioGrant? {
        // D243: the panel's reciter, only for the address its base gives.
        if WaqarAudioAuthorization.isPanelReciterKey(track.reciterKey) {
            guard WaqarPanelReciters.current.track(reciterKey: track.reciterKey, surah: track.surahNumber) == track else { return nil }
            return WaqarPanelReciters.grant(for: track)
        }
        return byTrackID[track.id]
    }

    private final class BundleToken {}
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
    private var currentLocalURL: URL?

    init(transport: WaqarAudioTransport, grantProvider: @escaping (WaqarAudioTrack) -> VerifiedAudioGrant?) {
        self.transport = transport
        self.grantProvider = grantProvider
        transport.onEvent = { [weak self] event in self?.handle(event) }
    }

    /// Arabic reason shown when a track may not be streamed.
    static func reason(for error: Error) -> String {
        switch error as? WaqarAudioError {
        case .unreviewedRights?, .missingScope?, .mismatchedLicense?: return tr("بانتظار إذن البث المكتوب من المصدر")
        case .expiredLicense?: return tr("انتهت صلاحية إذن البث")
        case .insecureURL?: return tr("رابط التسجيل غير موثوق")
        case .unsupportedTrack?: return tr("تسجيل غير مدعوم")
        default: return tr("التشغيل غير متاح")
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

    /// Plays a track: from `localURL` when it was downloaded (needs the download scope), otherwise
    /// streamed from its exact verified URL (needs the streaming scope).
    func play(_ track: WaqarAudioTrack, localURL: URL? = nil, now: Date = Date()) {
        if localURL == nil, let reason = blockingReason(for: track, now: now) {
            state = .unavailable(reason)
            return
        }
        if let localURL {
            do {
                try WaqarAudioAuthorization.validate(track, grant: grantProvider(track), scope: .offlineDownload, now: now)
            } catch {
                state = .unavailable(Self.reason(for: error))
                return
            }
            guard localURL.isFileURL else { state = .unavailable(tr("تسجيل غير مدعوم")); return }
        }
        if currentTrack != track {
            transport.stop()                 // safe cancellation of the previous recording
            currentTrack = track
            currentTrackID = track.id
            currentLocalURL = localURL
            position = 0
            duration = 0
            state = .loading
            transport.load(localURL ?? track.exactURL)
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
        play(track, localURL: currentLocalURL)
    }

    func stop() {
        transport.stop()
        currentTrack = nil
        currentTrackID = nil
        currentLocalURL = nil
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
        let local = currentLocalURL
        currentTrack = nil
        play(track, localURL: local)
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
/// headphone removal by pausing; never resumes on its own. The `.playback` session with the
/// app's `audio` background mode keeps a recitation going after leaving the app or locking the phone.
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
            onEvent?(.failed(tr("تعذّر تهيئة الصوت")))
            return
        }
        let item = AVPlayerItem(url: url)
        observations.append(item.observe(\.status, options: [.new]) { [weak self] item, _ in
            let status = item.status
            let seconds = item.duration.seconds
            Task { @MainActor in
                switch status {
                case .readyToPlay: self?.onEvent?(.ready(duration: seconds.isFinite ? seconds : 0))
                case .failed: self?.onEvent?(.failed(tr("تعذّر تحميل التسجيل. تحقّق من الاتصال ثم أعد المحاولة.")))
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
