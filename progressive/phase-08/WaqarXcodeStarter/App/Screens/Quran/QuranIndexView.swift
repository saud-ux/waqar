import SwiftUI
import WaqarQuranCore
import WaqarPresentationCore

/// Surah and juz' index plus "go to verse", all from the official dataset metadata.
struct QuranIndexView: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @State private var mode = 0
    @State private var goSurah = 1
    @State private var goAyah = 1

    var body: some View {
        List {
            Section {
                Picker("الفهرس", selection: $mode) {
                    Text("السور").tag(0)
                    Text("الأجزاء").tag(1)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            }
            if mode == 0 {
                Section("السور") {
                    ForEach(library.surahs) { surah in
                        NavigationLink(value: QuranRoute.reader(page: surah.firstPage,
                                                                focus: WaqarVerseKey(surah: surah.number, ayah: 1))) {
                            HStack(spacing: 12) {
                                Text(WaqarArabic.digits(surah.number))
                                    .font(.subheadline.monospacedDigit().weight(.semibold))
                                    .frame(minWidth: 34, minHeight: 34)
                                    .background(WaqarPalette.sageSoft, in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(library.surahTitle(surah.number))
                                        .font(.custom(WaqarQuranLibrary.fontName, size: 22, relativeTo: .headline))
                                    Text("\(WaqarArabic.digits(surah.ayahCount)) آية · الصفحة \(WaqarArabic.digits(surah.firstPage))")
                                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                                }
                            }
                            .foregroundStyle(WaqarPalette.ink)
                        }
                        .accessibilityIdentifier("surah.\(surah.number)")
                    }
                }
            } else {
                Section("الأجزاء") {
                    ForEach(library.juzStarts) { juz in
                        NavigationLink(value: QuranRoute.reader(page: juz.page,
                                                                focus: WaqarVerseKey(surah: juz.surah, ayah: juz.ayah))) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("الجزء \(WaqarArabic.digits(juz.juz))").font(.headline)
                                Text("يبدأ من \(library.surahTitle(juz.surah)) الآية \(WaqarArabic.digits(juz.ayah)) · الصفحة \(WaqarArabic.digits(juz.page))")
                                    .font(.caption).foregroundStyle(WaqarPalette.muted)
                            }
                            .foregroundStyle(WaqarPalette.ink)
                        }
                        .accessibilityIdentifier("juz.\(juz.juz)")
                    }
                }
            }
            Section("الانتقال إلى آية") {
                Stepper("السورة \(WaqarArabic.digits(goSurah))", value: $goSurah, in: 1...114)
                    .onChange(of: goSurah) { _, _ in goAyah = 1 }
                Stepper("الآية \(WaqarArabic.digits(goAyah))", value: $goAyah,
                        in: 1...(library.surah(goSurah)?.ayahCount ?? 1))
                if let verse = library.verse(WaqarVerseKey(surah: goSurah, ayah: goAyah)) {
                    NavigationLink("افتح \(library.surahTitle(goSurah)) الآية \(WaqarArabic.digits(goAyah))",
                                   value: QuranRoute.reader(page: verse.page, focus: verse.key))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("فهرس المصحف")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Offline search over the separate normalized index; results show the untouched official text.
struct QuranSearchView: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @State private var query = ""
    @State private var results: [WaqarVerse] = []

    var body: some View {
        List {
            Section {
                TextField("ابحث بكلمات من الآية", text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .accessibilityIdentifier("search.field")
                    .onSubmit(run)
                    .onChange(of: query) { _, _ in run() }
            } footer: {
                Text("البحث يتجاهل التشكيل في فهرس منفصل، ويعرض النص الأصلي دون تعديل.")
            }
            if query.trimmingCharacters(in: .whitespaces).count >= 2 {
                Section("النتائج: \(WaqarArabic.digits(results.count))") {
                    if results.isEmpty {
                        Text("لا توجد نتائج مطابقة.").foregroundStyle(WaqarPalette.muted)
                    }
                    ForEach(results, id: \.key) { verse in
                        NavigationLink(value: QuranRoute.reader(page: verse.page, focus: verse.key)) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(verse.uthmaniText)
                                    .font(.custom(WaqarQuranLibrary.fontName, size: 22, relativeTo: .body))
                                    .lineLimit(3)
                                Text("\(library.surahTitle(verse.surah)) · الآية \(WaqarArabic.digits(verse.ayah)) · الصفحة \(WaqarArabic.digits(verse.page))")
                                    .font(.caption).foregroundStyle(WaqarPalette.muted)
                            }
                            .foregroundStyle(WaqarPalette.ink)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(verse.imlaeiText)
                            .accessibilityValue("\(library.surahTitle(verse.surah))، الآية \(WaqarArabic.digits(verse.ayah))")
                        }
                        .accessibilityIdentifier("search.result")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("البحث في القرآن")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func run() {
        let text = query.trimmingCharacters(in: .whitespaces)
        results = text.count >= 2 ? library.search(text) : []
    }
}
