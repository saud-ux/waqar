import SwiftUI

struct QuranScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @State private var requestedPage: Int = 1
    @State private var showingConfirm = false

    var body: some View {
        WaqarPage {
            WaqarSectionTitle(title: "القرآن الكريم")
            WaqarEmptyState(symbol: "book.closed.fill", title: "المصحف برواية حفص",
                            explanation: "لن نعرض آيات من مصدر غير موثق. بعد استيراد قاعدة مجمع الملك فهد واجتياز فحوصات الآيات ستظهر صفحات المصحف والبحث والتفسير.")
            WaqarSurface {
                VStack(alignment: .leading, spacing: 12) {
                    Text("متابعة القراءة").font(.headline)
                    Text(session.lastReadPage.map { "آخر صفحة محفوظة: \($0)" } ?? "لا يوجد موضع محفوظ بعد")
                        .font(.subheadline).foregroundStyle(WaqarPalette.muted)
                    Text("العلامات المرجعية: \(session.savedState.bookmarks.count)")
                        .font(.subheadline)
                }
                .foregroundStyle(WaqarPalette.ink)
            }
            WaqarSectionTitle(title: "تقدم الختمة")
            WaqarSurface {
                VStack(alignment: .leading, spacing: 12) {
                    Text("\(session.confirmedPages) من 604 صفحة")
                        .font(.headline).foregroundStyle(WaqarPalette.ink)
                    ProgressView(value: Double(session.confirmedPages), total: 604)
                        .tint(WaqarPalette.forest)
                    Text("تأكيد الصفحة يتطلب ضغطك بنفسك؛ لا تُحسب الصفحات أثناء التمرير.")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                    Stepper("الصفحة التي قرأتها: \(requestedPage)", value: $requestedPage, in: 1...604)
                        .font(.subheadline)
                    Button("تأكيد إتمام قراءة الصفحة") { showingConfirm = true }
                        .buttonStyle(.borderedProminent)
                        .tint(WaqarPalette.forest)
                }
            }
            .confirmationDialog("هل أتممت قراءة الصفحة \(requestedPage) بالفعل؟",
                                isPresented: $showingConfirm, titleVisibility: .visible) {
                Button("نعم، أتممت قراءتها") {
                    Task { await session.confirmKhatma(page: requestedPage) }
                }
                Button("إلغاء", role: .cancel) { }
            }
        }
    }
}
