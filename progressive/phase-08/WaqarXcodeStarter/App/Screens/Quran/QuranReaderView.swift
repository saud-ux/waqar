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

/// Mushaf-page reader over the official KFGQPC Hafs text. Look «4» with tools «5» (owner-approved
/// 2026-11-10, D53): a green and gold illuminated frame, an ornamental surah plaque, a verse action
/// bar, a page scrubber and a reading toolbar. Swipe, scrub or use the arrows to turn pages.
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
    private static let cover = LinearGradient(colors: [Color(hex: 0x2B5A3C), Color(hex: 0x143524)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing)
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
            // D123: page arrows on the paper's two edges, vertically centred.
            .overlay { edgeArrows }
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

    /// Green cover frame with a gold-ruled paper page inside; the bands carry surah, juz and page number.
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
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(Self.paper, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(Self.paperEdge, lineWidth: 1).padding(4))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(Color(hex: 0xD6A954), lineWidth: 1.5))
            bottomBand
        }
        .padding(6)
        .background(Self.cover, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: Color(hex: 0x1F4A35).opacity(0.22), radius: 10, y: 6)
    }

    private var diamond: some View {
        Rectangle().fill(Self.goldLight).frame(width: 7, height: 7).rotationEffect(.degrees(45))
            .accessibilityHidden(true)
    }

    private func topBand(_ verses: [WaqarVerse]) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(surahNames(verses).joined(separator: " · "))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            diamond
            Spacer(minLength: 4)
            Text("الصفحة \(WaqarArabic.digits(page)) · الجزء \(WaqarArabic.digits(library.juz(forPage: page)))")
                .lineLimit(1)
                .accessibilityIdentifier("reader.pageLabel")
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Self.goldLight)
        .padding(.horizontal, 8)
        .padding(.top, 3)
        .padding(.bottom, 8)
    }

    private var bottomBand: some View {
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
            Text(library.surahTitle(surah))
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

    // MARK: - Tools (owner, 2026-11-26, D123, option «د»): arrows on the paper's edges and a small
    // capsule at the side above the native tab bar; the page number sits in the title.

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

    /// Listen, «أتممت», and «⋯» for search and the text size (the page arrows are on the paper, D123).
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

    /// Previous page on the right edge and next page on the left (RTL), small enough to leave the text clear.
    private var edgeArrows: some View {
        HStack {
            edgeArrow("chevron.right", enabled: page > 1, label: "الصفحة السابقة", id: "reader.previous") { page -= 1 }
            Spacer(minLength: 0)
            edgeArrow("chevron.left", enabled: page < 604, label: "الصفحة التالية", id: "reader.next") { page += 1 }
        }
        .padding(.horizontal, 2)
    }

    private func edgeArrow(_ symbol: String, enabled: Bool, label: String, id: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Self.forest)
                .frame(width: 26, height: 44)
                .background(Self.card.opacity(0.85), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Self.paperEdge, lineWidth: 1))
                .frame(width: 44, height: 52)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.35)
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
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

/// The surah-name plaque: a rectangle whose four corners are scooped inward, as on mushaf headings.
struct WaqarSurahPlaque: InsettableShape {
    var inset: CGFloat = 0

    func inset(by amount: CGFloat) -> WaqarSurahPlaque {
        WaqarSurahPlaque(inset: inset + amount)
    }

    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: inset, dy: inset)
        let scoop = min(box.height * 0.3, 14)
        var path = Path()
        path.move(to: CGPoint(x: box.minX + scoop, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX - scoop, y: box.minY))
        path.addArc(center: CGPoint(x: box.maxX, y: box.minY), radius: scoop,
                    startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
        path.addLine(to: CGPoint(x: box.maxX, y: box.maxY - scoop))
        path.addArc(center: CGPoint(x: box.maxX, y: box.maxY), radius: scoop,
                    startAngle: .degrees(270), endAngle: .degrees(180), clockwise: true)
        path.addLine(to: CGPoint(x: box.minX + scoop, y: box.maxY))
        path.addArc(center: CGPoint(x: box.minX, y: box.maxY), radius: scoop,
                    startAngle: .degrees(0), endAngle: .degrees(270), clockwise: true)
        path.addLine(to: CGPoint(x: box.minX, y: box.minY + scoop))
        path.addArc(center: CGPoint(x: box.minX, y: box.minY), radius: scoop,
                    startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
        path.closeSubpath()
        return path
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
