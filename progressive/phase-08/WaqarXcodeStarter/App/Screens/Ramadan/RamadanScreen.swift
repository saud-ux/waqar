import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// «رمضان» from «المزيد» (D30), in the night look the owner approved on 2026-11-24 (D89,
/// docs/design-proposals/2026-11-24-ramadan/): «أ١» before the month (a large crescent over a
/// mosque skyline and one big count of the days) and «خ١» during it (the fast's countdown with the
/// day's progress, then all five prayers with suhoor and iftar marked). Below the skyline: the day's
/// checklist, the khatma plan with today's wird, and the iftar supplication.
struct RamadanScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @ObservedObject private var store = WaqarRamadanStore.shared
    private typealias N = WaqarRamadanNightTheme

    private var timeZone: TimeZone { session.currentTimeZone }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                let ramadan = WaqarRamadan.day(now: .now, timeZone: timeZone)
                Group {
                    if let ramadan {
                        duringHero(day: ramadan.day)
                    } else {
                        beforeHero
                    }
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity)
                .background(alignment: .top) {
                    // The night sky runs up behind the navigation bar and any pull-down overscroll.
                    ZStack(alignment: .top) {
                        LinearGradient(colors: [N.sky, N.navy2, N.navy], startPoint: .top, endPoint: .bottom)
                        WaqarStarField().opacity(0.8)
                    }
                    .padding(.top, -400)
                }
                WaqarMosqueSkyline()
                    .frame(height: 50)
                    .background(alignment: .top) { N.navy.frame(height: 30) }
                    .accessibilityHidden(true)
                VStack(spacing: 12) {
                    if let ramadan {
                        checklist(day: ramadan.day, year: ramadan.year)
                        plan(day: ramadan.day, year: ramadan.year)
                    } else {
                        plan(day: nil, year: nil)
                    }
                    if let dua = WaqarRamadan.iftarDua { duaCard(dua) }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .foregroundStyle(N.cream)
        }
        .background(N.ground.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .navigationTitle("رمضان")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Before Ramadan («أ١»)

    @ViewBuilder private var beforeHero: some View {
        VStack(spacing: 4) {
            WaqarCrescent(size: 84)
                .padding(.top, 18)
                .padding(.bottom, 10)
                .background {
                    Circle()
                        .fill(RadialGradient(colors: [N.gold.opacity(0.22), N.gold.opacity(0)],
                                             center: .center, startRadius: 0, endRadius: 95))
                        .frame(width: 190, height: 190)
                }
            Text("رمضان كريم")
                .font(.system(size: 34, weight: .heavy))
            if let until = WaqarRamadan.untilRamadan(now: .now, timeZone: timeZone) {
                let model = WaqarHijriCalendar(timeZone: timeZone)
                Text("رمضان \(WaqarArabic.digits(until.start.year)) هـ · يبدأ \(model.gregorianText(until.start.date))")
                    .font(.caption)
                    .foregroundStyle(N.soft)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let left = max(0, Int(model.calendar.startOfDay(for: until.start.date).timeIntervalSince(context.date)))
                    let days = left / 86_400, hours = left / 3_600 % 24, minutes = left / 60 % 60, seconds = left % 60
                    VStack(spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(WaqarArabic.digits(days))
                                .font(WaqarBrandFont.numbers(size: 60, relativeTo: .largeTitle, weight: .bold,
                                                             fallback: .system(size: 60, weight: .bold)))
                                .foregroundStyle(N.gold)
                            Text(Self.count(days, one: "يوم", two: "يومان", few: "أيام", many: "يومًا", other: "يوم"))
                                .font(.title3.weight(.heavy))
                        }
                        Text(Self.clockLine(hours: hours, minutes: minutes, seconds: seconds))
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(N.soft)
                            .monospacedDigit()
                    }
                    .padding(.top, 10)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("رمضان بعد " + WaqarHijriCalendar.distance(until.days))
                .accessibilityIdentifier("ramadan.until")
            }
        }
        .multilineTextAlignment(.center)
        .padding(.bottom, 18)
    }

    /// «٤ ساعات · ٥٨ دقيقة · ١٧ ثانية».
    private static func clockLine(hours: Int, minutes: Int, seconds: Int) -> String {
        let h = WaqarArabic.digits(hours) + " " + count(hours, one: "ساعة", two: "ساعتان", few: "ساعات", many: "ساعة", other: "ساعة")
        let m = WaqarArabic.digits(minutes) + " " + count(minutes, one: "دقيقة", two: "دقيقتان", few: "دقائق", many: "دقيقة", other: "دقيقة")
        let s = WaqarArabic.digits(seconds) + " " + count(seconds, one: "ثانية", two: "ثانيتان", few: "ثوانٍ", many: "ثانية", other: "ثانية")
        return h + " · " + m + " · " + s
    }

    /// The word after an Arabic count: 1 «يوم», 2 «يومان», 3–10 «أيام», 11–99 «يومًا», else «يوم».
    private static func count(_ n: Int, one: String, two: String, few: String, many: String, other: String) -> String {
        switch n % 100 {
        case _ where n == 1: return one
        case _ where n == 2: return two
        case 3...10: return few
        case 11...99: return many
        default: return other
        }
    }

    // MARK: - During Ramadan («خ١»)

    @ViewBuilder private func duringHero(day: Int) -> some View {
        VStack(spacing: 4) {
            WaqarCrescent(size: 48)
                .padding(.top, 12)
                .padding(.bottom, 6)
            Text("رمضان مبارك")
                .font(.system(size: 28, weight: .heavy))
            Text("اليوم \(WaqarArabic.digits(day)) من رمضان")
                .font(.caption)
                .foregroundStyle(N.soft)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 0) {
                    if let phase = WaqarRamadan.phase(now: context.date, days: session.days, timeZone: timeZone) {
                        VStack(spacing: 2) {
                            Text(phase.countdownLabel)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(N.gold)
                            Text(WaqarRamadan.countdown(to: phase.target, now: context.date))
                                .font(WaqarBrandFont.numbers(size: 40, relativeTo: .largeTitle, weight: .bold,
                                                             fallback: .system(size: 40, weight: .bold)))
                                .environment(\.layoutDirection, .leftToRight)
                                .accessibilityIdentifier("ramadan.countdown")
                        }
                        .padding(.top, 10)
                        .accessibilityElement(children: .combine)
                        if let fraction = phase.fastFraction {
                            fastTrack(fraction)
                                .padding(.top, 12)
                        }
                    } else {
                        Text(WaqarPrayerEmptyMessage.text(for: session))
                            .font(.footnote)
                            .foregroundStyle(N.soft)
                            .padding(.top, 10)
                    }
                    prayerChips(now: context.date)
                        .padding(.top, 18)
                }
            }
        }
        .multilineTextAlignment(.center)
        .padding(.bottom, 16)
    }

    /// Fajr to Maghrib: the gold part is the fast already done, the glowing dot is now.
    private func fastTrack(_ fraction: Double) -> some View {
        VStack(spacing: 4) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.1))
                    Capsule()
                        .fill(LinearGradient(colors: [N.gold, N.gold2], startPoint: .leading, endPoint: .trailing))
                        .frame(width: width * fraction)
                    Circle()
                        .fill(Color(hex: 0xFFE3A6))
                        .frame(width: 13, height: 13)
                        .shadow(color: Color(hex: 0xFFE3A6).opacity(0.8), radius: 5)
                        .padding(.leading, max(0, width * fraction - 6.5))
                }
            }
            .frame(height: 13)
            HStack {
                Text("السحور انتهى " + shortClock(session.today?.times[.fajr]))
                Spacer()
                Text("الإفطار " + shortClock(session.today?.times[.maghrib]))
            }
            .font(.caption2)
            .foregroundStyle(N.soft)
        }
        .padding(.horizontal, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("مضى من الصيام")
        .accessibilityValue(WaqarArabic.digits(Int(fraction * 100)) + "%")
    }

    /// All five prayers; the next one is gold, and Fajr and Maghrib carry «السحور» and «الإفطار».
    @ViewBuilder private func prayerChips(now: Date) -> some View {
        if let times = session.today?.times {
            let next = WaqarPrayer.allCases.first { (times[$0] ?? .distantPast) > now }
            HStack(spacing: 5) {
                ForEach(WaqarPrayer.allCases, id: \.self) { prayer in
                    let isNext = prayer == next
                    let tag: String? = prayer == .fajr ? "السحور" : prayer == .maghrib ? "الإفطار" : nil
                    VStack(spacing: 1) {
                        Text(prayer.arabicName)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(isNext ? N.navy2 : N.soft)
                        Text(shortClock(times[prayer]))
                            .font(WaqarBrandFont.time(size: 13, relativeTo: .footnote, weight: .medium, fallback: .footnote))
                            .foregroundStyle(isNext ? N.navy2 : N.cream)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .padding(.top, tag == nil ? 6 : 10)
                    .padding(.bottom, 6)
                    .background(isNext ? N.gold : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(isNext ? N.gold : N.gold.opacity(tag == nil ? 0.18 : 0.55), lineWidth: 1))
                    .overlay(alignment: .top) {
                        // A solid pill on the chip's top edge; the chip's text starts below it.
                        if let tag {
                            let iftar = prayer == .maghrib
                            Text(tag)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(iftar ? N.navy2 : N.gold)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(iftar ? N.gold : Color(hex: 0x18224A), in: Capsule())
                                .overlay(Capsule().strokeBorder(N.gold.opacity(iftar ? 0 : 0.7), lineWidth: 1))
                                .fixedSize()
                                .offset(y: -8)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(isNext ? .isSelected : [])
                }
            }
            .accessibilityIdentifier("ramadan.prayers")
        }
    }

    /// «5:08» without «ص/م», so five times fit in one row.
    private func shortClock(_ time: Date?) -> String {
        guard let time else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm"
        return formatter.string(from: time)
    }

    // MARK: - Khatma plan

    private func plan(day: Int?, year: Int?) -> some View {
        let per = WaqarRamadan.pagesPerDay(plan: store.plan)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("خطة الختمة").font(.headline).foregroundStyle(N.gold)
                Spacer()
                Text("\(WaqarArabic.digits(Int(per.rounded()))) صفحة يوميًا").font(.caption).foregroundStyle(N.soft)
            }
            Picker("الخطة", selection: $store.plan) {
                Text("ختمة").tag(1)
                Text("ختمتان").tag(2)
                Text("ثلاث").tag(3)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("ramadan.plan")
            if let day, let year {
                let wird = WaqarRamadan.wird(day: day, plan: store.plan)
                let doneDays = store.wirdDays(year: year)
                let behind = Int(((Double(day) - Double(doneDays)) * per).rounded())
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("ورد اليوم: الصفحات \(WaqarArabic.digits(wird.from))–\(WaqarArabic.digits(wird.to))")
                            .font(.subheadline.weight(.semibold))
                        Text(store.finishedWird(year: year, day: day) && behind <= 0
                             ? "أنت على الخطة، بارك الله فيك."
                             : behind > 0 ? "متأخر \(WaqarArabic.digits(behind)) صفحة عن الخطة" : "متقدّم \(WaqarArabic.digits(-behind)) صفحة عن الخطة")
                            .font(.caption)
                            .foregroundStyle(N.soft)
                    }
                    Spacer(minLength: 8)
                    NavigationLink {
                        QuranReaderView(page: wird.from, focus: nil)
                    } label: {
                        Text("ابدأ")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(N.navy2)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(N.gold, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("ابدأ ورد اليوم من الصفحة \(WaqarArabic.digits(wird.from))")
                }
                ProgressView(value: min(1, Double(doneDays) / 30))
                    .tint(N.gold)
                    .accessibilityLabel("أيام الورد المكتملة")
                    .accessibilityValue("\(WaqarArabic.digits(doneDays)) من 30")
            } else {
                Text("يُقسَّم المصحف على أيام رمضان، ويظهر ورد كل يوم هنا عند دخول الشهر.")
                    .font(.caption)
                    .foregroundStyle(N.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .waqarRamadanNightCard()
    }

    // MARK: - Today

    private func checklist(day: Int, year: Int) -> some View {
        let todayKey = WaqarPrayerDay.dayString(for: .now, timeZone: timeZone)
        return VStack(alignment: .leading, spacing: 0) {
            Text("يومك").font(.headline).foregroundStyle(N.gold).padding(.bottom, 6)
            checkRow("صيام اليوم", detail: "يُستخدم لتذكير الإفطار إن فعّلته",
                     isOn: session.fastingDays.contains(todayKey), id: "ramadan.fasting") {
                session.setFasting(!session.fastingDays.contains(todayKey), onLocalDay: todayKey)
            }
            Divider().overlay(N.gold.opacity(0.16))
            checkRow("صلاة التراويح", detail: "تسجيل لك فقط", isOn: store.prayedTarawih(year: year, day: day), id: "ramadan.tarawih") {
                store.toggleTarawih(year: year, day: day)
            }
            Divider().overlay(N.gold.opacity(0.16))
            checkRow("ورد اليوم من القرآن", detail: "يحسب في خطة الختمة", isOn: store.finishedWird(year: year, day: day), id: "ramadan.wird") {
                store.toggleWird(year: year, day: day)
            }
        }
        .padding(16)
        .waqarRamadanNightCard()
    }

    private func checkRow(_ title: String, detail: String, isOn: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(isOn ? N.navy2 : .clear)
                    .frame(width: 26, height: 26)
                    .background(isOn ? N.gold : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(isOn ? N.gold : N.gold.opacity(0.5), lineWidth: 1.5))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.body.weight(.semibold))
                    Text(detail).font(.caption).foregroundStyle(N.soft)
                }
                Spacer()
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func duaCard(_ text: String) -> some View {
        VStack(spacing: 6) {
            Text("دعاء الإفطار").font(.caption.weight(.bold)).foregroundStyle(N.gold)
            Text(text)
                .font(.title3.weight(.semibold))
                .foregroundStyle(N.cream)
                .multilineTextAlignment(.center)
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
            // المصدر يُعرض في «الحقوق والتراخيص» فقط (owner, 2026-11-04).
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14)
        .padding(.vertical, 18)
        .background(LinearGradient(colors: [N.gold.opacity(0.12), N.gold.opacity(0.03)], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(N.gold.opacity(0.3), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// The Ramadan night palette (D89): a navy sky with gold, cream text and warm grey detail.
enum WaqarRamadanNightTheme {
    static let sky = Color(hex: 0x24346B)
    static let navy2 = Color(hex: 0x141D42)
    static let navy = Color(hex: 0x0F1630)
    /// The ground under the mosque skyline, behind the cards.
    static let ground = Color(hex: 0x0A1026)
    static let cream = Color(hex: 0xFFF6E2)
    static let soft = Color(hex: 0xC9BFA8)
    static let gold = Color(hex: 0xE9C97E)
    static let gold2 = Color(hex: 0xC9A25A)
}

private extension View {
    func waqarRamadanNightCard() -> some View {
        background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(WaqarRamadanNightTheme.gold.opacity(0.2), lineWidth: 1))
    }
}

/// A gold crescent with a soft glow.
struct WaqarCrescent: View {
    let size: CGFloat
    var body: some View {
        Circle()
            .fill(WaqarRamadanNightTheme.gold)
            .frame(width: size, height: size)
            .mask {
                Rectangle()
                    .overlay {
                        Circle()
                            .frame(width: size, height: size)
                            .offset(x: size * 0.3, y: -size * 0.14)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
            }
            .shadow(color: WaqarRamadanNightTheme.gold.opacity(0.45), radius: size * 0.16)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
    }
}

/// Fixed, scattered stars (the same pattern every time, so nothing flickers between redraws).
struct WaqarStarField: View {
    private static let stars: [(x: CGFloat, y: CGFloat, r: CGFloat, warm: Bool)] = [
        (0.12, 0.05, 1.2, false), (0.30, 0.02, 1.0, false), (0.72, 0.045, 1.4, true), (0.88, 0.11, 1.0, false),
        (0.52, 0.015, 1.0, false), (0.08, 0.15, 1.2, true), (0.92, 0.2, 1.0, false), (0.2, 0.26, 1.0, false),
        (0.8, 0.28, 1.0, true), (0.4, 0.09, 0.9, false), (0.64, 0.19, 0.9, false), (0.03, 0.33, 1.0, false),
        (0.97, 0.38, 1.1, true), (0.34, 0.36, 0.8, false), (0.6, 0.42, 0.9, false)]
    var body: some View {
        Canvas { context, size in
            for star in Self.stars {
                let rect = CGRect(x: star.x * size.width - star.r, y: star.y * size.height + 400 - star.r,
                                  width: star.r * 2, height: star.r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(star.warm ? Color(hex: 0xF6E4B5) : .white))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A row of domes and minarets in the night ground colour, with a few lit windows.
struct WaqarMosqueSkyline: View {
    var body: some View {
        ZStack {
            SkylineShape().fill(WaqarRamadanNightTheme.ground)
            WindowsShape().fill(Color(hex: 0xFFE7A8).opacity(0.7))
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    /// Drawn on a 300×54 grid and stretched to the frame.
    private struct SkylineShape: Shape {
        func path(in rect: CGRect) -> Path {
            let sx = rect.width / 300, sy = rect.height / 54
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
            var p = Path()
            p.move(to: pt(0, 54)); p.addLine(to: pt(0, 40)); p.addLine(to: pt(34, 40)); p.addLine(to: pt(34, 32))
            p.addLine(to: pt(46, 32)); p.addLine(to: pt(46, 40)); p.addLine(to: pt(64, 40)); p.addLine(to: pt(64, 28))
            p.addCurve(to: pt(80, 12), control1: pt(64, 20), control2: pt(74, 14))
            p.addCurve(to: pt(96, 28), control1: pt(86, 14), control2: pt(96, 20))
            p.addLine(to: pt(96, 40)); p.addLine(to: pt(112, 40)); p.addLine(to: pt(112, 16)); p.addLine(to: pt(116, 16))
            p.addLine(to: pt(116, 6)); p.addLine(to: pt(118, 2)); p.addLine(to: pt(120, 6)); p.addLine(to: pt(120, 16))
            p.addLine(to: pt(124, 16)); p.addLine(to: pt(124, 40)); p.addLine(to: pt(150, 40)); p.addLine(to: pt(150, 30))
            p.addCurve(to: pt(170, 12), control1: pt(150, 20), control2: pt(162, 14))
            p.addCurve(to: pt(190, 30), control1: pt(178, 14), control2: pt(190, 20))
            p.addLine(to: pt(190, 40)); p.addLine(to: pt(214, 40)); p.addLine(to: pt(214, 34)); p.addLine(to: pt(228, 34))
            p.addLine(to: pt(228, 40)); p.addLine(to: pt(254, 40)); p.addLine(to: pt(254, 22)); p.addLine(to: pt(258, 22))
            p.addLine(to: pt(258, 12)); p.addLine(to: pt(260, 8)); p.addLine(to: pt(262, 12)); p.addLine(to: pt(262, 22))
            p.addLine(to: pt(266, 22)); p.addLine(to: pt(266, 40)); p.addLine(to: pt(300, 40)); p.addLine(to: pt(300, 54))
            p.closeSubpath()
            return p
        }
    }

    private struct WindowsShape: Shape {
        func path(in rect: CGRect) -> Path {
            let sx = rect.width / 300, sy = rect.height / 54
            var p = Path()
            for x in [76, 82, 166, 172] as [CGFloat] {
                let y: CGFloat = x < 100 ? 30 : 32
                p.addRect(CGRect(x: rect.minX + x * sx, y: rect.minY + y * sy, width: 3 * sy, height: 5 * sy))
            }
            return p
        }
    }
}

/// Home in Ramadan (option د): the fast's countdown with today's times, under the next-prayer card,
/// leading to the Ramadan screen. Shown only during Ramadan.
struct RamadanHomeCard: View {
    @EnvironmentObject private var session: WaqarSession
    let day: Int

    var body: some View {
        NavigationLink { RamadanScreen() } label: {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                WaqarRamadanNight(compact: true) {
                    HStack(alignment: .center, spacing: 12) {
                        Image(systemName: "moon.stars.fill")
                            .font(.title2)
                            .foregroundStyle(Color(hex: 0xE3C995))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            let phase = WaqarRamadan.phase(now: context.date, days: session.days, timeZone: session.currentTimeZone)
                            Text("رمضان · اليوم \(WaqarArabic.digits(day))")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color(hex: 0xE3C995))
                            if let phase {
                                Text(WaqarRamadan.countdown(to: phase.target, now: context.date))
                                    .font(WaqarBrandFont.numbers(size: 26, relativeTo: .title, weight: .bold,
                                                                 fallback: .title.weight(.bold)))
                                    .environment(\.layoutDirection, .leftToRight)
                                Text(phase.countdownLabel).font(.caption).opacity(0.9)
                            } else {
                                Text("حدّد موقعك لعدّاد الإفطار").font(.subheadline)
                            }
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.left").font(.footnote.weight(.semibold)).opacity(0.7)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("يفتح صفحة رمضان")
        .accessibilityIdentifier("home.ramadan")
    }
}
