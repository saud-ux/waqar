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
    /// «لغة معاني القرآن» (D282).
    case meanings
}

/// The mushaf, page by page, from the official KFGQPC Hafs text (D53, D123). Look «أ — الصفحة كاملة» (owner,
/// 2026-12-19, D212): the whole page is on the screen without scrolling, the surah and the juz above it, and the
/// controls come with a tap and go again. The page follows the finger, or a tap on its edge turns it: the next one
/// comes from the left, and the lines above and below a page move with it (D296). A verse's tools come out around
/// the finger (D214). D261: «مصحف المدينة» is the 1421H print's page, its fifteen lines
/// with their printed words in the page's own QPC V2 font, fetched when the page is first shown; until the font is on
/// the phone the page is drawn as before, its lines following the screen. «مصحف بخط متغيّر» always follows the screen.
/// Android's `ReaderScreen` is the same.
struct QuranReaderView: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    @EnvironmentObject private var listening: WaqarListening
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    /// D256: the page and everything on it take the colours of the app's look.
    @Environment(\.waqarReaderInk) private var ink
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    /// Opened by the Quran tab itself (D21): the back button becomes «قائمة المصحف».
    private let isTabHome: Bool
    /// The screenful on view: a page, or a part of it when the text is large.
    @State private var leaf: WaqarLeaf
    @State private var focus: WaqarVerseKey?
    @State private var hasOpened = false
    @State private var confirming = false
    @State private var undoing = false
    /// The verse whose tools are out, where the finger touched it, and the tool just used with how many were, so that
    /// each one is seen for its own moment.
    @State private var actionVerse: WaqarVerse?
    @State private var finger: CGPoint = .zero
    @State private var done: WaqarVerseTool?
    @State private var uses = 0
    /// The bar above and the buttons below. Seen as the mushaf opens, then the page is alone.
    @State private var showsControls = true
    /// A control was used before they went by themselves: they stay until the page is tapped.
    @State private var touchedControls = false
    @State private var opensRecitations = false
    /// D234, D282: the Quran's meanings chosen, or in the app's language; nil in Arabic and until they are read.
    @ObservedObject private var meaningsShown = WaqarMeanings.shared
    /// D282: the verse whose tafsir card is open; its tools have gone by then.
    @State private var tafsirVerse: WaqarVerse?
    /// The height the shown meaning needs; a long one scrolls between its title and credit.
    @State private var meaningHeight: CGFloat = 0
    @State private var scrub: Double
    /// The page slider above the buttons, opened by tapping the page number.
    @State private var showScrubber = false
    @GestureState private var isDragging = false
    /// How the pages are moving (D296).
    @State private var roll = WaqarPageRoll()
    /// The pages beyond the two beside the open one are made ready once it is still, for a quick second pull.
    @State private var looksAhead = false
    @AppStorage(WaqarReaderMushaf.fontScaleKey) private var fontScale = 1.0
    /// D253: «مصحف المدينة» or «مصحف بخط متغيّر». `init` settles it before it is first read.
    @AppStorage(WaqarReaderMushaf.storageKey) private var mushafKind = WaqarReaderMushaf.madinah
    /// File 104 ٣: the tajweed button shows only when the panel's `tajweed_button` is true; the person's choice
    /// is kept, and the colours draw only while the button shows.
    @ObservedObject private var panel = WaqarPanel.shared
    /// D261: the 1421 page fonts on the phone, and «تنزيل المصحف كاملًا».
    @ObservedObject private var fonts = WaqarPageFonts.shared
    @AppStorage(WaqarTajweed.storageKey) private var tajweedChosen = false
    @State private var tajweedToast: String?
    /// Each toast hides only itself: a quick second tap keeps the new one up for its own moment.
    @State private var tajweedToasts = 0

    /// The same in every look; the rest are `ink`'s (D256).
    private static let goldLight = Color(hex: 0xE3C995)
    private static let deep = Color(hex: 0x1F4A35)
    private static var sizes: [(title: String, scale: Double)] {
        [(tr("صغير"), 0.88), (tr("متوسط"), 1.0), (tr("كبير"), 1.15), (tr("أكبر"), 1.3)]
    }

    init(page: Int, focus: WaqarVerseKey?, isTabHome: Bool = false) {
        self.isTabHome = isTabHome
        // D253: someone who chose a text size before the two mushafs came keeps the adjustable one.
        WaqarReaderMushaf.settle()
        let clamped = min(max(page, 1), 604)
        _leaf = State(initialValue: WaqarLeaf(page: clamped))
        _scrub = State(initialValue: Double(clamped))
        _focus = State(initialValue: focus)
    }

    private var meanings: WaqarQuranMeanings? { meaningsShown.current }
    private var tajweedOffered: Bool { WaqarTajweed.isOffered(panel.config) }
    private var tajweedShows: Bool { tajweedOffered && tajweedChosen }

    /// A screen reader cannot look for hidden buttons.
    private var areControlsShown: Bool { showsControls || isVoiceOverOn || UIAccessibility.isSwitchControlRunning }

    /// The page fits the screen, so the system's text size only counts when it is set for weak sight, and only in
    /// the adjustable mushaf (D253).
    private static func systemScale(_ size: DynamicTypeSize) -> Double {
        switch size {
        case .accessibility1: return 1.5
        case .accessibility2: return 1.65
        case .accessibility3: return 1.8
        case .accessibility4: return 1.9
        case .accessibility5: return 2
        default: return 1
        }
    }

    /// D256 (replaces D31 for the reader): the mushaf follows the look. Cream paper in «فاتح», the look's own page
    /// with light ink in «داكن» and «زيتوني»; nothing is forced light or dimmed any more.
    var body: some View {
        reader
            // Read as the mushaf opens, so the first verse touched already has its meaning.
            .task(id: WaqarWords.language) { await WaqarMeanings.shared.follow() }
    }

    @ViewBuilder private var reader: some View {
        GeometryReader { space in
            mushaf(size: space.size)
        }
        // Screen directions: the next page is always the one on the left.
        .environment(\.layoutDirection, .leftToRight)
        .background(ink[\.page].ignoresSafeArea())
        .navigationTitle(tr("الصفحة {}", WaqarArabic.digits(leaf.page)))
        .navigationBarTitleDisplayMode(.inline)
        // The reader's own bar comes and goes over the page, so the page never moves for it (D212).
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $opensRecitations) { RecitationsView().waqarPage(.listening) }
        .onChange(of: isDragging) { _, isDragging in
            // The system took the touch away without a last word: the page comes to rest.
            if !isDragging { release(speed: 0, pages: nil) }
        }
        .task(id: leaf) {
            try? await Task.sleep(for: .seconds(0.45))
            if !Task.isCancelled { looksAhead = true }
        }
        .onAppear { opened() }
        .task {
            // Seen once when the mushaf opens, then the page is alone.
            try? await Task.sleep(for: .seconds(WaqarLook.number(.controlsSeconds)))
            guard !Task.isCancelled, !touchedControls, !showScrubber, !confirming, !undoing else { return }
            hideControls()
        }
        // The circles of a used tool stay a moment, to say what happened.
        .task(id: doneID) {
            guard done != nil, actionVerse != nil else { return }
            try? await Task.sleep(for: .seconds(1.1))
            guard !Task.isCancelled else { return }
            putAway()
        }
        .confirmationDialog(tr("هل أتممت قراءة الصفحة {} بالفعل؟", WaqarArabic.digits(leaf.page)),
                            isPresented: $confirming, titleVisibility: .visible) {
            Button(tr("نعم، أتممت قراءتها")) { Task { await session.confirmKhatma(page: leaf.page) } }
            Button(tr("إلغاء"), role: .cancel) { }
        }
        .confirmationDialog(tr("التراجع عن تأكيد الصفحة {}؟", WaqarArabic.digits(leaf.page)),
                            isPresented: $undoing, titleVisibility: .visible) {
            Button(tr("نعم، تراجع عن التأكيد"), role: .destructive) { Task { await session.undoKhatma(page: leaf.page) } }
            Button(tr("إلغاء"), role: .cancel) { }
        }
    }

    private var doneID: String { "\(actionVerse?.key.anchorID ?? "-")-\(done?.rawValue ?? "-")-\(uses)" }

    // MARK: - The page

    /// The pages, and what floats over them.
    private func mushaf(size: CGSize) -> some View {
        let pages = WaqarMushafPages.of(library: library, width: size.width, height: size.height,
                                        scale: mushafKind.scale(fontScale: fontScale, systemScale: Self.systemScale(typeSize)),
                                        // With the tajweed colours the page keeps the print's lines and size (D299).
                                        book: mushafKind == .madinah && tajweedShows ? WaqarMadinah1421.shared : nil)
        // D261: the 1421 print, drawn for each page whose font is here; its own fonts take no tajweed colours (D273).
        let print = mushafKind == .madinah && !tajweedShows ? WaqarMadinahPrint.of(width: size.width, height: size.height) : nil
        return ZStack {
            ZStack {
                // Known by its place, the page that comes in stays as it is once it has arrived.
                ForEach(near(pages)) { shown in
                    leafView(shown.leaf, pages: pages, print: print)
                        .modifier(WaqarRollingPage(roll: roll, place: shown.place, width: size.width))
                        .transition(.identity)
                }
                // A tap at the edge turns the page; the edges show nothing (D213).
                // While a tafsir is open they rest: a tap beside its card closes it (D282).
                HStack(spacing: 0) {
                    if tafsirVerse == nil, pages.beside(leaf, forward: true) != nil { edge(forward: true, pages: pages) }
                    Spacer(minLength: 0)
                    if tafsirVerse == nil, pages.beside(leaf, forward: false) != nil { edge(forward: false, pages: pages) }
                }
            }
            .clipped()
            .simultaneousGesture(pagePull(width: size.width, pages: pages))
            controls
            tajweedMessage
            verseTools(size: size)
            tafsirCard(size: size, pages: pages, print: print)
        }
        .frame(width: size.width, height: size.height)
        .onChange(of: leaf) { _, shown in
            scrub = Double(shown.page)
            savePlace(of: shown, pages: pages)
        }
    }

    /// A page that is ready on the screen or beside it.
    private struct NearPage: Identifiable {
        let leaf: WaqarLeaf
        let place: Int
        var id: WaqarLeaf { leaf }
    }

    /// The open page and the ones beside it: 1 is the next, -1 the one before.
    private func near(_ pages: WaqarMushafPages) -> [NearPage] {
        var shown = [NearPage(leaf: leaf, place: 0)]
        for forward in [true, false] {
            var last = leaf
            for step in 1...(looksAhead ? 2 : 1) {
                guard let next = pages.beside(last, forward: forward) else { break }
                shown.append(NearPage(leaf: next, place: forward ? step : -step))
                last = next
            }
        }
        return shown
    }

    /// One screenful with the line above it, and its number, which move with it.
    private func leafView(_ shown: WaqarLeaf, pages: WaqarMushafPages, print: WaqarMadinahPrint?) -> some View {
        let isCurrent = shown == leaf
        return ZStack(alignment: .top) {
            WaqarMushafPageView(pages: pages, print: print, leaf: shown, focus: isCurrent ? focus : nil, tajweed: tajweedShows,
                                isSpoken: isCurrent,
                                onTap: { key, point in tapped(key, at: point) },
                                onLongPress: { key, point in select(key, at: point) })
            pageHead(shown.page, current: isCurrent)
            WaqarPageFoot(label: pages.label(shown), isShown: !areControlsShown)
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(width: pages.width, height: pages.height)
        // A page beside it is moved only as it is drawn: a touch would still find it over the open page, and take it.
        .allowsHitTesting(isCurrent)
        .accessibilityHidden(!isCurrent)
    }

    private func surahNames(_ verses: [WaqarVerse]) -> [String] {
        Array(Set(verses.map(\.surah))).sorted().map { library.surahTitle($0) }
    }

    /// The line above the page: the surah and the juz, as in a printed mushaf. A tap on it shows the controls.
    private func pageHead(_ page: Int, current: Bool) -> some View {
        let names = surahNames(library.page(page))
        let juz = WaqarArabic.digits(library.juz(forPage: page))
        return HStack(spacing: 12) {
            Text(names.joined(separator: " · "))
                .font(WaqarWords.isArabic ? Font.custom(WaqarQuranLibrary.fontName, size: 15, relativeTo: .subheadline)
                                          : Font.subheadline.weight(.semibold))
                .foregroundStyle(ink[\.accent])
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            Text(tr("الجزء {}", juz))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ink[\.muted])
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel(tr("الصفحة {} · الجزء {}", WaqarArabic.digits(page), juz) + tr("، ") + names.joined(separator: tr(" و")))
                // Only the page being read carries the name: while a page turns, both lines are on screen.
                .accessibilityIdentifier(current ? "reader.pageLabel" : "reader.pageLabel.leaving")
                .accessibilityHidden(!current)
        }
        .padding(.horizontal, 20)
        .frame(height: WaqarMushafPages.band)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { tapped(nil, at: .zero) }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .environment(\.layoutDirection, layoutDirection)
    }

    private func edge(forward: Bool, pages: WaqarMushafPages) -> some View {
        // Another finger on an edge does not turn a page while one is held.
        Button { if !roll.isHeld { settle(forward ? 1 : -1, speed: 0, pages: pages) } } label: {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(width: WaqarEdgePull.edgeWidth)
        .frame(maxHeight: .infinity)
        .accessibilityLabel(forward ? tr("الصفحة التالية") : tr("الصفحة السابقة"))
        .accessibilityIdentifier(forward ? "reader.edge.next" : "reader.edge.previous")
    }

    // MARK: - Turning (D296)

    /// Pull to the right for the next page, to the left for the one before. A page that is still moving is taken where
    /// it is.
    private func pagePull(width: CGFloat, pages: WaqarMushafPages) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($isDragging) { _, dragging, _ in dragging = true }
            .onChanged { value in
                guard roll.ignoredTouch != value.startLocation else { return }
                if !roll.isHeld {
                    guard WaqarEdgePull.isSideways(value.translation) else {
                        roll.ignoredTouch = value.startLocation
                        return
                    }
                    roll.isHeld = true
                    let caught = roll.takeHold()
                    let gives = caught != 0 && pages.beside(leaf, forward: caught > 0) == nil
                    roll.held = gives ? WaqarEdgePull.taken(caught) : caught
                    roll.grip = value.translation.width
                    hideControls()
                }
                roll.lastMove = value.time
                let moved = roll.held + (value.translation.width - roll.grip) / (width + WaqarEdgePull.gap)
                let hasPage = moved == 0 || pages.beside(leaf, forward: moved > 0) != nil
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) { roll.moved = hasPage ? moved : WaqarEdgePull.give(moved) }
            }
            .onEnded { value in
                roll.ignoredTouch = nil
                let stopped = value.time.timeIntervalSince(roll.lastMove) > WaqarEdgePull.stopped
                release(speed: stopped ? 0 : value.velocity.width / max(width, 1), pages: pages)
            }
    }

    /// The finger lifted: `speed` is in widths a second. Without `pages` the page goes back to its place.
    private func release(speed: CGFloat, pages: WaqarMushafPages?) {
        guard roll.isHeld else { return }
        roll.isHeld = false
        settle(pages == nil ? 0 : WaqarEdgePull.target(moved: roll.moved, speed: speed), speed: speed, pages: pages)
    }

    /// Opens the page on that side, when there is one: from where the finger left it, it comes to rest in its place.
    private func settle(_ step: Int, speed: CGFloat, pages: WaqarMushafPages?) {
        let target = step == 0 ? nil : pages?.beside(leaf, forward: step > 0)
        let from = roll.takeHold() - (target == nil ? 0 : CGFloat(step))
        // In pages a second; the animation wants it as a share of the way that is left.
        let pace = speed / (1 + WaqarEdgePull.gap / max(pages?.width ?? 400, 1))
        let share = abs(from) < 0.001 ? 0 : min(max(Double(-pace / from), -60), 60)
        let arrive = {
            if let target { go(target) }
            roll.moved = 0
        }
        if target != nil { looksAhead = false }
        if reduceMotion {
            arrive()
        } else {
            roll.comesToRest(from: from, speed: pace)
            withAnimation(.interpolatingSpring(mass: 1, stiffness: WaqarEdgePull.rest * WaqarEdgePull.rest,
                                               damping: 2 * WaqarEdgePull.rest, initialVelocity: share), arrive)
        }
        if target != nil { hideControls() }
    }

    /// Opening a screenful says where the reader is; it never counts for the khatma.
    private func go(_ target: WaqarLeaf) {
        guard target != leaf else { return }
        leaf = target
        focus = nil
        actionVerse = nil
        tafsirVerse = nil
    }

    private func opened() {
        guard !hasOpened else { return }
        hasOpened = true
        let verses = library.page(leaf.page)
        if let focus = focus, let verse = verses.first(where: { $0.key == focus }) {
            leaf = WaqarLeaf(page: leaf.page, start: WaqarMushaf.start(of: WaqarMushaf.Key(surah: focus.surah, ayah: focus.ayah), in: verses))
            Task { await session.saveReadingPosition(surah: verse.surah, ayah: verse.ayah, page: verse.page) }
        } else {
            focus = nil
            if let first = verses.first {
                Task { await session.saveReadingPosition(surah: first.surah, ayah: first.ayah, page: first.page) }
            }
        }
    }

    /// The verse opened from a list while it is marked, or else the first verse that begins on the screenful.
    private func savePlace(of shown: WaqarLeaf, pages: WaqarMushafPages) {
        let marked = focus.flatMap { focus in library.page(shown.page).first { $0.key == focus } }
        guard let verse = marked ?? pages.firstVerse(shown).flatMap({ library.verse($0) }) else { return }
        Task { await session.saveReadingPosition(surah: verse.surah, ayah: verse.ayah, page: verse.page) }
    }

    // MARK: - Taps and the verse's tools (D214)

    private func hideControls() {
        withAnimation(.easeInOut(duration: 0.22)) {
            showsControls = false
            showScrubber = false
        }
    }

    /// A verse opens its tools; the same verse again, or beside the text, puts everything away, and with nothing
    /// open a tap shows or hides the controls.
    private func tapped(_ key: WaqarVerseKey?, at point: CGPoint) {
        // D282: with a tafsir open, another verse takes the card and anything else closes it.
        if let open = tafsirVerse {
            guard let key, key != open.key, let verse = library.page(leaf.page).first(where: { $0.key == key }) else { return closeTafsir() }
            finger = point
            return openTafsir(verse)
        }
        if let key = key, key != actionVerse?.key { return select(key, at: point) }
        if actionVerse != nil {
            putAway()
        } else if showsControls {
            hideControls()
        } else {
            withAnimation(.easeInOut(duration: 0.22)) { showsControls = true }
        }
    }

    private func select(_ key: WaqarVerseKey, at point: CGPoint) {
        guard let verse = library.page(leaf.page).first(where: { $0.key == key }) else { return }
        done = nil
        finger = point
        actionVerse = verse
        tafsirVerse = nil
        focus = key
        // The circles need the room, and the page stays in view around them.
        hideControls()
    }

    /// «التفسير» (D282): the circles go, the verse stays marked, and its card opens beside it.
    private func openTafsir(_ verse: WaqarVerse) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
            actionVerse = nil
            tafsirVerse = verse
        }
        focus = verse.key
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    private func closeTafsir() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) { tafsirVerse = nil }
        focus = nil
    }

    /// The verse's first and last lines on the screenful, as its mark is drawn; where the finger was when it has none.
    private func ends(of key: WaqarVerseKey, pages: WaqarMushafPages, print: WaqarMadinahPrint?) -> (first: CGRect, last: CGRect) {
        var boxes: [CGRect] = []
        if let printed = print?.page(leaf.page) {
            boxes = printed.boxes(for: key).map { CGRect(x: $0.left, y: $0.top, width: $0.right - $0.left, height: $0.bottom - $0.top) }
        } else if let screen = pages.screen(leaf) {
            boxes = screen.boxes(for: WaqarMushaf.Key(surah: key.surah, ayah: key.ayah), height: screen.pitch)
                .map { CGRect(x: $0.left, y: $0.top, width: $0.right - $0.left, height: $0.bottom - $0.top) }
        }
        let placed = boxes.map { $0.offsetBy(dx: WaqarMushafPages.margin, dy: WaqarMushafPages.band) }.sorted { $0.minY < $1.minY }
        let touched = CGRect(x: finger.x - 20, y: finger.y - 20, width: 40, height: 40)
        return (placed.first ?? touched, placed.last ?? touched)
    }

    @ViewBuilder private func tafsirCard(size: CGSize, pages: WaqarMushafPages, print: WaqarMadinahPrint?) -> some View {
        if let verse = tafsirVerse {
            let marked = ends(of: verse.key, pages: pages, print: print)
            let place = WaqarVerseCardPlace.place(first: marked.first, last: marked.last, width: size.width, height: size.height)
            WaqarTafsirCard(verse: verse, surahName: library.surahShortName(verse.surah), place: place) { closeTafsir() }
                .environment(\.layoutDirection, layoutDirection)
                .padding(.horizontal, WaqarVerseCardPlace.side)
                .padding(.top, place.isAbove ? 0 : place.edge)
                .padding(.bottom, place.isAbove ? size.height - place.edge : 0)
                .frame(width: size.width, height: size.height, alignment: place.isAbove ? .bottom : .top)
                .transition(.opacity)
        }
    }

    private func putAway() {
        withAnimation(.easeOut(duration: 0.14)) { actionVerse = nil }
        focus = nil
    }

    private func use(_ tool: WaqarVerseTool, on verse: WaqarVerse) {
        // The circles of a verse that was left are still fading away.
        guard verse == actionVerse else { return }
        switch tool {
        case .save:
            Task { await session.saveReadingPosition(surah: verse.surah, ayah: verse.ayah, page: verse.page) }
        case .bookmark:
            toggleBookmark(verse)
        case .tafsir:
            openTafsir(verse)
            return
        case .listen:
            putAway()
            opensRecitations = true
            return
        case .copy:
            UIPasteboard.general.string =
                "\(verse.uthmaniText) [\(library.mushafTitle(verse.surah)): \(WaqarArabic.digits(verse.ayah))]"
        }
        done = tool
        uses += 1
    }

    /// The verse's meaning on the half of the page away from the finger, and its four circles around the finger.
    @ViewBuilder private func verseTools(size: CGSize) -> some View {
        if let verse = actionVerse {
            ZStack {
                if let meaning = meanings?.meaning(surah: verse.surah, ayah: verse.ayah) {
                    let atTop = finger.y > size.height / 2
                    verseMeaning(verse, meaning, room: size.height * 0.36)
                        .padding(.horizontal, 12)
                        .padding(.top, 10)
                        // Below, it stays clear of the page number.
                        .padding(.bottom, atTop ? 10 : WaqarMushafPages.band + 4)
                        .frame(maxHeight: .infinity, alignment: atTop ? .top : .bottom)
                }
                WaqarVerseRing(finger: finger, width: size.width, height: size.height,
                               isBookmarked: session.isBookmarked(surah: verse.surah, ayah: verse.ayah),
                               done: done) { tool in use(tool, on: verse) }
            }
            .frame(width: size.width, height: size.height)
            .id("\(verse.key.anchorID)-\(Int(finger.x))-\(Int(finger.y))")
            .transition(.asymmetric(insertion: .identity, removal: .opacity))
        }
    }

    // MARK: - The controls (D123, D212): the bar above and the buttons below come and go together.

    private var controls: some View {
        let verses = library.page(leaf.page)
        let shown = areControlsShown
        return ZStack {
            VStack(spacing: 0) {
                if shown {
                    bar(verses)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer(minLength: 0)
            }
            VStack(alignment: .trailing, spacing: 10) {
                Spacer(minLength: 0)
                if showScrubber { scrubber }
                if shown {
                    // On iOS 26.1+ the player is the tab bar's accessory (D78); earlier systems keep the pill.
                    if listening.currentTrack != nil && !WaqarTabAccessory.isAvailable { listeningPill }
                    buttons
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 12)
            .padding(.top, 8)
        }
        .environment(\.layoutDirection, layoutDirection)
        .animation(.easeInOut(duration: 0.22), value: shown)
        .animation(.easeInOut(duration: 0.2), value: showScrubber)
        .animation(.easeInOut(duration: 0.25), value: listening.currentTrack?.id)
    }

    /// Back (or the Quran menu), the title with the page number that opens the page slider, and the page's bookmark.
    private func bar(_ verses: [WaqarVerse]) -> some View {
        let isMarked = isPageBookmarked(verses)
        return HStack(spacing: 0) {
            Button {
                touchedControls = true
                dismiss()
            } label: {
                barIcon(isTabHome ? "list.bullet" : "chevron.backward")
            }
            .accessibilityLabel(isTabHome ? tr("قائمة المصحف") : tr("رجوع"))
            .accessibilityHint(isTabHome ? tr("الفهرس والبحث والعلامات والختمة") : "")
            .accessibilityIdentifier(isTabHome ? "reader.hub" : "reader.back")
            titleView(verses)
                .frame(maxWidth: .infinity)
            Button {
                touchedControls = true
                if let first = verses.first { toggleBookmark(first) }
            } label: {
                barIcon(isMarked ? "bookmark.fill" : "bookmark")
            }
            .accessibilityLabel(isMarked ? tr("إزالة العلامة المرجعية من هذه الصفحة") : tr("إضافة علامة مرجعية لهذه الصفحة"))
            .accessibilityIdentifier("reader.bookmarkPage")
            if tajweedOffered {
                WaqarTajweedButton(isOn: tajweedShows) { toggleTajweed() }
                    .accessibilityIdentifier("reader.tajweed")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(ink[\.accent])
        .padding(.horizontal, 4)
        .frame(minHeight: 52)
        .padding(.bottom, 20)
        // The page fades out under the bar.
        .background(LinearGradient(stops: [.init(color: ink[\.page], location: 0.72), .init(color: ink[\.page].opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom))
    }

    /// One tap on, one tap off.
    private func toggleTajweed() {
        touchedControls = true
        tajweedChosen.toggle()
        showTajweedToast(tajweedChosen ? tr("ألوان التجويد مفعّلة") : tr("عاد المصحف العادي"))
    }

    private func showTajweedToast(_ text: String) {
        UIAccessibility.post(notification: .announcement, argument: text)
        tajweedToasts += 1
        let shown = tajweedToasts
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.8)) { tajweedToast = text }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1600))
            guard tajweedToasts == shown else { return }
            withAnimation(reduceMotion ? nil : .easeIn(duration: 0.3)) { tajweedToast = nil }
        }
    }

    /// The tajweed toast, above the buttons.
    @ViewBuilder private var tajweedMessage: some View {
        if let tajweedToast {
            WaqarTajweedToast(text: tajweedToast)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.horizontal, 20)
                .padding(.bottom, WaqarMushafPages.band + 72)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .allowsHitTesting(false)
                // VoiceOver hears it as an announcement instead.
                .accessibilityHidden(true)
        }
    }

    private func barIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    /// D123: the title carries the page number; tapping it opens the page slider.
    private func titleView(_ verses: [WaqarVerse]) -> some View {
        Button {
            touchedControls = true
            withAnimation(.easeInOut(duration: 0.2)) { showScrubber.toggle() }
        } label: {
            VStack(spacing: 0) {
                Text(surahNames(verses).joined(separator: " · ") + " · " + WaqarArabic.digits(leaf.page))
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                Text(tr("الجزء {}", WaqarArabic.digits(library.juz(forPage: leaf.page))))
                    .font(.caption)
                    .foregroundStyle(ink[\.muted])
            }
            .foregroundStyle(ink[\.title])
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tr("الصفحة {}، {}", WaqarArabic.digits(leaf.page), surahNames(verses).joined(separator: tr(" و"))))
        .accessibilityHint(tr("يفتح شريط الانتقال إلى صفحة"))
        .accessibilityIdentifier("reader.pageJump")
    }

    /// The height of the buttons: they stand in the page number's place, clear of the last line (D297).
    private static let buttonHeight: CGFloat = 36

    /// Listen and «أتممت» by their names, and «⋯» for search, the mushaf (D253) and the text size (D123), across the page
    /// in the number's place (D297).
    private var buttons: some View {
        let confirmed = session.isKhatmaConfirmed(page: leaf.page)
        return HStack(spacing: 8) {
            // «التلاوات» off on the panel takes the mushaf's listening buttons with it (D267).
            if WaqarPanel.shared.config.allows(WaqarPanelSwitches.recitations), WaqarLook.shows(.readerListen) {
                Button {
                    touchedControls = true
                    listen()
                } label: { named(tr("استماع"), "headphones", text: ink[\.card], fill: ink[\.accent]) }
                    .accessibilityLabel(tr("استماع لسورة هذه الصفحة"))
                    .accessibilityIdentifier("reader.tool.listen")
            }
            Button {
                touchedControls = true
                if confirmed { undoing = true } else { confirming = true }
            } label: {
                named(tr("أتممت"), confirmed ? "checkmark.circle.fill" : "checkmark.circle", text: ink[\.accent], fill: ink[\.plaque])
                    .overlay(Capsule().strokeBorder(ink[\.gold], lineWidth: confirmed ? 1.5 : 0))
            }
            .accessibilityLabel(confirmed ? tr("الصفحة مؤكدة في الختمة") : tr("تأكيد إتمام قراءة هذه الصفحة"))
            .accessibilityHint(confirmed ? tr("اضغط للتراجع عن التأكيد") : "")
            .accessibilityIdentifier("reader.confirmPage")
            Menu {
                if WaqarLook.shows(.readerSearch) {
                    Button { router.quranPath.append(.search) } label: {
                        Label(tr("بحث"), systemImage: "magnifyingglass")
                    }
                    .accessibilityIdentifier("reader.tool.search")
                }
                // D282: the meanings of the Quran in any language, and the tafsirs on the phone.
                Button { router.quranPath.append(.meanings) } label: {
                    Label(tr("لغة معاني القرآن"), systemImage: "character.book.closed")
                }
                .accessibilityIdentifier("reader.tool.meanings")
                // D253: the two mushafs, each with its tick. The leaf stays, so the same words stay on the screen.
                Picker(tr("المصحف"), selection: $mushafKind) {
                    ForEach(WaqarReaderMushaf.allCases, id: \.self) { kind in
                        Text(tr(kind.arabicTitle))
                            .tag(kind)
                            .accessibilityIdentifier("reader.tool.mushaf.\(kind.rawValue)")
                    }
                }
                .pickerStyle(.inline)
                .accessibilityIdentifier("reader.tool.mushaf")
                // D261: the Madinah mushaf's page fonts, all at once, and the space they take back.
                if mushafKind == .madinah { wholeMushaf }
                // The Madinah mushaf has one size.
                if mushafKind == .adjustable {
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
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ink[\.accent])
                    .frame(width: 48, height: Self.buttonHeight)
                    .background(ink[\.plaque], in: Capsule())
                    .contentShape(Rectangle().inset(by: -4))
            }
            .accessibilityLabel(tr("أدوات أخرى"))
            .accessibilityIdentifier("reader.tool.more")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// A button with its picture and its name.
    private func named(_ title: String, _ symbol: String, text: Color, fill: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .foregroundStyle(text)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .frame(height: Self.buttonHeight)
        .background(fill, in: Capsule())
        .contentShape(Rectangle().inset(by: -4))
    }

    /// D261: «تنزيل المصحف كاملًا» with how many have come and a way to stop, then «المصحف كامل على الجوال» and
    /// «حذف الخطوط». A plain task while the app is open (`WaqarPageFonts`).
    @ViewBuilder private var wholeMushaf: some View {
        Section {
            if fonts.isComplete {
                Label(tr("المصحف كامل على الجوال"), systemImage: "checkmark.circle")
                    .accessibilityIdentifier("reader.tool.mushafComplete")
            } else if fonts.isFetchingAll {
                Label(tr("نُزّل {} من {}", WaqarArabic.digits(fonts.stored.count), WaqarArabic.digits(fonts.pageCount)),
                      systemImage: "arrow.down.circle")
                    .accessibilityIdentifier("reader.tool.mushafProgress")
                Button(role: .cancel) { fonts.cancelFetchAll() } label: {
                    Label(tr("إلغاء التنزيل"), systemImage: "xmark.circle")
                }
                .accessibilityIdentifier("reader.tool.mushafCancel")
            } else {
                Button {
                    touchedControls = true
                    fonts.fetchAll()
                } label: {
                    Label(tr("تنزيل المصحف كاملًا ({} م.ب)", WaqarArabic.digits(fonts.totalMegabytes)),
                          systemImage: "arrow.down.circle")
                }
                .accessibilityIdentifier("reader.tool.mushafDownload")
            }
            if !fonts.stored.isEmpty, !fonts.isFetchingAll {
                Button(role: .destructive) { fonts.deleteAll() } label: {
                    Label(tr("حذف الخطوط"), systemImage: "trash")
                }
                .accessibilityIdentifier("reader.tool.mushafDelete")
            }
        }
    }

    /// The recitation that is playing, as a small dark pill over the page; on the dark pages it has their edge.
    @ViewBuilder private var listeningPill: some View {
        if let track = listening.currentTrack {
            HStack(spacing: 6) {
                Button { listening.togglePause() } label: {
                    Image(systemName: listening.isPlaying ? "pause.fill" : "play.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(ink[\.pill])
                        .frame(width: 28, height: 28)
                        .background(ink[\.pillText], in: Circle())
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
            .foregroundStyle(ink[\.pillText])
            .padding(.horizontal, 4)
            .background(ink[\.pill].opacity(0.96), in: Capsule())
            .overlay(Capsule().stroke(ink[\.edge], lineWidth: 1).opacity(ink.look == .paper ? 0 : 1))
            .shadow(color: ink[\.pill].opacity(0.35), radius: 10, y: 5)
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
        guard let surah = library.page(leaf.page).first?.surah else { return }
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

    /// D234: with a verse's tools, its meaning in the chosen language, word for word as QuranEnc publishes it, with its
    /// footnotes and who translated it, at most `room` high. It reads from its own language's side whichever way
    /// the app does.
    private func verseMeaning(_ verse: WaqarVerse, _ meaning: WaqarQuranMeanings.Meaning, room: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr("المعنى · {} {}", library.surahShortName(verse.surah), WaqarArabic.digits(verse.ayah)))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ink[\.mark])
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            // A long meaning scrolls; the title and who translated it stay in view.
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: meaning.text)
                        .font(.callout)
                        .foregroundStyle(ink[\.title])
                    if !meaning.notes.isEmpty {
                        Text(verbatim: meaning.notes)
                            .font(.caption)
                            .foregroundStyle(ink[\.muted])
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // Not a preference: `onPreferenceChange` takes a @Sendable closure, which may not set this view's state.
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { meaningHeight = $0 }
            }
            .frame(height: min(max(meaningHeight, 20), max(room - 72, 48)))
            if let meanings {
                Text(verbatim: meanings.credit)
                    .font(.caption2)
                    .foregroundStyle(ink[\.muted])
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .environment(\.layoutDirection, meanings?.isRightToLeft == true ? .rightToLeft : .leftToRight)
        .background(ink[\.card], in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(ink[\.edge], lineWidth: 1))
        .shadow(color: Color(hex: 0x4B3620).opacity(0.14), radius: 10, y: 4)
        // A tap on the meaning stays on it rather than choosing the verse under it.
        .contentShape(Rectangle())
        .onTapGesture { }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reader.verseMeaning")
    }

    /// A slider across the 604 pages; the page changes when the finger lifts.
    private var scrubber: some View {
        HStack(spacing: 10) {
            Slider(value: $scrub, in: 1...604, step: 1, onEditingChanged: { editing in
                if !editing {
                    roll.moved = 0
                    go(WaqarLeaf(page: Int(scrub)))
                }
            })
            .tint(ink[\.gold])
            .accessibilityLabel(tr("الانتقال إلى صفحة"))
            .accessibilityValue(tr("الصفحة {}", WaqarArabic.digits(Int(scrub))))
            .accessibilityIdentifier("reader.scrubber")
            Text(verbatim: "\(WaqarArabic.digits(Int(scrub))) / 604")
                .font(WaqarBrandFont.time(size: 13, relativeTo: .caption, weight: .medium, fallback: .caption))
                .foregroundStyle(ink[\.muted])
                .monospacedDigit()
                .frame(minWidth: 62)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(ink[\.card], in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(ink[\.edge], lineWidth: 1))
        .shadow(color: Color(hex: 0x4B3620).opacity(0.14), radius: 10, y: 4)
        .transition(.move(edge: .bottom).combined(with: .opacity))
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
