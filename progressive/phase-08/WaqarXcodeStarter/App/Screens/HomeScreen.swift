import SwiftUI
import WaqarAdhkarCore
import WaqarLocalStateCore
import WaqarPresentationCore
import WaqarPrayerCore
import WaqarQuranCore

/// WAQAR Home — the owner's approved 2026-11-06 Arabic RTL layout, developed on 2026-11-10 (D45,
/// mockup in docs/design-proposals/2026-11-10-home-evolution/time-fonts.html, option 3): the next
/// prayer and its countdown sit on the photo's sky, the city and date in the top corner, coloured
/// shortcut tiles, a «يومك» section, Western digits and the Rubik time face.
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
    /// True once the page has scrolled under the status bar; only then does the status bar get
    /// its own page-coloured backing. At rest the hero's sky runs up behind the clock.
    @State private var heroUnderStatusBar = false
    @Environment(\.colorScheme) private var colorScheme
    /// Frames are captured only for the owner's approved Home shortcut and tab animations (D20).
    @State private var revealFrames = WaqarFrameBox()

    private typealias C = WaqarApprovedHomeColors

    private var timeZone: TimeZone { session.currentTimeZone }

    /// Friday in the prayer location's time zone.
    private var isFriday: Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.weekday, from: session.clock) == 6
    }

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
                        prayerTimesStrip
                            .padding(.top, -38)
                        if let ramadan = WaqarRamadan.day(now: session.clock, timeZone: timeZone) {
                            RamadanHomeCard(day: ramadan.day)
                        }
                        quickActions
                        Text("يومك")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(C.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 6)
                            .padding(.top, 4)
                            .accessibilityAddTraits(.isHeader)
                        // D113: on Fridays, a ready Friday card to send («ب٢»).
                        if isFriday {
                            WaqarFridayHomeCard(dayIndex: WaqarDailyContent.dayIndex(session.clock, timeZone: timeZone))
                        }
                        readingCard
                        dailyProgress
                        dailyVerseCard
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 18)
                }
            }
            .coordinateSpace(.named(Self.scrollSpace))
            .background(C.page.ignoresSafeArea())
            // Behind the status bar once the hero scrolls under it (and always in dark mode, where the
            // bar's white text needs a dark backing): the page colour fading into the photo instead of
            // a hard band across it (owner, 2026-11-26).
            .overlay(alignment: .top) {
                GeometryReader { geo in
                    let top = geo.safeAreaInsets.top
                    LinearGradient(stops: [.init(color: C.page, location: 0),
                                           .init(color: C.page.opacity(0.9), location: top / (top + 44)),
                                           .init(color: C.page.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: top + 44)
                        .offset(y: -top)
                }
                .frame(height: 0)
                .opacity(heroUnderStatusBar || colorScheme == .dark ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            // D122: Home uses the same native tab bar as every other tab (no custom floating bar).
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showPrayerTimes) {
                PrayerTimesSettingsView()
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

    // MARK: - Hero: city and date in the corner, the next prayer and its countdown on the sky

    private static let heroHeight: CGFloat = 348
    private static let scrollSpace = "home.scroll"

    private var hero: some View {
        ZStack(alignment: .top) {
            // Photo art is a cropped, text-free derivative of the exact approved concept
            // supplied by the owner. Bundled locally to work without network access.
            // The photo is drawn as an overlay of a box that takes exactly the offered width.
            // A fill-scaled image placed directly in the layout reports its own scaled width
            // (540×427 at this height is 440pt), which made the whole page wider than the
            // screen and cut both edges off on every iPhone narrower than that.
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: Self.heroHeight)
                .overlay(alignment: .bottom) {
                    Image("WaqarApprovedHomeHero")
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
                .overlay { skyTint }
                // A light veil over the sky keeps the header and the countdown readable in every
                // phase and in both appearances; the mosque below it stays clear.
                .overlay(alignment: .top) {
                    LinearGradient(stops: [.init(color: C.heroVeil.opacity(0.94), location: 0),
                                           .init(color: C.heroVeil.opacity(0.78), location: 0.46),
                                           .init(color: C.heroVeil.opacity(0), location: 0.7)],
                                   startPoint: .top, endPoint: .bottom)
                }
                // The photo melts into the page instead of ending on a hard edge.
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [C.page.opacity(0), C.page], startPoint: .top, endPoint: .bottom)
                        .frame(height: 76)
                }
                // The sky continues above the hero, behind the status bar and any pull-down
                // overscroll, built from the same layers as the photo's top edge so there is no seam.
                .background(alignment: .top) {
                    ZStack {
                        C.heroSkyTop
                        skyTint
                        C.heroVeil.opacity(0.94)
                    }
                    .frame(height: 400)
                    .offset(y: -400)
                }
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                heroHeader
                nextPrayer
                Spacer(minLength: 0)
            }
            .padding(.top, 14)
            // The hero has a fixed height, so its text stops growing at the largest standard size.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .frame(height: Self.heroHeight)
        .accessibilityElement(children: .contain)
        .onGeometryChange(for: Bool.self) { proxy in
            proxy.frame(in: .named(Self.scrollSpace)).minY < -10
        } action: { under in
            withAnimation(.easeInOut(duration: 0.2)) { heroUnderStatusBar = under }
        }
    }

    /// Quiet time-of-day colouring while preserving the photo.
    @ViewBuilder private var skyTint: some View {
        switch WaqarSkyPhase.current(next: session.upcoming) {
        case .night: Color(hex: 0x122344).opacity(0.43)
        case .day: Color(hex: 0xFFF6DB).opacity(0.10)
        case .sunset: Color.clear
        case .dusk: Color(hex: 0x31432E).opacity(0.14)
        }
    }

    private var heroHeader: some View {
        ZStack(alignment: .top) {
            HStack(alignment: .top, spacing: 8) {
                Button { showCityPicker = true } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Image(systemName: "location.fill")
                                .font(.system(size: 10, weight: .semibold))
                            Text(session.city ?? "حدّد مدينتك")
                                .font(.system(size: 14, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                        Text(Self.western(WaqarDates.hijriToday(timeZone: timeZone)))
                            .font(.system(size: 10.5, weight: .medium))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(C.heroInk)
                    .frame(maxWidth: 132, minHeight: 44, alignment: .topLeading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.city")

                Spacer(minLength: 0)

                Button { showNotifications = true } label: {
                    Image(systemName: "bell")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(C.heroForest)
                        .frame(width: 44, height: 44)
                        .background(Color(hex: 0xFFFAF3).opacity(0.92), in: Circle())
                        .shadow(color: .black.opacity(0.09), radius: 6, y: 3)
                        .overlay(alignment: .topTrailing) {
                            Circle().fill(C.alert)
                                .frame(width: 9, height: 9)
                                .overlay(Circle().stroke(Color(hex: 0xFFFAF3), lineWidth: 1.5))
                                .offset(x: -9, y: 9)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("إعدادات الإشعارات")
            }

            VStack(spacing: 0) {
                HStack(spacing: 5) {
                    Text("وقار")
                        .font(.system(size: 24, weight: .bold))
                    WaqarApprovedArch()
                        .stroke(C.heroForest, lineWidth: 2)
                        .frame(width: 26, height: 33)
                }
                Text("W A Q A R")
                    .font(.system(size: 7.5, weight: .bold, design: .serif))
            }
            .foregroundStyle(C.heroForest)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("وقار")
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Next prayer on the sky (real values + proper performed-state logic)

    private static let enteredPrayerWindow: TimeInterval = 30 * 60

    private var nextPrayer: some View {
        TimelineView(.periodic(from: .now, by: 15)) { timeline in
            let entered = WaqarPrayerTimeline.current(in: session.days, now: timeline.date)
            // D71: no «أُدّيت»/«صليتها؟» any more; the entered prayer simply shows for 30 minutes.
            let recent = entered.flatMap { $0.time <= timeline.date &&
                timeline.date.timeIntervalSince($0.time) < Self.enteredPrayerWindow ? $0 : nil }
            VStack(spacing: 0) {
                if let recent {
                    // «أ» of docs/design-proposals/2026-11-15-home-elapsed/ (D58): the prayer and the
                    // live time since it entered sit side by side, each under its own word, so the
                    // block is three lines tall and the button stays clear of the dome.
                    HStack(alignment: .bottom, spacing: 10) {
                        VStack(spacing: 0) {
                            Text("دخل وقت")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(C.heroInk.opacity(0.82))
                            Text(recent.prayer.arabicName)
                                .font(.system(size: 38, weight: .bold))
                                .foregroundStyle(C.heroForest)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                                .accessibilityIdentifier("next.prayerName")
                        }
                        .frame(maxWidth: .infinity)
                        Rectangle()
                            .fill(C.heroForest.opacity(0.25))
                            .frame(width: 1.5, height: 44)
                            .padding(.bottom, 6)
                            .accessibilityHidden(true)
                        VStack(spacing: 0) {
                            Text("منذ")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(C.heroInk.opacity(0.82))
                                .accessibilityHidden(true)
                            WaqarElapsedText(since: recent.time)
                                .foregroundStyle(C.heroForest)
                                .accessibilityIdentifier("next.elapsed")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.top, 6)
                } else {
                    // «أ مطوّر ١» of the 2026-11-19 canvas (owner, D79): the prayer and the time left side
                    // by side, each under its own word, a fading line between, and under the countdown
                    // its units and a bar filling from the previous prayer to this one.
                    // Owner, 2026-11-26: «الصلاة القادمة» and «متبقي» sit on ONE line (first text
                    // baselines aligned), so the name sits level with the digits; the countdown's
                    // units and bar no longer push the prayer name down to the block's middle.
                    // Each side fills half the width and centres its text in it, so the dividing
                    // line sits in the middle of the screen (owner, 2026-11-26).
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        VStack(spacing: 2) {
                            Text("الصلاة القادمة")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(C.heroInk.opacity(0.82))
                            Text(session.upcoming?.prayer.arabicName ?? "—")
                                .font(.system(size: 38, weight: .bold))
                                .foregroundStyle(C.heroForest)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                                .accessibilityIdentifier("next.prayerName")
                        }
                        .frame(maxWidth: .infinity)
                        LinearGradient(colors: [C.heroForest.opacity(0), C.heroForest.opacity(0.35), C.heroForest.opacity(0)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(width: 1.5, height: 70)
                            // Starts at the labels' line instead of resting on their baseline.
                            .alignmentGuide(.firstTextBaseline) { _ in 12 }
                            .accessibilityHidden(true)
                        VStack(spacing: 2) {
                            Text("متبقي")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(C.heroInk.opacity(0.82))
                                .accessibilityHidden(true)
                            if let next = session.upcoming {
                                WaqarNextPrayerCountdown(target: next.time, from: entered?.time)
                            } else {
                                Text("—").font(.system(size: 38, weight: .bold)).foregroundStyle(C.heroForest)
                            }
                        }
                        // The clock keeps its full width on narrow phones; the name side gives way.
                        .frame(maxWidth: .infinity)
                        .layoutPriority(1)
                    }
                    .padding(.top, 10)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            // The whole block opens the prayer times; its texts stay separate accessibility elements.
            .contentShape(Rectangle())
            .onTapGesture { showPrayerTimes = true }
            .accessibilityElement(children: .contain)
            .accessibilityAction(named: "عرض مواقيت الصلاة") { showPrayerTimes = true }
        }
    }

    // MARK: - Six-time strip: performed prayers are checked, passed times are quieter

    private var prayerTimesStrip: some View {
        VStack(spacing: 6) {
            let entries = session.dayTimeEntries()
            let columns = Array(repeating: GridItem(.flexible(), spacing: 2),
                                count: typeSize.isAccessibilitySize ? 2 : 6)
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(entries) { entry in
                    let passed = !entry.isNext && (entry.time.map { $0 < session.clock } ?? false)
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) {
                            selectedTimeID = selectedTimeID == entry.id ? nil : entry.id
                        }
                    } label: {
                        VStack(spacing: 2) {
                            Text(entry.name)
                                .font(.system(size: 11, weight: entry.isNext ? .bold : .medium))
                            Text(entry.time.map(stripTime) ?? "—")
                                .font(WaqarBrandFont.time(size: 13.5, relativeTo: .subheadline, weight: .medium,
                                                          fallback: .system(size: 13, weight: .semibold).monospacedDigit()))
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)
                        }
                        .foregroundStyle(entry.isNext ? C.ivory : (passed ? C.muted : C.ink))
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .background(entry.isNext ? C.forest : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay {
                            if selectedTimeID == entry.id {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(C.gold, lineWidth: entry.isNext ? 2 : 1.5)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    // D131, option «أ»: a small bubble under the tapped time, pointing at it.
                    .overlay(alignment: .bottom) {
                        if selectedTimeID == entry.id, let time = entry.time, !typeSize.isAccessibilitySize {
                            timeBubble(time, name: entry.name).alignmentGuide(.bottom) { $0[.top] - 6 }
                                .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .top)))
                        }
                    }
                    .zIndex(selectedTimeID == entry.id ? 1 : 0)
                    .disabled(entry.time == nil)
                    .accessibilityIdentifier("home.time.\(entry.id)")
                    .accessibilityLabel(entry.name)
                    .accessibilityValue(stripAccessibilityValue(entry))
                }
            }
            // Room for the bubble under the row; at accessibility sizes (two columns) it sits here instead.
            if let entry = entries.first(where: { $0.id == selectedTimeID }), let time = entry.time {
                if typeSize.isAccessibilitySize {
                    timeBubble(time, name: entry.name).padding(.vertical, 4)
                } else {
                    Color.clear.frame(height: 30).accessibilityHidden(true)
                }
            }
        }
        .padding(8)
        .background(C.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: C.shadow.opacity(0.12), radius: 10, y: 5)
    }

    /// «قبل 13 ساعة» / «بعد 34 د»: hours (rounded) beyond an hour, minutes under it. Upcoming is gold.
    private func timeBubble(_ time: Date, name: String) -> some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let seconds = time.timeIntervalSince(context.date)
            let upcoming = seconds >= 0
            Text(Self.shortRelative(seconds))
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(upcoming ? Color.white : C.card)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(upcoming ? C.gold : C.ink, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(alignment: .top) {
                    Triangle().fill(upcoming ? C.gold : C.ink)
                        .frame(width: 10, height: 5)
                        .offset(y: -5)
                }
                .accessibilityLabel(name + "، " + Self.shortRelative(seconds))
                .accessibilityIdentifier("home.timeDetail")
        }
    }

    private static func shortRelative(_ seconds: Double) -> String {
        let minutes = Int((abs(seconds) / 60).rounded())
        guard minutes >= 1 else { return "الحين" }
        let prefix = seconds >= 0 ? "بعد " : "قبل "
        if minutes < 60 { return prefix + "\(minutes) د" }
        let hours = Int((Double(minutes) / 60).rounded())
        switch hours {
        case 1: return prefix + "ساعة"
        case 2: return prefix + "ساعتين"
        case 3...10: return prefix + "\(hours) ساعات"
        default: return prefix + "\(hours) ساعة"
        }
    }

    private func stripAccessibilityValue(_ entry: WaqarDayTimeEntry) -> String {
        var parts = [entry.time.map { WaqarDates.time($0, timeZone: timeZone) } ?? "الوقت غير متاح"]
        if entry.isNext { parts.append("الصلاة القادمة") }
        return parts.joined(separator: "، ")
    }

    private func stripTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm"
        return Self.western(formatter.string(from: date))
    }

    /// Western digits for Home (owner, 2026-11-10; replaces the Arabic-Indic digits of D34 on this
    /// screen only). VoiceOver values keep the locale's own formatting.
    private static func western(_ text: String) -> String {
        String(text.map { character -> Character in
            switch character {
            case "٠": return "0"
            case "١": return "1"
            case "٢": return "2"
            case "٣": return "3"
            case "٤": return "4"
            case "٥": return "5"
            case "٦": return "6"
            case "٧": return "7"
            case "٨": return "8"
            case "٩": return "9"
            case "٪": return "%"
            default: return character
            }
        })
    }

    // MARK: - Four coloured shortcut tiles (option «أ», palette «أخضر وذهب»)

    /// Use eager stacks, not LazyVGrid, so VoiceOver finds each shortcut below the fold.
    /// Normal text sizes: the four equal tiles in one row. Accessibility: stacked.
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
        quickTile("القرآن", top: 0x3F8A63, bottom: 0x1F4A35) {
            Image(systemName: "book.fill")
                .font(.system(size: 29))
        } action: {
            open(.quran, shortcut: "القرآن", symbol: "book.closed.fill")
        }
    }

    private var adhkarQuickTile: some View {
        quickTile("الأذكار", top: 0xD6A954, bottom: 0xA5742C) {
            WaqarBeadsGlyph()
        } action: {
            open(.adhkar, shortcut: "الأذكار", symbol: "hands.sparkles.fill")
        }
    }

    private var qiblaQuickTile: some View {
        quickTile("القبلة", top: 0x8EA372, bottom: 0x587446) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.6), lineWidth: 2.5)
                Image(systemName: "cube.fill")
                    .font(.system(size: 16))
            }
        } action: {
            open(.qibla, shortcut: "القبلة", symbol: "location.north.circle")
        }
        .accessibilityIdentifier("home.qibla")
    }

    private var mosquesQuickTile: some View {
        quickTile("المساجد", top: 0xC39A72, bottom: 0x87592F) {
            WaqarMosqueGlyph()
                .fill(Color.white)
        } action: { openNearbyMosques() }
    }

    /// One tile: its own gradient, two soft highlights, a white glyph and the name.
    private func quickTile<Glyph: View>(_ name: String, top: UInt32, bottom: UInt32,
                                        @ViewBuilder glyph: () -> Glyph,
                                        action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let icon = glyph()
        return Button(action: action) {
            VStack(spacing: 7) {
                icon
                    .frame(width: 38, height: 38)
                    .shadow(color: .black.opacity(0.16), radius: 2, y: 1)
                    .waqarTrackFrame(name, in: revealFrames)
                    .accessibilityHidden(true)
                Text(name)
                    .font(.system(size: 13, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .shadow(color: .black.opacity(0.18), radius: 1, y: 1)
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity, minHeight: 98)
            .background {
                shape
                    .fill(LinearGradient(colors: [Color(hex: top), Color(hex: bottom)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(alignment: .topLeading) {
                        Circle().fill(Color.white.opacity(0.16))
                            .frame(width: 74, height: 74)
                            .offset(x: -24, y: -28)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        Circle().fill(Color.white.opacity(0.10))
                            .frame(width: 46, height: 46)
                            .offset(x: 12, y: 18)
                    }
                    .clipShape(shape)
            }
            .shadow(color: Color(hex: bottom).opacity(0.32), radius: 8, y: 5)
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

    // MARK: - «يومك»: continue reading, then daily adhkar and the khatma

    private var readingCard: some View {
        Button { open(.quran) } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("متابعة القراءة")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(C.muted)
                        if let position = session.readingPosition {
                            Text(library.surahTitle(position.surahNumber))
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(C.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(verbatim: "الصفحة \(position.pageNumber) من 604")
                                .font(.system(size: 12))
                                .foregroundStyle(C.muted)
                        } else {
                            Text("ابدأ قراءة القرآن")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(C.ink)
                            Text(library.isAvailable ? "من سورة الفاتحة" : "بانتظار استيراد المصحف")
                                .font(.system(size: 12))
                                .foregroundStyle(C.muted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Image(systemName: "play.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(Color.white)
                        .frame(width: 44, height: 44)
                        .background(LinearGradient(colors: [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: Circle())
                        .shadow(color: Color(hex: 0x1F4A35).opacity(0.3), radius: 6, y: 4)
                        .accessibilityHidden(true)
                }
                if let position = session.readingPosition {
                    ProgressView(value: Double(position.pageNumber), total: 604)
                        .tint(C.forest)
                        .accessibilityHidden(true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(C.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: C.shadow.opacity(0.10), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.continueReading")
        .accessibilityHint("يتابع القرآن من آخر موضع قراءة محفوظ")
    }

    @ViewBuilder private var dailyProgress: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) {
                adhkarProgressCard
                khatmaProgressCard
            }
        } else {
            HStack(spacing: 10) {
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
            HStack(spacing: 10) {
                Image(systemName: showsEveningAdhkar ? "moon.stars.fill" : "sun.max.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
                    .background(LinearGradient(colors: [Color(hex: 0xD6A954), Color(hex: 0xA5742C)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(showsEveningAdhkar ? "أذكار المساء" : "أذكار الصباح")
                        .font(.system(size: 14, weight: .bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Text(verbatim: state.total > 0
                         ? "\(state.done) من \(state.total)"
                         : "بانتظار اعتماد الأذكار")
                        .font(.system(size: 11))
                        .foregroundStyle(C.muted)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(C.ink)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(C.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: C.shadow.opacity(0.10), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.adhkarCard")
    }

    private var khatmaProgressCard: some View {
        Button { open(.quran) } label: {
            HStack(spacing: 10) {
                WaqarHorizonRing(fraction: session.khatmaFraction) {
                    Text(Self.western(WaqarArabic.progressPercent(session.khatmaFraction)))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(C.forest)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .padding(4)
                }
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("الختمة")
                        .font(.system(size: 14, weight: .bold))
                    Text(verbatim: "\(session.confirmedPages) من 604")
                        .font(.system(size: 11))
                        .foregroundStyle(C.muted)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(C.ink)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(C.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: C.shadow.opacity(0.10), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("ختمة القرآن")
        .accessibilityValue(WaqarArabic.progressPercent(session.khatmaFraction))
    }

    // MARK: - Daily verse from the official bundled Mushaf

    private var dailyVerse: WaqarVerse? {
        guard library.isAvailable, !WaqarDailyContent.verses.isEmpty else { return nil }
        let list = WaqarDailyContent.verses
        return library.verse(list[WaqarDailyContent.dayIndex(session.clock,
                                      timeZone: timeZone) % list.count])
    }

    /// Tapping the daily verse (or «اقرأ في المصحف») opens the EXACT displayed ayah; «مشاركة» opens
    /// the share page on the same ayah (owner, 2026-11-21, D112).
    /// The same official Mushaf data backs the label and reader route.
    private var dailyVerseCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Button(action: openDailyVerse) {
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
                    } else {
                        Text("ستظهر آية اليوم بعد استيراد النص الرسمي والتحقق منه.")
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(dailyVerse == nil)
            .accessibilityIdentifier("home.dailyVerse")
            .accessibilityHint(dailyVerse == nil
                ? "نص آية اليوم غير متاح حتى استيراد المصحف الرسمي"
                : "يفتح الآية المعروضة نفسها في المصحف")

            if let verse = dailyVerse {
                HStack(spacing: 8) {
                    Text(verbatim: "\(library.surahTitle(verse.surah)) • الآية \(verse.ayah)")
                        .font(.system(size: 11))
                    Spacer(minLength: 4)
                    Button { router.openShare(.ayah) } label: {
                        verseCardPill("مشاركة", symbol: "square.and.arrow.up")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.dailyVerse.share")
                    Button(action: openDailyVerse) {
                        verseCardPill("اقرأ في المصحف", symbol: "book")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.dailyVerse.read")
                }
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
    }

    private func verseCardPill(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 12)
            .frame(minHeight: 34)
            .background(.white.opacity(0.13), in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.3)))
    }

    private func openDailyVerse() {
        guard let verse = dailyVerse else { return }
        // Set the reader route before the tab switch, exactly as a deep link does
        // (WaqarRouter.open(_:)): the Quran tab's NavigationStack renders with the
        // route already present, so it pushes the reader on its first appearance.
        router.quranRoute = .reader(page: verse.page, focus: verse.key)
        open(.quran)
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
}

/// «MM:SS» since `since`, ticking every second (the word «منذ» sits above it), for the first minutes after a prayer's time has entered.
/// Each digit sits in a cell as wide as the widest digit, so the text does not shift as it ticks.
private struct WaqarElapsedText: View {
    let since: Date

    var body: some View {
        TimelineView(.periodic(from: since, by: 1)) { context in
            let seconds = max(0, Int(context.date.timeIntervalSince(since)))
            let clock = [seconds / 60, seconds % 60].map { $0 < 10 ? "0\($0)" : "\($0)" }.joined(separator: ":")
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ForEach(Array(clock.enumerated()), id: \.offset) { _, character in
                    if character.isNumber {
                        ZStack {
                            ForEach(Array("0123456789"), id: \.self) { Text(String($0)).hidden() }
                            Text(String(character))
                        }
                    } else {
                        Text(String(character))
                    }
                }
            }
            .font(WaqarBrandFont.time(size: 38, relativeTo: .largeTitle, weight: .medium,
                                      fallback: .system(size: 38, weight: .medium).monospacedDigit()))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // Clock digits read left to right even in the RTL layout.
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("منذ \(seconds / 60) دقيقة و\(seconds % 60) ثانية")
        }
    }
}

/// Local design tokens keep the new Home visual isolated from Quran, Adhkar,
/// Qibla and the existing widgets.
enum WaqarApprovedHomeColors {
    // Page and card are the app-wide tokens, so Home and the other tabs share one ground (D48).
    static let page = WaqarHorizonPalette.page
    static let card = WaqarHorizonPalette.card
    static let ivory = Color(hex: 0xFFF9EE)
    static let ink = Color(light: 0x25372B, dark: 0xF2EBDF)
    static let muted = Color(light: 0x766E63, dark: 0xC2B8A8)
    static let forest = Color(light: 0x254D32, dark: 0x9FC2A3)
    static let forestDeep = Color(hex: 0x183F29)
    static let sageSoft = Color(light: 0xE1E5D5, dark: 0x39463B)
    static let peach = Color(light: 0xEAD2B9, dark: 0x4D3D34)
    static let mist = Color(light: 0xB8D0CB, dark: 0x344945)
    static let sand = Color(light: 0xE4D4BD, dark: 0x494237)
    static let gold = Color(hex: 0xCEAA62)
    static let verseIvory = Color(hex: 0xF8F0DF)
    static let shadow = Color(hex: 0x4B3620)
    /// The hero photo and its veil are light in both appearances, so the text on it never adapts.
    static let heroVeil = Color(hex: 0xF5E5D8)
    /// The photo's sky along its top edge (sampled from the bundled hero image).
    static let heroSkyTop = Color(hex: 0xE8CDC8)
    static let heroInk = Color(hex: 0x25372B)
    static let heroForest = Color(hex: 0x254D32)
    static let alert = Color(hex: 0xB5451F)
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

/// A string of prayer beads with its tassel: the adhkar shortcut's glyph (an original drawing).
private struct WaqarBeadsGlyph: View {
    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2 - side * 0.06)
            let radius = side * 0.34
            let bead = side * 0.075
            for index in 0..<10 {
                let angle = Double(index) / 10 * 2 * Double.pi - Double.pi / 2
                let point = CGPoint(x: center.x + radius * CGFloat(cos(angle)), y: center.y + radius * CGFloat(sin(angle)))
                context.fill(Path(ellipseIn: CGRect(x: point.x - bead, y: point.y - bead, width: bead * 2, height: bead * 2)),
                             with: .color(.white))
            }
            var tassel = Path()
            tassel.move(to: CGPoint(x: center.x, y: center.y + radius + bead))
            tassel.addLine(to: CGPoint(x: center.x, y: center.y + radius + side * 0.26))
            context.stroke(tassel, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: side * 0.06, lineCap: .round))
        }
    }
}

/// A dome between two minarets: the nearby-mosques shortcut's glyph (an original drawing).
private struct WaqarMosqueGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * w, y: rect.minY + y * h) }
        var path = Path()
        // Dome.
        path.move(to: point(0.27, 0.56))
        path.addQuadCurve(to: point(0.5, 0.2), control: point(0.27, 0.3))
        path.addQuadCurve(to: point(0.73, 0.56), control: point(0.73, 0.3))
        path.closeSubpath()
        // Finial.
        path.addRect(CGRect(x: rect.minX + 0.485 * w, y: rect.minY + 0.08 * h, width: 0.03 * w, height: 0.14 * h))
        // Hall.
        path.addRoundedRect(in: CGRect(x: rect.minX + 0.22 * w, y: rect.minY + 0.56 * h, width: 0.56 * w, height: 0.32 * h),
                            cornerSize: CGSize(width: 0.03 * w, height: 0.03 * w))
        // Minarets with pointed caps.
        for x in [0.06, 0.84] as [CGFloat] {
            path.move(to: point(x, 0.88))
            path.addLine(to: point(x, 0.34))
            path.addLine(to: point(x + 0.05, 0.22))
            path.addLine(to: point(x + 0.1, 0.34))
            path.addLine(to: point(x + 0.1, 0.88))
            path.closeSubpath()
        }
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


/// The time left to the next prayer as hours, minutes and seconds, each with its word under it,
/// and a thin bar that fills from the previous prayer to this one (D79).
private struct WaqarNextPrayerCountdown: View {
    let target: Date
    let from: Date?
    private typealias C = WaqarApprovedHomeColors

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(target.timeIntervalSince(context.date).rounded(.up)))
            VStack(spacing: 6) {
                HStack(alignment: .top, spacing: 2) {
                    unit(left / 3600, "ساعة", strong: true)
                    colon
                    unit(left / 60 % 60, "دقيقة", strong: true)
                    colon
                    unit(left % 60, "ثانية", strong: false)
                }
                .environment(\.layoutDirection, .leftToRight)
                // Owner report 2026-11-19: on a narrow hero the digits were proposed less than their
                // width and truncated to «…». The clock always keeps its full width; the prayer name
                // beside it is the one that shrinks (it has a minimum scale factor).
                .fixedSize()
                if let from, target > from {
                    let fraction = min(1, max(0, context.date.timeIntervalSince(from) / target.timeIntervalSince(from)))
                    Capsule()
                        .fill(C.heroForest.opacity(0.12))
                        .frame(width: 128, height: 4)
                        // Fills from the right, the way Arabic reads.
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(LinearGradient(colors: [C.gold, C.heroForest], startPoint: .leading, endPoint: .trailing))
                                .frame(width: 128 * fraction, height: 4)
                        }
                        .accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("متبقي للصلاة")
            .accessibilityValue(WaqarArabic.relativeTime(seconds: left))
            .accessibilityIdentifier("next.countdown")
        }
    }

    private var colon: some View {
        Text(":")
            .font(WaqarBrandFont.time(size: 34, relativeTo: .largeTitle, weight: .medium,
                                      fallback: .system(size: 34, weight: .medium)))
            .foregroundStyle(C.heroForest.opacity(0.45))
            .accessibilityHidden(true)
    }

    private func unit(_ value: Int, _ word: String, strong: Bool) -> some View {
        VStack(spacing: 0) {
            Text(value < 10 ? "0\(value)" : "\(value)")
                .font(WaqarBrandFont.time(size: 38, relativeTo: .largeTitle, weight: .medium,
                                          fallback: .system(size: 38, weight: .medium).monospacedDigit()))
                .monospacedDigit()
                .foregroundStyle(strong ? C.heroForest : C.heroForest.opacity(0.6))
                .contentTransition(.numericText(countsDown: true))
                .lineLimit(1)
            Text(word)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(C.heroInk.opacity(strong ? 0.75 : 0.55))
        }
        .frame(minWidth: 46)
    }
}

/// The bubble's pointer, tip up.
private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}
