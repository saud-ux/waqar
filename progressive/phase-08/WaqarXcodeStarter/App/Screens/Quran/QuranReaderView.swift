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
    @AppStorage("waqar.reader.fontScale") private var fontScale = 1.0

    private static let paper = Color(hex: 0xFBF6E9)
    private static let paperEdge = Color(hex: 0xE3D2A6)
    private static let gold = Color(hex: 0xB5873F)
    private static let goldLight = Color(hex: 0xE3C995)
    private static let forest = Color(hex: 0x254D32)
    private static let ink = Color(hex: 0x25372B)
    private static let muted = Color(hex: 0x6B6459)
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
                    pageNote
                }
                .padding(.horizontal, 10)
                .padding(.top, 6)
                .padding(.bottom, 16)
            }
            .background(Self.paper.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
            .onAppear { reveal(verses, proxy: proxy) }
            .onChange(of: page) { _, newPage in
                focus = nil
                actionVerse = nil
                scrub = Double(newPage)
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

    private func titleView(_ verses: [WaqarVerse]) -> some View {
        VStack(spacing: 0) {
            Text(surahNames(verses).joined(separator: " · "))
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("الجزء \(WaqarArabic.digits(library.juz(forPage: page)))")
                .font(.caption)
                .foregroundStyle(Self.muted)
        }
        .foregroundStyle(Self.ink)
        .accessibilityElement(children: .combine)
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

    private var pageNote: some View {
        Text("تقسيم الأسطر يتبع عرض الشاشة، فلا يطابق أسطر مصحف المدينة المطبوع. اضغط على آية لإظهار خياراتها، واسحب يمينًا أو يسارًا لتقليب الصفحات.")
            .font(.caption2)
            .foregroundStyle(Self.muted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 6)
    }

    // MARK: - Tools

    private var bottomBar: some View {
        VStack(spacing: 8) {
            if let verse = actionVerse { verseActions(verse) }
            scrubber
            tools
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(Color(hex: 0xFFFAF3))
        .overlay(alignment: .top) { Rectangle().fill(Self.paperEdge).frame(height: 1) }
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

    /// Arrows and a slider across the 604 pages; the page changes when the finger lifts.
    private var scrubber: some View {
        HStack(spacing: 8) {
            Button { page -= 1 } label: {
                Image(systemName: "chevron.right").frame(width: 36, height: 36)
            }
            .disabled(page <= 1)
            .accessibilityLabel("الصفحة السابقة")
            .accessibilityIdentifier("reader.previous")
            Slider(value: $scrub, in: 1...604, step: 1, onEditingChanged: { editing in
                if !editing { page = Int(scrub) }
            })
            .tint(Color(hex: 0xB5873F))
            .accessibilityLabel("الانتقال إلى صفحة")
            .accessibilityValue("الصفحة \(WaqarArabic.digits(Int(scrub)))")
            .accessibilityIdentifier("reader.scrubber")
            Text(verbatim: "\(WaqarArabic.digits(Int(scrub))) / 604")
                .font(WaqarBrandFont.time(size: 13, relativeTo: .caption, weight: .medium, fallback: .caption))
                .foregroundStyle(Self.muted)
                .monospacedDigit()
                .frame(minWidth: 62)
                .accessibilityHidden(true)
            Button { page += 1 } label: {
                Image(systemName: "chevron.left").frame(width: 36, height: 36)
            }
            .disabled(page >= 604)
            .accessibilityLabel("الصفحة التالية")
            .accessibilityIdentifier("reader.next")
        }
        .font(.subheadline.weight(.semibold))
        .tint(Self.forest)
    }

    private var tools: some View {
        let confirmed = session.isKhatmaConfirmed(page: page)
        return HStack(alignment: .bottom, spacing: 0) {
            NavigationLink(value: QuranRoute.index) { tool("الفهرس", symbol: "list.bullet") }
                .accessibilityIdentifier("reader.tool.index")
            NavigationLink(value: QuranRoute.search) { tool("بحث", symbol: "magnifyingglass") }
                .accessibilityIdentifier("reader.tool.search")
            Button {
                if confirmed { undoing = true } else { confirming = true }
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(confirmed ? Color.white : Self.forest)
                        .frame(width: 34, height: 34)
                        .background {
                            if confirmed {
                                Circle().fill(LinearGradient(colors: [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)],
                                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                            } else {
                                Circle().stroke(Self.forest, lineWidth: 2)
                            }
                        }
                    Text(confirmed ? "مؤكدة" : "أتممت").font(.caption2.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(confirmed ? "الصفحة مؤكدة في الختمة" : "تأكيد إتمام قراءة هذه الصفحة")
            .accessibilityHint(confirmed ? "اضغط للتراجع عن التأكيد" : "")
            .accessibilityIdentifier("reader.confirmPage")
            NavigationLink(value: QuranRoute.recitations) { tool("استماع", symbol: "headphones") }
                .accessibilityIdentifier("reader.tool.listen")
            Menu {
                Picker("حجم الخط", selection: $fontScale) {
                    ForEach(Self.sizes, id: \.scale) { size in
                        Text(size.title).tag(size.scale)
                    }
                }
            } label: {
                tool("الخط", symbol: "textformat.size")
            }
            .accessibilityLabel("حجم الخط")
            .accessibilityIdentifier("reader.tool.fontSize")
        }
        .buttonStyle(.plain)
        .foregroundStyle(Self.forest)
    }

    private func tool(_ title: String, symbol: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .frame(height: 34)
                .accessibilityHidden(true)
            Text(title).font(.caption2.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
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
