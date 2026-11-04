import SwiftUI
import WaqarAdhkarCore
import WaqarLocalStateCore
import WaqarPresentationCore
import WaqarPrayerCore
import WaqarQuranCore

/// Home «أُفق» (owner-approved 2026-11-02, light aqua-green tone; mockup in docs/design-proposals/2026-11-02/):
/// illustrated sky that follows the time of day → next prayer with the six daily times inside the
/// same card → large Qibla tile beside two shortcuts → «وِردك اليوم»: continue reading, adhkar + khatma, verse.
/// Nothing is invented: no times without a place, adhkar stay gated, the verse is read from the
/// bundled official text.
struct HomeScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var colorScheme
    /// Same setting as «المزيد ← المظهر» (D31); the Home button switches it between فاتح and داكن.
    @AppStorage(WaqarAppearance.key) private var appearance = WaqarAppearance.system.rawValue
    @Binding var tab: WaqarTab
    /// The day time whose distance from now is shown under the strip (tap a time; tap again to hide).
    @State private var selectedTimeID: String?
    /// Frames of the shortcut icons that fly when tapped (D20), read without re-rendering.
    @State private var revealFrames = WaqarFrameBox()

    private typealias P = WaqarHorizonPalette

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    header
                    nextPrayerPanel
                        .padding(.horizontal, 16)
                        .padding(.top, -96)
                    quickActions
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                    // D30: Ramadan mode under the next-prayer card, during the Hijri month only.
                    if let ramadan = WaqarRamadan.day(now: session.clock, timeZone: timeZone) {
                        RamadanHomeCard(day: ramadan.day)
                            .padding(.horizontal, 16)
                            .padding(.top, 14)
                    }
                    sectionHeader
                        .padding(.horizontal, 20)
                        .padding(.top, 26)
                        .padding(.bottom, 10)
                    VStack(spacing: 12) {
                        readingCard
                        progressCards
                        verseCard
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(P.page.ignoresSafeArea())
            // Scrolled content must not show through the status bar (same fix as WaqarPage).
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear
                    .frame(height: 0)
                    .background(P.page)
                    .accessibilityHidden(true)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: - Header

    private var timeZone: TimeZone { session.currentTimeZone }

    private var localHour: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.hour, from: .now)
    }

    private var greeting: String { (4..<12).contains(localHour) ? "صباح الخير" : "مساء الخير" }

    /// The scene is a background, so the header grows with Dynamic Type (capped at accessibility1 so
    /// the next-prayer card is never pushed off screen). The bottom padding is where the card overlaps.
    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(greeting)
                    .font(.subheadline)
                Label(session.city ?? "حدّد موقعك", systemImage: "location.fill")
                    .font(.title2.weight(.semibold))
                    .accessibilityIdentifier("home.city")
                Label(WaqarDates.hijriToday(timeZone: timeZone), systemImage: "calendar")
                    .font(.footnote)
            }
            Spacer(minLength: 8)
            HStack(spacing: 10) {
                appearanceButton
                Button { open(.more) } label: { headerCircle("line.3.horizontal") }
                    .accessibilityLabel("الإعدادات والمزيد")
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.3), radius: 6)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 130)
        .frame(maxWidth: .infinity, minHeight: 320, alignment: .topLeading)
        .background { WaqarHorizonScene(phase: WaqarSkyPhase.current(next: session.upcoming)) }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous))
        .padding(.horizontal, 8)
    }

    private func headerCircle(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.title3.weight(.semibold))
            .frame(width: 44, height: 44)
            .background(.black.opacity(0.18), in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.3)))
    }

    /// Moon in the light mode (switches to the evening look), sun in the dark one (back to the
    /// morning look). From «تلقائي» it switches away from whatever the iPhone shows now; «تلقائي»
    /// can be chosen again in «المزيد ← المظهر».
    private var appearanceButton: some View {
        let isDark = colorScheme == .dark
        return Button {
            withAnimation(.easeInOut(duration: 0.35)) {
                appearance = (isDark ? WaqarAppearance.light : WaqarAppearance.dark).rawValue
            }
        } label: {
            headerCircle(isDark ? "sun.max.fill" : "moon.fill")
                .contentTransition(.symbolEffect(.replace))
        }
        .accessibilityLabel(isDark ? "الوضع الصباحي" : "الوضع المسائي")
        .accessibilityHint(isDark ? "يبدّل إلى المظهر الفاتح" : "يبدّل إلى المظهر الداكن")
        .accessibilityIdentifier("home.appearance")
    }

    // MARK: - Next prayer + day times

    /// Owner, 2026-11-04: for the first half hour after a prayer time enters, the card announces the
    /// prayer that entered and how long ago («دخل وقت العصر · منذ ٥ دقائق»); after that it goes back to
    /// counting down to the next prayer.
    private static let enteredWindow: TimeInterval = 30 * 60

    private var nextPrayerPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Re-evaluated on a schedule so the focus flips by itself: at a prayer time it switches to
            // «دخل وقت الصلاة · منذ…», and half an hour later back to the countdown to the next prayer.
            TimelineView(.periodic(from: .now, by: 15)) { context in
                prayerFocus(now: context.date)
            }
            Rectangle()
                .fill(P.track)
                .frame(height: 1)
                .padding(.top, 14)
                .accessibilityHidden(true)
            dayTimes
                .padding(.top, 10)
        }
        .foregroundStyle(P.ink)
        .padding(EdgeInsets(top: 14, leading: 18, bottom: 12, trailing: 18))
        .waqarHorizonCard(lifted: true)
    }

    /// The top of the card: «دخل وقت الصلاة» while a prayer entered within the last half hour,
    /// otherwise the countdown to the next prayer, or the empty state when no schedule exists.
    @ViewBuilder private func prayerFocus(now: Date) -> some View {
        if let entered = WaqarPrayerTimeline.current(in: session.days, now: now),
           now.timeIntervalSince(entered.time) < Self.enteredWindow {
            enteredFocus(entered, now: now)
        } else if let next = WaqarPrayerTimeline.next(in: session.days, now: now) {
            upcomingFocus(next)
        } else {
            unsetFocus
        }
    }

    private func focusHeader(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(P.muted)
            Spacer(minLength: 8)
            adhanBell
        }
    }

    /// First half hour after the adhan: the entered prayer and how long ago it entered.
    @ViewBuilder private func enteredFocus(_ entered: (prayer: WaqarPrayer, time: Date), now: Date) -> some View {
        focusHeader("دخل وقت الصلاة")
        nameAndSince(entered, now: now)
        HStack(spacing: 8) {
            Text("الأذان \(WaqarDates.time(entered.time, timeZone: timeZone))")
            Spacer(minLength: 8)
            if let iqama = iqamaText(for: entered) { Text(iqama) }
        }
        .font(.footnote)
        .foregroundStyle(P.muted)
        .padding(.top, 2)
    }

    /// The usual state: the next prayer, its countdown, and the elapsed bar.
    @ViewBuilder private func upcomingFocus(_ next: (prayer: WaqarPrayer, time: Date)) -> some View {
        focusHeader("الصلاة القادمة")
        nameAndCountdown(next)
        HStack(spacing: 8) {
            Text("الأذان \(WaqarDates.time(next.time, timeZone: timeZone))")
            Spacer(minLength: 8)
            if let iqama = iqamaText(for: next) { Text(iqama) }
        }
        .font(.footnote)
        .foregroundStyle(P.muted)
        .padding(.top, 2)
        // Share of the interval since the previous time that has passed; refreshed every 30 s.
        TimelineView(.periodic(from: .now, by: 30)) { context in
            if let fraction = elapsedFraction(until: next.time, now: context.date) {
                elapsedBar(fraction)
                    .accessibilityHidden(true)
                    .padding(.top, 14)
            }
        }
    }

    @ViewBuilder private var unsetFocus: some View {
        focusHeader("الصلاة القادمة")
        Text("لم تُحدّد المواقيت بعد")
            .font(.title3.weight(.bold))
            .padding(.top, 4)
        Text(WaqarPrayerEmptyMessage.text(for: session))
            .font(.footnote)
            .foregroundStyle(P.muted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }

    @ViewBuilder private func nameAndCountdown(_ next: (prayer: WaqarPrayer, time: Date)) -> some View {
        let name = Text(next.prayer.arabicName)
            .font(.largeTitle.weight(.bold))
            .accessibilityIdentifier("next.prayerName")
        // Counts down by itself; the session moves to the next prayer when this one enters.
        // Home numbers: Noto Kufi Arabic Bold (D19) with Arabic-Indic digits (D34).
        let countdown = WaqarCountdownText(
            target: next.time,
            font: WaqarBrandFont.numbers(size: 28, relativeTo: .title, weight: .bold,
                                         fallback: .title.monospacedDigit().weight(.medium)))
            .foregroundStyle(P.accent)
            .accessibilityLabel("الوقت المتبقي")
            .accessibilityIdentifier("next.countdown")
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) { name; countdown }
        } else {
            HStack(alignment: .firstTextBaseline) {
                name
                Spacer(minLength: 8)
                countdown
            }
        }
    }

    /// The entered prayer's name beside how long ago it entered («العصر … منذ ٥ دقائق»); refreshed by
    /// the card's own timeline, so the «منذ» grows minute by minute. Arabic-Indic digits (D34).
    @ViewBuilder private func nameAndSince(_ entered: (prayer: WaqarPrayer, time: Date), now: Date) -> some View {
        let relative = WaqarArabic.relativeTime(seconds: Int(entered.time.timeIntervalSince(now)))
        let name = Text(entered.prayer.arabicName)
            .font(.largeTitle.weight(.bold))
            .accessibilityIdentifier("next.prayerName")
        let since = Text(relative)
            .font(WaqarBrandFont.numbers(size: 20, relativeTo: .title3, weight: .bold,
                                         fallback: .title3.weight(.semibold)))
            .foregroundStyle(P.accent)
            .accessibilityLabel("منذ دخول الوقت")
            .accessibilityValue(relative)
            .accessibilityIdentifier("next.sinceEntered")
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) { name; since }
        } else {
            HStack(alignment: .firstTextBaseline) {
                name
                Spacer(minLength: 8)
                since
            }
        }
    }

    /// Shows whether adhan notifications are on and leads to «المزيد», where they are configured.
    private var adhanBell: some View {
        let isOn = session.enabledNoticeKinds.contains(.adhan)
        return Button { open(.more) } label: {
            Image(systemName: isOn ? "bell.fill" : "bell.slash")
                .font(.body.weight(.semibold))
                .foregroundStyle(P.accent)
                .frame(width: 44, height: 44)
                .background(P.soft, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOn ? "تنبيه الأذان مفعّل" : "تنبيه الأذان غير مفعّل")
        .accessibilityHint("يفتح المزيد لضبط الإشعارات")
    }

    /// Only a configured, valid iqama rule is shown; nothing is assumed.
    private func iqamaText(for next: (prayer: WaqarPrayer, time: Date)) -> String? {
        guard let rule = session.iqamaRules[next.prayer],
              let time = rule.time(adhan: next.time, timeZone: timeZone) else { return nil }
        return "الإقامة \(WaqarDates.time(time, timeZone: timeZone))"
    }

    /// From the latest prayer or sunrise already passed today. Before Fajr there is no earlier time
    /// in today's data, so no bar is drawn rather than a guessed one.
    private func elapsedFraction(until next: Date, now: Date) -> Double? {
        guard let start = session.dayTimeEntries().compactMap(\.time).filter({ $0 <= now && $0 < next }).max() else { return nil }
        let total = next.timeIntervalSince(start)
        guard total > 0 else { return nil }
        return min(max(now.timeIntervalSince(start) / total, 0), 1)
    }

    /// Thin track filled from the reading start (right) with a ringed knob at «now» (D34).
    private func elapsedBar(_ fraction: Double) -> some View {
        GeometryReader { proxy in
            let filled = proxy.size.width * fraction
            ZStack(alignment: .leading) {
                Capsule().fill(P.track).frame(height: 4)
                Capsule().fill(P.accent).frame(width: max(4, filled), height: 4)
                Circle()
                    .fill(P.card)
                    .overlay(Circle().strokeBorder(P.accent, lineWidth: 3))
                    .frame(width: 14, height: 14)
                    .padding(.leading, min(max(0, filled - 7), proxy.size.width - 14))
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 14)
    }

    /// «٦:٤٨» without ص/م, as in the approved card (D34); VoiceOver still reads the full time.
    private func stripTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm"
        return WaqarArabic.digits(formatter.string(from: date))
    }

    private var dayTimes: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: typeSize.isAccessibilitySize ? 2 : 6)
        let entries = session.dayTimeEntries()
        return VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(entries) { entry in timeCell(entry) }
            }
            if let entry = entries.first(where: { $0.id == selectedTimeID }), let time = referenceTime(entry) {
                selectedTimeLine(entry, time: time)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeOut(duration: 0.2), value: selectedTimeID)
    }

    /// The time the tap refers to. The next prayer uses the session's upcoming time, which after Isha
    /// is tomorrow's Fajr (the strip shows today's); every other entry uses today's time.
    private func referenceTime(_ entry: WaqarDayTimeEntry) -> Date? {
        if entry.isNext, let next = session.upcoming { return next.time }
        return entry.time
    }

    /// «العصر ٢:٥٥ م · بعد ساعتين و١٥ دقيقة» or «الظهر ١١:٤٥ ص · منذ ٣ ساعات»; refreshed every 15 s.
    private func selectedTimeLine(_ entry: WaqarDayTimeEntry, time: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 15)) { context in
            let seconds = Int(time.timeIntervalSince(context.date))
            let relative = WaqarArabic.relativeTime(seconds: seconds)
            HStack(spacing: 6) {
                Image(systemName: seconds >= 0 ? "hourglass" : "clock.arrow.circlepath")
                    .foregroundStyle(P.accent)
                    .accessibilityHidden(true)
                Text("\(entry.name) \(WaqarDates.time(time, timeZone: timeZone))")
                    .foregroundStyle(P.muted)
                Text("·").foregroundStyle(P.muted).accessibilityHidden(true)
                Text(relative)
                    .fontWeight(.semibold)
                    .foregroundStyle(P.ink)
            }
            .font(.footnote)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(P.soft, in: Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(entry.name)، \(relative)")
            .accessibilityIdentifier("home.timeDetail")
        }
    }

    private func timeCell(_ entry: WaqarDayTimeEntry) -> some View {
        let isSelected = entry.id == selectedTimeID
        return Button {
            selectedTimeID = isSelected ? nil : entry.id
        } label: {
            timeCellLabel(entry, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .disabled(entry.time == nil)
        .accessibilityLabel(entry.name)
        .accessibilityValue(timeAccessibilityValue(entry))
        .accessibilityHint(isSelected ? "يخفي الوقت المتبقي" : "يعرض الوقت المتبقي أو المنقضي")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("home.time.\(entry.id)")
    }

    private func timeCellLabel(_ entry: WaqarDayTimeEntry, isSelected: Bool) -> some View {
        VStack(spacing: 2) {
            Text(entry.name)
                .font(.caption)
                .foregroundStyle(entry.isNext ? P.onAccent.opacity(0.9) : P.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(entry.time.map(stripTime) ?? "—")
                .font(WaqarBrandFont.numbers(size: 15, relativeTo: .subheadline, weight: .bold,
                                             fallback: .subheadline.monospacedDigit().weight(.semibold)))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Circle()
                .fill(entry.isNext ? P.onAccent : P.gold)
                .frame(width: 5, height: 5)
                .opacity(entry.isPerformed ? 1 : 0)
        }
        .foregroundStyle(entry.isNext ? P.onAccent : P.ink)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(entry.isNext ? P.accent : (isSelected ? P.soft : Color.clear),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(entry.isNext ? P.onAccent.opacity(0.7) : P.accent, lineWidth: 1.5)
                .padding(entry.isNext ? 3 : 0)
                .opacity(isSelected ? 1 : 0)
        }
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func timeAccessibilityValue(_ entry: WaqarDayTimeEntry) -> String {
        var parts = [entry.time.map { WaqarDates.time($0, timeZone: timeZone) } ?? "غير متاح"]
        if entry.isNext { parts.append("الصلاة القادمة") }
        if entry.isPerformed { parts.append("أُدّيت") }
        return parts.joined(separator: "، ")
    }

    // MARK: - Shortcuts

    /// Shortcuts (owner-approved 2026-11-03, docs/design-proposals/2026-11-03-shortcuts/): a large
    /// Qibla tile on the leading side and two equal tiles stacked beside it at the same height.
    /// «المواقيت» moved to «المزيد» (owner, 2026-11-03).
    /// At accessibility text sizes everything stacks in one column. Plain stacks, not lazy ones: a
    /// lazy container below the fold has no buttons until it scrolls into view, which hid
    /// buttons from VoiceOver and the UI tests at the largest text size.
    private var quickActions: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 10) {
                    qiblaShortcut
                    quranShortcut
                    adhkarShortcut
                }
            } else {
                HStack(spacing: 10) {
                    qiblaShortcut
                    VStack(spacing: 10) {
                        quranShortcut
                        adhkarShortcut
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var quranShortcut: some View {
        Button { open(.quran, shortcut: "القرآن", symbol: "book.fill") } label: { quickLabel("القرآن", symbol: "book.fill") }
            .buttonStyle(.plain)
    }

    private var adhkarShortcut: some View {
        Button { open(.adhkar, shortcut: "الأذكار", symbol: "hands.sparkles.fill") } label: { quickLabel("الأذكار", symbol: "hands.sparkles.fill") }
            .buttonStyle(.plain)
    }

    /// D23: Qibla is a tab now.
    private var qiblaShortcut: some View {
        Button { open(.qibla, shortcut: "القبلة", symbol: "location.north.circle.fill") } label: {
            qiblaLabel
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.qibla")
    }

    /// Switches tab from Home with the icon flight (D20). `shortcut` names the tile whose icon flies;
    /// cards and buttons without an icon pass nil and get the same fade alone.
    private func open(_ target: WaqarTab, shortcut: String? = nil, symbol: String? = nil) {
        WaqarReveal.prepareFlight(shortcut.flatMap { title in symbol.flatMap { flyingIcon(title, symbol: $0) } })
        tab = target
    }

    private func flyingIcon(_ title: String, symbol: String) -> WaqarReveal.FlyingIcon? {
        revealFrames.frame(title).map { WaqarReveal.FlyingIcon(frame: $0, symbol: symbol) }
    }

    /// Small tile: icon chip then the title, on a white card.
    private func quickLabel(_ title: String, symbol: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.body)
                .foregroundStyle(P.accent)
                .frame(width: 38, height: 38)
                .background(P.soft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .waqarTrackFrame(title, in: revealFrames)
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(P.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 72)
        .waqarHorizonCard(radius: 20)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// Large Qibla tile: hero gradient, a decorative compass dial and a gold pill. The dial is drawn
    /// only; it never shows a bearing, the Qibla screen does that from the real location.
    private var qiblaLabel: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("القبلة")
                    .font(.headline.weight(.bold))
                Text("اتجاه الكعبة")
                    .font(.caption)
                    .opacity(0.8)
            }
            Spacer(minLength: 12)
            Text("حدّد الاتجاه")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(hex: 0x1A1407))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(P.gold, in: Capsule())
        }
        .foregroundStyle(P.onHero)
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .frame(minHeight: typeSize.isAccessibilitySize ? 120 : 0)
        .background(alignment: .trailing) {
            WaqarQiblaDial()
                .frame(width: 150, height: 150)
                .padding(.trailing, -38)
                .waqarTrackFrame("القبلة", in: revealFrames)
                .accessibilityHidden(true)
        }
        .background(
            LinearGradient(colors: [P.heroTop, P.heroBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color(hex: 0x173B32).opacity(0.22), radius: 10, y: 6)
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    // MARK: - وِردك اليوم

    private var sectionHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("وِردك اليوم")
                .font(.title3.weight(.bold))
                .foregroundStyle(P.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if session.upcoming != nil {
                Text("أدّيت \(WaqarArabic.digits(session.performedTodayCount)) من ٥ صلوات")
                    .font(.footnote)
                    .foregroundStyle(P.muted)
            }
        }
    }

    private func pill(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(P.onAccent)
            .padding(.horizontal, 16)
            .frame(minHeight: 36)
            .background(P.accent, in: Capsule())
            .padding(.top, 10)
    }

    private var readingCard: some View {
        Button { open(.quran) } label: {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("متابعة القراءة")
                        .font(.footnote)
                        .foregroundStyle(P.muted)
                    if let position = session.readingPosition {
                        Text(library.surahTitle(position.surahNumber))
                            .font(.title3.weight(.bold))
                        Text("الصفحة \(WaqarArabic.digits(position.pageNumber)) · الآية \(WaqarArabic.digits(position.ayahNumber))")
                            .font(.footnote)
                            .foregroundStyle(P.muted)
                        ProgressView(value: Double(position.pageNumber), total: 604)
                            .tint(P.accent)
                            .accessibilityHidden(true)
                            .padding(.top, 6)
                        pill("أكمل القراءة")
                    } else {
                        Text("لم تبدأ القراءة بعد")
                            .font(.title3.weight(.bold))
                        Text(library.isAvailable ? "ابدأ القراءة من سورة الفاتحة." : "تُتاح القراءة بعد استيراد المصحف الرسمي.")
                            .font(.footnote)
                            .foregroundStyle(P.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        pill("ابدأ القراءة")
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                if !typeSize.isAccessibilitySize {
                    ZStack {
                        LinearGradient(colors: [P.heroTop, P.heroBottom], startPoint: .top, endPoint: .bottom)
                        RadialGradient(colors: [Color(hex: 0xFFE3A3).opacity(0.55), .clear],
                                       center: .center, startRadius: 0, endRadius: 62)
                        WaqarMushafArt().padding(14)
                    }
                    .frame(width: 118, height: 134)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(8)
                    .accessibilityHidden(true)
                }
            }
            .foregroundStyle(P.ink)
            .waqarHorizonCard()
        }
        .buttonStyle(.plain)
        .accessibilityHint("يفتح القرآن")
    }

    @ViewBuilder private var progressCards: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) { adhkarCard; khatmaCard }
        } else {
            HStack(alignment: .top, spacing: 12) { adhkarCard; khatmaCard }
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Morning adhkar from Fajr until Asr, evening adhkar from Asr until the night ends.
    private var showsEveningAdhkar: Bool {
        switch session.upcoming?.prayer {
        case .maghrib?, .isha?: return true
        case .fajr?: return localHour >= 12
        default: return false
        }
    }

    /// Today's morning or evening adhkar: how many are complete, from the approved list (D16).
    private var adhkarProgress: (done: Int, total: Int) {
        let period: WaqarAdhkarPeriod = showsEveningAdhkar ? .evening : .morning
        let items = WaqarContentCatalogs.sharedAdhkar?
            .releasedItems(in: showsEveningAdhkar ? .evening : .morning, verifiedQuranCorpus: library.isAvailable) ?? []
        let done = items.filter { session.adhkarCount(id: $0.id, period: period) >= $0.repeatCount }.count
        return (done, items.count)
    }

    private var adhkarCard: some View {
        let evening = showsEveningAdhkar
        let progress = adhkarProgress
        return Button { open(.adhkar) } label: {
            VStack(alignment: .leading, spacing: 6) {
                WaqarHorizonRing(fraction: progress.total > 0 ? Double(progress.done) / Double(progress.total) : 0) {
                    Image(systemName: evening ? "moon.fill" : "sun.max.fill")
                        .font(.title3)
                        .foregroundStyle(P.accent)
                }
                .frame(width: 58, height: 58)
                .accessibilityHidden(true)
                Text(evening ? "أذكار المساء" : "أذكار الصباح")
                    .font(.headline)
                    .padding(.top, 4)
                if progress.total > 0 {
                    Text(progress.done == progress.total ? "أتممتها اليوم"
                         : "\(WaqarArabic.digits(progress.done)) من \(WaqarArabic.digits(progress.total))")
                        .font(.caption)
                        .foregroundStyle(P.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Text(progress.done == 0 ? "ابدأ" : (progress.done == progress.total ? "تقبّل الله" : "أكمل"))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(P.onAccent)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 32)
                        .background(P.accent, in: Capsule())
                } else {
                    Text("تعذّر عرض الأذكار الآن")
                        .font(.caption)
                        .foregroundStyle(P.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                }
            }
            .foregroundStyle(P.ink)
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .waqarHorizonCard()
        }
        .buttonStyle(.plain)
        .accessibilityHint("يفتح الأذكار")
        .accessibilityIdentifier("home.adhkarCard")
    }

    private var khatmaCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            WaqarHorizonRing(fraction: session.khatmaFraction) {
                Text(WaqarArabic.progressPercent(session.khatmaFraction))
                    .font(WaqarBrandFont.numbers(size: 13, relativeTo: .caption, weight: .bold,
                                                 fallback: .caption.weight(.bold)))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                    .padding(4)
            }
            .frame(width: 58, height: 58)
            Text("ختمة القرآن")
                .font(.headline)
                .padding(.top, 4)
            Text("\(WaqarArabic.digits(session.confirmedPages)) من ٦٠٤ صفحات مؤكدة")
                .font(.caption)
                .foregroundStyle(P.muted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(P.ink)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .waqarHorizonCard()
        .accessibilityElement(children: .combine)
        .accessibilityValue(WaqarArabic.progressPercent(session.khatmaFraction))
    }

    // MARK: - آية اليوم

    /// Editorial rotation, one verse per local day. Owner review pending: replace the keys freely; the
    /// text always comes from the bundled official dataset, never typed here.
    /// Same rotation as the «آية اليوم» widget (`WaqarDailyContent`).
    private var dailyVerse: WaqarVerse? {
        guard library.isAvailable else { return nil }
        let list = WaqarDailyContent.verses
        return library.verse(list[WaqarDailyContent.dayIndex(.now, timeZone: timeZone) % list.count])
    }

    private var verseCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("آية اليوم")
                .font(.footnote.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if let verse = dailyVerse {
                Text(WaqarQuranLibrary.displayText(verse.uthmaniText))
                    .font(.custom(WaqarQuranLibrary.fontName, size: 24, relativeTo: .title3))
                    .lineSpacing(10)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(library.surahTitle(verse.surah)) · الآية \(WaqarArabic.digits(verse.ayah))")
                    .font(.footnote)
                Button {
                    // The verse route first, so the tab does not open on the last reading position instead.
                    router.quranRoute = .reader(page: verse.page, focus: verse.key)
                    open(.quran)
                } label: {
                    Label("اقرأها في المصحف", systemImage: "book")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(.black.opacity(0.22), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.4)))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            } else {
                Text("ستظهر آية موثّقة بعد استيراد المصحف الرسمي والتحقق من النص.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { verseBackground }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    /// Deep green with two dune lines; white text stays above 6:1 on every part of it.
    private var verseBackground: some View {
        ZStack {
            LinearGradient(colors: [P.heroTop, P.heroBottom], startPoint: .top, endPoint: .bottom)
            Canvas { context, size in
                let w = size.width, h = size.height
                var far = Path()
                far.move(to: CGPoint(x: 0, y: h * 0.80))
                far.addQuadCurve(to: CGPoint(x: w, y: h * 0.74), control: CGPoint(x: w * 0.5, y: h * 0.62))
                far.addLine(to: CGPoint(x: w, y: h))
                far.addLine(to: CGPoint(x: 0, y: h))
                far.closeSubpath()
                context.fill(far, with: .color(.white.opacity(0.07)))
                var near = Path()
                near.move(to: CGPoint(x: 0, y: h * 0.90))
                near.addQuadCurve(to: CGPoint(x: w, y: h * 0.86), control: CGPoint(x: w * 0.6, y: h * 0.78))
                near.addLine(to: CGPoint(x: w, y: h))
                near.addLine(to: CGPoint(x: 0, y: h))
                near.closeSubpath()
                context.fill(near, with: .color(Color(hex: 0x10291F).opacity(0.6)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Decorative compass for the Qibla tile: two rings, four ticks and a gold needle pointing up.
private struct WaqarQiblaDial: View {
    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = side * 0.46
            let cream = Color(hex: 0xFFF9EC)
            func ring(_ radius: CGFloat, _ opacity: Double, _ width: CGFloat) {
                let rect = CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)
                context.stroke(Path(ellipseIn: rect), with: .color(cream.opacity(opacity)), lineWidth: width)
            }
            ring(r, 0.16, 1.5)
            ring(side * 0.34, 0.10, 1)
            var ticks = Path()
            for angle in stride(from: 0.0, to: 360.0, by: 90.0) {
                let a = angle * .pi / 180
                let outer = side * 0.48, inner = side * 0.41
                ticks.move(to: CGPoint(x: c.x + outer * sin(a), y: c.y - outer * cos(a)))
                ticks.addLine(to: CGPoint(x: c.x + inner * sin(a), y: c.y - inner * cos(a)))
            }
            context.stroke(ticks, with: .color(cream.opacity(0.35)), lineWidth: 1.5)
            let w = side * 0.08
            var north = Path()
            north.move(to: CGPoint(x: c.x, y: c.y - side * 0.32))
            north.addLine(to: CGPoint(x: c.x + w, y: c.y))
            north.addLine(to: CGPoint(x: c.x, y: c.y - side * 0.04))
            north.addLine(to: CGPoint(x: c.x - w, y: c.y))
            north.closeSubpath()
            context.fill(north, with: .color(WaqarHorizonPalette.gold))
            var south = Path()
            south.move(to: CGPoint(x: c.x, y: c.y + side * 0.32))
            south.addLine(to: CGPoint(x: c.x + w, y: c.y))
            south.addLine(to: CGPoint(x: c.x, y: c.y + side * 0.04))
            south.addLine(to: CGPoint(x: c.x - w, y: c.y))
            south.closeSubpath()
            context.fill(south, with: .color(cream.opacity(0.28)))
            let dot = side * 0.03
            context.fill(Path(ellipseIn: CGRect(x: c.x - dot, y: c.y - dot, width: dot * 2, height: dot * 2)), with: .color(cream))
        }
    }
}
