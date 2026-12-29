import SwiftUI
import WaqarPresentationCore
import WaqarWords

/// Attribution and license notices for bundled or referenced content (config/WAQAR_CONTENT_SOURCES.json).
/// D165 (owner, 2026-11-28, option «ب»): a short list grouped into content, data and fonts; each row
/// opens its own page with an Arabic summary, its links, and the original license text verbatim in a
/// reading box. The texts are the same as before; only their layout changed.
struct SourcesView: View {
    var body: some View {
        List {
            Section(tr("المحتوى")) {
                row(.quran)
                row(.meanings)
                row(.tafsirs)
                row(.recitations)
                row(.adhkar)
                row(.adhkarMeanings)
                row(.names)
                row(.hadiths)
            }
            Section(tr("البيانات")) {
                row(.prayerTimes)
                row(.cities)
            }
            Section(tr("الخطوط")) {
                row(.mushafFont)
                row(.appFonts)
            }
        }
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle(tr("الحقوق والتراخيص"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ source: WaqarSource) -> some View {
        NavigationLink { SourceDetailView(source: source) } label: {
            HStack(spacing: 12) {
                SourceIcon(source: source, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(source.title).font(.subheadline.weight(.semibold)).foregroundStyle(WaqarPalette.ink)
                    Text(source.subtitle).font(.caption).foregroundStyle(WaqarPalette.muted)
                }
            }
            .padding(.vertical, 2)
        }
        .accessibilityIdentifier("sources.\(source.rawValue)")
    }
}

/// Every source the app credits, with its summary, links and bundled license files.
enum WaqarSource: String, CaseIterable, Identifiable {
    case quran, meanings, tafsirs, recitations, adhkar, adhkarMeanings, names, hadiths, prayerTimes, cities, mushafFont, appFonts
    var id: String { rawValue }

    var title: String {
        switch self {
        case .quran: return tr("القرآن الكريم")
        case .meanings: return tr("معاني القرآن")
        case .tafsirs: return tr("التفسير")
        case .adhkarMeanings: return tr("معاني الأذكار")
        case .names: return tr("أسماء الله الحسنى من الكتاب والسنة")
        case .hadiths: return tr("نصوص الأحاديث")
        case .recitations: return tr("التلاوات")
        case .adhkar: return tr("الأذكار")
        case .prayerTimes: return tr("مواقيت الصلاة")
        case .cities: return tr("المدن")
        case .mushafFont: return tr("خط المصحف")
        case .appFonts: return tr("خطوط التطبيق والبطاقات")
        }
    }

    var subtitle: String {
        switch self {
        case .quran: return tr("مجمع الملك فهد لطباعة المصحف الشريف")
        case .meanings: return "QuranEnc.com"
        case .tafsirs: return tr("الميسر والسعدي وبيان المعاني")
        case .adhkarMeanings: return "IslamHouse.com"
        case .names: return "TerminologyEnc.com · IslamEnc.com"
        case .hadiths: return "HadeethEnc.com"
        case .recitations: return "MP3Quran.net"
        case .adhkar: return tr("حصن المسلم")
        case .prayerTimes: return "Adhan · MIT"
        case .cities: return "GeoNames · CC BY 4.0"
        case .mushafFont: return tr("مجمع الملك فهد")
        case .appFonts: return tr("10 خطوط · SIL Open Font License 1.1")
        }
    }

    var symbol: String {
        switch self {
        case .quran: return "book.closed.fill"
        case .meanings: return "character.bubble.fill"
        case .tafsirs: return "text.book.closed.fill"
        case .adhkarMeanings: return "text.bubble.fill"
        case .names: return "sparkles"
        case .hadiths: return "quote.bubble.fill"
        case .recitations: return "waveform"
        case .adhkar: return "hands.sparkles.fill"
        case .prayerTimes: return "clock.fill"
        case .cities: return "mappin.and.ellipse"
        case .mushafFont: return "character.book.closed.fill"
        case .appFonts: return "textformat"
        }
    }

    var tint: Color {
        switch self {
        case .quran, .mushafFont: return Color(hex: 0x294936)
        case .meanings, .tafsirs, .hadiths: return Color(hex: 0x3E6B5A)
        case .recitations: return Color(hex: 0xB98A3E)
        case .adhkar, .adhkarMeanings, .names: return Color(hex: 0x7A6A9E)
        case .prayerTimes: return Color(hex: 0x3F80B0)
        case .cities: return Color(hex: 0x4E8A5E)
        case .appFonts: return Color(hex: 0x8A6A4A)
        }
    }

    /// The Arabic notes shown on the source's page, as they were on the single page before.
    var notes: [String] {
        switch self {
        case .quran:
            return [tr("نص القرآن الكريم وخطه من مجمع الملك فهد لطباعة المصحف الشريف — المدينة المنورة."),
                    tr("الخط الحاسوبي يونيكود (رواية حفص) — الإصدار 15.0، بلا أي تعديل على النص.")]
        case .meanings:
            // D234, D282: QuranEnc's terms: the name, the version and the source of each, with the text unchanged; the
            // page lists those on the phone, as their files say.
            return [tr("ترجمات معاني القرآن الكريم كما ينشرها موقع QuranEnc.com، بلا أي تعديل أو إضافة أو حذف. هي ترجمة لمعانيه، وليست القرآن نفسه."),
                    tr("ترجمة معاني القرآن الكريم إلى الإنجليزية من مركز رواد الترجمة، بالتعاون مع جمعية الربوة للدعوة وجمعية خدمة المحتوى الإسلامي باللغات وموقع IslamHouse.com، كما ينشرها موقع موسوعة القرآن الكريم QuranEnc.com، بلا أي تعديل أو إضافة أو حذف."),
                    tr("ملاحظاتك على الترجمة تُرسل إلى QuranEnc.com من صفحة الآية هناك.")]
        case .tafsirs:
            return [tr("نصوص التفسير كما نُشرت، بلا أي تعديل أو إضافة أو حذف.")]
        case .adhkarMeanings:
            return [tr("معاني الأذكار من كتب موقع IslamHouse.com كما نُشرت، بلا أي تعديل أو إضافة أو حذف.")]
        case .names:
            return [tr("معاني أسماء الله الحسنى كما نشرتها مصادرها، بلا أي تعديل أو إضافة أو حذف.")]
        case .hadiths:
            return [tr("نصوص الأحاديث ودرجاتها من HadeethEnc.com كما نُشرت، بلا أي تعديل أو إضافة أو حذف.")]
        case .recitations:
            return [tr("التلاوات تُبث وتُنزَّل من موقع MP3Quran.net، الذي ينصّ في صفحته على أن جميع الحقوق متاحة لكل زائر أو مطوّر. لا يتضمن التطبيق تسجيلات صوتية مضمّنة؛ السور المنزّلة تُحفظ على جهازك فقط."),
                    tr("أوقات الآيات التي تُظهر الآيات مع التلاوة من MP3Quran.net أيضًا، لتسجيلات ياسر الدوسري وعبدالله البعيجان ومحمد صديق المنشاوي وعلي جابر.")]
        case .adhkar:
            return [tr("حصن المسلم من أذكار الكتاب والسنة — الشيخ سعيد بن علي بن وهف القحطاني، من موقع hisnmuslim.com، نصًّا وعددًا كما نُشرت. الآيات ضمن الأذكار تُعرض من نص مجمع الملك فهد."),
                    tr("الرقية الشرعية: آيات من القرآن الكريم تُعرض من نص مجمع الملك فهد، والرقية النبوية من حصن المسلم، ورقيتان من رياض الصالحين (٩٠٢ و٩٠٨) كما في شرح الشيخ عبدالعزيز بن باز على موقعه binbaz.org.sa. وأدعية المرض: آيات من نص مجمع الملك فهد، وأدعية من حصن المسلم (الألم، والعافية، والكرب، والهم والحزن، وما استصعب من أمر، وحسبنا الله، والحوقلة، والمصيبة)."),
                    tr("أدعية الحج والعمرة: من حصن المسلم، ومعها أدعية للطواف وشرب ماء زمزم والسعي من صفحتين رسميتين كما نُشرتا: «أدعية الحاج والمعتمر» في بوابة القاصد (رئاسة الشؤون الدينية بالمسجد الحرام والمسجد النبوي)، و«أدعية ترافقك في رحلة العمرة» في منصة نسك (وزارة الحج والعمرة).")]
        case .prayerTimes:
            return [tr("تُحسب المواقيت على جهازك بمكتبة Adhan (رخصة MIT). طريقة أم القرى قورنت بجداول تقويم أم القرى الرسمي (مدينة الملك عبدالعزيز للعلوم والتقنية). وطريقة لجنة رؤية الهلال في المملكة المتحدة قورنت بجدول لندن الموحّد لأوقات الصلاة (مسجد شرق لندن والمسجد المركزي في لندن).")]
        case .cities:
            return [tr("بيانات المدن من GeoNames (geonames.org) بترخيص المشاع الإبداعي CC BY 4.0، وبعض الأسماء العربية من Wikidata (CC0).")]
        case .mushafFont:
            // D261: the 1421 print's page fonts, fetched by the reader, and its page layout.
            return [tr("خط مجمع الملك فهد لطباعة المصحف الشريف، الخط الحاسوبي يونيكود (رواية حفص) — الإصدار 15.0، مستخدم كما هو بلا تعديل. نص ترخيصه الأصلي أدناه."),
                    tr("خط مصحف المدينة (طبعة 1421هـ) QPC V2 من مجمع الملك فهد لطباعة المصحف الشريف، ومخطط الصفحات من مكتبة QUL")]
        case .appFonts:
            return [tr("أرقام الشاشة الرئيسية بخط Noto Kufi Arabic من مشروع Noto، بترخيص SIL Open Font License 1.1."),
                    tr("عدّاد الشاشة الرئيسية وأوقاتها بخط Rubik من مشروع Rubik، بترخيص SIL Open Font License 1.1."),
                    tr("الأدعية والأذكار في بطاقات المشاركة بالخط الذي يختاره المستخدم. كل الخطوط من مكتبة Google Fonts، بترخيص SIL Open Font License 1.1.")]
        }
    }

    var links: [(title: String, url: URL)] {
        switch self {
        case .quran:
            return [(tr("منصة مطوري برمجيات القرآن الكريم"), URL(string: "https://qurancomplex.gov.sa/quran-dev/")!)]
        case .mushafFont:
            return [(tr("منصة مطوري برمجيات القرآن الكريم"), URL(string: "https://qurancomplex.gov.sa/quran-dev/")!),
                    (tr("شروط استخدام خطوط المجمع"), URL(string: "https://dm.qurancomplex.gov.sa/en/copyright-2")!),
                    (tr("مكتبة QUL"), URL(string: "https://qul.tarteel.ai")!)]
        case .meanings:
            return [(tr("شروط QuranEnc.com"), URL(string: "https://quranenc.com/en/home/api/")!)]
        case .adhkarMeanings:
            return [("IslamHouse.com", URL(string: "https://islamhouse.com/")!)]
        case .names:
            return [("TerminologyEnc.com", URL(string: "https://terminologyenc.com/ar/browse/category/758")!),
                    ("IslamEnc.com", URL(string: "https://islamenc.com/")!)]
        case .hadiths:
            return [("HadeethEnc.com", URL(string: "https://hadeethenc.com/")!)]
        case .recitations:
            return [("MP3Quran.net", URL(string: "https://www.mp3quran.net/ar/privacy")!)]
        case .cities:
            return [(tr("ترخيص CC BY 4.0"), URL(string: "https://creativecommons.org/licenses/by/4.0/")!),
                    ("GeoNames", URL(string: "https://www.geonames.org/")!)]
        case .tafsirs, .adhkar, .prayerTimes, .appFonts:
            return []
        }
    }

    /// D282: a published text on the phone, in the words its permission asks for, with its page.
    struct Work: Identifiable {
        let id: String
        let line: String
        let url: URL?
        var isRightToLeft = false
    }

    /// What is on the phone now, with the versions its own files have.
    @MainActor var works: [Work] {
        let store = WaqarEncStore.shared
        switch self {
        case .meanings:
            return WaqarMeaningChoice.onPhone(store.installed).map {
                Work(id: $0.id, line: "\($0.title) · v\($0.version) · Source: \($0.source)", url: $0.link)
            }
        case .tafsirs:
            return WaqarTafsirKey.allCases.map { key in
                let ref = WaqarTafsirs.ref(key)
                let version = store.installed.item(ref)?.version ?? WaqarEncBundled.version(ref)
                return Work(id: key.rawValue, line: key.credit + (version.map { " · " + $0 } ?? ""),
                            url: URL(string: "https://quranenc.com/ar/browse/" + key.rawValue), isRightToLeft: true)
            }
        case .adhkarMeanings:
            return (WaqarOwnLanguageTexts.shared.adhkar?.books ?? []).map { Work(id: $0.id, line: $0.credit, url: $0.link) }
        case .names:
            let book = WaqarNames.shared.list?.listSource.map {
                Work(id: "list", line: tr("مصدر الأسماء") + ": " + $0.line, url: $0.link, isRightToLeft: true)
            }
            return (book.map { [$0] } ?? []) + store.installed.items(.names).map { Work(id: $0.id, line: "\($0.native) · \($0.version) · Source: \($0.source)", url: $0.link) }
        default:
            return []
        }
    }

    /// Bundled license files shown verbatim (display name, file name without ".txt").
    var licenses: [(name: String, file: String)] {
        switch self {
        case .mushafFont:
            return [(tr("ترخيص خط المجمع (النص الأصلي)"), "KFGQPC_FONT_LICENSE")]
        case .appFonts:
            return [("Noto Kufi Arabic", "NOTO_KUFI_ARABIC_OFL"), ("Rubik", "RUBIK_OFL"),
                    ("Amiri", "AMIRI_OFL"), ("Markazi Text", "MARKAZI_TEXT_OFL"),
                    ("El Messiri", "EL_MESSIRI_OFL"), ("Reem Kufi", "REEM_KUFI_OFL"),
                    ("IBM Plex Sans Arabic", "IBM_PLEX_SANS_ARABIC_OFL"), ("Readex Pro", "READEX_PRO_OFL"),
                    ("Tajawal", "TAJAWAL_OFL"), ("Aref Ruqaa", "AREF_RUQAA_OFL")]
        default:
            return []
        }
    }
}

private struct SourceIcon: View {
    let source: WaqarSource
    let size: CGFloat
    var body: some View {
        Image(systemName: source.symbol)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(source.tint, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// One source: its icon and name, the Arabic notes and links, then each license verbatim.
struct SourceDetailView: View {
    let source: WaqarSource
    /// What was downloaded or deleted shows on the open page.
    @ObservedObject private var store = WaqarEncStore.shared
    @ObservedObject private var ownLanguage = WaqarOwnLanguageTexts.shared

    init(source: WaqarSource) { self.source = source }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(spacing: 8) {
                    SourceIcon(source: source, size: 52)
                    Text(source.title).font(.title3.weight(.bold)).foregroundStyle(WaqarPalette.ink)
                    Text(source.subtitle).font(.subheadline).foregroundStyle(WaqarPalette.muted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(source.notes, id: \.self) { note in
                        Text(note)
                            .font(.subheadline)
                            .foregroundStyle(WaqarPalette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(source.works) { work in
                        Group {
                            if let url = work.url {
                                Link(destination: url) { Text(verbatim: work.line).underline() }
                            } else {
                                Text(verbatim: work.line)
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(WaqarPalette.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .environment(\.layoutDirection, work.isRightToLeft ? .rightToLeft : .leftToRight)
                    }
                    ForEach(Array(source.links.enumerated()), id: \.offset) { _, link in
                        Link(destination: link.url) {
                            Label(link.title, systemImage: "arrow.up.forward")
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(WaqarPalette.sageSoft, in: Capsule())
                        }
                        .foregroundStyle(WaqarPalette.forest)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))

                ForEach(Array(source.licenses.enumerated()), id: \.offset) { _, license in
                    if source.licenses.count == 1 {
                        Text(tr("النص الأصلي للترخيص"))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(WaqarPalette.muted)
                            .padding(.horizontal, 4)
                        LicenseText(file: license.file)
                    } else {
                        DisclosureGroup {
                            LicenseText(file: license.file).padding(.top, 8)
                        } label: {
                            Text(license.name).font(.subheadline.weight(.semibold)).foregroundStyle(WaqarPalette.ink)
                        }
                        .tint(WaqarPalette.forest)
                        .padding(14)
                        .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
                    }
                }
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle(source.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A bundled license file, verbatim, left-to-right in a quiet reading box.
private struct LicenseText: View {
    let file: String

    private var text: String {
        guard let url = Bundle.main.url(forResource: file, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text
    }

    var body: some View {
        Text(text)
            .font(.system(.caption2, design: .monospaced))
            .foregroundStyle(WaqarPalette.ink.opacity(0.85))
            .multilineTextAlignment(.leading)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(WaqarPalette.sageSoft.opacity(0.55), in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
            .environment(\.layoutDirection, .leftToRight)
    }
}
