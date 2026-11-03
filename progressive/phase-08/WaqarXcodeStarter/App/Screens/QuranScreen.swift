import SwiftUI
import WaqarLocalStateCore
import WaqarPresentationCore

/// Quran tab. The reader opens only when the bundled official database passes the store's
/// publication gate (owner-approved KFGQPC Hafs v15.0); otherwise the honest gate stays.
struct QuranScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    @State private var requestedPage: Int = 1
    @State private var confirmingPage = false
    @State private var undoingPage = false
    @State private var bookmarkToDelete: WaqarQuranBookmark?

    var body: some View {
        WaqarPage {
            // One container INSIDE the page's NavigationStack so destinations and dialogs register once.
            VStack(alignment: .leading, spacing: 16) {
                WaqarHeaderBanner(title: "القرآن الكريم",
                                  subtitle: library.isAvailable ? "رواية حفص عن عاصم" : nil)
                sourceCard
                if library.isAvailable {
                    resumeSection
                    navigationRow
                }
                bookmarksSection
                khatmaSection
                recitationsLink
            }
            .navigationDestination(for: QuranRoute.self) { route in destination(route) }
            // Widget deep links (waqar://quran/resume, waqar://quran/page/N) push the reader once.
            .navigationDestination(item: $router.quranRoute) { route in destination(route) }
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
    }

    @ViewBuilder private func destination(_ route: QuranRoute) -> some View {
        switch route {
        case .reader(let page, let focus): QuranReaderView(page: page, focus: focus)
        case .mushaf(let page, let focus): QuranReaderView(page: page, focus: focus, isTabHome: true)
        case .index: QuranIndexView()
        case .search: QuranSearchView()
        case .recitations: RecitationsView()
        }
    }

    @ViewBuilder private var sourceCard: some View {
        if library.isAvailable {
            WaqarEmptyState(symbol: "book.closed.fill", title: "المصحف برواية حفص",
                            explanation: "النص الرسمي من \(WaqarQuranLibrary.datasetLabel)، دون أي تعديل، في صفحات بإطار المصحف مرتبة حسب صفحاته.")
        } else {
            WaqarEmptyState(symbol: "book.closed.fill", title: "المصحف برواية حفص",
                            explanation: "لن نعرض آيات من مصدر غير موثق. بعد استيراد قاعدة مجمع الملك فهد واجتياز فحوصات الآيات ستظهر صفحات المصحف والبحث والتفسير.")
        }
    }

    private var resumeSection: some View {
        let position = session.readingPosition
        let page = position?.pageNumber ?? 1
        let focus = position.map { WaqarVerseKey(surah: $0.surahNumber, ayah: $0.ayahNumber) }
        return NavigationLink(value: QuranRoute.reader(page: page, focus: focus)) {
            WaqarSurface {
                HStack(spacing: 12) {
                    Image(systemName: "book.pages.fill")
                        .font(.title2)
                        .foregroundStyle(WaqarPalette.forest)
                        .frame(width: 50, height: 50)
                        .background(WaqarPalette.sageSoft, in: RoundedRectangle(cornerRadius: 14))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("متابعة القراءة").font(.headline)
                        if let position {
                            Text("آخر موضع: \(library.surahTitle(position.surahNumber)) · الآية \(WaqarArabic.digits(position.ayahNumber)) · الصفحة \(WaqarArabic.digits(position.pageNumber))")
                                .font(.subheadline)
                                .accessibilityIdentifier("quran.resumeLine")
                        } else {
                            Text("ابدأ من سورة الفاتحة").font(.subheadline).foregroundStyle(WaqarPalette.muted)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.left").foregroundStyle(WaqarPalette.muted).accessibilityHidden(true)
                }
                .foregroundStyle(WaqarPalette.ink)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("quran.resume")
    }

    private var navigationRow: some View {
        HStack(spacing: 10) {
            navTile("فهرس السور والأجزاء", symbol: "list.number", route: .index, id: "quran.index")
            navTile("البحث في القرآن", symbol: "magnifyingglass", route: .search, id: "quran.search")
        }
    }

    private func navTile(_ title: String, symbol: String, route: QuranRoute, id: String) -> some View {
        NavigationLink(value: route) {
            VStack(spacing: 8) {
                Image(systemName: symbol).font(.title3).foregroundStyle(WaqarPalette.forest).accessibilityHidden(true)
                Text(title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(WaqarPalette.ink)
            .frame(maxWidth: .infinity, minHeight: 76)
            .padding(.vertical, 6)
            .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(WaqarPalette.sage.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private var bookmarksSection: some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 10) {
                Text("العلامات المرجعية").font(.headline)
                if session.bookmarks.isEmpty {
                    Text(library.isAvailable ? "لا توجد علامات مرجعية بعد. أضفها من شريط صفحة القراءة أو بالضغط المطوّل على آية."
                                             : "لا توجد علامات مرجعية بعد. تُضاف من صفحات المصحف بعد استيراده.")
                        .font(.subheadline).foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(session.bookmarks) { bookmark in
                        HStack {
                            NavigationLink(value: QuranRoute.reader(page: bookmark.position.pageNumber,
                                                                    focus: WaqarVerseKey(surah: bookmark.position.surahNumber,
                                                                                         ayah: bookmark.position.ayahNumber))) {
                                HStack {
                                    Image(systemName: "bookmark.fill").foregroundStyle(WaqarPalette.forest)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(bookmark.label).font(.subheadline.weight(.semibold))
                                        Text("الصفحة \(WaqarArabic.digits(bookmark.position.pageNumber))")
                                            .font(.caption).foregroundStyle(WaqarPalette.muted)
                                    }
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!library.isAvailable)
                            .accessibilityIdentifier("bookmark.open")
                            Button { bookmarkToDelete = bookmark } label: {
                                Image(systemName: "trash").frame(minWidth: 44, minHeight: 44)
                            }
                            .accessibilityLabel("حذف العلامة " + bookmark.label)
                            .accessibilityIdentifier("bookmark.delete")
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
                            Text(WaqarArabic.progressPercent(session.khatmaFraction))
                                .font(.caption2.weight(.bold))
                                .multilineTextAlignment(.center)
                                .minimumScaleFactor(0.7)
                                .padding(6)
                        }
                        .frame(width: 70, height: 70)
                        Text("\(WaqarArabic.digits(session.confirmedPages)) من ٦٠٤ صفحات مؤكدة")
                            .font(.headline)
                            .accessibilityIdentifier("khatma.summary")
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityValue(WaqarArabic.progressPercent(session.khatmaFraction))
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
                            // Explicit white: the card's ink style would otherwise override the label.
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

    private var recitationsLink: some View {
        NavigationLink(value: QuranRoute.recitations) {
            WaqarSurface {
                HStack(spacing: 12) {
                    Image(systemName: "waveform").font(.title3).foregroundStyle(WaqarPalette.forest)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("التلاوات").font(.headline)
                        Text("خمسة قرّاء معتمدون · التشغيل بانتظار إذن المصدر")
                            .font(.caption).foregroundStyle(WaqarPalette.muted)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.left").foregroundStyle(WaqarPalette.muted).accessibilityHidden(true)
                }
                .foregroundStyle(WaqarPalette.ink)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("quran.recitations")
    }
}
