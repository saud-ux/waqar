import SwiftUI
import WaqarLocalStateCore
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// The Quran tab behind the mushaf (owner, 2026-12-20, «الرف»): the page reading stopped at, the bookmarks after it, and
/// three buttons. The reader opens only when the bundled official database passes the store's publication gate
/// (owner-approved KFGQPC Hafs v15.0); otherwise the honest gate stays.
struct QuranScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    /// «التلاوات · القراءة» (owner, 2026-11-04); reading stays the default.
    @AppStorage(QuranMode.storageKey) private var mode = QuranMode.reading.rawValue
    /// D243: the panel can turn the listening side off; the saved choice is kept for when it is back.
    @ObservedObject private var panel = WaqarPanel.shared
    private var listeningShown: Bool {
        mode == QuranMode.listening.rawValue && panel.config.allows(WaqarPanelSwitches.recitations)
    }
    @State private var openPlayer = false
    @State private var sheet: QuranSheet?
    /// Where a sheet leads once it has gone.
    @State private var afterSheet: QuranRoute?
    @State private var removed: Removed?
    private typealias P = WaqarHorizonPalette

    private enum QuranSheet: String, Identifiable {
        case index, marks, khatma
        var id: String { rawValue }
    }

    /// A bookmark just taken away, kept for a moment so that it can come back to its place.
    private struct Removed: Equatable {
        let bookmark: WaqarQuranBookmark
        let index: Int
    }

    var body: some View {
        NavigationStack(path: $router.quranPath) {
            ScrollView {
                // One container INSIDE the NavigationStack so destinations and dialogs register once.
                VStack(spacing: 0) {
                    header.padding(.bottom, 20)
                    if listeningShown {
                        QuranListeningHome().waqarPage(.listening)
                    } else if library.isAvailable {
                        QuranReadingShelf(onIndex: { sheet = .index }, onMarks: { sheet = .marks }, onKhatma: { sheet = .khatma }, onRemove: remove)
                    } else {
                        WaqarEmptyState(symbol: "book.closed.fill", title: tr("المصحف برواية حفص"),
                                        explanation: tr("لن نعرض آيات من مصدر غير موثق. بعد استيراد قاعدة مجمع الملك فهد واجتياز فحوصات الآيات ستظهر صفحات المصحف والبحث والتفسير."))
                            .padding(.horizontal, 16)
                    }
                }
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
            .background(P.page.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0).background(P.page).accessibilityHidden(true)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if sheet == nil { undoNote }
                    // While reading, a recitation that is playing stays one tap away.
                    if !listeningShown { WaqarListeningBar { openPlayer = true } }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $openPlayer) { RecitationsView(openPlayer: true).waqarPage(.listening) }
            .onChange(of: router.playerRequest) { _, _ in openPlayer = true }
            // Widget deep links, Home shortcuts and the tab's own mushaf set the path (router.quranRoute).
            .navigationDestination(for: QuranRoute.self) { route in destination(route) }
            .sheet(item: $sheet, onDismiss: openAfterSheet) { content($0) }
            .task(id: removed) {
                guard removed != nil, (try? await Task.sleep(for: .seconds(5))) != nil else { return }
                withAnimation { removed = nil }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text(tr("القرآن الكريم"))
                .font(.title.weight(.bold))
                .foregroundStyle(P.ink)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            if panel.config.allows(WaqarPanelSwitches.recitations) {
                HStack(spacing: 0) {
                    modeButton(.listening, title: tr("التلاوات"), symbol: "headphones")
                    modeButton(.reading, title: tr("القراءة"), symbol: "book")
                }
                .padding(3)
                .background(P.card, in: Capsule())
                .shadow(color: P.shadow.opacity(0.12), radius: 6, y: 3)
            }
        }
        .padding(.horizontal, 20)
    }

    private func modeButton(_ value: QuranMode, title: String, symbol: String) -> some View {
        let on = mode == value.rawValue
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) { mode = value.rawValue }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: WaqarLook.text(19, .quran), weight: .medium))
                .foregroundStyle(on ? P.onAccent : P.muted)
                .frame(width: 52, height: 46)
                .background(on ? P.accent : Color.clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("quran.mode.\(value.rawValue)")
    }

    @ViewBuilder private func destination(_ route: QuranRoute) -> some View {
        switch route {
        case .reader(let page, let focus): QuranReaderView(page: page, focus: focus).waqarPage(nil)
        case .mushaf(let page, let focus): QuranReaderView(page: page, focus: focus, isTabHome: true)
        case .search: QuranSearchView()
        case .recitations: RecitationsView().waqarPage(.listening)
        case .meanings: WaqarMeaningsListView().waqarPage(.quran)
        }
    }

    // MARK: - The three sheets

    @ViewBuilder private func content(_ sheet: QuranSheet) -> some View {
        Group {
            switch sheet {
            case .index:
                VStack(alignment: .leading, spacing: 4) {
                    sheetTitle(tr("الفهرس"))
                    QuranFinder(startsTyping: false, onOpen: leave)
                }
                .presentationDetents([.large])
            case .marks:
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        sheetTitle(tr("العلامات المرجعية"))
                        QuranMarksList(onRemove: remove, onOpen: leave)
                    }
                    .padding(.bottom, 24)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { undoNote }
                .presentationDetents([.medium, .large])
            case .khatma:
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        sheetTitle(tr("الختمة"))
                        WaqarKhatmaBook().padding(.horizontal, 18)
                    }
                    .padding(.bottom, 24)
                }
                .presentationDetents([.fraction(0.75), .large])
            }
        }
        .presentationDragIndicator(.visible)
        .presentationBackground(P.page)
    }

    private func sheetTitle(_ title: String) -> some View {
        Text(title)
            .font(.title2.weight(.bold))
            .foregroundStyle(P.ink)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 22)
            .padding(.top, 26)
    }

    private func leave(to route: QuranRoute) {
        afterSheet = route
        sheet = nil
    }

    private func openAfterSheet() {
        guard let route = afterSheet else { return }
        afterSheet = nil
        router.quranPath.append(route)
    }

    // MARK: - Removing a bookmark, and taking it back

    private func remove(_ bookmark: WaqarQuranBookmark) {
        guard let index = session.bookmarks.firstIndex(of: bookmark) else { return }
        Task { @MainActor in
            await session.removeBookmark(bookmark.id)
            guard !session.bookmarks.contains(bookmark) else { return }
            withAnimation { removed = Removed(bookmark: bookmark, index: index) }
        }
    }

    @ViewBuilder private var undoNote: some View {
        if let removed {
            HStack(spacing: 4) {
                Text(tr("حُذفت العلامة")).foregroundStyle(P.onHero)
                Button {
                    Task { @MainActor in
                        await session.restoreBookmark(removed.bookmark, at: removed.index)
                        withAnimation { self.removed = nil }
                    }
                } label: {
                    Text(tr("تراجع"))
                        .fontWeight(.bold)
                        .foregroundStyle(Color(hex: 0xEBCB86))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("bookmark.undo")
            }
            .font(.subheadline)
            .padding(.leading, 20)
            .padding(.trailing, 6)
            .frame(minHeight: 50)
            .background(Color(hex: 0x26302A), in: Capsule())
            .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
            .padding(16)
            .frame(maxWidth: .infinity)
            .transition(.opacity)
        }
    }
}

