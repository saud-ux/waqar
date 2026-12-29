import Combine
import Foundation
import MediaPlayer
import UIKit
import WaqarAudioCatalogCore
import WaqarAudioPlaybackCore
import WaqarPresentationCore
import WaqarWords
import WidgetKit

/// Storage shared by every recitation screen. The offline library is an actor that reads its saved
/// index once, so the app must keep exactly one.
enum WaqarAudioStorage {
    static let offline: WaqarOfflineAudioLibrary? = {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return try? WaqarOfflineAudioLibrary(root: base.appendingPathComponent("Waqar", isDirectory: true))
    }()

    /// The approved reciters from the bundled snapshot, decoded once.
    static let bundledReciters: [ResolvedReciter] = WaqarContentCatalogs.reciters()?.reciters ?? []

    /// D243: in the panel's order (`reciters`), without the hidden ones, with the ones it adds.
    static var reciters: [ResolvedReciter] { WaqarPanelReciters.current.apply(to: bundledReciters) }

    static func reciterName(_ key: String) -> String {
        // A hidden reciter still playing keeps its name.
        (reciters.first { $0.ownerKey == key } ?? bundledReciters.first { $0.ownerKey == key })?.title ?? ""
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
/// It also keeps playing when the user leaves the app or locks the phone (background audio, owner
/// 2026-11-19), with the surah, reciter and controls on the Lock Screen and Control Center. Every
/// track still needs a verified grant (D28). Where the user stopped and the favourite surahs are kept on
/// this device only.
@MainActor
final class WaqarListening: ObservableObject {
    /// The one player of the app. D238: the listening widgets' buttons reach it here, also when the system
    /// starts the app in the background for them.
    static let shared = WaqarListening()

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
    /// The surah's Arabic name for the Lock Screen, set by the app from the official Quran index.
    var surahName: (Int) -> String? = { _ in nil }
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
    /// D238: what the listening widgets were last given (see `publishWidget`).
    fileprivate var widgetKey = ""

    init() {
        // A saved place whose track is no longer granted (هزاع البلوشي, replaced in D207) is dropped.
        resume = defaults.data(forKey: Key.resume).flatMap { try? JSONDecoder().decode(Resume.self, from: $0) }
            .flatMap { WaqarAudioStorage.track(fromID: $0.trackID) == nil ? nil : $0 }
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
        // Lock Screen and Control Center: refresh on every change except the half-second ticks
        // (the system advances the elapsed time itself from the rate).
        player.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateNowPlaying()
                self?.publishWidget()
            }
            .store(in: &subscriptions)
        setUpRemoteCommands()
    }

    // MARK: - Lock Screen and Control Center

    private var nowPlayingKey = ""
    private var nowPlayingPublished = (position: 0.0, at: Date.distantPast)

    private func updateNowPlaying() {
        let center = MPNowPlayingInfoCenter.default()
        guard let track = currentTrack else {
            if !nowPlayingKey.isEmpty { center.nowPlayingInfo = nil; nowPlayingKey = "" }
            return
        }
        let rate: Double = player.state == .playing ? 1 : 0
        // Ticks only move the position; re-publish when anything else changes, or after a seek.
        let key = "\(track.id)|\(rate)|\(Int(player.duration))"
        let expected = nowPlayingPublished.position + Date().timeIntervalSince(nowPlayingPublished.at) * rate
        if key == nowPlayingKey, abs(expected - player.position) < 2 { return }
        nowPlayingKey = key
        nowPlayingPublished = (player.position, Date())
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: surahName(track.surahNumber).map { tr("سورة {}", WaqarPlainName.of($0)) } ?? "",
            MPMediaItemPropertyArtist: WaqarAudioStorage.reciterName(track.reciterKey),
            MPMediaItemPropertyAlbumTitle: tr("وقار"),
            MPNowPlayingInfoPropertyElapsedPlaybackTime: player.position,
            MPNowPlayingInfoPropertyPlaybackRate: rate,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue
        ]
        if player.duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = player.duration }
        if let image = WaqarPanelReciters.photo(track.reciterKey) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        center.nowPlayingInfo = info
    }

    /// The system calls these handlers on the main thread.
    private func setUpRemoteCommands() {
        let commands = MPRemoteCommandCenter.shared()
        commands.playCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { () -> MPRemoteCommandHandlerStatus in
                guard let self, self.currentTrack != nil else { return .noActionableNowPlayingItem }
                if !self.isPlaying { self.togglePause() }
                return .success
            }
        }
        commands.pauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { () -> MPRemoteCommandHandlerStatus in
                guard let self, self.currentTrack != nil else { return .noActionableNowPlayingItem }
                if self.isPlaying { self.player.pause() }
                return .success
            }
        }
        commands.togglePlayPauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { () -> MPRemoteCommandHandlerStatus in
                guard let self, self.currentTrack != nil else { return .noActionableNowPlayingItem }
                self.togglePause()
                return .success
            }
        }
        commands.changePlaybackPositionCommand.addTarget { [weak self] event in
            let seconds = (event as? MPChangePlaybackPositionCommandEvent)?.positionTime
            return MainActor.assumeIsolated { () -> MPRemoteCommandHandlerStatus in
                guard let self, let seconds else { return .commandFailed }
                self.player.seek(to: seconds)
                self.nowPlayingKey = ""
                self.updateNowPlaying()
                return .success
            }
        }
        commands.nextTrackCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.step(1) ?? .commandFailed }
        }
        commands.previousTrackCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.step(-1) ?? .commandFailed }
        }
    }

    /// The reciter's next or previous verified surah, from the Lock Screen.
    private func step(_ direction: Int) -> MPRemoteCommandHandlerStatus {
        guard let track = currentTrack,
              let reciter = WaqarAudioStorage.reciters.first(where: { $0.ownerKey == track.reciterKey }) else {
            return .noActionableNowPlayingItem
        }
        let ordered = reciter.availableSurahs.filter {
            WaqarAudioGrantRegistry.track(reciterKey: reciter.ownerKey, surah: $0) != nil
        }
        guard let index = ordered.firstIndex(of: track.surahNumber), ordered.indices.contains(index + direction) else {
            return .noSuchContent
        }
        let target = ordered[index + direction]
        Task { await play(reciterKey: reciter.ownerKey, surah: target) }
        return .success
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
        publishWidget(force: true)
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

// MARK: - D238: the listening widgets

extension WaqarListening {
    /// The reciter and surah the widgets show: what is loaded, else the last one, else Yasser al-Dossary's Al-Kahf.
    private var widgetChoice: (reciter: String, surah: Int) {
        if let track = currentTrack { return (track.reciterKey, track.surahNumber) }
        if let saved = resume { return (saved.reciterKey, saved.surah) }
        return (WaqarWidgetListening.reciters[0], WaqarWidgetListening.defaultFavorites[0])
    }

    /// Writes what the widgets show to the App Group and reloads them when the recitation starts, pauses,
    /// changes or its length becomes known. The position is read, not followed: the widgets move it on
    /// themselves while it plays.
    func publishWidget(force: Bool = false) {
        let choice = widgetChoice
        let key = "\(choice.reciter)|\(choice.surah)|\(isPlaying)|\(player.duration > 0)|\(resume != nil)"
        guard force || key != widgetKey else { return }
        widgetKey = key
        let group = UserDefaults(suiteName: WaqarWidgetStorage.appGroup)
        let before = WaqarWidgetListening.load(from: group)
        // Started in the background by a widget, the app may not have its Quran index yet: the names
        // written before are kept.
        func name(_ number: Int) -> String {
            if let known = surahName(number) { return known }
            if let known = WaqarWords.surah(number) { return known }
            if let saved = before?.favorites.first(where: { $0.number == number }) { return saved.name }
            if let before, before.surah == number { return before.surahName }
            return ""
        }
        let loaded = currentTrack != nil
        let position = loaded ? player.position : (resume?.position ?? 0)
        let duration = loaded ? player.duration : (resume?.duration ?? 0)
        var shown: [Int] = []
        for number in favorites + WaqarWidgetListening.defaultFavorites where !shown.contains(number) && shown.count < 3 {
            shown.append(number)
        }
        var names: [String: String] = [:]
        for reciter in WaqarWidgetListening.reciters { names[reciter] = WaqarAudioStorage.reciterName(reciter) }
        // D243: the widget's five in the panel's order, without the hidden ones (the widget has their photos).
        let shownKeys = WaqarAudioStorage.reciters.map(\.ownerKey)
        let widgetOrder = shownKeys.filter { WaqarWidgetListening.reciters.contains($0) }
        let state = WaqarWidgetListening(reciterKey: choice.reciter, reciterName: WaqarAudioStorage.reciterName(choice.reciter),
                                         surah: choice.surah, surahName: name(choice.surah), playing: isPlaying,
                                         started: loaded || resume != nil, position: position, duration: duration,
                                         measuredAt: Date(), favorites: shown.map { WaqarWidgetListening.Surah(number: $0, name: name($0)) },
                                         reciterNames: names)
        var withOrder = state
        withOrder.order = widgetOrder.isEmpty || widgetOrder == WaqarWidgetListening.reciters ? nil : widgetOrder
        WaqarWidgetListening.save(withOrder, to: group)
        WidgetCenter.shared.reloadTimelines(ofKind: "waqar.widget.listening")
    }

    /// A widget button (`WaqarListeningIntent`): «toggle», «reciter:<key>» or «surah:<number>».
    func widgetCommand(_ command: String) async {
        let parts = command.split(separator: ":").map(String.init)
        let choice = widgetChoice
        switch parts.first ?? "" {
        case "toggle":
            if currentTrack != nil {
                togglePause()
            } else if resume != nil {
                await resumeLast()
            } else {
                await play(reciterKey: choice.reciter, surah: choice.surah)
            }
        case "reciter":
            guard parts.count == 2, let reciter = WaqarAudioStorage.reciters.first(where: { $0.ownerKey == parts[1] }) else { return }
            if reciter.ownerKey == currentReciterKey { return }
            let surah = WaqarAudioGrantRegistry.track(reciterKey: reciter.ownerKey, surah: choice.surah) != nil
                ? choice.surah : (lastSurah(for: reciter) ?? firstSurah(for: reciter))
            await play(reciterKey: reciter.ownerKey, surah: surah)
        case "surah":
            guard parts.count == 2, let surah = Int(parts[1]) else { return }
            let keys = [choice.reciter] + WaqarWidgetListening.reciters
            guard let key = keys.first(where: { WaqarAudioGrantRegistry.track(reciterKey: $0, surah: surah) != nil }) else { return }
            await play(reciterKey: key, surah: surah)
        default:
            return
        }
        publishWidget(force: true)
    }
}

extension ResolvedReciter {
    /// The reciter's name in the language on screen. `nameArabic` is the one stored and searched.
    /// D243: the panel's name, as written, when it gives one.
    var title: String { WaqarPanelReciters.name(ownerKey) ?? tr(nameArabic) }
}
