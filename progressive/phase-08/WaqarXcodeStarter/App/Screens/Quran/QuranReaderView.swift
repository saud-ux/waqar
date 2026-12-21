import SwiftUI
import UIKit
import WaqarQuranCore
import WaqarPresentationCore
import WaqarWords

/// Navigation inside the Quran tab.
enum QuranRoute: Hashable {
    case reader(page: Int, focus: WaqarVerseKey?)
    /// The mushaf the Quran tab opens on (D21): the last reading position, with a menu button that
    /// leads to the index, search, bookmarks and khatma instead of a back button.
    case mushaf(page: Int, focus: WaqarVerseKey?)
    /// «الفهرس» as a page of its own, with the field ready.
    case search
    case recitations
}

/// Mushaf-page reader over the official KFGQPC Hafs text. Look «4» with tools «5» (owner-approved
/// 2026-11-10, D53): a green and gold illuminated frame, an ornamental surah plaque, a verse action
/// bar, a page scrubber and a reading toolbar. Tap a page's edge, pull it sideways or use the page slider (tap the title) to turn pages.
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
    /// D234: the Quran's meanings in the app's language; nil in Arabic and until they are read.
    @State private var meanings: WaqarQuranMeanings?
    /// The height the shown meaning needs; a long one scrolls in at most 180 points between its title and credit.
    @State private var meaningHeight: CGFloat = 0
    @State private var scrub: Double
    @State private var copied = false
    /// The page slider above the capsule, opened by tapping the page number.
    @State private var showScrubber = false
    /// One swipe turns one page, though both the text and the page around it hear it.
    @State private var turnGate = WaqarPageTurnGate()
    @GestureState private var isDragging = false
    /// The page that is turning, and how far it has come.
    @State private var turn: WaqarPageTurn?
    @State private var pull = WaqarPagePull()
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
    private static let cover = LinearGradient(colors: [Color(hex: 0x2B5A3C), Color(hex: 0x143524)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing)
    private static var sizes: [(title: String, scale: Double)] {
        [(tr("صغير"), 0.88), (tr("متوسط"), 1.0), (tr("كبير"), 1.15), (tr("أكبر"), 1.3)]
    }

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
            // Read as the mushaf opens, so the first verse touched already has its meaning.
            .task(id: WaqarWords.language) { meanings = await WaqarMeaningsCache.shared.meanings(WaqarWords.language) }
    }

    private func paperAppearance(_ content: some View) -> some View {
        content
            .environment(\.colorScheme, .light)
            .brightness(scheme == .dark ? -0.06 : 0)
    }

    @ViewBuilder private var reader: some View {
        let verses = library.page(page)
        ScrollViewReader { proxy in
            GeometryReader { space in
                ZStack {
                    // Known by its number, the page that comes in stays as it is once it has arrived.
                    ForEach(turn?.pages ?? [page], id: \.self) { number in
                        leaf(number, height: space.size.height, proxy: proxy)
                            .environment(\.layoutDirection, layoutDirection)
                            .modifier(WaqarTurningPage(pull: pull, turn: turn, page: number, width: space.size.width))
                            .accessibilityHidden(number != page)
                    }
                    WaqarEdgeMarks(pull: pull, turn: turn, page: page)
                }
                // A tap or a pull at the edge turns the page (vertical scrolling is untouched).
                .simultaneousGesture(pagePull(width: space.size.width))
            }
            // Screen directions: the next page is always the one on the left.
            .environment(\.layoutDirection, .leftToRight)
            .background(Self.paper.ignoresSafeArea())
            // The controls float over the paper; as an inset the last lines still scroll clear of them.
            .safeAreaInset(edge: .bottom, spacing: 0) { floatingControls }
            .onChange(of: isDragging) { _, isDragging in
                // The system took the touch away without a last word: the page goes back.
                if !isDragging { release(turns: false) }
            }
            .onChange(of: page) { _, newPage in
                focus = nil
                actionVerse = nil
                showScrubber = false
                scrub = Double(newPage)
                saveFirstVerse()
            }
        }
        .navigationTitle(tr("الصفحة {}", WaqarArabic.digits(page)))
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
                    .accessibilityLabel(tr("قائمة المصحف"))
                    .accessibilityHint(tr("الفهرس والبحث والعلامات والختمة"))
                    .accessibilityIdentifier("reader.hub")
                }
            }
            ToolbarItem(placement: .principal) { titleView(verses) }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if let first = verses.first { toggleBookmark(first) }
                } label: {
                    Image(systemName: isPageBookmarked(verses) ? "bookmark.fill" : "bookmark")
                }
                .tint(Self.forest)
                .accessibilityLabel(isPageBookmarked(verses) ? tr("إزالة العلامة المرجعية من هذه الصفحة") : tr("إضافة علامة مرجعية لهذه الصفحة"))
                .accessibilityIdentifier("reader.bookmarkPage")
            }
        }
        .confirmationDialog(tr("هل أتممت قراءة الصفحة {} بالفعل؟", WaqarArabic.digits(page)),
                            isPresented: $confirming, titleVisibility: .visible) {
            Button(tr("نعم، أتممت قراءتها")) { Task { await session.confirmKhatma(page: page) } }
            Button(tr("إلغاء"), role: .cancel) { }
        }
        .confirmationDialog(tr("التراجع عن تأكيد الصفحة {}؟", WaqarArabic.digits(page)),
                            isPresented: $undoing, titleVisibility: .visible) {
            Button(tr("نعم، تراجع عن التأكيد"), role: .destructive) { Task { await session.undoKhatma(page: page) } }
            Button(tr("إلغاء"), role: .cancel) { }
        }
    }

    /// One page with its own scroll place, and a tap area at each edge that leads somewhere.
    private func leaf(_ number: Int, height: CGFloat, proxy: ScrollViewProxy) -> some View {
        ScrollView {
            sheet(number)
                .padding(.horizontal, 10)
                .padding(.top, 6)
                .padding(.bottom, 16)
                .frame(minHeight: height, alignment: .top)
                .overlay {
                    HStack(spacing: 0) {
                        if number < 604 { edge(forward: true) }
                        Spacer(minLength: 0)
                        if number > 1 { edge(forward: false) }
                    }
                    .environment(\.layoutDirection, .leftToRight)
                }
        }
        .scrollDisabled(turn != nil)
        .onAppear {
            if let turn {
                if turn.isTap, turn.to == number { settle(turn, turns: true) }
            } else {
                reveal(library.page(number), proxy: proxy)
            }
        }
    }

    private func edge(forward: Bool) -> some View {
        Button { flip(forward: forward) } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(WaqarEdgeButtonStyle(pull: pull, forward: forward))
            .frame(width: WaqarEdgePull.edgeWidth)
            .accessibilityLabel(forward ? tr("الصفحة التالية") : tr("الصفحة السابقة"))
            .accessibilityIdentifier(forward ? "reader.edge.next" : "reader.edge.previous")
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
                Text(tr("الجزء {}", WaqarArabic.digits(library.juz(forPage: page))))
                    .font(.caption)
                    .foregroundStyle(Self.muted)
            }
            .foregroundStyle(Self.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tr("الصفحة {}، {}", WaqarArabic.digits(page), surahNames(verses).joined(separator: tr(" و"))))
        .accessibilityHint(tr("يفتح شريط الانتقال إلى صفحة"))
        .accessibilityIdentifier("reader.pageJump")
    }

    // MARK: - The illuminated page

    /// Green cover frame with a gold-ruled paper page inside; the bands carry surah, juz and page number.
    private func sheet(_ number: Int) -> some View {
        let verses = library.page(number)
        return VStack(spacing: 0) {
            topBand(verses, page: number)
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
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(Self.paper, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(Self.paperEdge, lineWidth: 1).padding(4))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(Color(hex: 0xD6A954), lineWidth: 1.5))
            bottomBand(page: number)
        }
        .padding(6)
        .background(Self.cover, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: Color(hex: 0x1F4A35).opacity(0.22), radius: 10, y: 6)
    }

    private var diamond: some View {
        Rectangle().fill(Self.goldLight).frame(width: 7, height: 7).rotationEffect(.degrees(45))
            .accessibilityHidden(true)
    }

    private func topBand(_ verses: [WaqarVerse], page: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(surahNames(verses).joined(separator: " · "))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            diamond
            Spacer(minLength: 4)
            Text(tr("الصفحة {} · الجزء {}", WaqarArabic.digits(page), WaqarArabic.digits(library.juz(forPage: page))))
                .lineLimit(1)
                .accessibilityIdentifier("reader.pageLabel")
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Self.goldLight)
        .padding(.horizontal, 8)
        .padding(.top, 3)
        .padding(.bottom, 8)
    }

    private func bottomBand(page: Int) -> some View {
        HStack(spacing: 12) {
            diamond
            Text(verbatim: WaqarArabic.digits(page))
                .font(WaqarBrandFont.time(size: 15, relativeTo: .subheadline, weight: .medium, fallback: .subheadline))
                .foregroundStyle(Self.goldLight)
            diamond
        }
        .padding(.top, 8)
        .padding(.bottom, 3)
        .accessibilityHidden(true)
    }

    private func surahHeading(_ surah: Int) -> some View {
        VStack(spacing: 8) {
            Text(library.mushafTitle(surah))
                .font(.custom(WaqarQuranLibrary.fontName, size: 24, relativeTo: .title2))
                .foregroundStyle(Self.forest)
                .padding(.vertical, 9)
                .padding(.horizontal, 34)
                .frame(maxWidth: .infinity)
                .background {
                    WaqarSurahPlaque().fill(Color(hex: 0xF3EAD0))
                    WaqarSurahPlaque().stroke(Self.gold, lineWidth: 1.5)
                    WaqarSurahPlaque().stroke(Self.forest.opacity(0.8), lineWidth: 0.8).padding(4)
                }
                .overlay {
                    HStack {
                        Circle().fill(Color(hex: 0xD6A954)).frame(width: 7, height: 7)
                        Spacer()
                        Circle().fill(Color(hex: 0xD6A954)).frame(width: 7, height: 7)
                    }
                    .padding(.horizontal, 15)
                    .accessibilityHidden(true)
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
        let detail = first.map { tr("{}، الآيات {} إلى {}", library.surahTitle($0.surah), WaqarArabic.digits($0.ayah), WaqarArabic.digits(last?.ayah ?? $0.ayah)) } ?? ""
        return WaqarMushafParagraph(
            runs: run.map { WaqarMushafParagraph.Run(key: $0.key, text: WaqarQuranLibrary.displayText($0.uthmaniText)) },
            focus: focus,
            typeSize: typeSize,
            fontScale: fontScale,
            accessibilityText: run.map(\.imlaeiText).joined(separator: "، "),
            accessibilityDetail: detail,
            onTap: { key in select(run.first { $0.key == key }, toggle: true) },
            onLongPress: { key in select(run.first { $0.key == key }, toggle: false) },
            onSwipe: { forward in
                if turnGate.textSwiped(whileDragging: isDragging) { flip(forward: forward) }
            })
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

    /// Turns one page by itself: a tap on its edge. The new page's arrival starts the movement.
    private func flip(forward: Bool) {
        guard turn == nil else { return }
        let next = WaqarPageTurn(from: page, forward: forward, isTap: true)
        guard let target = next.to else { return }
        if reduceMotion { page = target } else { turn = next }
    }

    /// The page moves the rest of the way, or goes back to its place.
    private func settle(_ settling: WaqarPageTurn, turns: Bool) {
        pull.isHeld = false
        if turns, let target = settling.to { page = target }
        guard !reduceMotion else { return endTurn() }
        withAnimation(.easeOut(duration: WaqarEdgePull.settling)) {
            pull.shift = turns ? 1 : 0
        } completion: {
            if turn == settling { endTurn() }
        }
    }

    private func endTurn() {
        turn = nil
        pull.shift = 0
        pull.filled = 0
    }

    private func release(turns: Bool) {
        guard let turn, pull.isHeld else { return }
        settle(turn, turns: turns && turn.to != nil)
    }

    // MARK: - Tools (owner, 2026-11-26, D123, option «د» without the arrows): a small capsule at the
    // side above the native tab bar; the page number sits in the title; the page's edges turn it.

    private var floatingControls: some View {
        VStack(spacing: 10) {
            if let verse = actionVerse {
                if let meaning = meanings?.meaning(surah: verse.surah, ayah: verse.ayah) { verseMeaning(verse, meaning) }
                verseActions(verse)
            }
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

    /// Listen, «أتممت», and «⋯» for search and the text size (pages turn at their edges).
    private var capsule: some View {
        let confirmed = session.isKhatmaConfirmed(page: page)
        return HStack(spacing: 2) {
            Button(action: listen) { capsuleIcon("headphones") }
                .accessibilityLabel(tr("استماع لسورة هذه الصفحة"))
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
            .accessibilityLabel(confirmed ? tr("الصفحة مؤكدة في الختمة") : tr("تأكيد إتمام قراءة هذه الصفحة"))
            .accessibilityHint(confirmed ? tr("اضغط للتراجع عن التأكيد") : "")
            .accessibilityIdentifier("reader.confirmPage")
            Menu {
                Button { router.quranPath.append(.search) } label: {
                    Label(tr("بحث"), systemImage: "magnifyingglass")
                }
                .accessibilityIdentifier("reader.tool.search")
                Menu {
                    Picker(tr("حجم الخط"), selection: $fontScale) {
                        ForEach(Self.sizes, id: \.scale) { size in
                            Text(size.title).tag(size.scale)
                        }
                    }
                } label: {
                    Label(tr("حجم الخط"), systemImage: "textformat.size")
                }
                .accessibilityIdentifier("reader.tool.fontSize")
            } label: {
                capsuleIcon("ellipsis")
                    .background(Self.track, in: Circle())
                    .padding(2)
            }
            .accessibilityLabel(tr("أدوات أخرى"))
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

    /// Like turning a mushaf's leaf: pull to the right for the next page, to the left for the previous.
    /// The page resists until the ring is full; let go earlier and it returns.
    private func pagePull(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: WaqarEdgePull.slop)
            .updating($isDragging) { _, dragging, _ in dragging = true }
            .onChanged { value in
                turnGate.dragMoved(from: value.startLocation)
                guard pull.ignoredTouch != value.startLocation else { return }
                if !pull.isHeld {
                    guard turn == nil, WaqarEdgePull.isSideways(value.translation) else {
                        pull.ignoredTouch = value.startLocation
                        return
                    }
                    pull.isHeld = true
                    turn = WaqarPageTurn(from: page, forward: value.translation.width > 0, isTap: false)
                }
                guard let turn else { return }
                pull.filled = WaqarEdgePull.filled(by: value.translation.width, forward: turn.forward, width: width)
                guard !reduceMotion else { return }
                pull.shift = turn.to == nil ? WaqarEdgePull.give(filled: pull.filled, width: width)
                                            : WaqarEdgePull.shift(filled: pull.filled)
            }
            .onEnded { value in
                pull.ignoredTouch = nil
                let mayTurn = turnGate.dragEnded(from: value.startLocation)
                release(turns: mayTurn && pull.filled >= 1)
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
                .accessibilityLabel(listening.isPlaying ? tr("إيقاف مؤقت") : tr("متابعة"))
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
                .accessibilityHint(tr("يفتح شاشة التشغيل الكاملة"))
                .accessibilityIdentifier("reader.player.open")
                Button { listening.player.stop() } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Self.goldLight)
                        .frame(width: 34, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(tr("إيقاف التلاوة"))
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
        library.surahLabel(number)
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
        let marked = session.isBookmarked(surah: verse.surah, ayah: verse.ayah)
        return VStack(spacing: 4) {
            Text(tr("{} — الآية {}", library.surahTitle(verse.surah), WaqarArabic.digits(verse.ayah)))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Self.goldLight)
            HStack(spacing: 0) {
                actionButton(tr("حفظ الموضع"), symbol: "mappin.and.ellipse") {
                    Task { await session.saveReadingPosition(surah: verse.surah, ayah: verse.ayah, page: verse.page) }
                    actionVerse = nil
                }
                .accessibilityIdentifier("reader.verse.save")
                actionButton(marked ? tr("إزالة العلامة") : tr("علامة"), symbol: marked ? "bookmark.fill" : "bookmark") {
                    toggleBookmark(verse)
                    actionVerse = nil
                }
                .accessibilityIdentifier("reader.verse.bookmark")
                NavigationLink(value: QuranRoute.recitations) {
                    actionLabel(tr("استماع"), symbol: "headphones")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("reader.verse.listen")
                actionButton(copied ? tr("نُسخت") : tr("نسخ"), symbol: copied ? "checkmark" : "doc.on.doc") {
                    UIPasteboard.general.string =
                        "\(verse.uthmaniText) [\(library.mushafTitle(verse.surah)): \(WaqarArabic.digits(verse.ayah))]"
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

    /// D234: above the verse's tools, its meaning in the app's language, word for word as QuranEnc publishes it,
    /// with its footnotes and who translated it. Never in Arabic. It reads from the left whichever way the app does.
    private func verseMeaning(_ verse: WaqarVerse, _ meaning: WaqarQuranMeanings.Meaning) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr("المعنى · {} {}", library.surahShortName(verse.surah), WaqarArabic.digits(verse.ayah)))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(hex: 0x9A6F26))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            // A long meaning scrolls; the title and who translated it stay in view.
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: meaning.text)
                        .font(.callout)
                        .foregroundStyle(Self.ink)
                    if !meaning.notes.isEmpty {
                        Text(verbatim: meaning.notes)
                            .font(.caption)
                            .foregroundStyle(Self.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(GeometryReader { Color.clear.preference(key: WaqarMeaningHeight.self, value: $0.size.height) })
            }
            .onPreferenceChange(WaqarMeaningHeight.self) { meaningHeight = $0 }
            .frame(height: min(max(meaningHeight, 20), 180))
            if let meanings {
                Text(verbatim: meanings.credit)
                    .font(.caption2)
                    .foregroundStyle(Self.muted)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .environment(\.layoutDirection, .leftToRight)
        .background(Self.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Self.paperEdge, lineWidth: 1))
        .shadow(color: Color(hex: 0x4B3620).opacity(0.14), radius: 10, y: 4)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reader.verseMeaning")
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
                if !editing {
                    endTurn()
                    page = Int(scrub)
                }
            })
            .tint(Self.gold)
            .accessibilityLabel(tr("الانتقال إلى صفحة"))
            .accessibilityValue(tr("الصفحة {}", WaqarArabic.digits(Int(scrub))))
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

    private func toggleBookmark(_ verse: WaqarVerse) {
        // Stored in Arabic in every language; the lists write it again from the verse.
        let label = "\(library.mushafTitle(verse.surah)) — الآية \(WaqarArabic.digits(verse.ayah))"
        Task { await session.toggleBookmark(label: label, surah: verse.surah, ayah: verse.ayah, page: verse.page) }
    }

    private func isPageBookmarked(_ verses: [WaqarVerse]) -> Bool {
        guard let first = verses.first else { return false }
        return session.isBookmarked(surah: first.surah, ayah: first.ayah)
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

/// How tall the verse's meaning is in the reader (D234).
private struct WaqarMeaningHeight: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
