import SwiftUI

/// Attribution and license notices for bundled or referenced content (config/WAQAR_CONTENT_SOURCES.json).
struct SourcesView: View {
    private var fontLicense: String { bundledText("KFGQPC_FONT_LICENSE") }

    private func bundledText(_ name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text
    }

    var body: some View {
        List {
            Section("القرآن الكريم") {
                Text("نص القرآن الكريم وخطه من مجمع الملك فهد لطباعة المصحف الشريف — المدينة المنورة.")
                Text("الخط الحاسوبي يونيكود (رواية حفص) — الإصدار ١٥٫٠، بلا أي تعديل على النص.")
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
            Section("مواقيت الصلاة والمدن") {
                Text("تُحسب المواقيت على جهازك بمكتبة Adhan (رخصة MIT). طريقة أم القرى قورنت بجداول تقويم أم القرى الرسمي (مدينة الملك عبدالعزيز للعلوم والتقنية).")
                    .font(.subheadline)
                Text("بيانات المدن من GeoNames (geonames.org) بترخيص المشاع الإبداعي CC BY 4.0، وبعض الأسماء العربية من Wikidata (CC0).")
                    .font(.subheadline)
                Link("ترخيص CC BY 4.0", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
                Link("GeoNames", destination: URL(string: "https://www.geonames.org/")!)
            }
            Section("التلاوات") {
                Text("أسماء القرّاء وتوفّر السور مأخوذة من فهرس MP3Quran.net (بيانات وصفية فقط). لا يتضمن التطبيق تسجيلات صوتية، والتشغيل غير مفعّل حتى الحصول على إذن مكتوب.")
                    .font(.subheadline)
            }
            Section("الأذكار") {
                Text("المرجع المرشّح: حصن المسلم من أذكار الكتاب والسنة — الشيخ سعيد بن علي بن وهف القحطاني. لا يُعرض أي ذكر قبل المراجعة الشرعية والتحقق من إذن إعادة النشر.")
                    .font(.subheadline)
            }
        }
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("المصادر والتراخيص")
        .navigationBarTitleDisplayMode(.inline)
    }
}
