import SwiftUI
import UIKit
import WaqarAudioCatalogCore
import WaqarAudioPlaybackCore
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// «التلاوات · القراءة» at the top of the Quran tab (owner, 2026-11-04, from the owner's reference
/// image). The choice is remembered.
enum QuranMode: String {
    case listening, reading
    static let storageKey = "waqar.quran.mode"
}

/// «التلاوات» on the Quran tab (owner, 2026-12-20, «الرف»): the reciters side by side, the one last heard in the middle, and
/// four ways in. Every recitation still needs a verified grant (D28); no source or rights line here, those live in
/// «الحقوق والتراخيص».
struct QuranListeningHome: View {
    @EnvironmentObject private var listening: WaqarListening
    @EnvironmentObject private var library: WaqarQuranLibrary
    @AppStorage("waqar.recitations.reciter") private var reciterKey = "yasser_aldossary"
    @State private var middle: String?
    @State private var place: Place?

    private enum Place: Hashable { case surahs, reciters, favorites, downloads }

    private var reciters: [ResolvedReciter] { WaqarAudioStorage.reciters.filter { $0.status == .listed } }

    var body: some View {
        let reciters = self.reciters
        VStack(spacing: 0) {
            if let reciter = reciters.first(where: { $0.ownerKey == middle }) ?? reciters.first {
                WaqarShelf(ids: reciters.map(\.ownerKey), middle: $middle) { photo($0, reciter: reciter) }
                details(reciter, at: reciters.firstIndex { $0.ownerKey == reciter.ownerKey } ?? 0, count: reciters.count)
            }
        }
        .onAppear {
            if middle == nil { middle = listening.currentReciterKey ?? listening.resume?.reciterKey ?? reciterKey }
        }
        .navigationDestination(item: $place) { place in
            switch place {
            case .surahs: RecitationsView().waqarPage(.listening)
            case .reciters: RecitersListView()
            case .favorites: RecitationFavoritesView()
            case .downloads: RecitationsView(filter: .downloaded).waqarPage(.listening)
            }
        }
    }

