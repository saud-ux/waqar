import SwiftUI
import WaqarAudioPlaybackCore
import WaqarLocalStateCore
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarQuranCore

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

    @State private var pickedInitialPage = false
    /// «التلاوات · القراءة» (owner, 2026-11-04); reading stays the default.
    @AppStorage(QuranMode.storageKey) private var mode = QuranMode.reading.rawValue
    @State private var openPlayer = false
    private typealias P = WaqarHorizonPalette
    private static let paper = Color(hex: 0xFBF6E9)
    private static let paperEdge = Color(hex: 0xE3D2A6)
    private static let paperInk = Color(hex: 0x25372B)
    private static let paperMuted = Color(hex: 0x6B6459)

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    // One container INSIDE the NavigationStack so destinations and dialogs register once.
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        modePicker
                        if mode == QuranMode.listening.rawValue {
                            // The only entry to recitations is the upper segmented tab.
                            QuranListeningHome()
                        } else {
                            if library.isAvailable {
                                readingResumeCard
                            } else {
                                sourceCard
                            }
                            readingActions(proxy)
                            bookmarksSection.id("bookmarks")
                            khatmaSection.id("khatma")
                            readingDailyVerse
                        }
                        // حقوق النص والخط تُعرض في «المصادر والتراخيص» فقط (owner, 2026-11-04).
                    }
                    .foregroundStyle(P.ink)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
                .background(P.page.ignoresSafeArea())
                .safeAreaInset(edge: .top, spacing: 0) {
                    Color.clear.frame(height: 0).background(P.page).accessibilityHidden(true)
                }
                // While reading, a recitation that is playing stays one tap away.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if mode == QuranMode.reading.rawValue {
                        WaqarListeningBar { openPlayer = true }
                    }
                }
                .toolbar(.hidden, for: .navigationBar)
            }
            .navigationDestination(isPresented: $openPlayer) { RecitationsView(openPlayer: true) }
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
        .onAppear {
            // The page to confirm starts at the last page read.
            guard !pickedInitialPage else { return }
            pickedInitialPage = true
            if let page = session.lastReadPage { requestedPage = page }
            // navigationDestination(item:) on a newly-appearing NavigationStack may not fire
            // when the item is already set before the first render (lazy tab init). Re-trigger.
            if let pending = router.quranRoute {
                router.quranRoute = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    router.quranRoute = pending
                }
            }
        }
    }

    // MARK: - Quran reading dashboard (owner-approved 2026-11-06)
    // The actual QuranReaderView is intentionally NOT changed.

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("القرآن الكريم")
                .font(.largeTitle.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            Text("قراءة واستماع لكتاب الله")
                .font(.subheadline)
                .foregroundStyle(P.muted)
            if library.isAvailable {
                Text("رواية حفص عن عاصم")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(P.goldInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(P.goldSoft, in: Capsule())
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .padding(.horizontal, 4)
        .padding(.top, 10)
        // Art on the far side from the title; reaches the screen edge (trailing is the left in RTL).
        .background(alignment: .topTrailing) {
            WaqarQuranHeroArt()
                .frame(width: 170, height: 132)
                .padding(.trailing, -16)
        }
    }

    /// «التلاوات · القراءة» as in the owner's reference image: التلاوات on the right.
    private var modePicker: some View {
        HStack(spacing: 4) {
            modeButton(.listening, title: "التلاوات", symbol: "headphones")
            modeButton(.reading, title: "القراءة", symbol: "book")
        }
        .padding(5)
        .background(P.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color(hex: 0x3C321E).opacity(0.07), radius: 10, y: 4)
    }

    private func modeButton(_ value: QuranMode, title: String, symbol: String) -> some View {
        let on = mode == value.rawValue
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) { mode = value.rawValue }
        } label: {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(on ? P.onAccent : P.ink)
                .frame(maxWidth: .infinity, minHeight: 42)
                .background(on ? P.accent : Color.clear, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("quran.mode.\(value.rawValue)")
    }

    /// Paper-coloured resume card (owner-approved «ب», 2026-11-10): the verse the reader stopped at,
    /// in the mushaf font on mushaf paper, so it stays cream in dark mode like the reader (D31).
    private var readingResumeCard: some View {
        let position = session.readingPosition
        let page = position?.pageNumber ?? 1
        let focus = position.map { WaqarVerseKey(surah: $0.surahNumber, ayah: $0.ayahNumber) }
        let verse = library.verse(focus ?? WaqarVerseKey(surah: 1, ayah: 1))
        return VStack(spacing: 12) {
            Text(resumeLine(position))
                .font(.caption)
                .foregroundStyle(Self.paperMuted)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("quran.resumeLine")
            if let verse {
                Text(WaqarQuranLibrary.displayText(verse.uthmaniText))
                    .font(.custom(WaqarQuranLibrary.fontName, size: 23, relativeTo: .title3))
                    .multilineTextAlignment(.center)
                    .lineSpacing(8)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(verse.imlaeiText)
            }
            HStack(spacing: 10) {
                Text(position.map { "سورة \(library.surahTitle($0.surahNumber))" } ?? "سورة الفاتحة")
                    .font(.title3.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                NavigationLink(value: QuranRoute.reader(page: page, focus: focus)) {
                    HStack(spacing: 6) {
                        Text("تابع القراءة")
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                            .accessibilityHidden(true)
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color(hex: 0xFFF9EE))
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(Color(hex: 0x254D32), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("تابع القراءة من الصفحة \(WaqarArabic.digits(page))")
                .accessibilityIdentifier("quran.resume")
            }
        }
        .foregroundStyle(Self.paperInk)
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Self.paper, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .stroke(Self.paperEdge, lineWidth: 1)
                .padding(6)
        }
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Self.paperEdge, lineWidth: 1))
        .shadow(color: P.shadow.opacity(0.12), radius: 12, y: 6)
        // Preserve the accessibility identities of resumeLine and resume link.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quran.readingResumeCard")
    }

    private func resumeLine(_ position: WaqarQuranReadingPosition?) -> String {
        guard let position else { return "ابدأ من أول المصحف · الصفحة 1" }
        let juz = position.pageNumber < 22 ? 1 : min(30, (position.pageNumber - 2) / 20 + 1)
        return "آخر موضع: الآية \(WaqarArabic.digits(position.ayahNumber)) · الصفحة \(WaqarArabic.digits(position.pageNumber)) · الجزء \(WaqarArabic.digits(juz))"
    }

    /// The reading tools as one list, each with its current value (count of bookmarks, khatma percent).
    private func readingActions(_ proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 0) {
            NavigationLink(value: QuranRoute.index) {
                toolRow("فهرس السور والأجزاء", detail: "114 سورة · 30 جزءًا",
                        symbol: "list.bullet", top: 0x3F8A63, bottom: 0x1F4A35)
            }
            .buttonStyle(.plain)
            .disabled(!library.isAvailable)
            .accessibilityLabel("فهرس السور والأجزاء")
            .accessibilityHint(library.isAvailable ? "افتح فهرس المصحف" : "الفهرس غير متاح قبل التحقق من المصحف")
            .accessibilityIdentifier("quran.index")
            toolDivider
            NavigationLink(value: QuranRoute.search) {
                toolRow("البحث في القرآن", detail: "بالكلمة أو جزء من الآية",
                        symbol: "magnifyingglass", top: 0xD6A954, bottom: 0xA5742C)
            }
            .buttonStyle(.plain)
            .disabled(!library.isAvailable)
            .accessibilityLabel("البحث في القرآن")
            .accessibilityHint(library.isAvailable ? "ابحث في المصحف" : "البحث غير متاح قبل التحقق من المصحف")
            .accessibilityIdentifier("quran.search")
            toolDivider
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo("bookmarks", anchor: .top) }
            } label: {
                toolRow("العلامات المرجعية",
                        detail: session.bookmarks.first.map { "آخرها: \($0.label)" } ?? "لا توجد علامات بعد",
                        symbol: "bookmark.fill", top: 0x58B0AC, bottom: 0x27727A,
                        value: session.bookmarks.isEmpty ? nil : WaqarArabic.digits(session.bookmarks.count))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("quran.bookmarksAction")
            toolDivider
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo("khatma", anchor: .top) }
            } label: {
                toolRow("الختمة", detail: "\(WaqarArabic.digits(session.confirmedPages)) من 604 صفحة",
                        symbol: "square.stack.fill", top: 0xC39A72, bottom: 0x87592F,
                        value: WaqarArabic.progressPercent(session.khatmaFraction))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("quran.khatmaAction")
        }
        .waqarHorizonCard(radius: 22)
        // Expose every individual Quran navigation button to VoiceOver/XCTest.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quran.readingActions")
    }

    private var toolDivider: some View {
        Rectangle().fill(P.track).frame(height: 1).padding(.leading, 64)
    }

    private func toolRow(_ title: String, detail: String, symbol: String,
                         top: UInt32, bottom: UInt32, value: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.white)
                .frame(width: 38, height: 38)
                .background(LinearGradient(colors: [Color(hex: top), Color(hex: bottom)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            if let value {
                Text(verbatim: value)
                    .font(WaqarBrandFont.time(size: 15, relativeTo: .subheadline, weight: .medium, fallback: .subheadline))
                    .foregroundStyle(P.muted)
            }
            Image(systemName: "chevron.left")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(P.muted)
                .accessibilityHidden(true)
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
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

    private var bookmarksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("العلامات المرجعية").font(.headline)
            if session.bookmarks.isEmpty {
                Text(library.isAvailable ? "لا توجد علامات مرجعية بعد. أضفها من شريط صفحة القراءة أو بالضغط المطوّل على آية."
                                         : "لا توجد علامات مرجعية بعد. تُضاف من صفحات المصحف بعد استيراده.")
                    .font(.subheadline).foregroundStyle(P.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(session.bookmarks) { bookmark in
                    HStack {
                        NavigationLink(value: QuranRoute.reader(page: bookmark.position.pageNumber,
                                                                focus: WaqarVerseKey(surah: bookmark.position.surahNumber,
                                                                                     ayah: bookmark.position.ayahNumber))) {
                            HStack(spacing: 12) {
                                Image(systemName: "bookmark.fill")
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(Color(hex: 0xB5873F), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(bookmark.label).font(.subheadline.weight(.semibold))
                                    Text("الصفحة \(WaqarArabic.digits(bookmark.position.pageNumber))")
                                        .font(.caption).foregroundStyle(P.muted)
                                }
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!library.isAvailable)
                        .accessibilityIdentifier("bookmark.open")
                        Button { bookmarkToDelete = bookmark } label: {
                            Image(systemName: "trash").foregroundStyle(P.muted).frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel("حذف العلامة " + bookmark.label)
                        .accessibilityIdentifier("bookmark.delete")
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .waqarHorizonCard(radius: 22)
    }

    /// Khatma confirmation is explicit; viewing or swiping a page does not count it.
    /// Previous controls in the former arch are now here, so nothing is lost.
    private var khatmaSection: some View {
        let confirmed = session.isKhatmaConfirmed(page: requestedPage)
        return VStack(alignment: .leading, spacing: 10) {
            Text("الختمة").font(.headline)
            Text("\(WaqarArabic.digits(session.confirmedPages)) من 604 صفحات مؤكدة")
                .font(.caption)
                .foregroundStyle(P.muted)
                .accessibilityIdentifier("khatma.summary")
            ProgressView(value: session.khatmaFraction)
                .tint(P.accent)
                .accessibilityValue(WaqarArabic.progressPercent(session.khatmaFraction))
            Stepper(value: $requestedPage, in: 1...604) {
                Text("الصفحة \(WaqarArabic.digits(requestedPage))")
                    .font(.subheadline.weight(.semibold))
            }
            .accessibilityLabel("رقم الصفحة")
            .accessibilityValue(WaqarArabic.digits(requestedPage))
            Label(confirmed ? "مؤكدة" : "غير مؤكدة",
                  systemImage: confirmed ? "checkmark.circle.fill" : "circle")
                .font(.subheadline)
                .foregroundStyle(confirmed ? P.accent : P.muted)
                .accessibilityIdentifier("khatma.pageStatus")
            if confirmed {
                Button("التراجع عن تأكيد الصفحة") { undoingPage = true }
                    .buttonStyle(.bordered)
                    .tint(P.accent)
            } else {
                Button("تأكيد إتمام قراءة الصفحة") { confirmingPage = true }
                    .buttonStyle(.borderedProminent)
                    .tint(P.accent)
            }
            Text("تُحسب الصفحة بتأكيدك فقط؛ لا تُحسب أثناء التمرير، ويمكنك التراجع عن أي تأكيد.")
                .font(.caption)
                .foregroundStyle(P.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .waqarHorizonCard(radius: 22)
        // Keep khatma.summary and the confirmation controls separately queryable.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quran.khatmaSection")
    }

    /// Same verified, location-day-rotated Quran verse as Home and the widget.
    /// The whole card opens the *exact* ayah displayed; never hard-code Quran text.
    private var dailyVerse: WaqarVerse? {
        guard library.isAvailable, !WaqarDailyContent.verses.isEmpty else { return nil }
        let items = WaqarDailyContent.verses
        let index = WaqarDailyContent.dayIndex(.now, timeZone: session.currentTimeZone)
        return library.verse(items[index % items.count])
    }

    @ViewBuilder private var readingDailyVerse: some View {
        if let verse = dailyVerse {
            NavigationLink(value: QuranRoute.reader(page: verse.page, focus: verse.key)) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("آية اليوم", systemImage: "sparkle")
                        .font(.subheadline.weight(.bold))
                    Text(WaqarQuranLibrary.displayText(verse.uthmaniText))
                        .font(.custom(WaqarQuranLibrary.fontName, size: 23, relativeTo: .title3))
                        .multilineTextAlignment(.center)
                        .lineSpacing(8)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                    Text("\(library.surahTitle(verse.surah)) · الآية \(WaqarArabic.digits(verse.ayah))")
                        .font(.caption)
                        .foregroundStyle(P.muted)
                        .frame(maxWidth: .infinity)
                }
                .foregroundStyle(P.ink)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 23, style: .continuous)
                        .fill(LinearGradient(colors: [P.goldSoft, P.soft],
                                             startPoint: .top, endPoint: .bottom))
                }
                .contentShape(RoundedRectangle(cornerRadius: 23))
            }
            .buttonStyle(.plain)
            .accessibilityHint("يفتح الآية المعروضة نفسها في المصحف")
            .accessibilityIdentifier("quran.dailyVerse")
        } else {
            WaqarEmptyState(symbol: "book.closed", title: "آية اليوم",
                            explanation: "ستظهر آية اليوم بعد التحقق من النص الرسمي للمصحف.")
        }
    }

}
