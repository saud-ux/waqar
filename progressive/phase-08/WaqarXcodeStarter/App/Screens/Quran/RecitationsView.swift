import SwiftUI
import WaqarAudioCatalogCore
import WaqarAudioPlaybackCore
import WaqarPresentationCore

/// The five owner-approved reciters, in the approved order, with availability taken from the
/// bundled MP3Quran metadata snapshot. Since D28 (2026-11-03) every verified surah of the four
/// listed reciters can be streamed or downloaded for offline listening inside the app; a surah
/// without a verified grant stays disabled and says why. Playback is foreground-only (the app
/// declares no background audio mode).
struct RecitationsView: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @State private var selectedKey: String?
    @StateObject private var player = WaqarRecitationPlayer(transport: WaqarAVPlayerTransport(),
                                                            grantProvider: WaqarAudioGrantRegistry.grant)
    @State private var localURLs: [String: URL] = [:]
    @State private var downloading: Set<String> = []
    @State private var message: String?
    private let snapshot = WaqarContentCatalogs.reciters()
    /// One library for the app's lifetime (a View struct is re-created often).
    private static let sharedOffline = makeOfflineLibrary()
    private var offline: WaqarOfflineAudioLibrary? { Self.sharedOffline }

    var body: some View {
        List {
            Section {
                Text("التلاوات من موقع MP3Quran.net، الذي يتيح استخدام موادّه لكل مطوّر. تُبث مباشرة من روابطه الموثّقة، ويمكن تنزيل السورة للاستماع دون اتصال داخل التطبيق فقط.")
                    .font(.footnote).foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Link("MP3Quran.net", destination: URL(string: "https://www.mp3quran.net")!)
                    .font(.footnote.weight(.semibold))
                    .tint(WaqarPalette.forest)
            }
            Section("القرّاء المعتمدون") {
                ForEach(snapshot?.reciters ?? [], id: \.ownerKey) { reciter in
                    Button { selectedKey = selectedKey == reciter.ownerKey ? nil : reciter.ownerKey } label: {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(reciter.nameArabic).font(.headline)
                                Text(availabilityText(reciter)).font(.caption).foregroundStyle(WaqarPalette.muted)
                            }
                            Spacer(minLength: 8)
                            WaqarStatusBadge(text: badge(reciter))
                        }
                        .foregroundStyle(WaqarPalette.ink)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("reciter.\(reciter.ownerKey)")
                    if selectedKey == reciter.ownerKey, reciter.status == .listed {
                        surahRows(reciter)
                    }
                }
            }
            if let retrieved = snapshot?.retrievedUTC {
                Section {
                    Text("تاريخ لقطة الفهرس: \(WaqarArabic.digits(String(retrieved.prefix(10))))")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("التلاوات")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { miniPlayer }
        .task { await loadDownloads() }
        .onDisappear { player.stop() }
        .alert("تعذّر التنزيل", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("حسنًا", role: .cancel) { }
        } message: {
            Text(message ?? "")
        }
    }

    private func availabilityText(_ reciter: ResolvedReciter) -> String {
        switch reciter.status {
        case .listed:
            return "رواية حفص عن عاصم · \(WaqarArabic.digits(reciter.availableSurahs.count)) سورة متاحة"
        case .missingFromCatalog:
            return "غير متوفر في المصدر — لم نعثر على تسجيلات موثّقة لهذا القارئ"
        default:
            return "بيانات المصدر غير مكتملة"
        }
    }

    private func badge(_ reciter: ResolvedReciter) -> String {
        guard reciter.status == .listed else { return "غير متاح" }
        return WaqarAudioGrantRegistry.track(reciterKey: reciter.ownerKey, surah: reciter.availableSurahs.first ?? 1) == nil
            ? "بانتظار إذن البث" : "متاح للاستماع"
    }

    @ViewBuilder private func surahRows(_ reciter: ResolvedReciter) -> some View {
        ForEach(reciter.availableSurahs, id: \.self) { number in
            let track = WaqarAudioGrantRegistry.track(reciterKey: reciter.ownerKey, surah: number)
            HStack(spacing: 4) {
                Text("\(WaqarArabic.digits(number)). \(library.surahTitle(number))")
                    .font(.subheadline)
                Spacer()
                if let track {
                    downloadButton(track, title: library.surahTitle(number))
                }
                playButton(track, title: library.surahTitle(number))
            }
            .foregroundStyle(WaqarPalette.ink)
            .padding(.leading, 12)
        }
    }

    private func isCurrent(_ track: WaqarAudioTrack) -> Bool { player.currentTrackID == track.id }

    private func playButton(_ track: WaqarAudioTrack?, title: String) -> some View {
        let playing = track.map { isCurrent($0) && (player.state == .playing || player.state == .buffering || player.state == .loading) } ?? false
        return Button {
            guard let track else { return }
            if isCurrent(track) {
                switch player.state {
                case .playing, .buffering, .loading: player.pause()
                case .paused: player.resume()
                default: player.play(track, localURL: localURLs[track.id])
                }
            } else {
                player.play(track, localURL: localURLs[track.id])
            }
        } label: {
            Image(systemName: playing ? "pause.circle.fill" : "play.circle")
                .font(.title3)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .foregroundStyle(track == nil ? WaqarPalette.muted : WaqarPalette.forest)
        .disabled(track == nil)
        .accessibilityLabel((playing ? "إيقاف مؤقت " : "تشغيل ") + title)
        .accessibilityValue(track == nil ? "غير متاح: بانتظار إذن البث المكتوب من المصدر" : "")
    }

    @ViewBuilder private func downloadButton(_ track: WaqarAudioTrack, title: String) -> some View {
        if downloading.contains(track.id) {
            ProgressView()
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("جارٍ تنزيل " + title)
        } else if localURLs[track.id] != nil {
            Menu {
                Button("حذف التنزيل", role: .destructive) { Task { await delete(track) } }
            } label: {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(WaqarPalette.forest)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(title + " منزّلة، اضغط للحذف")
        } else {
            Button { Task { await download(track) } } label: {
                Image(systemName: "arrow.down.circle")
                    .font(.title3)
                    .foregroundStyle(WaqarPalette.muted)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .disabled(offline == nil)
            .accessibilityLabel("تنزيل " + title + " للاستماع دون اتصال")
        }
    }

    // MARK: - Mini player

    @ViewBuilder private var miniPlayer: some View {
        if let id = player.currentTrackID, let track = trackFromID(id) {
            VStack(spacing: 6) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(library.surahTitle(track.surahNumber)).font(.subheadline.weight(.semibold))
                        Text(statusLine(track)).font(.caption).foregroundStyle(WaqarPalette.muted)
                    }
                    Spacer()
                    if case .failed = player.state {
                        Button("إعادة المحاولة") { player.retry() }.font(.caption.weight(.semibold))
                    } else {
                        Button {
                            if player.state == .paused { player.resume() } else { player.pause() }
                        } label: {
                            Image(systemName: player.state == .paused ? "play.fill" : "pause.fill")
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityLabel(player.state == .paused ? "متابعة" : "إيقاف مؤقت")
                    }
                    Button { player.stop() } label: {
                        Image(systemName: "xmark").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("إيقاف التلاوة")
                }
                if player.duration > 0 {
                    ProgressView(value: min(player.position, player.duration), total: player.duration)
                        .tint(WaqarPalette.forest)
                        .environment(\.layoutDirection, .rightToLeft)
                        .accessibilityLabel("موضع التلاوة")
                }
            }
            .foregroundStyle(WaqarPalette.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("recitation.miniPlayer")
        }
    }

    private func statusLine(_ track: WaqarAudioTrack) -> String {
        let name = snapshot?.reciters.first { $0.ownerKey == track.reciterKey }?.nameArabic ?? ""
        switch player.state {
        case .loading, .buffering: return name + " · جارٍ التحميل…"
        case .paused: return name + " · متوقفة مؤقتًا"
        case .finished: return name + " · انتهت"
        case .failed(let reason), .unavailable(let reason): return reason
        default:
            guard player.duration > 0 else { return name }
            return name + " · " + clock(player.position) + " / " + clock(player.duration)
        }
    }

    private func clock(_ seconds: Double) -> String {
        let total = Int(seconds.rounded(.down))
        return WaqarArabic.digits(String(format: "%d:%02d", total / 60, total % 60))
    }

    // MARK: - Downloads

    private static func makeOfflineLibrary() -> WaqarOfflineAudioLibrary? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return try? WaqarOfflineAudioLibrary(root: base.appendingPathComponent("Waqar", isDirectory: true))
    }

    private func trackFromID(_ id: String) -> WaqarAudioTrack? {
        let parts = id.components(separatedBy: "__")
        guard parts.count == 3, let surah = Int(parts[2]) else { return nil }
        return WaqarAudioGrantRegistry.track(reciterKey: parts[0], surah: surah)
    }

    private func loadDownloads() async {
        guard let offline else { return }
        var found: [String: URL] = [:]
        for recording in await offline.savedRecordings() {
            guard let track = trackFromID(recording.trackID),
                  let url = try? await offline.localPlaybackURL(track: track, grant: WaqarAudioGrantRegistry.grant(for: track))
            else { continue }
            found[track.id] = url
        }
        localURLs = found
    }

    private func download(_ track: WaqarAudioTrack) async {
        guard let offline else { return }
        downloading.insert(track.id)
        defer { downloading.remove(track.id) }
        let grant = WaqarAudioGrantRegistry.grant(for: track)
        do {
            try await offline.download(track: track, grant: grant)
            if let url = try await offline.localPlaybackURL(track: track, grant: grant) { localURLs[track.id] = url }
        } catch {
            message = "تحقّق من الاتصال ثم أعد المحاولة."
        }
    }

    private func delete(_ track: WaqarAudioTrack) async {
        guard let offline else { return }
        if isCurrent(track) { player.stop() }
        try? await offline.delete(trackID: track.id)
        localURLs[track.id] = nil
    }
}
