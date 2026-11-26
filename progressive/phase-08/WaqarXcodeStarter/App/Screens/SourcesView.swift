import SwiftUI

/// Attribution and license notices for bundled or referenced content (config/WAQAR_CONTENT_SOURCES.json).
struct SourcesView: View {
    private var fontLicense: String { bundledText("KFGQPC_FONT_LICENSE") }

    private struct FontLicense { let name: String; let file: String }

    private static let shareFontLicenses = [
        FontLicense(name: "Amiri", file: "AMIRI_OFL"), FontLicense(name: "Markazi Text", file: "MARKAZI_TEXT_OFL"),
        FontLicense(name: "El Messiri", file: "EL_MESSIRI_OFL"), FontLicense(name: "Reem Kufi", file: "REEM_KUFI_OFL"),
        FontLicense(name: "IBM Plex Sans Arabic", file: "IBM_PLEX_SANS_ARABIC_OFL"),
        FontLicense(name: "Readex Pro", file: "READEX_PRO_OFL"), FontLicense(name: "Tajawal", file: "TAJAWAL_OFL"),
        FontLicense(name: "Aref Ruqaa", file: "AREF_RUQAA_OFL"),
    ]

    private func bundledText(_ name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text
    }

    var body: some View {
        List {
            Section("القرآن الكريم") {
                Text("نص القرآن الكريم وخطه من مجمع الملك فهد لطباعة المصحف الشريف — المدينة المنورة.")
                Text("الخط الحاسوبي يونيكود (رواية حفص) — الإصدار 15.0، بلا أي تعديل على النص.")
                    .font(.subheadline).foregroundStyle(WaqarPalette.muted)
                Link("منصة مطوري برمجيات القرآن الكريم", destination: URL(string: "https://qurancomplex.gov.sa/quran-dev/")!)
            }
            Section("ترخيص خط المجمع (النص الأصلي)") {
                Text(fontLicense)
                    .font(.caption2)
                    .environment(\.layoutDirection, .leftToRight)
                    .multilineTextAlignment(.leading)
            }
            Section("خط الأرقام") {
                Text("أرقام الشاشة الرئيسية بخط Noto Kufi Arabic من مشروع Noto، بترخيص SIL Open Font License 1.1.")
                    .font(.subheadline)
                Text(bundledText("NOTO_KUFI_ARABIC_OFL"))
                    .font(.caption2)
                    .environment(\.layoutDirection, .leftToRight)
                    .multilineTextAlignment(.leading)
            }
            Section("خط الوقت") {
                Text("عدّاد الشاشة الرئيسية وأوقاتها بخط Rubik من مشروع Rubik، بترخيص SIL Open Font License 1.1.")
                    .font(.subheadline)
                Text(bundledText("RUBIK_OFL"))
                    .font(.caption2)
                    .environment(\.layoutDirection, .leftToRight)
                    .multilineTextAlignment(.leading)
            }
            Section("خطوط بطاقات المشاركة") {
                Text("الأدعية والأذكار في بطاقات المشاركة بالخط اللي يختاره المستخدم. كل الخطوط من مكتبة Google Fonts، بترخيص SIL Open Font License 1.1.")
                    .font(.subheadline)
                ForEach(Self.shareFontLicenses, id: \.file) { license in
                    DisclosureGroup(license.name) {
                        Text(bundledText(license.file))
                            .font(.caption2)
                            .environment(\.layoutDirection, .leftToRight)
                            .multilineTextAlignment(.leading)
                    }
                    .font(.subheadline)
                }
            }
            Section("مواقيت الصلاة والمدن") {
                Text("تُحسب المواقيت على جهازك بمكتبة Adhan (رخصة MIT). طريقة أم القرى قورنت بجداول تقويم أم القرى الرسمي (مدينة الملك عبدالعزيز للعلوم والتقنية).")
                    .font(.subheadline)
                Text("بيانات المدن من GeoNames (geonames.org) بترخيص المشاع الإبداعي CC BY 4.0، وبعض الأسماء العربية من Wikidata (CC0).")
                    .font(.subheadline)
                Link("ترخيص CC BY 4.0", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
                Link("GeoNames", destination: URL(string: "https://www.geonames.org/")!)
            }
            Section("التلاوات") {
                Text("التلاوات تُبث وتُنزَّل من موقع MP3Quran.net، الذي ينصّ في صفحته على أن جميع الحقوق متاحة لكل زائر أو مطوّر. لا يتضمن التطبيق تسجيلات صوتية مضمّنة؛ السور المنزّلة تُحفظ على جهازك فقط.")
                    .font(.subheadline)
                Text("أوقات الآيات التي تُظهر الآيات مع التلاوة من MP3Quran.net أيضًا، لتسجيلات ياسر الدوسري وعبدالله البعيجان ومحمد صديق المنشاوي.")
                    .font(.subheadline)
                Link("MP3Quran.net", destination: URL(string: "https://www.mp3quran.net/ar/privacy")!)
            }
            Section("المساجد القريبة") {
                Text("بيانات المساجد من OpenStreetMap © مساهمو OpenStreetMap، بترخيص قاعدة البيانات المفتوحة (ODbL)، عبر Overpass API.")
                    .font(.subheadline)
                Text("الخريطة من OpenFreeMap و© OpenMapTiles، ببيانات © مساهمي OpenStreetMap، وتُعرض بمكتبة MapLibre Native (ترخيص BSD).")
                    .font(.subheadline)
                Link("OpenStreetMap", destination: URL(string: "https://www.openstreetmap.org/copyright")!)
                Link("OpenFreeMap", destination: URL(string: "https://openfreemap.org/")!)
            }
            Section("الأذكار") {
                Text("حصن المسلم من أذكار الكتاب والسنة — الشيخ سعيد بن علي بن وهف القحطاني، من موقع hisnmuslim.com، نصًّا وعددًا كما نُشرت. الآيات ضمن الأذكار تُعرض من نص مجمع الملك فهد.")
                    .font(.subheadline)
            }
        }
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("الحقوق والتراخيص")
        .navigationBarTitleDisplayMode(.inline)
    }
}
