import SwiftUI
import WaqarQuranCore
import WaqarPresentationCore

/// Navigation inside the Quran tab.
enum QuranRoute: Hashable {
    case reader(page: Int, focus: WaqarVerseKey?)
    case index
    case search
    case recitations
}

/// Verse-by-verse reading mode over the official KFGQPC Hafs text, grouped by Mushaf page.
/// It is NOT a facsimile of the printed Madinah Mushaf page layout (the dataset's own note says the
/// verse text is for verse-level display); this is stated on screen and in the docs.
struct QuranReaderView: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @State private var page: Int
    @State private var focus: WaqarVerseKey?
    @State private var confirming = false
    @State private var undoing = false

    init(page: Int, focus: WaqarVerseKey?) {
        _page = State(initialValue: min(max(page, 1), 604))
        _focus = State(initialValue: focus)
    }

    var body: some View {
        let verses = library.page(page)
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    pageHeader(verses).id("page-top")
                    ForEach(verses, id: \.key) { verse in
                        if verse.ayah == 1 { surahHeading(verse.surah) }
                        verseRow(verse)
                    }
                    pageFooter
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .background(WaqarPalette.cream.ignoresSafeArea())
            .onAppear { reveal(verses, proxy: proxy) }
            .onChange(of: page) { _, _ in
                focus = nil
                withAnimation(nil) { proxy.scrollTo("page-top", anchor: .top) }
                saveFirstVerse()
            }
        }
        .navigationTitle("الصفحة \(WaqarArabic.digits(page))")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if let first = verses.first { addBookmark(first) }
                } label: {
                    Image(systemName: isPageBookmarked(verses) ? "bookmark.fill" : "bookmark")
                }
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

    private func pageHeader(_ verses: [WaqarVerse]) -> some View {
        let surahs = Array(Set(verses.map(\.surah))).sorted().map { library.surahTitle($0) }
        return VStack(alignment: .leading, spacing: 4) {
            Text("الصفحة \(WaqarArabic.digits(page)) · الجزء \(WaqarArabic.digits(library.juz(forPage: page)))")
                .font(.subheadline.weight(.semibold))
                .accessibilityIdentifier("reader.pageLabel")
            Text(surahs.joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(WaqarPalette.muted)
        }
        .foregroundStyle(WaqarPalette.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func surahHeading(_ surah: Int) -> some View {
        VStack(spacing: 10) {
            Text(library.surahTitle(surah))
                .font(.custom(WaqarQuranLibrary.fontName, size: 26, relativeTo: .title2))
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(WaqarPalette.sageSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(WaqarPalette.sand, lineWidth: 1))
                .accessibilityAddTraits(.isHeader)
            if library.shouldShowBasmalaHeading(beforeSurah: surah), let basmala = library.basmalaHeading {
                Text(basmala)
                    .font(.custom(WaqarQuranLibrary.fontName, size: 26, relativeTo: .title2))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("بسم الله الرحمن الرحيم")
            }
        }
        .foregroundStyle(WaqarPalette.ink)
        .padding(.top, 6)
    }

    private func verseRow(_ verse: WaqarVerse) -> some View {
        // Official Uthmani text exactly as published (end-of-ayah mark and number included), plus a
        // display-only word joiner that keeps the mark on the line of the verse's last word.
        Text(WaqarQuranLibrary.displayText(verse.uthmaniText))
            .font(.custom(WaqarQuranLibrary.fontName, size: 28, relativeTo: .title2))
            .lineSpacing(14)
            .foregroundStyle(WaqarPalette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .background(focus == verse.key ? WaqarPalette.sageSoft : .clear,
                        in: RoundedRectangle(cornerRadius: 10))
            .id(verse.key.anchorID)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(verse.imlaeiText)
            .accessibilityValue("\(library.surahTitle(verse.surah))، الآية \(WaqarArabic.digits(verse.ayah))")
            .contextMenu {
                Button {
                    focus = verse.key
                    Task { await session.saveReadingPosition(surah: verse.surah, ayah: verse.ayah, page: verse.page) }
                } label: { Label("حفظ موضع القراءة هنا", systemImage: "bookmark.square") }
                Button { addBookmark(verse) } label: { Label("إضافة علامة مرجعية", systemImage: "bookmark") }
            }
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
            Text("عرض نصي آية بآية من نص مجمع الملك فهد، مرتب حسب صفحات المصحف؛ ليس نسخة مطابقة لتخطيط صفحات مصحف المدينة المطبوع.")
                .font(.caption2)
                .foregroundStyle(WaqarPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 8)
    }

    private func reveal(_ verses: [WaqarVerse], proxy: ScrollViewProxy) {
        if let focus, verses.contains(where: { $0.key == focus }) {
            proxy.scrollTo(focus.anchorID, anchor: .top)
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