/// The place reading stopped at, then every bookmark, each as its own page of the mushaf.
private struct QuranReadingShelf: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    let onIndex: () -> Void
    let onMarks: () -> Void
    let onKhatma: () -> Void
    let onRemove: (WaqarQuranBookmark) -> Void
    @State private var middle: Place? = .reading

    private enum Place: Hashable {
        case reading
        case mark(UUID)
    }

    private var places: [Place] { [.reading] + session.bookmarks.map { Place.mark($0.id) } }

    private func bookmark(_ place: Place) -> WaqarQuranBookmark? {
        guard case .mark(let id) = place else { return nil }
        return session.bookmarks.first { $0.id == id }
    }

    private func position(_ place: Place) -> WaqarQuranReadingPosition? {
        place == .reading ? session.readingPosition : bookmark(place)?.position
    }

    private func route(_ place: Place) -> QuranRoute {
        guard let position = self.position(place) else { return .reader(page: 1, focus: nil) }
        return .reader(page: position.pageNumber, focus: WaqarVerseKey(surah: position.surahNumber, ayah: position.ayahNumber))
    }

    var body: some View {
        let places = self.places
        let at = middle.flatMap { places.firstIndex(of: $0) } ?? 0
        let shown = places[at]
        let position = self.position(shown)
        let page = WaqarArabic.digits(position?.pageNumber ?? 1)
        VStack(spacing: 0) {
            WaqarShelf(ids: places, middle: $middle) { leaf($0, isMiddle: $0 == shown) }
            WaqarShelfCaption(title: library.surahShortName(position?.surahNumber ?? 1),
                              detail: position == nil ? tr("الصفحة {}", page)
                                : shown == .reading ? tr("آخر موضع · الصفحة {}", page)
                                : tr("الآية {} · الصفحة {}", WaqarArabic.digits(position?.ayahNumber ?? 1), page),
                              identifier: "quran.resumeLine")
            WaqarShelfDots(count: places.count, at: at)
            WaqarShelfButton(title: position == nil ? tr("ابدأ القراءة") : shown == .reading ? tr("تابع القراءة") : tr("افتح العلامة")) {
                router.quranPath.append(route(shown))
            }
            .accessibilityIdentifier("quran.resume")
            HStack(spacing: 0) {
                WaqarShelfTool(title: tr("الفهرس"), symbol: "list.bullet", identifier: "quran.index", action: onIndex)
                if WaqarLook.shows(.quranMarks) { WaqarShelfTool(title: tr("العلامات"), symbol: "bookmark", identifier: "quran.bookmarksAction", badge: session.bookmarks.count, action: onMarks) }
                if WaqarLook.shows(.quranKhatma) { WaqarShelfTool(title: tr("الختمة"), symbol: "checkmark.circle", identifier: "quran.khatmaAction", action: onKhatma) }
            }
            .padding(.horizontal, 12)
            .padding(.top, 24)
        }
        // When the page in the middle is taken away, the one that stood after it comes to its place.
        .onChange(of: places) { old, new in
            guard let middle, !new.contains(middle) else { return }
            self.middle = new[min(old.firstIndex(of: middle) ?? 0, new.count - 1)]
        }
    }

    private func leaf(_ place: Place, isMiddle: Bool) -> some View {
        let position = self.position(place)
        let page = position?.pageNumber ?? 1
        let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(9), style: .continuous)
        return Button {
            // A page at the side comes forward first.
            if isMiddle { router.quranPath.append(route(place)) } else { withAnimation(.snappy) { middle = place } }
        } label: {
            WaqarMushafLeaf(page: page, width: 206, focus: position.map { WaqarVerseKey(surah: $0.surahNumber, ayah: $0.ayahNumber) })
                .clipShape(shape)
                .shadow(color: WaqarHorizonPalette.shadow.opacity(0.2), radius: 12, y: 8)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("{} · الصفحة {}", library.surahShortName(position?.surahNumber ?? 1), WaqarArabic.digits(page)))
        .accessibilityIdentifier("quran.leaf")
        .overlay(alignment: .bottomTrailing) {
            if let bookmark = self.bookmark(place) {
                // The bookmark hangs below the page, never over its words; one tap takes it away.
                Button { onRemove(bookmark) } label: {
                    WaqarRibbon()
                        .fill(LinearGradient(colors: [Color(hex: 0xC99A4B), Color(hex: 0xA97A33)], startPoint: .top, endPoint: .bottom))
                        .frame(width: 20, height: 38)
                        .frame(width: 48, height: 48, alignment: .top)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 12)
                .offset(y: 47)
                .accessibilityLabel(tr("حذف العلامة {}", library.bookmarkTitle(bookmark)))
                .accessibilityIdentifier("bookmark.ribbon")
            }
        }
    }
}

