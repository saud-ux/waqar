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
    private static let gold = Color(hex: 0xE3C995)
    @Environment(\.dynamicTypeSize) private var dynamicType
    private static let parchment = Color(light: 0xF4EAD3, dark: 0x453A2B)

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

    /// Reading-specific resume card. No prayer hours, celestial prayer progress, or
    /// prayer-derived visuals are allowed in the Quran dashboard.
    private var readingResumeCard: some View {
        let position = session.readingPosition
        let page = position?.pageNumber ?? 1
        let focus = position.map { WaqarVerseKey(surah: $0.surahNumber, ayah: $0.ayahNumber) }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 9) {
                Label("متابعة القراءة", systemImage: "bookmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Self.gold)
                Text(position.map { "سورة \(library.surahTitle($0.surahNumber))" } ?? "سورة الفاتحة")
                    .font(.system(size: 27, weight: .bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.68)
                Text(resumeLine(position))
                    .font(.footnote)
                    .foregroundStyle(P.onHero.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("quran.resumeLine")
                NavigationLink(value: QuranRoute.reader(page: page, focus: focus)) {
                    HStack(spacing: 6) {
                        Text("تابع من الصفحة \(WaqarArabic.digits(page))")
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color(hex: 0x173B32))
                    .padding(.horizontal, 16)
                    .frame(minHeight: 43)
                    .background(Self.gold, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("quran.resume")
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "book.closed.fill")
                .font(.system(size: 58, weight: .ultraLight))
                .foregroundStyle(Self.gold)
                .frame(width: dynamicType.isAccessibilitySize ? 55 : 89,
                       height: dynamicType.isAccessibilitySize ? 85 : 140)
                .background(
                    UnevenRoundedRectangle(topLeadingRadius: 41, bottomLeadingRadius: 8,
                                           bottomTrailingRadius: 8, topTrailingRadius: 41)
                        .fill(Self.gold.opacity(0.08))
                )
                .overlay(
                    UnevenRoundedRectangle(topLeadingRadius: 41, bottomLeadingRadius: 8,
                                           bottomTrailingRadius: 8, topTrailingRadius: 41)
                        .stroke(Self.gold.opacity(0.45), lineWidth: 1.5)
                )
                .accessibilityHidden(true)
            }
            VStack(spacing: 5) {
                ProgressView(value: session.khatmaFraction)
                    .tint(Self.gold)
                    .accessibilityHidden(true)
                Text("\(WaqarArabic.digits(session.confirmedPages)) من ٦٠٤ صفحات مؤكدة")
                    .font(.caption2)
                    .foregroundStyle(P.onHero.opacity(0.88))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityLabel("تقدم الختمة")
            .accessibilityValue(WaqarArabic.progressPercent(session.khatmaFraction))
        }
        .foregroundStyle(P.onHero)
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 215, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 27, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(hex: 0x285C4A), Color(hex: 0x153D32)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay {
                    RoundedRectangle(cornerRadius: 25, style: .continuous)
                        .stroke(Self.gold.opacity(0.65), lineWidth: 1)
                        .padding(6)
                }
        }
        .shadow(color: Color(hex: 0x142A20).opacity(0.16), radius: 13, y: 7)
        // Preserve the accessibility identities of resumeLine and resume link.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quran.readingResumeCard")
    }

    private func resumeLine(_ position: WaqarQuranReadingPosition?) -> String {
        guard let position else { return "ابدأ من أول المصحف · الصفحة ١" }
        let juz = position.pageNumber < 22 ? 1 : min(30, (position.pageNumber - 2) / 20 + 1)
        return "آخر موضع: الآية \(WaqarArabic.digits(position.ayahNumber)) · الصفحة \(WaqarArabic.digits(position.pageNumber)) · الجزء \(WaqarArabic.digits(juz))"
    }

    /// Reading actions only; the listening section is exclusively behind the tab above.
    /// Two clear rows match the reference rather than miniature mosque arches.
    private func readingActions(_ proxy: ScrollViewProxy) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10),
                            count: dynamicType.isAccessibilitySize ? 1 : 2)
        return LazyVGrid(columns: columns, spacing: 10) {
            NavigationLink(value: QuranRoute.index) {
                readingActionLabel("فهرس السور", symbol: "list.bullet")
            }
            .buttonStyle(.plain)
            .disabled(!library.isAvailable)
            .accessibilityLabel("فهرس السور والأجزاء")
            .accessibilityHint(library.isAvailable ? "افتح فهرس المصحف" : "الفهرس غير متاح قبل التحقق من المصحف")
            .accessibilityIdentifier("quran.index")

            NavigationLink(value: QuranRoute.search) {
                readingActionLabel("البحث", symbol: "magnifyingglass")
            }
            .buttonStyle(.plain)
            .disabled(!library.isAvailable)
            .accessibilityLabel("البحث في القرآن")
            .accessibilityHint(library.isAvailable ? "ابحث في المصحف" : "البحث غير متاح قبل التحقق من المصحف")
            .accessibilityIdentifier("quran.search")

            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo("bookmarks", anchor: .top)
                }
            } label: {
                readingActionLabel("العلامات المرجعية", symbol: "bookmark")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("quran.bookmarksAction")

            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo("khatma", anchor: .top)
                }
            } label: {
                readingActionLabel("الختمة", symbol: "square.stack")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("quran.khatmaAction")
        }
        // Expose every individual Quran navigation button to VoiceOver/XCTest.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quran.readingActions")
    }

    private func readingActionLabel(_ title: String, symbol: String) -> some View {
        VStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 27, weight: .regular))
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(P.ink)
        .frame(maxWidth: .infinity, minHeight: dynamicType.isAccessibilitySize ? 108 : 88)
        .padding(.horizontal, 9)
        .background(Self.parchment.opacity(0.74),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20)
            .stroke(P.goldSoft.opacity(0.9), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 20))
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
            Text("\(WaqarArabic.digits(session.confirmedPages)) من ٦٠٤ صفحات مؤكدة")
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
