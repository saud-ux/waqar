import SwiftUI
import WaqarAudioPlaybackCore
import WaqarLocalStateCore
import WaqarPrayerCore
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

    @State private var pickedInitialPage = false
    /// «التلاوات · القراءة» (owner, 2026-11-04); reading stays the default.
    @AppStorage(QuranMode.storageKey) private var mode = QuranMode.reading.rawValue
    @State private var openPlayer = false
    private typealias P = WaqarHorizonPalette
    private static let gold = Color(hex: 0xE3C995)

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    // One container INSIDE the NavigationStack so destinations and dialogs register once.
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        modePicker
                        if mode == QuranMode.listening.rawValue {
                            QuranListeningHome()
                        } else {
                            if library.isAvailable {
                                arch
                                actions(proxy)
                            } else {
                                sourceCard
                            }
                            bookmarksSection.id("bookmarks")
                            khatmaSection
                            recitationsLink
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

    // MARK: - D27 «الساحة مع المواقيت»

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

    private var arch: some View {
        TimelineView(.everyMinute) { context in
            let position = session.readingPosition
            let page = position?.pageNumber ?? 1
            let focus = position.map { WaqarVerseKey(surah: $0.surahNumber, ayah: $0.ayahNumber) }
            WaqarQuranSky(now: context.date, day: session.today, timeZone: session.currentTimeZone,
                          hijriDay: WaqarHijriCalendar(timeZone: session.currentTimeZone).day(context.date).day) {
                VStack(spacing: 6) {
                    Text("تابع القراءة").font(.caption).foregroundStyle(Self.gold)
                    Text(position.map { "سورة \(library.surahTitle($0.surahNumber))" } ?? "سورة الفاتحة")
                        .font(.system(size: 30, weight: .bold, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(resumeLine(position))
                        .font(.footnote)
                        .opacity(0.9)
                        .accessibilityIdentifier("quran.resumeLine")
                    NavigationLink(value: QuranRoute.reader(page: page, focus: focus)) {
                        Text("تابع من الصفحة \(WaqarArabic.digits(page))")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color(hex: 0x173B32))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(Self.gold, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                    .accessibilityIdentifier("quran.resume")
                    timesRow(context.date)
                    khatmaBar
                }
            }
        }
    }

    private func resumeLine(_ position: WaqarQuranReadingPosition?) -> String {
        guard let position else { return "ابدأ من أول المصحف · الصفحة ١" }
        let juz = position.pageNumber < 22 ? 1 : min(30, (position.pageNumber - 2) / 20 + 1)
        return "آخر موضع: الآية \(WaqarArabic.digits(position.ayahNumber)) · الصفحة \(WaqarArabic.digits(position.pageNumber)) · الجزء \(WaqarArabic.digits(juz))"
    }

    /// The day's six times, the next one in gold; nothing is shown without a place.
    @ViewBuilder
    private func timesRow(_ now: Date) -> some View {
        let entries = session.dayTimeEntries()
        VStack(spacing: 0) {
            Rectangle().fill(Self.gold.opacity(0.35)).frame(height: 1).padding(.vertical, 8)
            if session.today != nil {
                HStack(spacing: 2) {
                    ForEach(entries) { entry in
                        VStack(spacing: 1) {
                            Text(entry.name).font(.system(size: 10))
                            Text(entry.time.map { clock($0) } ?? "—")
                                .font(WaqarBrandFont.numbers(size: 12, relativeTo: .caption2, weight: .medium,
                                                             fallback: .caption2.weight(.semibold)))
                        }
                        .foregroundStyle(entry.isNext ? Color(hex: 0x173B32) : P.onHero)
                        .opacity(entry.isNext ? 1 : ((entry.time ?? .distantFuture) < now ? 0.5 : 0.85))
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(entry.isNext ? Self.gold : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityElement(children: .combine)
                    }
                }
            } else {
                Text("حدّد موقعك أو مدينتك لتظهر مواقيت اليوم هنا.")
                    .font(.caption)
                    .opacity(0.85)
            }
        }
    }

    private func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = session.currentTimeZone
        formatter.dateFormat = "h:mm"
        return formatter.string(from: date)
    }

    private var khatmaBar: some View {
        VStack(spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(P.onHero.opacity(0.22))
                    Capsule().fill(Color(hex: 0xFFF2CF))
                        .frame(width: max(4, geo.size.width * session.khatmaFraction))
                }
                .environment(\.layoutDirection, .rightToLeft)
            }
            .frame(height: 5)
            Text("\(WaqarArabic.digits(session.confirmedPages)) من ٦٠٤ صفحات مؤكدة")
                .font(.caption2)
                .opacity(0.9)
                .accessibilityIdentifier("khatma.summary")
        }
        .padding(.horizontal, 30)
        .padding(.top, 6)
        .accessibilityElement(children: .contain)
        .accessibilityValue(WaqarArabic.progressPercent(session.khatmaFraction))
    }

    /// Index, search, bookmarks and the page confirmation as small arches.
    private func actions(_ proxy: ScrollViewProxy) -> some View {
        let confirmed = session.isKhatmaConfirmed(page: requestedPage)
        return HStack(alignment: .top, spacing: 8) {
            NavigationLink(value: QuranRoute.index) { archLabel("الفهرس", symbol: "list.bullet") }
                .buttonStyle(.plain)
                .accessibilityLabel("فهرس السور والأجزاء")
                .accessibilityIdentifier("quran.index")
            NavigationLink(value: QuranRoute.search) { archLabel("البحث", symbol: "magnifyingglass") }
                .buttonStyle(.plain)
                .accessibilityLabel("البحث في القرآن")
                .accessibilityIdentifier("quran.search")
            Button { withAnimation { proxy.scrollTo("bookmarks", anchor: .top) } } label: {
                archLabel("العلامات", symbol: "bookmark")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("العلامات المرجعية")
            Button { if confirmed { undoingPage = true } else { confirmingPage = true } } label: {
                archLabel(confirmed ? "تراجع" : "أتممتها",
                          symbol: confirmed ? "arrow.uturn.backward" : "checkmark", filled: confirmed)
            }
            .buttonStyle(.plain)
            // The labels the khatma tests and VoiceOver use.
            .accessibilityLabel(confirmed ? "التراجع عن تأكيد الصفحة" : "تأكيد إتمام قراءة الصفحة")
            .accessibilityValue("الصفحة \(WaqarArabic.digits(requestedPage))")
        }
    }

    private func archLabel(_ title: String, symbol: String, filled: Bool = false) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.title3.weight(.medium))
                .foregroundStyle(filled ? P.onAccent : P.accent)
                .frame(width: 62, height: 70)
                .background(filled ? P.accent : P.card,
                            in: UnevenRoundedRectangle(topLeadingRadius: 31, bottomLeadingRadius: 12,
                                                       bottomTrailingRadius: 12, topTrailingRadius: 31, style: .continuous))
                .overlay(UnevenRoundedRectangle(topLeadingRadius: 31, bottomLeadingRadius: 12,
                                                bottomTrailingRadius: 12, topTrailingRadius: 31, style: .continuous)
                    .stroke(filled ? P.accent : Self.gold, lineWidth: 1.5))
                .shadow(color: Color(hex: 0x142A20).opacity(0.1), radius: 4, y: 2)
                .accessibilityHidden(true)
            Text(title)
                .font(.footnote.weight(.semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(P.ink)
        .frame(maxWidth: .infinity)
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

    /// Which page the arch's «أتممتها» confirms (the last page read by default), with its state. The
    /// confirm and undo buttons live in the arch; without the mushaf they appear here instead.
    private var khatmaSection: some View {
        let confirmed = session.isKhatmaConfirmed(page: requestedPage)
        return VStack(alignment: .leading, spacing: 10) {
            Text("الختمة").font(.headline)
            if !library.isAvailable {
                Text("\(WaqarArabic.digits(session.confirmedPages)) من ٦٠٤ صفحات مؤكدة")
                    .font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("khatma.summary")
            }
            Stepper(value: $requestedPage, in: 1...604) {
                Text("الصفحة \(WaqarArabic.digits(requestedPage))")
                    .font(.subheadline.weight(.semibold))
            }
            .accessibilityLabel("رقم الصفحة")
            .accessibilityValue(WaqarArabic.digits(requestedPage))
            Label(confirmed ? "مؤكدة" : "غير مؤكدة", systemImage: confirmed ? "checkmark.circle.fill" : "circle")
                .font(.subheadline)
                .foregroundStyle(confirmed ? P.accent : P.muted)
                .accessibilityIdentifier("khatma.pageStatus")
            if !library.isAvailable {
                if confirmed {
                    Button("التراجع عن تأكيد الصفحة") { undoingPage = true }
                        .buttonStyle(.bordered)
                        .tint(P.accent)
                } else {
                    Button { confirmingPage = true } label: {
                        Text("تأكيد إتمام قراءة الصفحة").foregroundStyle(.white)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(P.accent)
                }
            }
            Text("تُحسب الصفحة بتأكيدك فقط؛ لا تُحسب أثناء التمرير، ويمكنك التراجع عن أي تأكيد.")
                .font(.caption).foregroundStyle(P.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .waqarHorizonCard(radius: 22)
    }

    private var recitationsLink: some View {
        NavigationLink(value: QuranRoute.recitations) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("التلاوات").font(.headline)
                    Spacer()
                    Text(WaqarAudioGrantRegistry.grants.isEmpty ? "قريبًا" : "متاح")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(P.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(P.soft, in: Capsule())
                }
                HStack(alignment: .top, spacing: 6) {
                    ForEach(reciterNames, id: \.self) { name in
                        VStack(spacing: 6) {
                            Text(String(name.prefix(1)))
                                .font(.title3.weight(.bold))
                                .foregroundStyle(Color(hex: 0x6E5530))
                                .frame(width: 50, height: 58)
                                .background(LinearGradient(colors: [Color(hex: 0xF4ECD8), Color(hex: 0xE7D7B2)],
                                                           startPoint: .top, endPoint: .bottom),
                                            in: UnevenRoundedRectangle(topLeadingRadius: 25, bottomLeadingRadius: 10,
                                                                       bottomTrailingRadius: 10, topTrailingRadius: 25,
                                                                       style: .continuous))
                            Text(name)
                                .font(.caption2)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityHidden(true)
                Text(WaqarAudioGrantRegistry.grants.isEmpty ? "خمسة قرّاء معتمدون · التشغيل بانتظار إذن المصدر"
                                                            : "أربعة قرّاء متاحون للاستماع والتنزيل")
                    .font(.caption).foregroundStyle(P.muted)
            }
            .foregroundStyle(P.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .waqarHorizonCard(radius: 22)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("quran.recitations")
    }

    private var reciterNames: [String] {
        WaqarContentCatalogs.reciters()?.reciters.map(\.nameArabic) ?? []
    }
}
