import SwiftUI
import WaqarAdhkarCore
import WaqarLocalStateCore
import WaqarPresentationCore
import WaqarPrayerCore
import WaqarQuranCore

/// WAQAR Home — the owner's approved 2026-11-06 Arabic RTL layout.
/// This is a presentation-only replacement of the old Ufuq Home screen.
/// Existing prayer/Quran/adhkar/session logic, all other tabs and every WidgetKit kind stay unchanged.
/// The supplied concept picture is a visual reference, not a source of fictitious prayer times.
struct HomeScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var tab: WaqarTab

    @State private var showCityPicker = false
    @State private var showNotifications = false
    @State private var showPrayerTimes = false
    @State private var showNearbyMosques = false
    @State private var selectedTimeID: String?
    /// Frames are captured only for the owner's approved Home shortcut and tab animations (D20).
    @State private var revealFrames = WaqarFrameBox()

    private typealias C = WaqarApprovedHomeColors

    private var timeZone: TimeZone { session.currentTimeZone }

    private var localHour: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.hour, from: session.clock)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    hero
                    VStack(spacing: 12) {
                        nextPrayerCard
                            .padding(.top, -40)
                        prayerTimesStrip
                        if let ramadan = WaqarRamadan.day(now: session.clock, timeZone: timeZone) {
                            RamadanHomeCard(day: ramadan.day)
                        }
                        quickActions
                        readingCard
                        dailyProgress
                        dailyVerseCard
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 18)
                }
            }
            .background(C.page.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0)
                    .background(C.page)
                    .accessibilityHidden(true)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                approvedTabBar
                    .padding(.horizontal, 12)
                    .padding(.bottom, 4)
                    .background(
                        LinearGradient(colors: [C.page.opacity(0.03), C.page.opacity(0.96)],
                                       startPoint: .top, endPoint: .bottom)
                    )
            }
            .toolbar(.hidden, for: .navigationBar)
            .toolbar(.hidden, for: .tabBar)
            .navigationDestination(isPresented: $showPrayerTimes) {
                PrayerScreen(embedded: true)
            }
            .navigationDestination(isPresented: $showNearbyMosques) {
                WaqarNearbyMosquesView()
            }
            .sheet(isPresented: $showCityPicker) {
                NavigationStack { CityPickerView() }
                    .environment(\.layoutDirection, .rightToLeft)
            }
            .sheet(isPresented: $showNotifications) {
                NavigationStack { NotificationSettingsView() }
                    .environment(\.layoutDirection, .rightToLeft)
            }
        }
        .accessibilityIdentifier("home.approvedDesign")
    }

    // MARK: - Sunset mosque hero with the approved centred wordmark

    private var hero: some View {
        ZStack(alignment: .top) {
            // Photo art is a cropped, text-free derivative of the exact approved concept
            // supplied by the owner. Bundled locally to work without network access.
            Image("WaqarApprovedHomeHero")
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 313)
                .clipped()
                .overlay {
                    // Quiet time-of-day colouring while preserving the photo.
                    switch WaqarSkyPhase.current(next: session.upcoming) {
                    case .night: Color(hex: 0x122344).opacity(0.43)
                    case .day: Color(hex: 0xFFF6DB).opacity(0.10)
                    case .sunset: Color.clear
                    case .dusk: Color(hex: 0x31432E).opacity(0.14)
                    }
                }
                .overlay(alignment: .top) {
                    LinearGradient(colors: [C.heroVeil, C.heroVeil.opacity(0.58), .clear],
                                   startPoint: .top, endPoint: .bottom)
                }
                .accessibilityHidden(true)

            VStack(spacing: 10) {
                HStack(alignment: .center, spacing: 0) {
                    HStack(spacing: 10) {
                        Button { open(.more) } label: {
                            headerButton(symbol: "line.3.horizontal", filled: true)
                        }
                        .accessibilityLabel("الإعدادات والمزيد")

                        Button { showNotifications = true } label: {
                            headerButton(symbol: "bell", filled: false)
                                .overlay(alignment: .topTrailing) {
                                    Circle().fill(C.forest)
                                        .frame(width: 7, height: 7)
                                        .offset(x: 1, y: -1)
                                }
                        }
                        .accessibilityLabel("إعدادات الإشعارات")
                    }

                    Spacer(minLength: 2)

                    VStack(spacing: 0) {
                        HStack(spacing: 5) {
                            Text("وقار")
                                .font(.system(size: 26, weight: .bold))
                            WaqarApprovedArch()
                                .stroke(C.forest, lineWidth: 2)
                                .frame(width: 29, height: 37)
                        }
                        Text("W A Q A R")
                            .font(.system(size: 8, weight: .bold, design: .serif))
                    }
                    .foregroundStyle(C.forest)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("وقار")

                    Spacer(minLength: 2)

                    Button { showCityPicker = true } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "location.fill")
                            Text(session.city ?? "حدّد مدينتك")
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(C.ink)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 40)
                        .background(C.card.opacity(0.88), in: Capsule())
                    }
                    .accessibilityIdentifier("home.city")
                }
                .padding(.horizontal, 16)

                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                    Text(WaqarDates.hijriToday(timeZone: timeZone))
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(C.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)

                Spacer()
            }
            .padding(.top, 17)
        }
        .frame(height: 313)
        .accessibilityElement(children: .contain)
    }

    private func headerButton(symbol: String, filled: Bool) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(filled ? C.ivory : C.forest)
            .frame(width: 43, height: 43)
            .background(filled ? C.forest : C.card.opacity(0.9), in: Circle())
            .shadow(color: .black.opacity(0.09), radius: 6, y: 3)
    }

    // MARK: - One prayer card (real values + proper performed-state logic)

    private static let enteredPrayerWindow: TimeInterval = 30 * 60

    private var nextPrayerCard: some View {
        TimelineView(.periodic(from: .now, by: 15)) { timeline in
            let entered = WaqarPrayerTimeline.current(in: session.days, now: timeline.date)
            let recent = entered.flatMap { $0.time <= timeline.date &&
                timeline.date.timeIntervalSince($0.time) < Self.enteredPrayerWindow &&
                !session.prayerPerformed($0.prayer) ? $0 : nil }
            VStack(spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(recent == nil ? "الصلاة القادمة" : "دخل وقت الصلاة")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(C.muted)

                        Text(recent?.prayer.arabicName ?? session.upcoming?.prayer.arabicName ?? "—")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(C.forest)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .accessibilityIdentifier("next.prayerName")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(recent == nil
                             ? "متبقي للصلاة"
                             : "منذ دخول الوقت")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(C.ink)
                        if let recent {
                            Text(WaqarArabic.relativeTime(
                                seconds: Int(recent.time.timeIntervalSince(timeline.date))))
                                .font(WaqarBrandFont.numbers(size: 18, relativeTo: .headline,
                                     weight: .bold, fallback: .headline))
                                .foregroundStyle(C.forest)
                        } else if let next = session.upcoming {
                            WaqarCountdownText(
                                target: next.time,
                                font: WaqarBrandFont.numbers(size: 24, relativeTo: .title2,
                                    weight: .bold, fallback: .title2.monospacedDigit()))
                                .foregroundStyle(C.forest)
                                .accessibilityIdentifier("next.countdown")
                        } else {
                            Text("—").foregroundStyle(C.muted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: 25))
                        .foregroundStyle(C.forest)
                        .frame(width: 54, height: 62)
                        .background(C.sageSoft, in: RoundedRectangle(cornerRadius: 15))
                        .accessibilityHidden(true)
                }

                HStack {
                    if let recent {
                        if session.prayerPerformed(recent.prayer) {
                            Label("تم تأكيد الصلاة", systemImage: "checkmark.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(C.forest)
                        } else {
                            Button {
                                Task { await session.setPrayerPerformed(true, prayer: recent.prayer) }
                            } label: {
                                HStack {
                                    Image(systemName: "xmark.circle.fill")
                                    Text("صليتها؟")
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(C.forest)
                                .padding(.horizontal, 22)
                                .frame(minHeight: 38)
                                .background(C.sageSoft, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("يؤكد أنك أدّيت هذه الصلاة، ويمكن التراجع من صفحة المواقيت")
                        }
                    } else {
                        Button { showPrayerTimes = true } label: {
                            Label("عرض مواقيت الصلاة", systemImage: "clock")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(C.forest)
                                .padding(.horizontal, 17)
                                .frame(minHeight: 36)
                                .background(C.sageSoft, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 6)
                    if let upcoming = session.upcoming {
                        Text("الأذان " + WaqarDates.time(upcoming.time, timeZone: timeZone))
                            .font(.system(size: 11))
                            .foregroundStyle(C.muted)
                    }
                }
            }
            .padding(.horizontal, 17)
            .padding(.vertical, 17)
            .frame(maxWidth: .infinity)
            .background(C.card, in: RoundedRectangle(cornerRadius: 24))
            .shadow(color: C.shadow.opacity(0.16), radius: 17, y: 8)
        }
    }

    // MARK: - Separated six-time strip

    private var prayerTimesStrip: some View {
        VStack(spacing: 6) {
            let entries = session.dayTimeEntries()
            let columns = Array(repeating: GridItem(.flexible(), spacing: 2),
                                count: typeSize.isAccessibilitySize ? 2 : 6)
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(entries) { entry in
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) {
                            selectedTimeID = selectedTimeID == entry.id ? nil : entry.id
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Text(entry.name)
                                .font(.system(size: 11, weight: entry.isNext ? .bold : .medium))
                            Text(entry.time.map(stripTime) ?? "—")
                                .font(WaqarBrandFont.numbers(size: 13, relativeTo: .subheadline,
                                     weight: .bold, fallback: .system(size: 13, weight: .bold)))
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)
                        }
                        .foregroundStyle(entry.isNext ? C.ivory : C.ink)
                        .frame(maxWidth: .infinity, minHeight: 57)
                        .background(entry.isNext ? C.forest : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 13))
                    }
                    .buttonStyle(.plain)
                    .disabled(entry.time == nil)
                    .accessibilityIdentifier("home.time.\(entry.id)")
                    .accessibilityLabel(entry.name)
                    .accessibilityValue(entry.time.map { WaqarDates.time($0, timeZone: timeZone) }
                                        ?? "الوقت غير متاح")
                }
            }
            if let entry = entries.first(where: { $0.id == selectedTimeID }),
               let time = entry.time {
                TimelineView(.periodic(from: .now, by: 15)) { context in
                    Text("\(entry.name)، \(WaqarArabic.relativeTime(seconds: Int(time.timeIntervalSince(context.date))))")
                        .font(.caption)
                        .foregroundStyle(C.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .accessibilityIdentifier("home.timeDetail")
                }
            }
        }
        .padding(8)
        .background(C.card, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: C.shadow.opacity(0.11), radius: 9, y: 4)
    }

    private func stripTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm"
        return WaqarArabic.digits(formatter.string(from: date))
    }

    // MARK: - Four equal illustrated shortcuts

    /// Use eager stacks, not LazyVGrid, so VoiceOver finds each shortcut below the fold.
    /// Normal text sizes: the four equal approved tiles in one row. Accessibility: stacked.
    private var quickActions: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 9) {
                    quranQuickTile
                    adhkarQuickTile
                    qiblaQuickTile
                    mosquesQuickTile
                }
            } else {
                HStack(spacing: 9) {
                    quranQuickTile
                    adhkarQuickTile
                    qiblaQuickTile
                    mosquesQuickTile
                }
            }
        }
        .padding(.top, 1)
    }

    private var quranQuickTile: some View {
        quickTile("القرآن", symbol: "book.closed.fill", fg: C.ivory,
                  bg: C.forest, motif: "book.closed.fill") {
            open(.quran, shortcut: "القرآن", symbol: "book.closed.fill")
        }
    }

    private var adhkarQuickTile: some View {
        quickTile("الأذكار", symbol: "hands.sparkles.fill", fg: C.ink,
                  bg: C.peach, motif: "leaf.fill") {
            open(.adhkar, shortcut: "الأذكار", symbol: "hands.sparkles.fill")
        }
    }

    private var qiblaQuickTile: some View {
        quickTile("القبلة", symbol: "location.north.circle", fg: C.forest,
                  bg: C.mist, motif: "mountain.2") {
            open(.qibla, shortcut: "القبلة", symbol: "location.north.circle")
        }
        .accessibilityIdentifier("home.qibla")
    }

    private var mosquesQuickTile: some View {
        quickTile("المساجد", symbol: "building.columns.fill", fg: C.forest,
                  bg: C.sand, motif: "building.columns") { openNearbyMosques() }
    }

    private func quickTile(_ name: String, symbol: String, fg: Color, bg: Color,
                           motif: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 28, weight: .regular))
                    .frame(height: 36)
                    .waqarTrackFrame(name, in: revealFrames)
                    .accessibilityHidden(true)
                Text(name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity, minHeight: 104)
            .background {
                RoundedRectangle(cornerRadius: 21)
                    .fill(bg.gradient)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: motif)
                            .font(.system(size: 61))
                            .foregroundStyle(fg.opacity(0.07))
                            .offset(x: 8, y: 10)
                            .clipped()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 21))
            }
            .overlay(RoundedRectangle(cornerRadius: 21)
                .strokeBorder(C.card.opacity(0.75), lineWidth: 1))
            .shadow(color: C.shadow.opacity(0.12), radius: 7, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityHint(name == "المساجد"
            ? "يفتح صفحة المساجد القريبة داخل وقار"
            : "يفتح قسم \(name)")
    }

    private func openNearbyMosques() {
        showNearbyMosques = true
    }

    // MARK: - Mushaf continue-reading card

    private var readingCard: some View {
        Button { open(.quran) } label: {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("متابعة القراءة")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(C.muted)
                    if let position = session.readingPosition {
                        Text(library.surahTitle(position.surahNumber))
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(C.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text("الصفحة \(WaqarArabic.digits(position.pageNumber)) من ٦٠٤")
                            .font(.system(size: 12))
                            .foregroundStyle(C.muted)
                        ProgressView(value: Double(position.pageNumber), total: 604)
                            .tint(C.forest)
                            .accessibilityHidden(true)
                    } else {
                        Text("ابدأ قراءة القرآن")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(C.ink)
                        Text(library.isAvailable ? "من سورة الفاتحة" : "بانتظار استيراد المصحف")
                            .font(.system(size: 12))
                            .foregroundStyle(C.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)

                Image(systemName: "play.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(C.ivory)
                    .frame(width: 36, height: 36)
                    .background(C.forest, in: Circle())
                    .accessibilityHidden(true)
                    .padding(.trailing, 6)

                ZStack {
                    LinearGradient(colors: [C.sageSoft, C.sand], startPoint: .top, endPoint: .bottom)
                    WaqarMushafArt().padding(7)
                }
                .frame(width: typeSize.isAccessibilitySize ? 84 : 108, height: 112)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20))
                .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 112)
            .background(C.card, in: RoundedRectangle(cornerRadius: 22))
            .shadow(color: C.shadow.opacity(0.10), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.continueReading")
        .accessibilityHint("يتابع القرآن من آخر موضع قراءة محفوظ")
    }

    // MARK: - Khatma and daily adhkar in one row

    @ViewBuilder private var dailyProgress: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) {
                adhkarProgressCard
                khatmaProgressCard
            }
        } else {
            HStack(spacing: 9) {
                adhkarProgressCard
                khatmaProgressCard
            }
        }
    }

    private var showsEveningAdhkar: Bool {
        switch session.upcoming?.prayer {
        case .maghrib?, .isha?: return true
        case .fajr?: return localHour >= 12
        default: return false
        }
    }

    private var adhkarProgress: (done: Int, total: Int) {
        let section: WaqarAdhkarSection = showsEveningAdhkar ? .evening : .morning
        let period: WaqarAdhkarPeriod = showsEveningAdhkar ? .evening : .morning
        let items = WaqarContentCatalogs.sharedAdhkar?
            .releasedItems(in: section, verifiedQuranCorpus: library.isAvailable) ?? []
        let done = items.filter { session.adhkarCount(id: $0.id, period: period) >= $0.repeatCount }.count
        return (done, items.count)
    }

    private var adhkarProgressCard: some View {
        let state = adhkarProgress
        return Button { open(.adhkar) } label: {
            HStack(spacing: 7) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("أذكار اليوم").font(.system(size: 15, weight: .bold))
                    Text(showsEveningAdhkar ? "أذكار المساء" : "أذكار الصباح")
                        .font(.system(size: 12))
                    Text(state.total > 0
                         ? "\(WaqarArabic.digits(state.done)) من \(WaqarArabic.digits(state.total))"
                         : "بانتظار اعتماد الأذكار")
                        .font(.system(size: 11))
                        .foregroundStyle(C.muted)
                        .lineLimit(2)
                }
                Spacer(minLength: 1)
                Image(systemName: showsEveningAdhkar ? "moon.stars.fill" : "sun.horizon.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(C.gold)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(C.ink)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 85)
            .background(C.card, in: RoundedRectangle(cornerRadius: 21))
            .shadow(color: C.shadow.opacity(0.10), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.adhkarCard")
    }

    private var khatmaProgressCard: some View {
        Button { open(.quran) } label: {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ختمة القرآن")
                        .font(.system(size: 15, weight: .bold))
                    Text("\(WaqarArabic.digits(session.confirmedPages)) من ٦٠٤ صفحة")
                        .font(.system(size: 11))
                        .foregroundStyle(C.muted)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                WaqarHorizonRing(fraction: session.khatmaFraction) {
                    Text(WaqarArabic.progressPercent(session.khatmaFraction))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(C.forest)
                        .minimumScaleFactor(0.6)
                }
                .frame(width: 49, height: 49)
                .accessibilityHidden(true)
            }
            .foregroundStyle(C.ink)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 85)
            .background(C.card, in: RoundedRectangle(cornerRadius: 21))
            .shadow(color: C.shadow.opacity(0.10), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityValue(WaqarArabic.progressPercent(session.khatmaFraction))
    }

    // MARK: - Daily verse from the official bundled Mushaf

    private var dailyVerse: WaqarVerse? {
        guard library.isAvailable, !WaqarDailyContent.verses.isEmpty else { return nil }
        let list = WaqarDailyContent.verses
        return library.verse(list[WaqarDailyContent.dayIndex(session.clock,
                                      timeZone: timeZone) % list.count])
    }

    /// Tapping anywhere on the daily verse opens the EXACT displayed ayah.
    /// The same official Mushaf data backs the label and reader route.
    private var dailyVerseCard: some View {
        Button {
            guard let verse = dailyVerse else { return }
            router.quranRoute = .reader(page: verse.page, focus: verse.key)
            open(.quran)
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                Text("آية اليوم")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(C.verseIvory.opacity(0.85))

                if let verse = dailyVerse {
                    Text(WaqarQuranLibrary.displayText(verse.uthmaniText))
                        .font(.custom(WaqarQuranLibrary.fontName, size: 22, relativeTo: .title3))
                        .lineSpacing(9)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack {
                        Text("\(library.surahTitle(verse.surah)) • الآية \(WaqarArabic.digits(verse.ayah))")
                            .font(.system(size: 11))
                        Spacer(minLength: 4)
                        Label("اقرأ في المصحف", systemImage: "book")
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 12)
                            .frame(minHeight: 34)
                            .background(.white.opacity(0.13), in: Capsule())
                            .overlay(Capsule().stroke(.white.opacity(0.3)))
                    }
                } else {
                    Text("ستظهر آية اليوم بعد استيراد النص الرسمي والتحقق منه.")
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(C.verseIvory)
            .padding(17)
            .frame(maxWidth: .infinity, minHeight: 124, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 22)
                    .fill(LinearGradient(colors: [C.forest, C.forestDeep],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(WaqarApprovedDunes().clipShape(RoundedRectangle(cornerRadius: 22)))
            }
            .shadow(color: C.shadow.opacity(0.12), radius: 9, y: 5)
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .disabled(dailyVerse == nil)
        .accessibilityIdentifier("home.dailyVerse")
        .accessibilityHint(dailyVerse == nil
            ? "نص آية اليوم غير متاح حتى استيراد المصحف الرسمي"
            : "يفتح الآية المعروضة نفسها في المصحف")
    }

    // MARK: - Home-only custom floating tab bar; native tabs remain in other screens

    private var approvedTabBar: some View {
        HStack(spacing: 2) {
            tabButton(.home, title: "الرئيسية", symbol: "house.fill")
            tabButton(.quran, title: "القرآن", symbol: "book.closed")
            tabButton(.adhkar, title: "الأذكار", symbol: "hands.sparkles")
            tabButton(.qibla, title: "القبلة", symbol: "location.north.circle")
            tabButton(.more, title: "المزيد", symbol: "square.grid.2x2")
        }
        .padding(7)
        .background(C.card.opacity(0.97), in: RoundedRectangle(cornerRadius: 27))
        .shadow(color: C.shadow.opacity(0.18), radius: 15, y: 7)
        // Give the navigation group its own accessibility node. Without an explicit
        // container, SwiftUI propagates this identifier to the child buttons and
        // hides their individual home.tab.* identifiers from VoiceOver / XCTest.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.tabBar")
    }

    private func tabButton(_ destination: WaqarTab, title: String, symbol: String) -> some View {
        Button { selectTab(destination) } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 22))
                Text(title)
                    .font(.system(size: 10, weight: destination == .home ? .bold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(destination == .home ? C.forest : C.ink)
            .frame(maxWidth: .infinity, minHeight: 53)
            .background(destination == .home ? C.sageSoft : .clear,
                        in: RoundedRectangle(cornerRadius: 19))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier("home.tab.\(destination.rawValue)")
        .waqarTrackFrame("home.tab.\(destination.rawValue)", in: revealFrames)
        .accessibilityAddTraits(destination == .home ? .isSelected : [])
    }

    /// The native tab selection binding still owns the actual transition and Reduce Motion.
    /// Shortcut gestures use the owner's approved icon-flight; card gestures use the fade.
    private func open(_ destination: WaqarTab, shortcut: String? = nil, symbol: String? = nil) {
        guard destination != tab else { tab = destination; return }
        let flight = shortcut.flatMap { name in
            symbol.flatMap { glyph in
                revealFrames.frame(name).map { WaqarReveal.FlyingIcon(frame: $0, symbol: glyph) }
            }
        }
        WaqarReveal.prepareFlight(flight)
        tab = destination
    }

    /// The Home-only tab bar is floating rather than native, so its circular reveal must start
    /// at the *actual button* rather than at a hidden native tab-item position.
    private func selectTab(_ destination: WaqarTab) {
        guard destination != tab else { tab = destination; return }
        let origin = revealFrames.frame("home.tab.\(destination.rawValue)")
            .map { CGPoint(x: $0.midX, y: $0.midY) }
        WaqarReveal.prepareReveal(from: origin)
        tab = destination
    }
}

/// Local design tokens keep the new Home visual isolated from Quran, Adhkar,
/// Qibla and the existing widgets.
private enum WaqarApprovedHomeColors {
    // Page and card are the app-wide tokens, so Home and the other tabs share one ground in both
    // appearances (2026-11-10).
    static let page = WaqarHorizonPalette.page
    static let card = WaqarHorizonPalette.card
    static let ivory = Color(hex: 0xFFF9EE)
    static let ink = Color(light: 0x25372B, dark: 0xF2EBDF)
    static let muted = Color(light: 0x6B6459, dark: 0xC2B8A8)
    static let forest = Color(light: 0x254D32, dark: 0x9FC2A3)
    static let forestDeep = Color(hex: 0x183F29)
    static let sageSoft = Color(light: 0xE1E5D5, dark: 0x39463B)
    static let peach = Color(light: 0xEAD2B9, dark: 0x4D3D34)
    static let mist = Color(light: 0xB8D0CB, dark: 0x344945)
    static let sand = Color(light: 0xE4D4BD, dark: 0x494237)
    static let gold = Color(hex: 0xCEAA62)
    static let verseIvory = Color(hex: 0xF8F0DF)
    static let shadow = Color(hex: 0x4B3620)
    static let heroVeil = Color(light: 0xF5E5D8, dark: 0xD1BBA8).opacity(0.78)
}

/// The two-line arched Waqar logo silhouette.
private struct WaqarApprovedArch: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let x = rect.midX, top = rect.minY + 2, bottom = rect.maxY - 1
        let half = rect.width * 0.42
        path.move(to: CGPoint(x: x - half, y: bottom))
        path.addLine(to: CGPoint(x: x - half, y: top + 12))
        path.addLine(to: CGPoint(x: x, y: top))
        path.addLine(to: CGPoint(x: x + half, y: top + 12))
        path.addLine(to: CGPoint(x: x + half, y: bottom))
        path.move(to: CGPoint(x: x - half * 0.65, y: bottom))
        path.addLine(to: CGPoint(x: x - half * 0.65, y: top + 17))
        path.addLine(to: CGPoint(x: x, y: top + 8))
        path.addLine(to: CGPoint(x: x + half * 0.65, y: top + 17))
        path.addLine(to: CGPoint(x: x + half * 0.65, y: bottom))
        return path
    }
}

/// Low contrast rolling landscape in the approved green verse banner.
private struct WaqarApprovedDunes: View {
    var body: some View {
        Canvas { context, size in
            var far = Path()
            far.move(to: CGPoint(x: 0, y: size.height * 0.78))
            far.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.78),
                             control: CGPoint(x: size.width * 0.42, y: size.height * 0.53))
            far.addLine(to: CGPoint(x: size.width, y: size.height))
            far.addLine(to: CGPoint(x: 0, y: size.height))
            far.closeSubpath()
            context.fill(far, with: .color(.white.opacity(0.06)))
            var near = Path()
            near.move(to: CGPoint(x: 0, y: size.height * 0.92))
            near.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.85),
                              control: CGPoint(x: size.width * 0.60, y: size.height * 0.75))
            near.addLine(to: CGPoint(x: size.width, y: size.height))
            near.addLine(to: CGPoint(x: 0, y: size.height))
            near.closeSubpath()
            context.fill(near, with: .color(Color(hex: 0x092719).opacity(0.35)))
        }
        .accessibilityHidden(true)
    }
}
