import SwiftUI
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

/// Mushaf-page reader (owner-approved design «أ», 2026-11-02) over the official KFGQPC Hafs text:
/// cream paper, a gold double frame, surah and juz in the header, the page's verses as justified
/// paragraphs, and the page number in a medallion. Swipe or use the buttons to turn pages.
/// Line breaks follow the screen, so it is NOT a facsimile of the printed Madinah page layout
/// (fifteen fixed lines need the KFGQPC word-layout data); this is stated on screen and in the docs.
struct QuranReaderView: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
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
    @State private var actionVerse: WaqarVerse?

    private static let paper = Color(hex: 0xFBF6E9)
    private static let paperEdge = Color(hex: 0xE9DDBF)
    private static let gold = Color(hex: 0xB5873F)

    init(page: Int, focus: WaqarVerseKey?, isTabHome: Bool = false) {
        self.isTabHome = isTabHome
        _page = State(initialValue: min(max(page, 1), 604))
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
                VStack(spacing: 18) {
                    sheet(verses).id("page-top")
                    pageFooter
                }
                .padding(.horizontal, 12)
                .padding(.top, 6)
                .padding(.bottom, 16)
            }
            .background(Self.paper.ignoresSafeArea())
            .onAppear { reveal(verses, proxy: proxy) }
            .onChange(of: page) { _, _ in
                focus = nil
                withAnimation(nil) { proxy.scrollTo("page-top", anchor: .top) }
                saveFirstVerse()
            }
        }
        .navigationTitle("الصفحة \(WaqarArabic.digits(page))")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Self.paper, for: .navigationBar)
        .navigationBarBackButtonHidden(isTabHome)
        .toolbar {
            if isTabHome {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "list.bullet")
                    }
                    .tint(WaqarPalette.forest)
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
                .tint(WaqarPalette.forest)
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

    private func titleView(_ verses: [WaqarVerse]) -> some View {
        VStack(spacing: 0) {
            Text(surahNames(verses).joined(separator: " · "))
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("الجزء \(WaqarArabic.digits(library.juz(forPage: page)))")
                .font(.caption)
                .foregroundStyle(WaqarPalette.muted)
        }
        .foregroundStyle(WaqarPalette.ink)
        .accessibilityElement(children: .combine)
    }

    /// The framed page: header, verses, page-number medallion on the bottom edge.
    private func sheet(_ verses: [WaqarVerse]) -> some View {
        VStack(spacing: 10) {
            pageHeader(verses)
            ForEach(blocks(verses)) { block in
                switch block {
                case .heading(let surah):
                    surahHeading(surah)
                case .paragraph(let run):
                    paragraph(run).id(block.id)
                }
            }
            Color.clear.frame(height: 18)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .overlay(RoundedRectangle(cornerRadius: 3).stroke(Self.paperEdge, lineWidth: 1).padding(5))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Self.gold, lineWidth: 1.5))
        .overlay(alignment: .bottom) { pageMedallion.offset(y: 22) }
        .padding(.bottom, 22)
    }

    private var pageMedallion: some View {
        Text(WaqarArabic.digits(page))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(WaqarPalette.forest)
            .frame(width: 44, height: 44)
            .background(Self.paper, in: Circle())
            .overlay(Circle().stroke(Self.gold, lineWidth: 1.5))
            .accessibilityHidden(true)
    }

    private func pageHeader(_ verses: [WaqarVerse]) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(surahNames(verses).joined(separator: " · "))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(WaqarPalette.forest)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            Text("الصفحة \(WaqarArabic.digits(page)) · الجزء \(WaqarArabic.digits(library.juz(forPage: page)))")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(WaqarPalette.forest)
                .accessibilityIdentifier("reader.pageLabel")
        }
    }

    private func surahHeading(_ surah: Int) -> some View {
        VStack(spacing: 8) {
            Text(library.surahTitle(surah))
                .font(.custom(WaqarQuranLibrary.fontName, size: 24, relativeTo: .title2))
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(WaqarPalette.sageSoft.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Self.gold, lineWidth: 1))
                .accessibilityAddTraits(.isHeader)
            if library.shouldShowBasmalaHeading(beforeSurah: surah), let basmala = library.basmalaHeading {
                Text(basmala)
                    .font(.custom(WaqarQuranLibrary.fontName, size: 24, relativeTo: .title2))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("بسم الله الرحمن الرحيم")
            }
        }
        .foregroundStyle(WaqarPalette.ink)
        .padding(.top, 4)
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
            accessibilityText: run.map(\.imlaeiText).joined(separator: "، "),
            accessibilityDetail: detail,
            onTap: { key in focus = (focus == key) ? nil : key },
            onLongPress: { key in actionVerse = run.first { $0.key == key } },
            onSwipe: { forward in turn(forward: forward) })
        .confirmationDialog(actionVerse.map { "\(library.surahTitle($0.surah)) — الآية \(WaqarArabic.digits($0.ayah))" } ?? "",
                            isPresented: Binding(get: { actionVerse != nil && run.contains { $0.key == actionVerse?.key } },
                                                 set: { if !$0 { actionVerse = nil } }),
                            titleVisibility: .visible) {
            if let verse = actionVerse {
                Button("حفظ موضع القراءة هنا") {
                    focus = verse.key
                    Task { await session.saveReadingPosition(surah: verse.surah, ayah: verse.ayah, page: verse.page) }
                }
                Button("إضافة علامة مرجعية") { addBookmark(verse) }
            }
            Button("إلغاء", role: .cancel) { }
        }
    }

    private func turn(forward: Bool) {
        let target = page + (forward ? 1 : -1)
        guard (1...604).contains(target) else { return }
        page = target
    }

    private var pageFooter: some View {
        let confirmed = session.isKhatmaConfirmed(page: page)
        return VStack(spacing: 14) {
            Divider()
            if confirmed {
                Label("الصفحة مؤكدة في الختمة", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(WaqarPalette.forest)
                Button("التراجع عن تأكيد الصفحة") { undoing = true }
                    .buttonStyle(.bordered).tint(WaqarPalette.forest)
            } else {
                Button { confirming = true } label: {
                    Text("تأكيد إتمام قراءة هذه الصفحة").foregroundStyle(.white)
                }
                .buttonStyle(.borderedProminent).tint(WaqarPalette.forest)
                .accessibilityIdentifier("reader.confirmPage")
            }
            HStack {
                Button { page += 1 } label: { Label("الصفحة التالية", systemImage: "chevron.left") }
                    .disabled(page >= 604)
                    .accessibilityIdentifier("reader.next")
                Spacer()
                Button { page -= 1 } label: { Label("الصفحة السابقة", systemImage: "chevron.right") }
                    .disabled(page <= 1)
                    .accessibilityIdentifier("reader.previous")
            }
            .buttonStyle(.bordered)
            .tint(WaqarPalette.forest)
            Text("نص مجمع الملك فهد مرتب حسب صفحات المصحف. تقسيم الأسطر يتبع عرض الشاشة، فلا يطابق أسطر مصحف المدينة المطبوع. اضغط على آية لتظليلها، واضغط مطولًا لحفظ موضعها، واسحب يمينًا أو يسارًا لتقليب الصفحات.")
                .font(.caption2)
                .foregroundStyle(WaqarPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 8)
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
