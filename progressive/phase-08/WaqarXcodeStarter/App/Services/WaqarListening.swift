import Combine
import Foundation
import WaqarAudioCatalogCore
import WaqarAudioPlaybackCore

/// Storage shared by every recitation screen. The offline library is an actor that reads its saved
/// index once, so the app must keep exactly one.
enum WaqarAudioStorage {
    static let offline: WaqarOfflineAudioLibrary? = {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return try? WaqarOfflineAudioLibrary(root: base.appendingPathComponent("Waqar", isDirectory: true))
    }()

    /// The approved reciters from the bundled snapshot, decoded once.
    static let reciters: [ResolvedReciter] = WaqarContentCatalogs.reciters()?.reciters ?? []

    static func reciterName(_ key: String) -> String {
        reciters.first { $0.ownerKey == key }?.nameArabic ?? ""
    }

    /// "yasser_aldossary__102__67" → the verified track, or nil when no grant covers it.
    static func track(fromID id: String) -> WaqarAudioTrack? {
        let parts = id.components(separatedBy: "__")
        guard parts.count == 3, let surah = Int(parts[2]) else { return nil }
        return WaqarAudioGrantRegistry.track(reciterKey: parts[0], surah: surah)
    }
}

/// One listening session for the whole app (owner, 2026-11-04, the «التلاوات» listening home).
/// The Quran tab's «متابعة الاستماع», the reciters list, the surah index and the mini players all
/// drive this one player, so a recitation keeps playing while the user moves between screens.
/// Playback stays foreground-only (the app declares no background audio mode) and every track
/// still needs a verified grant (D28). Where the user stopped and the favourite surahs are kept on
/// this device only.
@MainActor
final class WaqarListening: ObservableObject {
    /// The last recitation listened to and where it stopped.
    struct Resume: Codable, Equatable {
        let trackID: String
        let reciterKey: String
        let surah: Int
        var position: Double
        var duration: Double
    }

    let player = WaqarRecitationPlayer(transport: WaqarAVPlayerTransport(),
                                       grantProvider: WaqarAudioGrantRegistry.grant)
    @Published private(set) var resume: Resume?
    @Published private(set) var favorites: [Int]

    private enum Key {
        static let resume = "waqar.recitations.resume"
        static let favorites = "waqar.recitations.favorites"
        /// Last surah per reciter, "key:surah" entries joined by "," (shared with the surah index, D35).
        static let lastPerReciter = "waqar.recitations.last"
    }

    private let defaults = UserDefaults.standard
    private var subscriptions = Set<AnyCancellable>()
    /// Seconds to seek to once the resumed track reports its duration.
    private var pendingSeek: Double?
    private var lastSaved = Date.distantPast

    init() {
        resume = defaults.data(forKey: Key.resume).flatMap { try? JSONDecoder().decode(Resume.self, from: $0) }
        favorites = defaults.array(forKey: Key.favorites) as? [Int] ?? []
        // Views observe this object; pass the player's changes on so they redraw.
        player.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        // @Published emits the new value before it is stored, so only the emitted values are used.
        player.$currentTrackID
            .sink { [weak self] id in self?.trackStarted(id) }
            .store(in: &subscriptions)
        player.$position
            .sink { [weak self] seconds in self?.progressed(seconds) }
            .store(in: &subscriptions)
        player.$duration
            .sink { [weak self] seconds in self?.durationKnown(seconds) }
            .store(in: &subscriptions)
        player.$state
            .sink { [weak self] state in
                if state == .paused || state == .finished { self?.save(force: true) }
            }
            .store(in: &subscriptions)
    }

    // MARK: - What is playing

    var currentTrack: WaqarAudioTrack? { player.currentTrackID.flatMap(WaqarAudioStorage.track(fromID:)) }
    var currentReciterKey: String? { currentTrack?.reciterKey }

    var isPlaying: Bool {
        switch player.state {
        case .playing, .buffering, .loading: return true
        default: return false
        }
    }

    // MARK: - Commands

    /// Plays a surah of a reciter from the start (the downloaded copy when there is one).
    func play(reciterKey: String, surah: Int) async {
        guard let track = WaqarAudioGrantRegistry.track(reciterKey: reciterKey, surah: surah) else { return }
        pendingSeek = nil
        let local = await localURL(for: track)
        player.play(track, localURL: local)
    }

