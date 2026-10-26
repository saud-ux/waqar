import SwiftUI
import WaqarLocalStateCore
import WaqarPresentationCore

/// Quran tab. The reader stays gated until the official KFGQPC Hafs text is imported and verified
/// (Phase 05); resume, bookmarks and khatma progress use the real local store.
struct QuranScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @State private var requestedPage: Int = 1
    @State private var confirmingPage = false
    @State private var undoingPage = false
    @State private var bookmarkToDelete: WaqarQuranBookmark?

    var body: some View {
        WaqarPage {
            WaqarHeaderBanner(title: "القرآن الكريم")
            WaqarEmptyState(symbol: "book.closed.fill", title: "المصحف برواية حفص",
                            explanation: "لن نعرض آيات من مصدر غير موثق. بعد استيراد قاعدة مجمع الملك فهد واجتياز فحوصات الآيات ستظهر صفحات المصحف والبحث والتفسير.")
            resumeSection
            bookmarksSection
            khatmaSection
        }
        .confirmationDialog("هل أتممت قراءة الصفحة \(WaqarArabic.digits(requestedPage)) بالفعل؟",
                            isPresented: $confirmingPage, titleVisibility: .visible) {
            Button("نعم، أتممت قراءتها") { Task { await session.confirmKhatma(page: requestedPage) } }
            Button("إلغاء", role: .cancel) { }
        }
        .confirmationDialog("التراجع عن تأكيد الصفحة \(WaqarArabic.digits(requestedPage))؟",
                            isPresented: $undoingPage, titleVisibility: .visible) {
            Button("نعم، تراجع عن التأكيد", role: .destructive) { Task { await session.undoKhatma(page: requestedPage) } }
            Button("إلغاء", role: .cancel) { }
        } message: {
            Text("لن يؤثر ذلك في موضع القراءة أو العلامات المرجعية.")
        }
        .confirmationDialog("حذف العلامة المرجعية؟", isPresented: Binding(
            get: { bookmarkToDelete != nil }, set: { if !$0 { bookmarkToDelete = nil } }),
                            titleVisibility: .visible) {
            Button("حذف", role: .destructive) {
                if let id = bookmarkToDelete?.id { Task { await session.removeBookmark(id) } }
            }
            Button("إلغاء", role: .cancel) { }
        }
    }

    private var resumeSection: some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 8) {
                Text("متابعة القراءة").font(.headline)
                if let position = session.readingPosition {
                    Text("آخر موضع: الصفحة \(WaqarArabic.digits(position.pageNumber)) · السورة \(WaqarArabic.digits(position.surahNumber)) · الآية \(WaqarArabic.digits(position.ayahNumber))")
                        .font(.subheadline)
                } else {
                    Text("لا يوجد موضع محفوظ بعد")
                        .font(.subheadline).foregroundStyle(WaqarPalette.muted)
                }
            }
            .foregroundStyle(WaqarPalette.ink)
        }
    }

    private var bookmarksSection: some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 10) {
                Text("العلامات المرجعية").font(.headline)
                if session.bookmarks.isEmpty {
                    Text("لا توجد علامات مرجعية بعد. تُضاف من صفحات المصحف بعد استيراده.")
                        .font(.subheadline).foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(session.bookmarks) { bookmark in
                        HStack {
                            Image(systemName: "bookmark.fill").foregroundStyle(WaqarPalette.forest)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(bookmark.label).font(.subheadline.weight(.semibold))
                                Text("الصفحة \(WaqarArabic.digits(bookmark.position.pageNumber))")
                                    .font(.caption).foregroundStyle(WaqarPalette.muted)
                            }
                            Spacer()
                            Button { bookmarkToDelete = bookmark } label: {
                                Image(systemName: "trash").frame(minWidth: 44, minHeight: 44)
                            }
                            .accessibilityLabel("حذف العلامة " + bookmark.label)
                        }
                    }
                }
            }
            .foregroundStyle(WaqarPalette.ink)
        }
    }

    private var khatmaSection: some View {
        let confirmed = session.isKhatmaConfirmed(page: requestedPage)
        return VStack(alignment: .leading, spacing: 12) {
            WaqarSectionTitle(title: "تقدم الختمة")
            WaqarSurface {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) {
                        WaqarProgressRing(fraction: session.khatmaFraction) {
                            Text(WaqarArabic.percent(session.khatmaFraction)).font(.caption.weight(.bold))
                        }
                        .frame(width: 64, height: 64)
                        Text("\(WaqarArabic.digits(session.confirmedPages)) من ٦٠٤ صفحات مؤكدة")
                            .font(.headline)
                            .accessibilityIdentifier("khatma.summary")
                    }
                    Text("تُحسب الصفحة بتأكيدك فقط؛ لا تُحسب أثناء التمرير، ويمكنك التراجع عن أي تأكيد.")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Stepper(value: $requestedPage, in: 1...604) {
                        Text("الصفحة \(WaqarArabic.digits(requestedPage))")
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityLabel("رقم الصفحة")
                    .accessibilityValue(WaqarArabic.digits(requestedPage))
                    Label(confirmed ? "مؤكدة" : "غير مؤكدة",
                          systemImage: confirmed ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline)
                        .foregroundStyle(confirmed ? WaqarPalette.forest : WaqarPalette.muted)
                        .accessibilityIdentifier("khatma.pageStatus")
                    if confirmed {
                        Button("التراجع عن تأكيد الصفحة") { undoingPage = true }
                            .buttonStyle(.bordered)
                            .tint(WaqarPalette.forest)
                    } else {
                        Button { confirmingPage = true } label: {
                            // Explicit white: the card's ink foreground style would otherwise
                            // override the prominent button's label (found in a CI screenshot).
                            Text("تأكيد إتمام قراءة الصفحة").foregroundStyle(.white)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(WaqarPalette.forest)
                    }
                }
                .foregroundStyle(WaqarPalette.ink)
            }
        }
    }
}
