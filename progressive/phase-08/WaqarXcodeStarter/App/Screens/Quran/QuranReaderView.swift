import SwiftUI
import UIKit
import WaqarQuranCore
import WaqarPresentationCore

/// Navigation inside the Quran tab.
enum QuranRoute: Hashable {
    case reader(page: Int, focus: WaqarVerseKey?)
    /// The mushaf the Quran tab opens on (D21): the last reading position, with a menu button that
    /// leads to the index, search, bookmarks and khatma instead of a back button.
    case mushaf(page: Int, focus: WaqarVerseKey?)
    case index
    case search
    case recitations
}

/// Mushaf-page reader over the official KFGQPC Hafs text. Frame «و», a mushaf in Waqar's theme
/// (owner, 2026-12-08, D207, replacing look «4» of D53): a dark green border of small gold florets, the
/// surah and the page in two cream cartouches above the paper, a floret-band surah heading, a verse action
/// bar, a page scrubber and a reading toolbar. Swipe sideways or use the page slider (tap the title) to turn pages.
/// Line breaks follow the screen, so it is NOT a facsimile of the printed Madinah page layout
/// (fifteen fixed lines need the KFGQPC word-layout data); this is stated on screen and in the docs.
struct QuranReaderView: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    @EnvironmentObject private var listening: WaqarListening
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    /// The appearance around the reader; the mushaf page itself always reads as paper (D31).
    @Environment(\.colorScheme) private var scheme
    /// Opened by the Quran tab itself (D21): the back button becomes «قائمة المصحف».
    private let isTabHome: Bool
    @State private var page: Int
    @State private var focus: WaqarVerseKey?
    @State private var confirming = false
    @State private var undoing = false
    /// The verse whose action bar is showing.
    @State private var actionVerse: WaqarVerse?
    @State private var scrub: Double
    @State private var copied = false
    /// The page slider above the capsule, opened by tapping the page number.
    @State private var showScrubber = false
    @AppStorage("waqar.reader.fontScale") private var fontScale = 1.0

    private static let paper = Color(hex: 0xFBF6E9)
    private static let paperEdge = Color(hex: 0xE3D2A6)
    private static let gold = Color(hex: 0xB5873F)
    private static let goldLight = Color(hex: 0xE3C995)
    private static let forest = Color(hex: 0x254D32)
    private static let ink = Color(hex: 0x25372B)
    private static let muted = Color(hex: 0x6B6459)
    private static let card = Color(hex: 0xFFFAF3)
    private static let track = Color(hex: 0xEFE6D3)
    private static let deep = Color(hex: 0x1F4A35)
    private static let cream = Color(hex: 0xFFF8EA)
    /// D207: the gold of the floret frame, its rules and its diamonds.
    private static let floretGold = Color(hex: 0xD6A954)
    private static let sizes: [(title: String, scale: Double)] =
        [("صغير", 0.88), ("متوسط", 1.0), ("كبير", 1.15), ("أكبر", 1.3)]

    init(page: Int, focus: WaqarVerseKey?, isTabHome: Bool = false) {
        self.isTabHome = isTabHome
        let clamped = min(max(page, 1), 604)
        _page = State(initialValue: clamped)
        _scrub = State(initialValue: Double(clamped))
        _focus = State(initialValue: focus)
    }

    /// A page is headings and paragraphs: a new surah closes the running paragraph.
    private enum Block: Identifiable {
        case heading(surah: Int)
        case paragraph([WaqarVerse])
        var id: String {
            switch self {
            case .heading(let surah): return "heading-\(surah)"
            case .paragraph(let verses): return verses.first?.key.anchorID ?? "empty"
            }
        }
    }

    private func blocks(_ verses: [WaqarVerse]) -> [Block] {
        var result: [Block] = []
        var run: [WaqarVerse] = []
        for verse in verses {
            if verse.ayah == 1 {
                if !run.isEmpty { result.append(.paragraph(run)); run = [] }
                result.append(.heading(surah: verse.surah))
            }
            run.append(verse)
        }
        if !run.isEmpty { result.append(.paragraph(run)) }
        return result
    }

    /// D31: the mushaf stays cream paper in dark mode, slightly dimmed so it does not glare at night.
    var body: some View {
        paperAppearance(reader)
    }

    private func paperAppearance(_ content: some View) -> some View {
        content
            .environment(\.colorScheme, .light)
            .brightness(scheme == .dark ? -0.06 : 0)
    }

    @ViewBuilder private var reader: some View {
        let verses = library.page(page)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 14) {
                    sheet(verses).id("page-top")
                }
                .padding(.horizontal, 10)
                .padding(.top, 6)
                .padding(.bottom, 16)
            }
            .background(Self.paper.ignoresSafeArea())
            // The controls float over the paper; as an inset the last lines still scroll clear of them.
            .safeAreaInset(edge: .bottom, spacing: 0) { floatingControls }
            // D123: no page arrows; a horizontal swipe turns the page (vertical scrolling is untouched).
            .simultaneousGesture(pageSwipe)
            .onAppear { reveal(verses, proxy: proxy) }
            .onChange(of: page) { _, newPage in
                focus = nil
                actionVerse = nil
                showScrubber = false
                scrub = Double(newPage)
                withAnimation(nil) { proxy.scrollTo("page-top", anchor: .top) }
                saveFirstVerse()
            }
        }
        .navigationTitle("الصفحة \(WaqarArabic.digits(page))")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Self.paper, for: .navigationBar)
        // D123 (2026-11-26): the native tab bar shows in the mushaf like on every other tab, and
        // on iOS 26.1+ its accessory carries the recitation player (D78).
        .navigationBarBackButtonHidden(isTabHome)
        .toolbar {
            if isTabHome {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "list.bullet")
                    }
                    .tint(Self.forest)
                    .accessibilityLabel("قائمة المصحف")
                    .accessibilityHint("الفهرس والبحث والعلامات والختمة")
                    .accessibilityIdentifier("reader.hub")
                }
            }
            ToolbarItem(placement: .principal) { titleView(verses) }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if let first = verses.first { addBookmark(first) }
                } label: {
                    Image(systemName: isPageBookmarked(verses) ? "bookmark.fill" : "bookmark")
                }
                .tint(Self.forest)
                .accessibilityLabel("إضافة علامة مرجعية لهذه الصفحة")
                .accessibilityIdentifier("reader.bookmarkPage")
            }
        }
        .confirmationDialog("هل أتممت قراءة الصفحة \(WaqarArabic.digits(page)) بالفعل؟",
                            isPresented: $confirming, titleVisibility: .visible) {
            Button("نعم، أتممت قراءتها") { Task { await session.confirmKhatma(page: page) } }
            Button("إلغاء", role: .cancel) { }
        }
        .confirmationDialog("التراجع عن تأكيد الصفحة \(WaqarArabic.digits(page))؟",
                            isPresented: $undoing, titleVisibility: .visible) {
            Button("نعم، تراجع عن التأكيد", role: .destructive) { Task { await session.undoKhatma(page: page) } }
            Button("إلغاء", role: .cancel) { }
        }
    }

    private func surahNames(_ verses: [WaqarVerse]) -> [String] {
        Array(Set(verses.map(\.surah))).sorted().map { library.surahTitle($0) }
    }

    /// D123: the title carries the page number; tapping it opens the page slider.
    private func titleView(_ verses: [WaqarVerse]) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.2)) { showScrubber.toggle() } } label: {
            VStack(spacing: 0) {
                Text(surahNames(verses).joined(separator: " · ") + " · " + WaqarArabic.digits(page))
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("الجزء \(WaqarArabic.digits(library.juz(forPage: page)))")
                    .font(.caption)
                    .foregroundStyle(Self.muted)
            }
            .foregroundStyle(Self.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("الصفحة \(WaqarArabic.digits(page))، \(surahNames(verses).joined(separator: " و"))")
        .accessibilityHint("يفتح شريط الانتقال إلى صفحة")
        .accessibilityIdentifier("reader.pageJump")
    }

    // MARK: - The illuminated page

    /// D207: a dark green border of gold florets around a gold-ruled paper page; the top band carries the
    /// surah and the page and juz in cream cartouches, the bottom band the page number.
    private func sheet(_ verses: [WaqarVerse]) -> some View {
        VStack(spacing: 0) {
            topBand(verses)
            VStack(spacing: 10) {
                ForEach(blocks(verses)) { block in
                    switch block {
                    case .heading(let surah):
                        surahHeading(surah)
                    case .paragraph(let run):
                        paragraph(run).id(block.id)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .background(Self.paper)
            .overlay(Rectangle().stroke(Self.forest, lineWidth: 0.7).padding(4).accessibilityHidden(true))
            .overlay(Rectangle().stroke(Self.floretGold, lineWidth: 1.8).accessibilityHidden(true))
            bottomBand
        }
        .padding(.horizontal, 14)
        .padding(.top, 5)
        .padding(.bottom, 5)
        .background { WaqarFloretFrame() }
        .shadow(color: Color(hex: 0x1F4A35).opacity(0.22), radius: 10, y: 6)
    }

    private var diamond: some View {
        Rectangle().fill(Self.floretGold).frame(width: 9, height: 9).rotationEffect(.degrees(45))
            .accessibilityHidden(true)
    }

    /// A cream cartouche with a gold rim, as the labels of the top and bottom bands.
    private func cartouche(_ content: some View) -> some View {
        content
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(Self.forest)
            .padding(.horizontal, 12)
            .frame(minHeight: 30)
            .background(Self.cream, in: Capsule())
            .overlay(Capsule().stroke(Self.floretGold, lineWidth: 1.3).accessibilityHidden(true))
    }

    private func topBand(_ verses: [WaqarVerse]) -> some View {
        HStack(alignment: .center, spacing: 10) {
            cartouche(
                Text(surahNames(verses).joined(separator: " · "))
                    .font(.custom(WaqarQuranLibrary.fontName, size: 17, relativeTo: .footnote))
                    .padding(.top, 3)
            )
            .frame(maxWidth: .infinity)
            diamond
            cartouche(
                Text("الصفحة \(WaqarArabic.digits(page)) · الجزء \(WaqarArabic.digits(library.juz(forPage: page)))")
                    .font(.footnote.weight(.semibold))
                    .accessibilityIdentifier("reader.pageLabel")
            )
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var bottomBand: some View {
        HStack(spacing: 12) {
            diamond
            cartouche(
                Text(verbatim: WaqarArabic.digits(page))
                    .font(WaqarBrandFont.time(size: 15, relativeTo: .subheadline, weight: .semibold, fallback: .subheadline))
                    .frame(minWidth: 36)
            )
            diamond
        }
        .padding(.top, 8)
        .padding(.bottom, 6)
        .accessibilityHidden(true)
    }

    private func surahHeading(_ surah: Int) -> some View {
        VStack(spacing: 8) {
            Text(library.surahTitle(surah))
                .font(.custom(WaqarQuranLibrary.fontName, size: 24, relativeTo: .title2))
                .foregroundStyle(Self.forest)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.top, 4)
                .padding(.vertical, 6)
                .padding(.horizontal, 30)
                .background {
                    Capsule().fill(Self.cream)
                    Capsule().stroke(Self.floretGold, lineWidth: 1.5)
                    Capsule().stroke(Self.forest, lineWidth: 0.8).padding(4)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                // D207: the heading is a band of the frame's florets with the name in a cream cartouche.
                .background {
                    WaqarFloretTile.fill
                        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                    RoundedRectangle(cornerRadius: 3, style: .continuous).stroke(Self.floretGold, lineWidth: 1.8)
                }
                .accessibilityAddTraits(.isHeader)
            if library.shouldShowBasmalaHeading(beforeSurah: surah), let basmala = library.basmalaHeading {
                Text(basmala)
                    .font(.custom(WaqarQuranLibrary.fontName, size: 24, relativeTo: .title2))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("بسم الله الرحمن الرحيم")
            }
        }
        .foregroundStyle(Self.ink)
        .padding(.top, 2)
    }

    /// Official Uthmani text exactly as published (end-of-ayah mark and number included), plus the
    /// display-only word joiner that keeps the mark on the line of the verse's last word.
    private func paragraph(_ run: [WaqarVerse]) -> some View {
        let first = run.first, last = run.last
        let detail = first.map { "\(library.surahTitle($0.surah))، الآيات \(WaqarArabic.digits($0.ayah)) إلى \(WaqarArabic.digits(last?.ayah ?? $0.ayah))" } ?? ""
        return WaqarMushafParagraph(
            runs: run.map { WaqarMushafParagraph.Run(key: $0.key, text: WaqarQuranLibrary.displayText($0.uthmaniText)) },
            focus: focus,
            typeSize: typeSize,
            fontScale: fontScale,
            accessibilityText: run.map(\.imlaeiText).joined(separator: "، "),
            accessibilityDetail: detail,
            onTap: { key in select(run.first { $0.key == key }, toggle: true) },
            onLongPress: { key in select(run.first { $0.key == key }, toggle: false) },
            onSwipe: { forward in turn(forward: forward) })
    }

    /// Tapping a verse highlights it and shows its actions; tapping it again clears both.
    private func select(_ verse: WaqarVerse?, toggle: Bool) {
        copied = false
        withAnimation(.easeInOut(duration: 0.18)) {
            if toggle, let verse, actionVerse?.key == verse.key {
                actionVerse = nil
                focus = nil
            } else {
                actionVerse = verse
                focus = verse?.key
            }
        }
    }

    private func turn(forward: Bool) {
        let target = page + (forward ? 1 : -1)
        guard (1...604).contains(target) else { return }
        page = target
    }

    // MARK: - Tools (owner, 2026-11-26, D123, option «د» without the arrows): a small capsule at the
    // side above the native tab bar; the page number sits in the title; swipe to turn pages.

    private var floatingControls: some View {
        VStack(spacing: 10) {
            if let verse = actionVerse { verseActions(verse) }
            if showScrubber { scrubber }
            // On iOS 26.1+ the player is the tab bar's accessory (D78); earlier systems keep the pill.
            if listening.currentTrack != nil && !WaqarTabAccessory.isAvailable { listeningPill }
            capsule
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .animation(.easeInOut(duration: 0.2), value: showScrubber)
        .animation(.easeInOut(duration: 0.25), value: listening.currentTrack?.id)
    }

    /// Listen, «أتممت», and «⋯» for search and the text size (pages turn by swiping, D123).
    private var capsule: some View {
        let confirmed = session.isKhatmaConfirmed(page: page)
        return HStack(spacing: 2) {
            Button(action: listen) { capsuleIcon("headphones") }
                .accessibilityLabel("استماع لسورة هذه الصفحة")
                .accessibilityIdentifier("reader.tool.listen")
            Button {
                if confirmed { undoing = true } else { confirming = true }
            } label: {
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(confirmed ? Color.white : Self.forest)
                    .frame(width: 28, height: 28)
                    .background {
                        if confirmed {
                            Circle().fill(LinearGradient(colors: [Color(hex: 0x3F8A63), Self.deep],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                        } else {
                            Circle().stroke(Self.forest, lineWidth: 1.8)
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(confirmed ? "الصفحة مؤكدة في الختمة" : "تأكيد إتمام قراءة هذه الصفحة")
            .accessibilityHint(confirmed ? "اضغط للتراجع عن التأكيد" : "")
            .accessibilityIdentifier("reader.confirmPage")
            Menu {
                Button { router.quranPath.append(.search) } label: {
                    Label("بحث", systemImage: "magnifyingglass")
                }
                .accessibilityIdentifier("reader.tool.search")
                Menu {
                    Picker("حجم الخط", selection: $fontScale) {
                        ForEach(Self.sizes, id: \.scale) { size in
                            Text(size.title).tag(size.scale)
                        }
                    }
                } label: {
                    Label("حجم الخط", systemImage: "textformat.size")
                }
                .accessibilityIdentifier("reader.tool.fontSize")
            } label: {
                capsuleIcon("ellipsis")
                    .background(Self.track, in: Circle())
                    .padding(2)
            }
            .accessibilityLabel("أدوات أخرى")
            .accessibilityIdentifier("reader.tool.more")
        }
        .buttonStyle(.plain)
        .foregroundStyle(Self.forest)
        .padding(4)
        .background(.ultraThinMaterial, in: Capsule())
        .background(Self.card.opacity(0.82), in: Capsule())
        .overlay(Capsule().stroke(Self.paperEdge, lineWidth: 1))
        .shadow(color: Color(hex: 0x4B3620).opacity(0.18), radius: 12, y: 6)
    }

    /// Like turning a mushaf's leaf: drag to the right for the next page, to the left for the previous.
    /// Only a clearly horizontal drag counts, so reading by scrolling up and down never turns a page.
    private var pageSwipe: some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { value in
                let dx = value.translation.width, dy = value.translation.height
                guard abs(dx) > 60, abs(dx) > abs(dy) * 1.5 else { return }
                if dx > 0, page < 604 { page += 1 } else if dx < 0, page > 1 { page -= 1 }
            }
    }

    private func capsuleIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.body.weight(.medium))
            .frame(width: 40, height: 40)
            .contentShape(Rectangle())
    }

    /// The recitation that is playing, as a small dark pill over the paper.
    @ViewBuilder private var listeningPill: some View {
        if let track = listening.currentTrack {
            HStack(spacing: 6) {
                Button { listening.togglePause() } label: {
                    Image(systemName: listening.isPlaying ? "pause.fill" : "play.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Self.deep)
                        .frame(width: 28, height: 28)
                        .background(Self.cream, in: Circle())
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(listening.isPlaying ? "إيقاف مؤقت" : "متابعة")
                .accessibilityIdentifier("reader.player.toggle")
                Button { router.openPlayer() } label: {
                    HStack(spacing: 8) {
                        WaqarListeningWave(active: listening.isPlaying)
                        Text("\(surahName(track.surahNumber)) · \(WaqarAudioStorage.reciterName(track.reciterKey))")
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }
                    .frame(minHeight: 40)
                    .contentShape(Rectangle())
                }
                .accessibilityHint("يفتح شاشة التشغيل الكاملة")
                .accessibilityIdentifier("reader.player.open")
                Button { listening.player.stop() } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Self.goldLight)
                        .frame(width: 34, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("إيقاف التلاوة")
                .accessibilityIdentifier("reader.player.stop")
            }
            .buttonStyle(.plain)
            .foregroundStyle(Self.cream)
            .padding(.horizontal, 4)
            .background(Self.deep.opacity(0.96), in: Capsule())
            .shadow(color: Self.deep.opacity(0.35), radius: 10, y: 5)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("reader.player")
        }
    }

    private func surahName(_ number: Int) -> String {
        let name = RecitationsView.plain(library.surah(number)?.nameArabic ?? "")
        return name.isEmpty ? "السورة " + WaqarArabic.digits(number) : "سورة " + name
    }

    /// «استماع» plays this page's surah right here, with the reciter playing now or listened to last.
    /// With no reciter chosen yet (or none licensed for this surah) it opens the recitations to pick one.
    private func listen() {
        guard let surah = library.page(page).first?.surah else { return }
        if let track = listening.currentTrack, track.surahNumber == surah {
            if !listening.isPlaying { listening.togglePause() }
            return
        }
        if let key = listening.currentReciterKey ?? listening.resume?.reciterKey,
           WaqarAudioGrantRegistry.track(reciterKey: key, surah: surah) != nil {
            Task { await listening.play(reciterKey: key, surah: surah) }
        } else {
            router.quranPath.append(.recitations)
        }
    }

    private func verseActions(_ verse: WaqarVerse) -> some View {
        VStack(spacing: 4) {
            Text("\(library.surahTitle(verse.surah)) — الآية \(WaqarArabic.digits(verse.ayah))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Self.goldLight)
            HStack(spacing: 0) {
                actionButton("حفظ الموضع", symbol: "mappin.and.ellipse") {
                    Task { await session.saveReadingPosition(surah: verse.surah, ayah: verse.ayah, page: verse.page) }
                    actionVerse = nil
                }
                .accessibilityIdentifier("reader.verse.save")
                actionButton("علامة", symbol: "bookmark") {
                    addBookmark(verse)
                    actionVerse = nil
                }
                .accessibilityIdentifier("reader.verse.bookmark")
                NavigationLink(value: QuranRoute.recitations) {
                    actionLabel("استماع", symbol: "headphones")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("reader.verse.listen")
                actionButton(copied ? "نُسخت" : "نسخ", symbol: copied ? "checkmark" : "doc.on.doc") {
                    UIPasteboard.general.string =
                        "\(verse.uthmaniText) [\(library.surahTitle(verse.surah)): \(WaqarArabic.digits(verse.ayah))]"
                    copied = true
                }
                .accessibilityIdentifier("reader.verse.copy")
            }
        }
        .foregroundStyle(Color(hex: 0xFFF8EA))
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(Color(hex: 0x1F4A35), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: Color(hex: 0x1F4A35).opacity(0.3), radius: 10, y: 5)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reader.verseActions")
    }

    private func actionLabel(_ title: String, symbol: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol).font(.body).accessibilityHidden(true)
            Text(title).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
    }

    private func actionButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { actionLabel(title, symbol: symbol) }
            .buttonStyle(.plain)
    }

    /// A slider across the 604 pages; the page changes when the finger lifts.
    private var scrubber: some View {
        HStack(spacing: 10) {
            Slider(value: $scrub, in: 1...604, step: 1, onEditingChanged: { editing in
                if !editing { page = Int(scrub) }
            })
            .tint(Self.gold)
            .accessibilityLabel("الانتقال إلى صفحة")
            .accessibilityValue("الصفحة \(WaqarArabic.digits(Int(scrub)))")
            .accessibilityIdentifier("reader.scrubber")
            Text(verbatim: "\(WaqarArabic.digits(Int(scrub))) / 604")
                .font(WaqarBrandFont.time(size: 13, relativeTo: .caption, weight: .medium, fallback: .caption))
                .foregroundStyle(Self.muted)
                .monospacedDigit()
                .frame(minWidth: 62)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Self.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Self.paperEdge, lineWidth: 1))
        .shadow(color: Color(hex: 0x4B3620).opacity(0.14), radius: 10, y: 4)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func reveal(_ verses: [WaqarVerse], proxy: ScrollViewProxy) {
        if let focus, verses.contains(where: { $0.key == focus }) {
            // Paragraphs are the scroll targets; the focused verse is highlighted inside its paragraph.
            if let block = blocks(verses).first(where: {
                if case .paragraph(let run) = $0 { return run.contains { $0.key == focus } } else { return false }
            }) {
                proxy.scrollTo(block.id, anchor: .top)
            }
            Task { await session.saveReadingPosition(surah: focus.surah, ayah: focus.ayah, page: page) }
        } else {
            saveFirstVerse()
        }
    }

    /// Opening a page records where the reader is; it never confirms khatma progress.
    private func saveFirstVerse() {
        guard let first = library.page(page).first else { return }
        Task { await session.saveReadingPosition(surah: first.surah, ayah: first.ayah, page: first.page) }
    }

    private func addBookmark(_ verse: WaqarVerse) {
        let label = "\(library.surahTitle(verse.surah)) — الآية \(WaqarArabic.digits(verse.ayah))"
        Task { await session.addBookmark(label: label, surah: verse.surah, ayah: verse.ayah, page: verse.page) }
    }

    private func isPageBookmarked(_ verses: [WaqarVerse]) -> Bool {
        guard let first = verses.first else { return false }
        return session.isBookmarked(surah: first.surah, ayah: first.ayah)
    }
}

/// D207: the reader's border, dark green with a gold rim and a field of small gold florets.
private struct WaqarFloretFrame: View {
    var body: some View {
        let outer = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let inner = RoundedRectangle(cornerRadius: 9, style: .continuous)
        ZStack {
            outer.fill(Color(hex: 0x1E4029))
            WaqarFloretTile.fill
                .clipShape(inner)
                .padding(4)
            inner.stroke(Color(hex: 0xD6A954), lineWidth: 1.2).padding(2.5)
        }
        .accessibilityHidden(true)
    }
}

/// A 14-point tile: four gold petals around a pale centre on Waqar's forest green, repeated as a pattern.
enum WaqarFloretTile {
    static let size: CGFloat = 14

    static let image: UIImage = {
        let side = size
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor(red: 0x25 / 255, green: 0x4D / 255, blue: 0x32 / 255, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: side, height: side))
            cg.setFillColor(UIColor(red: 0xD6 / 255, green: 0xA9 / 255, blue: 0x54 / 255, alpha: 1).cgColor)
            let c = side / 2
            cg.fillEllipse(in: CGRect(x: c - 1.6, y: c - 5.7, width: 3.2, height: 5))
            cg.fillEllipse(in: CGRect(x: c - 1.6, y: c + 0.7, width: 3.2, height: 5))
            cg.fillEllipse(in: CGRect(x: c - 5.7, y: c - 1.6, width: 5, height: 3.2))
            cg.fillEllipse(in: CGRect(x: c + 0.7, y: c - 1.6, width: 5, height: 3.2))
            cg.setFillColor(UIColor(red: 0xF3 / 255, green: 0xE3 / 255, blue: 0xB5 / 255, alpha: 1).cgColor)
            cg.fillEllipse(in: CGRect(x: c - 1.4, y: c - 1.4, width: 2.8, height: 2.8))
        }
    }()

    static var fill: some View {
        Image(uiImage: image)
            .resizable(resizingMode: .tile)
            .accessibilityHidden(true)
    }
}

/// Four small bars that move while a recitation plays (still with Reduce Motion or when paused).
private struct WaqarListeningWave: View {
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let moving = active && !reduceMotion
        TimelineView(.animation(minimumInterval: 0.1, paused: !moving)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule()
                        .fill(Color(hex: 0xE3C995))
                        .frame(width: 2, height: moving ? 5 + 8 * abs(sin(t * 4 + Double(i) * 0.9)) : 6)
                }
            }
            .frame(height: 14)
        }
        .accessibilityHidden(true)
    }
}
