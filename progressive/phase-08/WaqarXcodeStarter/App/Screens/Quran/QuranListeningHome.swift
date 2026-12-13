import SwiftUI
import UIKit
import WaqarAudioCatalogCore
import WaqarAudioPlaybackCore
import WaqarPresentationCore
import WaqarQuranCore

/// «التلاوات · القراءة» at the top of the Quran tab (owner, 2026-11-04, from the owner's reference
/// image). The choice is remembered.
enum QuranMode: String {
    case listening, reading
    static let storageKey = "waqar.quran.mode"
}

/// The listening side of the Quran tab: «متابعة الاستماع» with where the user stopped, four tiles
/// (فهرس السور · قائمة القراء · المفضلة · التنزيلات) and a verse about the Quran from the official
/// text. Every recitation still needs a verified grant (D28); no source or rights line here, those
/// live in «الحقوق والتراخيص».
struct QuranListeningHome: View {
    @EnvironmentObject private var listening: WaqarListening
    @EnvironmentObject private var library: WaqarQuranLibrary
    @AppStorage("waqar.recitations.reciter") private var reciterKey = "yasser_aldossary"
    private typealias P = WaqarHorizonPalette

    var body: some View {
        VStack(spacing: 12) {
            resumeCard
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                tile("فهرس السور", symbol: "list.bullet", id: "listen.index") { RecitationsView() }
                tile("قائمة القراء", symbol: "headphones", id: "listen.reciters") { RecitersListView() }
                tile("المفضلة", symbol: "bookmark", id: "listen.favorites") { RecitationFavoritesView() }
                tile("التنزيلات", symbol: "arrow.down.to.line", id: "listen.downloads") { RecitationsView(filter: .downloaded) }
            }
            verseCard
        }
    }

    // MARK: - متابعة الاستماع

    private var resumeCard: some View {
        let saved = listening.resume
        let live = saved != nil && saved?.trackID == listening.player.currentTrackID
        let position = live ? listening.player.position : (saved?.position ?? 0)
        let duration = live ? listening.player.duration : (saved?.duration ?? 0)
        let playing = live && listening.isPlaying
        return HStack(spacing: 12) {
            WaqarRecitationCover()
                .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 3) {
                Text(saved == nil ? "ابدأ الاستماع" : "متابعة الاستماع")
                    .font(.subheadline.weight(.bold))
                Text(subtitle(saved))
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if duration > 0 {
                    HStack(spacing: 8) {
                        Text(clock(position))
                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule().fill(P.track)
                                Capsule().fill(P.accent)
                                    .frame(width: max(3, proxy.size.width * min(1, position / duration)))
                            }
                        }
                        .frame(height: 3)
                        Text(clock(duration))
                    }
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(P.muted)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
                }
            }
            Spacer(minLength: 4)
            Button {
                Task {
                    if saved == nil {
                        await startFirstListen()
                    } else if live {
                        listening.togglePause()
                    } else {
                        await listening.resumeLast()
                    }
                }
            } label: {
                Image(systemName: playing ? "pause.fill" : "play.fill")
                    .font(.subheadline)
                    .foregroundStyle(P.onAccent)
                    .frame(width: 30, height: 30)
                    .background(P.accent, in: Circle())
                    .padding(6)
                    .background(P.soft, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(playing ? "إيقاف مؤقت" : (saved == nil ? "ابدأ الاستماع" : "متابعة الاستماع"))
            .accessibilityValue(subtitle(saved))
            .accessibilityIdentifier("listen.resume")
        }
        .foregroundStyle(P.ink)
        .padding(12)
        .background(P.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(P.track))
        .shadow(color: Color(hex: 0x3C321E).opacity(0.05), radius: 8, y: 4)
    }

    /// «سورة الملك · ياسر الدوسري», or the chosen reciter's first surah before any listening.
    private func subtitle(_ saved: WaqarListening.Resume?) -> String {
        if let saved {
            return surahLabel(saved.surah) + " · " + WaqarAudioStorage.reciterName(saved.reciterKey)
        }
        let reciter = chosenReciter
        let first = reciter.map { listening.firstSurah(for: $0) } ?? 1
        return surahLabel(first) + " · " + (reciter?.nameArabic ?? "")
    }

    private var chosenReciter: ResolvedReciter? {
        let listed = WaqarAudioStorage.reciters.filter { $0.status == .listed }
        return listed.first { $0.ownerKey == reciterKey } ?? listed.first
    }

    private func startFirstListen() async {
        guard let reciter = chosenReciter else { return }
        await listening.play(reciterKey: reciter.ownerKey, surah: listening.firstSurah(for: reciter))
    }

    private func surahLabel(_ number: Int) -> String {
        let name = RecitationsView.plain(library.surah(number)?.nameArabic ?? "")
        return name.isEmpty ? "السورة " + WaqarArabic.digits(number) : "سورة " + name
    }

    private func clock(_ seconds: Double) -> String {
        let total = Int(seconds.rounded(.down))
        return WaqarArabic.digits(String(format: "%d:%02d", total / 60, total % 60))
    }

    // MARK: - Tiles

    private func tile<Destination: View>(_ title: String, symbol: String, id: String,
                                         @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            VStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.title3)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.bold))
            }
            .foregroundStyle(P.ink)
            .frame(maxWidth: .infinity, minHeight: 74)
            .background(P.goldSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    // MARK: - Verse

    /// Al-Isrāʾ 17:9, about the Quran itself, read from the bundled official text.
    @ViewBuilder private var verseCard: some View {
        if let verse = library.verse(WaqarVerseKey(surah: 17, ayah: 9)) {
            VStack(spacing: 6) {
                Text(WaqarQuranLibrary.displayText(verse.uthmaniText))
                    .font(.custom(WaqarQuranLibrary.fontName, size: 19, relativeTo: .body))
                    .lineSpacing(6)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("سورة " + RecitationsView.plain(library.surah(17)?.nameArabic ?? "") + " · آية " + WaqarArabic.digits(9))
                    .font(.caption)
                    .foregroundStyle(P.muted)
            }
            .foregroundStyle(P.ink)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 26)
            .frame(maxWidth: .infinity)
            .background {
                ZStack(alignment: .bottom) {
                    LinearGradient(colors: [P.goldSoft.opacity(0.7), P.soft], startPoint: .top, endPoint: .bottom)
                    WaqarHills().fill(P.track).frame(height: 30)
                    WaqarHills(phase: 0.5).fill(P.soft.opacity(0.9)).frame(height: 18)
                }
                .accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityElement(children: .combine)
        }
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
                NavigationLink { RecitationsView() } label: {
                    HStack {
                        Text("اختيار سورة للاستماع")
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.left")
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
        .navigationDestination(isPresented: $openPlayer) { RecitationsView(openPlayer: true) }
        .navigationDestination(isPresented: $openSurahs) { RecitationsView() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.right")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(P.ink)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("رجوع")
                Text("التلاوات")
                    .font(.title.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
            }
            Text("استمع إلى القرآن بأصوات قراء معتمدين")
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
        .background(P.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(P.track))
    }

    private func row(_ reciter: ResolvedReciter) -> some View {
        let key = reciter.ownerKey
        let current = listening.currentReciterKey == key
        let playing = current && listening.isPlaying
        let highlighted = current || (listening.currentReciterKey == nil && key == reciterKey)
        return HStack(spacing: 12) {
            WaqarReciterPhoto(key: key, size: 50)
            Text(reciter.nameArabic)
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
            .accessibilityLabel((playing ? "إيقاف " : "تشغيل ") + reciter.nameArabic)
            .accessibilityIdentifier("reciters.play.\(key)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(highlighted ? P.soft : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
        .accessibilityHint("يفتح السور لاختيار ما تسمعه بصوته")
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
                    Text("بصوت " + reciter.nameArabic)
                        .font(.subheadline)
                        .foregroundStyle(P.muted)
                }
                if listening.favorites.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "heart")
                            .font(.largeTitle)
                            .foregroundStyle(P.gold)
                            .accessibilityHidden(true)
                        Text("لا توجد سور في المفضلة بعد")
                            .font(.headline)
                        Text("اضغط ♡ بجانب أي سورة في «فهرس السور» لتظهر هنا.")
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
                    .background(P.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
            .foregroundStyle(P.ink)
            .padding(16)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle("المفضلة")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { WaqarListeningBar { openPlayer = true } }
        .navigationDestination(isPresented: $openPlayer) { RecitationsView(openPlayer: true) }
    }

    private func row(_ surah: Int) -> some View {
        let title = library.surahTitle(surah)
        let available = reciter.map { $0.offersSurah(surah) && WaqarAudioGrantRegistry.track(reciterKey: $0.ownerKey, surah: surah) != nil } ?? false
        let playing = listening.currentTrack.map { $0.surahNumber == surah && $0.reciterKey == reciter?.ownerKey } == true
            && listening.isPlaying
        return HStack(spacing: 10) {
            Text(WaqarArabic.digits(surah))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(P.goldInk)
                .frame(width: 30, height: 30)
                .background(P.goldSoft, in: WaqarOctagon())
                .accessibilityHidden(true)
            Text(title.isEmpty ? "السورة " + WaqarArabic.digits(surah) : title)
                .font(.custom(WaqarQuranLibrary.fontName, size: 17, relativeTo: .body))
                .lineLimit(1)
            Spacer(minLength: 4)
            Button { listening.toggleFavorite(surah) } label: {
                Image(systemName: "heart.fill")
                    .foregroundStyle(P.gold)
                    .frame(minWidth: 40, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("إزالة " + title + " من المفضلة")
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
            .accessibilityLabel((playing ? "إيقاف مؤقت " : "تشغيل ") + title)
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
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(P.onAccent.opacity(0.5), lineWidth: 1.5))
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
                .accessibilityHint("يفتح شاشة التشغيل الكاملة")
                Button { listening.togglePause() } label: {
                    Image(systemName: listening.isPlaying ? "pause.fill" : "play.fill")
                        .font(.subheadline)
                        .frame(width: 38, height: 38)
                        .background(P.onAccent.opacity(0.18), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(listening.isPlaying ? "إيقاف مؤقت" : "متابعة")
            }
            .foregroundStyle(P.onAccent)
            .padding(.horizontal, 12)
            .frame(height: 64)
            .background(P.accent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Color(hex: 0x24584A).opacity(0.3), radius: 10, y: 6)
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("recitation.listeningBar")
        }
    }

    private func surahName(_ number: Int) -> String {
        let name = RecitationsView.plain(library.surah(number)?.nameArabic ?? "")
        return name.isEmpty ? "السورة " + WaqarArabic.digits(number) : "سورة " + name
    }
}

/// An owner-supplied reciter photo (asset «Reciter-<key>», D35) in a rounded square.
struct WaqarReciterPhoto: View {
    let key: String
    var size: CGFloat = 46

    var body: some View {
        Group {
            if let image = UIImage(named: "Reciter-" + key) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Color(hex: 0xF4ECD8), Color(hex: 0xE7D7B2)], startPoint: .top, endPoint: .bottom)
                    .overlay(Image(systemName: "headphones").foregroundStyle(Color(hex: 0x6E5530)))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// The «متابعة الاستماع» cover: deep green with a gold eight-point star (an original drawing).
struct WaqarRecitationCover: View {
    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let gold = Color(hex: 0xE3C88C)
            func star(_ r: CGFloat) -> Path {
                var path = Path()
                for i in 0..<16 {
                    let a = CGFloat(i) * .pi / 8 - .pi / 2
                    let radius: CGFloat = i % 2 == 0 ? r : r * 0.62
                    let point = CGPoint(x: c.x + radius * cos(a), y: c.y + radius * sin(a))
                    if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                path.closeSubpath()
                return path
            }
            let inset = side * 0.08
            context.stroke(Path(roundedRect: CGRect(x: inset, y: inset, width: side - inset * 2, height: side - inset * 2),
                                cornerRadius: side * 0.1), with: .color(gold.opacity(0.6)), lineWidth: 1)
            context.stroke(star(side * 0.36), with: .color(gold), lineWidth: 1.3)
            context.fill(star(side * 0.23), with: .color(gold.opacity(0.3)))
            context.stroke(star(side * 0.23), with: .color(gold), lineWidth: 1)
            let dot = side * 0.04
            context.fill(Path(ellipseIn: CGRect(x: c.x - dot, y: c.y - dot, width: dot * 2, height: dot * 2)),
                         with: .color(Color(hex: 0xF1DCA8)))
        }
        .background(LinearGradient(colors: [Color(hex: 0x2F6E58), Color(hex: 0x1E4B3E)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: Color(hex: 0x1E4B3E).opacity(0.25), radius: 5, y: 3)
        .accessibilityHidden(true)
    }
}

/// Soft rolling hills at the foot of the verse card.
struct WaqarHills: Shape {
    var phase: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width, h = rect.height
        path.move(to: CGPoint(x: 0, y: h * (0.55 - phase * 0.2)))
        path.addCurve(to: CGPoint(x: w * 0.5, y: h * (0.4 + phase * 0.2)),
                      control1: CGPoint(x: w * 0.15, y: h * 0.1), control2: CGPoint(x: w * 0.3, y: h * 0.7))
        path.addCurve(to: CGPoint(x: w, y: h * 0.3),
                      control1: CGPoint(x: w * 0.7, y: h * 0.1), control2: CGPoint(x: w * 0.85, y: h * 0.5))
        path.addLine(to: CGPoint(x: w, y: h))
        path.addLine(to: CGPoint(x: 0, y: h))
        path.closeSubpath()
        return path
    }
}

/// The Quran tab's header art: an arch with two minarets, a dome and a palm in soft sepia that
/// fades into the page (an original drawing). Drawn left-to-right; it is geometry.
struct WaqarQuranHeroArt: View {
    private typealias P = WaqarHorizonPalette

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let ink = P.gold
            // Two minarets (shaft, pointed cap, balcony) and a dome.
            func minaret(x: CGFloat, top: CGFloat, width: CGFloat) -> Path {
                var path = Path(CGRect(x: x, y: top, width: width, height: h - top))
                path.move(to: CGPoint(x: x, y: top))
                path.addLine(to: CGPoint(x: x + width / 2, y: top - width * 2))
                path.addLine(to: CGPoint(x: x + width, y: top))
                path.closeSubpath()
                path.addRect(CGRect(x: x - width * 0.3, y: top + (h - top) * 0.25, width: width * 1.6, height: 3))
                return path
            }
            context.fill(minaret(x: w * 0.5, top: h * 0.28, width: w * 0.045), with: .color(ink.opacity(0.28)))
            context.fill(minaret(x: w * 0.64, top: h * 0.38, width: w * 0.04), with: .color(ink.opacity(0.28)))
            var dome = Path()
            dome.move(to: CGPoint(x: w * 0.3, y: h))
            dome.addLine(to: CGPoint(x: w * 0.3, y: h * 0.7))
            dome.addQuadCurve(to: CGPoint(x: w * 0.56, y: h * 0.7), control: CGPoint(x: w * 0.43, y: h * 0.42))
            dome.addLine(to: CGPoint(x: w * 0.56, y: h))
            dome.closeSubpath()
            context.fill(dome, with: .color(ink.opacity(0.22)))
            // A palm.
            var trunk = Path()
            trunk.move(to: CGPoint(x: w * 0.17, y: h))
            trunk.addQuadCurve(to: CGPoint(x: w * 0.22, y: h * 0.52), control: CGPoint(x: w * 0.17, y: h * 0.75))
            context.stroke(trunk, with: .color(ink.opacity(0.3)), lineWidth: 2.5)
            let crown = CGPoint(x: w * 0.22, y: h * 0.52)
            let leaves: [(CGFloat, CGFloat)] = [(-0.16, 0.08), (-0.12, -0.08), (0.02, -0.12), (0.14, -0.06), (0.17, 0.07)]
            for (dx, dy) in leaves {
                var leaf = Path()
                leaf.move(to: crown)
                leaf.addQuadCurve(to: CGPoint(x: crown.x + w * dx, y: crown.y + h * dy + h * 0.06),
                                  control: CGPoint(x: crown.x + w * dx * 0.5, y: crown.y + h * dy - h * 0.04))
                context.stroke(leaf, with: .color(ink.opacity(0.3)), lineWidth: 2)
            }
            // The arch framing it.
            var arch = Path()
            arch.move(to: CGPoint(x: w * 0.08, y: h))
            arch.addLine(to: CGPoint(x: w * 0.08, y: h * 0.42))
            arch.addQuadCurve(to: CGPoint(x: w * 0.92, y: h * 0.42), control: CGPoint(x: w * 0.5, y: -h * 0.25))
            arch.addLine(to: CGPoint(x: w * 0.92, y: h))
            context.stroke(arch, with: .color(ink.opacity(0.3)), lineWidth: 5)
        }
        .mask {
            LinearGradient(colors: [.black, .black.opacity(0.6), .clear], startPoint: .leading, endPoint: .trailing)
                .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}