    private func photo(_ key: String, reciter: ResolvedReciter) -> some View {
        Button {
            // A reciter at the side comes forward first.
            if key == reciter.ownerKey { listen(to: reciter) } else { withAnimation(.snappy) { middle = key } }
        } label: {
            WaqarReciterPhoto(key: key, size: 212, isRound: true)
                .padding(6)
                .background(WaqarHorizonPalette.card, in: Circle())
                .shadow(color: WaqarHorizonPalette.shadow.opacity(0.2), radius: 13, y: 8)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(WaqarAudioStorage.reciterName(key))
        .accessibilityIdentifier("listen.photo.\(key)")
        // As tall as the page on the other side, and in the middle of it.
        .frame(height: 319)
    }

    private func details(_ reciter: ResolvedReciter, at index: Int, count: Int) -> some View {
        let isCurrent = listening.currentReciterKey == reciter.ownerKey
        let stopped = isCurrent ? nil : listening.resume.flatMap { $0.reciterKey == reciter.ownerKey ? $0 : nil }
        let position = isCurrent ? listening.player.position : (stopped?.position ?? 0)
        let duration = isCurrent ? listening.player.duration : (stopped?.duration ?? 0)
        let isPlaying = isCurrent && listening.isPlaying
        let time = duration > 0 ? " · " + tr("{} من {}", clock(position), clock(duration)) : ""
        return VStack(spacing: 0) {
            WaqarShelfCaption(title: reciter.title, detail: library.surahLabel(surah(of: reciter)) + time, identifier: "listen.line")
            WaqarShelfDots(count: count, at: index)
            WaqarShelfButton(title: isPlaying ? tr("إيقاف مؤقت") : isCurrent || stopped != nil ? tr("تابع الاستماع") : tr("استمع"),
                             symbol: isPlaying ? "pause.fill" : "play.fill") { listen(to: reciter) }
                .accessibilityIdentifier("listen.resume")
            HStack(spacing: 0) {
                WaqarShelfTool(title: tr("السور"), symbol: "list.bullet", identifier: "listen.index") { open(.surahs, with: reciter) }
                WaqarShelfTool(title: tr("المفضلة"), symbol: "heart", identifier: "listen.favorites") { open(.favorites, with: reciter) }
                WaqarShelfTool(title: tr("التنزيلات"), symbol: "arrow.down.to.line", identifier: "listen.downloads") { open(.downloads, with: reciter) }
            }
            .padding(.horizontal, 12)
            .padding(.top, 24)
        }
    }

    /// What this reciter is playing, stopped at or was heard in last.
    private func surah(of reciter: ResolvedReciter) -> Int {
        if let track = listening.currentTrack, track.reciterKey == reciter.ownerKey { return track.surahNumber }
        if let saved = listening.resume, saved.reciterKey == reciter.ownerKey { return saved.surah }
        return listening.lastSurah(for: reciter) ?? listening.firstSurah(for: reciter)
    }

    private func listen(to reciter: ResolvedReciter) {
        reciterKey = reciter.ownerKey
        if listening.currentReciterKey == reciter.ownerKey {
            listening.togglePause()
        } else if listening.resume?.reciterKey == reciter.ownerKey {
            Task { await listening.resumeLast() }
        } else {
            let surah = self.surah(of: reciter)
            Task { await listening.play(reciterKey: reciter.ownerKey, surah: surah) }
        }
    }

    /// The pages behind the buttons open in the voice that is shown.
    private func open(_ place: Place, with reciter: ResolvedReciter) {
        reciterKey = reciter.ownerKey
        self.place = place
    }

    private func clock(_ seconds: Double) -> String {
        let total = Int(seconds.rounded(.down))
        return WaqarArabic.digits(String(format: "%d:%02d", total / 60, total % 60))
    }
}

// MARK: - قائمة القراء

/// The reciters list (owner's reference image, screen 2): photo, name and play for each verified
/// reciter, the one playing highlighted; «اختيار سورة للاستماع» opens the surah index for the chosen
/// reciter, and the green bar at the bottom follows what is playing.
struct RecitersListView: View {
    @EnvironmentObject private var listening: WaqarListening
    @Environment(\.dismiss) private var dismiss
    @AppStorage("waqar.recitations.reciter") private var reciterKey = "yasser_aldossary"
    @State private var openPlayer = false
    /// D136: tapping a reciter opens «التلاوات» with that reciter chosen, to pick the surah.
    @State private var openSurahs = false
    private typealias P = WaqarHorizonPalette