private struct WaqarRibbon: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.78))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

private struct QuranMarksList: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    let onRemove: (WaqarQuranBookmark) -> Void
    let onOpen: (QuranRoute) -> Void
    private typealias P = WaqarHorizonPalette

    var body: some View {
        VStack(spacing: 0) {
            if session.bookmarks.isEmpty {
                Text(tr("لا توجد علامات مرجعية بعد. أضفها من شريط صفحة القراءة أو بالضغط المطوّل على آية."))
                    .font(.subheadline)
                    .foregroundStyle(P.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 36)
            }
            ForEach(session.bookmarks) { bookmark in
                let place = bookmark.position
                HStack(spacing: 0) {
                    WaqarNumberedRow(number: place.ayahNumber, title: library.surahShortName(place.surahNumber),
                                     detail: tr("الآية {} · الصفحة {}", WaqarArabic.digits(place.ayahNumber), WaqarArabic.digits(place.pageNumber)),
                                     hasLine: false) {
                        onOpen(.reader(page: place.pageNumber, focus: WaqarVerseKey(surah: place.surahNumber, ayah: place.ayahNumber)))
                    }
                    .accessibilityIdentifier("bookmark.open")
                    Button { onRemove(bookmark) } label: {
                        Image(systemName: "trash").foregroundStyle(P.muted).frame(width: 48, height: 48).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("حذف العلامة {}", library.bookmarkTitle(bookmark)))
                    .accessibilityIdentifier("bookmark.delete")
                }
                Rectangle().fill(P.track).frame(height: 1)
            }
        }
        .padding(.horizontal, 18)
    }
}

private extension WaqarQuranLibrary {
    /// The label is stored in Arabic; the screen writes it from the verse, in the language on screen.
    func bookmarkTitle(_ bookmark: WaqarQuranBookmark) -> String {
        tr("{} — الآية {}", surahTitle(bookmark.position.surahNumber), WaqarArabic.digits(bookmark.position.ayahNumber))
    }
}