    /// «متابعة الاستماع»: the last recitation from where it stopped.
    func resumeLast() async {
        guard let saved = resume, let track = WaqarAudioStorage.track(fromID: saved.trackID) else { return }
        if player.currentTrackID == track.id, player.state == .paused {
            player.resume()
            return
        }
        pendingSeek = saved.position
        let local = await localURL(for: track)
        player.play(track, localURL: local)
    }

    /// Pause or continue what is loaded; a finished or failed recitation starts again.
    func togglePause() {
        switch player.state {
        case .playing, .buffering, .loading:
            player.pause()
        case .paused:
            player.resume()
        default:
            guard let track = currentTrack else { return }
            Task { await play(reciterKey: track.reciterKey, surah: track.surahNumber) }
        }
    }

    func localURL(for track: WaqarAudioTrack) async -> URL? {
        guard let offline = WaqarAudioStorage.offline else { return nil }
        return try? await offline.localPlaybackURL(track: track, grant: WaqarAudioGrantRegistry.grant(for: track))
    }

    // MARK: - Favourites («المفضلة»)

    func isFavorite(_ surah: Int) -> Bool { favorites.contains(surah) }

    func toggleFavorite(_ surah: Int) {
        if let index = favorites.firstIndex(of: surah) {
            favorites.remove(at: index)
        } else {
            favorites.append(surah)
        }
        defaults.set(favorites, forKey: Key.favorites)
    }

    // MARK: - Last surah per reciter

    func lastSurah(for reciter: ResolvedReciter) -> Int? {
        (defaults.string(forKey: Key.lastPerReciter) ?? "").split(separator: ",").compactMap { entry -> Int? in
            let parts = entry.split(separator: ":")
            guard parts.count == 2, parts[0] == reciter.ownerKey, let surah = Int(parts[1]),
                  reciter.offersSurah(surah) else { return nil }
            return surah
        }.first
    }

    /// The reciter's first surah that has a verified track (al-Fātiḥah for the four listed reciters).
    func firstSurah(for reciter: ResolvedReciter) -> Int {
        reciter.availableSurahs.first { WaqarAudioGrantRegistry.track(reciterKey: reciter.ownerKey, surah: $0) != nil } ?? 1
    }

    private func rememberLast(_ surah: Int, for key: String) {
        var entries = (defaults.string(forKey: Key.lastPerReciter) ?? "")
            .split(separator: ",").map(String.init)
            .filter { !$0.isEmpty && !$0.hasPrefix(key + ":") }
        entries.append(key + ":" + String(surah))
        defaults.set(entries.joined(separator: ","), forKey: Key.lastPerReciter)
    }

    // MARK: - Remembering where the user stopped

    private func trackStarted(_ id: String?) {
        guard let id, let track = WaqarAudioStorage.track(fromID: id) else { return }
        if resume?.trackID != id {
            resume = Resume(trackID: id, reciterKey: track.reciterKey, surah: track.surahNumber, position: 0, duration: 0)
        }
        rememberLast(track.surahNumber, for: track.reciterKey)
        save(force: true)
    }

    private func progressed(_ seconds: Double) {
        guard seconds > 0, var saved = resume, saved.trackID == player.currentTrackID else { return }
        saved.position = seconds
        resume = saved
        save(force: false)
    }

    private func durationKnown(_ seconds: Double) {
        guard seconds > 0 else { return }
        if var saved = resume, saved.trackID == player.currentTrackID {
            saved.duration = seconds
            resume = saved
        }
        guard let target = pendingSeek else { return }
        pendingSeek = nil
        // Not in the last few seconds: that would end the surah at once.
        guard target > 3, target < seconds - 5 else { return }
        // The player stores the duration after this publisher fires; seek on the next turn.
        Task { @MainActor [weak self] in self?.player.seek(to: target) }
    }

    /// Writes the resume point at most every few seconds while playing, and at once on pause/stop.
    private func save(force: Bool) {
        guard force || Date().timeIntervalSince(lastSaved) > 5 else { return }
        lastSaved = Date()
        if let resume, let data = try? JSONEncoder().encode(resume) {
            defaults.set(data, forKey: Key.resume)
        }
    }
}