    /// Only reciters with recordings in the source; all six have them (D132, D175, D207).
    private var reciters: [ResolvedReciter] { WaqarAudioStorage.reciters.filter { $0.status == .listed } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                list.padding(.top, 20)
                NavigationLink { RecitationsView().waqarPage(.listening) } label: {
                    HStack {
                        Text(tr("اختيار سورة للاستماع"))
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.forward")
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(P.onAccent)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 52)
                    .background(P.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 24)
                .padding(.horizontal, 8)
                .accessibilityIdentifier("reciters.chooseSurah")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(P.page.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) { WaqarListeningBar { openPlayer = true } }
        .navigationDestination(isPresented: $openPlayer) { RecitationsView(openPlayer: true).waqarPage(.listening) }
        .navigationDestination(isPresented: $openSurahs) { RecitationsView().waqarPage(.listening) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.backward")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(P.ink)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(tr("رجوع"))
                Text(tr("التلاوات"))
                    .font(.title.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
            }
            Text(tr("استمع إلى القرآن بأصوات قراء معتمدين"))
                .font(.subheadline)
                .foregroundStyle(P.muted)
                .padding(.leading, 4)
        }
        .foregroundStyle(P.ink)
        .padding(.top, 8)
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(Array(reciters.enumerated()), id: \.element.ownerKey) { index, reciter in
                if index > 0 { Divider().padding(.horizontal, 10).opacity(0.6) }
                row(reciter)
            }
        }
        .padding(6)
        .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous).stroke(P.track))
    }

    private func row(_ reciter: ResolvedReciter) -> some View {
        let key = reciter.ownerKey
        let current = listening.currentReciterKey == key
        let playing = current && listening.isPlaying
        let highlighted = current || (listening.currentReciterKey == nil && key == reciterKey)
        return HStack(spacing: 12) {
            WaqarReciterPhoto(key: key, size: 50)
            Text(reciter.title)
                .font(.body.weight(.semibold))
                .foregroundStyle(P.ink)
            Spacer(minLength: 8)
            Button { Task { await togglePlay(reciter) } } label: {
                Image(systemName: playing ? "pause.fill" : "play.fill")
                    .font(.subheadline)
                    .foregroundStyle(playing ? P.onAccent : P.accent)
                    .frame(width: 40, height: 40)
                    .background(playing ? P.accent : P.soft, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(playing ? tr("إيقاف {}", reciter.title) : tr("تشغيل {}", reciter.title))
            .accessibilityIdentifier("reciters.play.\(key)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(highlighted ? P.soft : Color.clear, in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
        .contentShape(Rectangle())
        // D136: the row opens the surah list with this reciter chosen; ▶ still plays straight away.
        .onTapGesture {
            reciterKey = key
            openSurahs = true
        }
        // One element that CONTAINS the ▶ button, so the row's id and traits do not replace the
        // button's own «reciters.play.<key>».
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(highlighted ? [.isSelected, .isButton] : .isButton)
        .accessibilityHint(tr("يفتح السور لاختيار ما تسمعه بصوته"))
        .accessibilityIdentifier("reciters.row.\(key)")
    }

    /// The reciter's last surah (or al-Fātiḥah); on the reciter already loaded it pauses or continues.
    private func togglePlay(_ reciter: ResolvedReciter) async {
        reciterKey = reciter.ownerKey
        if listening.currentReciterKey == reciter.ownerKey {
            listening.togglePause()
            return
        }
        let surah = listening.lastSurah(for: reciter) ?? listening.firstSurah(for: reciter)
        await listening.play(reciterKey: reciter.ownerKey, surah: surah)
    }
}

// MARK: - المفضلة

/// Favourite surahs (marked with ♡ in the surah index), played with the chosen reciter.
struct RecitationFavoritesView: View {
    @EnvironmentObject private var listening: WaqarListening
    @EnvironmentObject private var library: WaqarQuranLibrary
    @AppStorage("waqar.recitations.reciter") private var reciterKey = "yasser_aldossary"
    @State private var openPlayer = false
    private typealias P = WaqarHorizonPalette

    private var reciter: ResolvedReciter? {
        let listed = WaqarAudioStorage.reciters.filter { $0.status == .listed }
        return listed.first { $0.ownerKey == reciterKey } ?? listed.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let reciter {
                    Text(tr("بصوت {}", reciter.title))
                        .font(.subheadline)
                        .foregroundStyle(P.muted)
                }
                if listening.favorites.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "heart")
                            .font(.largeTitle)
                            .foregroundStyle(P.gold)
                            .accessibilityHidden(true)
                        Text(tr("لا توجد سور في المفضلة بعد"))
                            .font(.headline)
                        Text(tr("اضغط ♡ بجانب أي سورة في «فهرس السور» لتظهر هنا."))
                            .font(.subheadline)
                            .foregroundStyle(P.muted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(listening.favorites.enumerated()), id: \.element) { index, surah in
                            if index > 0 { Divider().padding(.horizontal, 10).opacity(0.6) }
                            row(surah)
                        }
                    }
                    .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
                }
            }
            .foregroundStyle(P.ink)
            .padding(16)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle(tr("المفضلة"))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { WaqarListeningBar { openPlayer = true } }
        .navigationDestination(isPresented: $openPlayer) { RecitationsView(openPlayer: true).waqarPage(.listening) }
    }

    private func row(_ surah: Int) -> some View {
        let title = library.surahTitle(surah)
        let available = reciter.map { $0.offersSurah(surah) && WaqarAudioGrantRegistry.track(reciterKey: $0.ownerKey, surah: surah) != nil } ?? false
        let playing = listening.currentTrack.map { $0.surahNumber == surah && $0.reciterKey == reciter?.ownerKey } == true
            && listening.isPlaying
        return HStack(spacing: 10) {
            Text(WaqarArabic.digits(surah))
                .font(.system(size: WaqarLook.text(11, .listening), weight: .bold))
                .foregroundStyle(P.goldInk)
                .frame(width: 30, height: 30)
                .background(P.goldSoft, in: WaqarOctagon())
                .accessibilityHidden(true)
            Text(title.isEmpty ? tr("السورة {}", WaqarArabic.digits(surah)) : title)
                .font(.custom(WaqarQuranLibrary.fontName, size: 17, relativeTo: .body))
                .lineLimit(1)
            Spacer(minLength: 4)
            Button { listening.toggleFavorite(surah) } label: {
                Image(systemName: "heart.fill")
                    .foregroundStyle(P.gold)
                    .frame(minWidth: 40, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("إزالة {} من المفضلة", title))
            Button {
                Task {
                    guard let reciter else { return }
                    if playing { listening.togglePause() } else { await listening.play(reciterKey: reciter.ownerKey, surah: surah) }
                }
            } label: {
                Image(systemName: playing ? "pause.circle.fill" : "play.circle")
                    .font(.title3)
                    .foregroundStyle(available ? P.accent : P.muted)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .disabled(!available)
            .accessibilityLabel(playing ? tr("إيقاف مؤقت {}", title) : tr("تشغيل {}", title))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
    }
}

// MARK: - Shared pieces

/// The green bar that follows the current recitation: reciter photo, surah, reciter, pause/play.
/// Tapping it opens the full player.
struct WaqarListeningBar: View {
    @EnvironmentObject private var listening: WaqarListening
    @EnvironmentObject private var library: WaqarQuranLibrary
    var onOpen: () -> Void
    private typealias P = WaqarHorizonPalette

    var body: some View {
        if !WaqarTabAccessory.isAvailable, let track = listening.currentTrack {
            HStack(spacing: 12) {
                Button(action: onOpen) {
                    HStack(spacing: 12) {
                        WaqarReciterPhoto(key: track.reciterKey, size: 44)
                            .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(11), style: .continuous).stroke(P.onAccent.opacity(0.5), lineWidth: 1.5))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(surahName(track.surahNumber))
                                .font(.subheadline.weight(.bold))
                                .lineLimit(1)
                            Text(WaqarAudioStorage.reciterName(track.reciterKey))
                                .font(.caption)
                                .opacity(0.85)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Image(systemName: "chevron.up")
                            .font(.footnote.weight(.semibold))
                            .opacity(0.9)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(tr("يفتح شاشة التشغيل الكاملة"))
                Button { listening.togglePause() } label: {
                    Image(systemName: listening.isPlaying ? "pause.fill" : "play.fill")
                        .font(.subheadline)
                        .frame(width: 38, height: 38)
                        .background(P.onAccent.opacity(0.18), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(listening.isPlaying ? tr("إيقاف مؤقت") : tr("متابعة"))
            }
            .foregroundStyle(P.onAccent)
            .padding(.horizontal, 12)
            .frame(height: 64)
            .background(P.accent, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
            .shadow(color: Color(hex: 0x24584A).opacity(0.3), radius: 10, y: 6)
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("recitation.listeningBar")
        }
    }

    private func surahName(_ number: Int) -> String {
        library.surahLabel(number)
    }
}

/// An owner-supplied reciter photo (asset «Reciter-<key>», D35) in a rounded square, or in a circle.
struct WaqarReciterPhoto: View {
    let key: String
    var size: CGFloat = 46
    var isRound = false
    /// D243: the panel's photo, drawn once it is on the phone.
    @ObservedObject private var pictures = WaqarPanelImages.shared

    var body: some View {
        Group {
            if let image = WaqarPanelReciters.photo(key) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Color(hex: 0xF4ECD8), Color(hex: 0xE7D7B2)], startPoint: .top, endPoint: .bottom)
                    .overlay(Image(systemName: "headphones").foregroundStyle(Color(hex: 0x6E5530)))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * (isRound ? 0.5 : 0.25), style: isRound ? .circular : .continuous))
        .accessibilityHidden(true)
    }
}
