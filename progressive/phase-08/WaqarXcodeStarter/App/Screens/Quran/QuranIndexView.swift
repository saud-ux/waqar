import SwiftUI
import WaqarQuranCore
import WaqarPresentationCore
import WaqarWords

/// The index as a page of its own, with the field ready: the reader's «بحث».
struct QuranSearchView: View {
    @EnvironmentObject private var router: WaqarRouter

    var body: some View {
        QuranFinder(startsTyping: true) { router.quranPath.append($0) }
            .background(WaqarHorizonPalette.page.ignoresSafeArea())
            .navigationTitle(tr("الفهرس"))
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// «الفهرس» and the search in one (owner, 2026-12-20): the surahs and the juz, and with a word in the field the page, the
/// surahs and the verses that match. All from the official database; a result shows its text untouched.
struct QuranFinder: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    let startsTyping: Bool
    let onOpen: (QuranRoute) -> Void
    @State private var query = ""
    @State private var showsJuz = false
    @State private var verses: [WaqarVerse] = []
    /// D234, D282: each verse found has its meaning under it, in the language chosen or the app's.
    @ObservedObject private var meaningsShown = WaqarMeanings.shared
    private typealias P = WaqarHorizonPalette
    private static let mostVerses = 50

    private var text: String { query.trimmingCharacters(in: .whitespaces) }
    private var number: Int? {
        let digits = text.map(\.wholeNumberValue)
        guard !digits.isEmpty, digits.count < 6, !digits.contains(nil) else { return nil }
        return digits.reduce(0) { $0 * 10 + ($1 ?? 0) }
    }

    private var surahs: [WaqarSurahInfo] {
        guard !text.isEmpty else { return library.surahs }
        guard number == nil else { return [] }
        let name = text.hasPrefix("سورة ") ? String(text.dropFirst(5)) : text
        let wanted = WaqarSurahNames.searchable(name)
        return library.surahs.filter {
            WaqarSurahNames.searchable($0.nameArabic).contains(wanted) || library.surahShortName($0.number).lowercased().contains(wanted)
        }
    }

    var body: some View {
        let surahs = self.surahs
        VStack(spacing: 0) {
            field
            if text.isEmpty {
                HStack(spacing: 8) {
                    choice(tr("السور"), isOn: !showsJuz, id: "index.surahs") { showsJuz = false }
                    choice(tr("الأجزاء"), isOn: showsJuz, id: "index.juz") { showsJuz = true }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 4)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if text.isEmpty, showsJuz {
                        ForEach(library.juzStarts) { juz in
                            WaqarNumberedRow(number: juz.juz, title: tr("الجزء {}", WaqarArabic.digits(juz.juz)),
                                             detail: tr("{} · الصفحة {}", library.surahShortName(juz.surah), WaqarArabic.digits(juz.page))) {
                                onOpen(.reader(page: juz.page, focus: WaqarVerseKey(surah: juz.surah, ayah: juz.ayah)))
                            }
                            .accessibilityIdentifier("juz.\(juz.juz)")
                        }
                    } else {
                        pageResult
                        ForEach(surahs) { surah in
                            WaqarNumberedRow(number: surah.number, title: library.surahShortName(surah.number),
                                             detail: tr("{} · الصفحة {}", WaqarArabic.ayahs(surah.ayahCount), WaqarArabic.digits(surah.firstPage))) {
                                onOpen(.reader(page: surah.firstPage, focus: WaqarVerseKey(surah: surah.number, ayah: 1)))
                            }
                            .accessibilityIdentifier("surah.\(surah.number)")
                        }
                        verseResults
                        if !text.isEmpty, surahs.isEmpty, verses.isEmpty, !(1...604).contains(number ?? 0) {
                            Text(tr("لا توجد نتائج مطابقة."))
                                .foregroundStyle(P.muted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 36)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
            }
            // A new word or the other list starts at its top; coming back from a page does not.
            .id("\(showsJuz) \(text)")
            .scrollDismissesKeyboard(.immediately)
        }
        .foregroundStyle(P.ink)
        .task(id: WaqarWords.language) { await WaqarMeanings.shared.follow() }
    }

    private var field: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(P.muted).accessibilityHidden(true)
            // Right-aligned and RTL whatever the keyboard language (Phase 05 screenshot 13).
            WaqarRTLTextField(placeholder: tr("سورة أو صفحة أو كلمة من آية"), text: $query, identifier: "search.field", startsTyping: startsTyping)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 48)
        }
        .padding(.horizontal, 14)
        .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(17), style: .continuous))
        .shadow(color: P.shadow.opacity(0.1), radius: 6, y: 3)
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
        .onChange(of: query) { _, _ in
            verses = number == nil && text.count >= 2 ? library.search(text, limit: Self.mostVerses) : []
        }
    }

    private func choice(_ title: String, isOn: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(isOn ? P.accent : P.muted)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(isOn ? P.soft : Color.clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    @ViewBuilder private var pageResult: some View {
        if let number, let first = library.page(number).first {
            WaqarNumberedRow(number: number, title: tr("الصفحة {}", WaqarArabic.digits(number)),
                             detail: tr("{} · الجزء {}", library.surahShortName(first.surah), WaqarArabic.digits(library.juz(forPage: number)))) {
                onOpen(.reader(page: number, focus: first.key))
            }
            .accessibilityIdentifier("search.page")
        }
    }

    @ViewBuilder private var verseResults: some View {
        if !verses.isEmpty {
            Text(verses.count == Self.mostVerses ? tr("أول {} نتيجة", WaqarArabic.digits(Self.mostVerses)) : tr("النتائج: {}", WaqarArabic.digits(verses.count)))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(P.goldInk)
                .padding(.horizontal, 4)
                .padding(.top, 16)
                .accessibilityAddTraits(.isHeader)
        }
        ForEach(verses, id: \.key) { verse in
            Button { onOpen(.reader(page: verse.page, focus: verse.key)) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(WaqarQuranLibrary.displayText(verse.uthmaniText)).arabicContent()
                        .font(.custom(WaqarQuranLibrary.fontName, size: 22, relativeTo: .body))
                        .lineLimit(3)
                    if let shown = meaningsShown.current, let meaning = shown.meaning(surah: verse.surah, ayah: verse.ayah) {
                        Text(verbatim: meaning.text)
                            .font(.footnote)
                            .foregroundStyle(P.muted)
                            .lineLimit(3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .environment(\.layoutDirection, shown.isRightToLeft ? .rightToLeft : .leftToRight)
                    }
                    Text(tr("{} · الآية {} · الصفحة {}", library.surahShortName(verse.surah), WaqarArabic.digits(verse.ayah), WaqarArabic.digits(verse.page)))
                        .font(.caption)
                        .foregroundStyle(P.muted)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(verse.imlaeiText)
            .accessibilityValue(tr("{}، الآية {}", library.surahTitle(verse.surah), WaqarArabic.digits(verse.ayah)))
            .accessibilityAction { onOpen(.reader(page: verse.page, focus: verse.key)) }
            .accessibilityIdentifier("search.result")
            Rectangle().fill(P.track).frame(height: 1)
        }
    }
}

/// A row of the index, the juz and the bookmarks: its number in the mushaf's own verse mark (owner, 2026-12-20, look «ج»).
struct WaqarNumberedRow: View {
    let number: Int
    let title: String
    let detail: String
    var hasLine = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                WaqarVerseSeal(number: number)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.bold)).foregroundStyle(WaqarHorizonPalette.ink)
                    Text(detail).font(.footnote).foregroundStyle(WaqarHorizonPalette.muted)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 7)
            .frame(minHeight: 66)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            if hasLine { Rectangle().fill(WaqarHorizonPalette.track).frame(height: 1) }
        }
    }
}
