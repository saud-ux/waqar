import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

/// «رمضان» from «المزيد» (D30), in the night look of D89 and the design the owner approved for D226,
/// «الهلال يحضن العدّاد» (app-designs/43-ramadan.html, design 1). Before the month a large waxing
/// crescent holds the days left; during it the crescent becomes a ring round the fast's countdown
/// that fills from Fajr to Maghrib, over the five prayers (suhoor and iftar marked) and the day's three
/// tiles. Then the khatma plan with today's wird, and the iftar supplication.
struct RamadanScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @ObservedObject private var store = WaqarRamadanStore.shared
    private typealias N = WaqarRamadanNightTheme

    private var timeZone: TimeZone { session.currentTimeZone }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                let ramadan = WaqarRamadan.day(now: .now, timeZone: timeZone)
                if let ramadan {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(spacing: 14) {
                            duringHero(day: ramadan.day, now: context.date)
                            prayerRow(now: context.date)
                        }
                    }
                    dayTiles(day: ramadan.day, year: ramadan.year)
                    plan(day: ramadan.day, year: ramadan.year)
                } else {
                    beforeHero
                    plan(day: nil, year: nil)
                }
                if let dua = WaqarRamadan.iftarDua { duaCard(dua) }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity)
            .background(alignment: .top) {
                // The design's stars start at the top of the phone, about 106 points above the page.
                WaqarStarField()
                    .frame(height: 480)
                    .offset(y: -106)
            }
            .foregroundStyle(N.cream)
        }
        .background {
            // The sky starts under the title bar, which has the sky's top colour, so the two meet.
            GeometryReader { proxy in
                LinearGradient(stops: [.init(color: N.sky, location: 0), .init(color: N.navy2, location: 0.38),
                                       .init(color: N.navy, location: 0.62), .init(color: N.navy, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: max(proxy.size.height, 740))
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(N.navy)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .environment(\.colorScheme, .dark)
        .navigationTitle(tr("رمضان"))
        .navigationBarTitleDisplayMode(.inline)
        // The bar is always night, so its title, back button and the clock above it are light
        // in both appearances (owner's iPhone showed them black on the navy sky).
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(N.sky, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(tr("رمضان"))
                    .font(.headline)
                    .foregroundStyle(N.cream)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .tint(N.cream)
    }

    // MARK: - Before Ramadan: the crescent holds the count

    @ViewBuilder private var beforeHero: some View {
        if let until = WaqarRamadan.untilRamadan(now: .now, timeZone: timeZone) {
            let model = WaqarHijriCalendar(timeZone: timeZone)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let left = max(0, Int(model.calendar.startOfDay(for: until.start.date).timeIntervalSince(context.date)))
                let days = left / 86_400, hours = left / 3_600 % 24, minutes = left / 60 % 60, seconds = left % 60
                VStack(spacing: 14) {
                    ZStack {
                        WaqarRamadanCrescent(side: 302)
                        VStack(spacing: 0) {
                            Text(tr("باقي على رمضان"))
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(N.soft)
                            Text(WaqarArabic.digits(days))
                                .font(WaqarBrandFont.numbers(size: 92, relativeTo: .largeTitle, weight: .bold,
                                                             fallback: .system(size: 92, weight: .bold)))
                                .foregroundStyle(N.gold)
                            Text(Self.count(days, one: "يوم", two: "يومان", few: "أيام", many: "يومًا", other: "يوم"))
                                .font(.system(size: 22, weight: .bold))
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 170)
                        // In the crescent's hollow, which is on its left whatever the language.
                        .offset(x: -13)
                        .dynamicTypeSize(...DynamicTypeSize.large)
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    .frame(maxWidth: .infinity)
                    .frame(height: 302)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(tr("رمضان {}", WaqarHijriCalendar.distance(until.days)))
                    .accessibilityIdentifier("ramadan.until")
                    VStack(spacing: 2) {
                        // It changes every second; VoiceOver gets the days above instead.
                        Text(Self.clockLine(hours: hours, minutes: minutes, seconds: seconds))
                            .font(.system(size: 15, weight: .medium))
                            .monospacedDigit()
                            .accessibilityHidden(true)
                        Text(tr("رمضان {} هـ · يبدأ {}", WaqarArabic.digits(until.start.year), model.gregorianText(until.start.date)))
                            .font(.system(size: 14))
                    }
                    .foregroundStyle(N.soft)
                    .multilineTextAlignment(.center)
                }
            }
        }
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
        guard WaqarWords.isArabic else { return tr(n == 1 ? one : few) }
        switch n % 100 {
        case _ where n == 1: return one
        case _ where n == 2: return two
        case 3...10: return few
        case 11...99: return many
        default: return other
        }
    }

    // MARK: - During Ramadan: the crescent becomes the fast's ring

    @ViewBuilder private func duringHero(day: Int, now: Date) -> some View {
        let phase = WaqarRamadan.phase(now: now, days: session.days, timeZone: timeZone)
        // The fast so far: empty before Fajr, full after Maghrib.
        let fraction = phase?.fastFraction ?? (phase?.kind == .afterIftar ? 1 : 0)
        ZStack {
            WaqarFastRing(fraction: fraction, fasting: phase?.kind == .fasting)
                .frame(width: 302, height: 302)
                .accessibilityElement()
                .accessibilityLabel(tr("مضى من الصيام"))
                .accessibilityValue(WaqarArabic.digits(Int(fraction * 100)) + "%")
                .accessibilityHidden(phase?.fastFraction == nil)
            VStack(spacing: 2) {
                if let phase {
                    Text(phase.countdownLabel)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(N.gold)
                        .lineLimit(2)
                    Text(WaqarRamadan.countdown(to: phase.target, now: now))
                        .font(WaqarBrandFont.numbers(size: 42, relativeTo: .largeTitle, weight: .bold,
                                                     fallback: .system(size: 42, weight: .bold)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityIdentifier("ramadan.countdown")
                } else {
                    Text(WaqarPrayerEmptyMessage.text(for: session))
                        .font(.footnote)
                        .foregroundStyle(N.soft)
                }
                Text(tr("اليوم {} من رمضان", WaqarArabic.digits(day)))
                    .font(.system(size: 14))
                    .foregroundStyle(N.soft)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: 206)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 302)
    }

    /// All five prayers; the next one is gold, and Fajr and Maghrib carry «السحور» and «الإفطار».
    @ViewBuilder private func prayerRow(now: Date) -> some View {
        if let times = session.today?.times {
            let next = WaqarPrayer.allCases.first { (times[$0] ?? .distantPast) > now }
            HStack(spacing: 5) {
                ForEach(WaqarPrayer.allCases, id: \.self) { prayer in
                    let isNext = prayer == next
                    let tag: String? = prayer == .fajr ? tr("السحور") : prayer == .maghrib ? tr("الإفطار") : nil
                    VStack(spacing: 1) {
                        Text(tag ?? " ")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(isNext ? N.navy2 : N.gold)
                            .frame(minHeight: 16)
                            .accessibilityHidden(tag == nil)
                        Text(prayer.title)
                            .font(.system(size: 12.5))
                            .foregroundStyle(isNext ? N.navy2 : N.soft)
                        Text(shortClock(times[prayer]))
                            .font(WaqarBrandFont.time(size: 15.5, relativeTo: .subheadline, weight: .bold, fallback: .subheadline.weight(.bold)))
                            .foregroundStyle(isNext ? N.navy2 : N.cream)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 7)
                    .padding(.horizontal, 2)
                    .background(isNext ? N.gold : N.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(isNext ? N.gold : N.edge, lineWidth: 1))
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(isNext ? .isSelected : [])
                }
            }
            .fixedSize(horizontal: false, vertical: true)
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

    // MARK: - Today

    /// «يومك»: three tiles; a done one turns gold with a tick.
    private func dayTiles(day: Int, year: Int) -> some View {
        let todayKey = WaqarPrayerDay.dayString(for: .now, timeZone: timeZone)
        return VStack(alignment: .leading, spacing: 10) {
            Text(tr("يومك"))
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(N.gold)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                dayTile(tr("صيام اليوم"), icon: .moon, isOn: session.fastingDays.contains(todayKey), id: "ramadan.fasting") {
                    session.setFasting(!session.fastingDays.contains(todayKey), onLocalDay: todayKey)
                }
                dayTile(tr("صلاة التراويح"), icon: .prayer, isOn: store.prayedTarawih(year: year, day: day), id: "ramadan.tarawih") {
                    store.toggleTarawih(year: year, day: day)
                }
                dayTile(tr("ورد القرآن"), icon: .book, isOn: store.finishedWird(year: year, day: day), id: "ramadan.wird") {
                    store.toggleWird(year: year, day: day)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .waqarRamadanNightCard()
    }

    private func dayTile(_ title: String, icon: WaqarRamadanTileIcon.Kind, isOn: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                WaqarRamadanTileIcon(kind: isOn ? .tick : icon)
                    .stroke(isOn ? N.navy2 : N.cream, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    .frame(width: 30, height: 30)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(isOn ? N.navy2 : N.cream)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 12)
            .padding(.bottom, 10)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: 96, maxHeight: .infinity)
            .background(isOn ? N.gold : N.well, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .animation(.easeOut(duration: 0.3), value: isOn)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    // MARK: - Khatma plan

    private func plan(day: Int?, year: Int?) -> some View {
        let per = WaqarRamadan.pagesPerDay(plan: store.plan)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(tr("خطة الختمة"))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(N.gold)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(tr("{} صفحة يوميًا", WaqarArabic.digits(Int(per.rounded())))).font(.system(size: 14)).foregroundStyle(N.soft)
            }
            HStack(spacing: 4) {
                ForEach(1...3, id: \.self) { value in
                    let isOn = store.plan == value
                    Button {
                        store.plan = value
                    } label: {
                        Text([tr("ختمة"), tr("ختمتان"), tr("ثلاث")][value - 1])
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(isOn ? N.navy2 : N.cream)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(isOn ? N.gold : .clear, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .accessibilityIdentifier("ramadan.plan.\(value)")
                }
            }
            .padding(4)
            .background(N.well, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(tr("الخطة"))
            .accessibilityIdentifier("ramadan.plan")
            if let day, let year {
                let wird = WaqarRamadan.wird(day: day, plan: store.plan)
                let doneDays = store.wirdDays(year: year)
                let behind = Int(((Double(day) - Double(doneDays)) * per).rounded())
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(tr("ورد اليوم: الصفحات {}–{}", WaqarArabic.digits(wird.from), WaqarArabic.digits(wird.to)))
                            .font(.system(size: 15.5, weight: .bold))
                        Text(store.finishedWird(year: year, day: day) && behind <= 0
                             ? tr("أنت على الخطة، بارك الله فيك.")
                             : behind > 0 ? tr("متأخر {} صفحة عن الخطة", WaqarArabic.digits(behind)) : tr("متقدّم {} صفحة عن الخطة", WaqarArabic.digits(-behind)))
                            .font(.system(size: 14))
                            .foregroundStyle(N.soft)
                    }
                    Spacer(minLength: 8)
                    NavigationLink {
                        QuranReaderView(page: wird.from, focus: nil)
                    } label: {
                        Text(tr("ابدأ"))
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(N.navy2)
                            .padding(.horizontal, 20)
                            .frame(minHeight: 44)
                            .background(N.gold, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("ابدأ ورد اليوم من الصفحة {}", WaqarArabic.digits(wird.from)))
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.13))
                        Capsule().fill(N.gold).frame(width: proxy.size.width * min(1, Double(doneDays) / 30))
                    }
                }
                .frame(height: 6)
                .accessibilityElement()
                .accessibilityLabel(tr("أيام الورد المكتملة"))
                .accessibilityValue(tr("{} من 30", WaqarArabic.digits(doneDays)))
            } else {
                let perPrayer = Int((per / 5).rounded())
                Text(tr("يعني تقريبًا {} بعد كل صلاة. وإذا دخل الشهر يطلع لك ورد كل يوم هنا.",
                        WaqarArabic.digits(perPrayer) + " " + Self.count(perPrayer, one: "صفحة", two: "صفحتين", few: "صفحات", many: "صفحة", other: "صفحة")))
                    .font(.system(size: 14))
                    .foregroundStyle(N.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .waqarRamadanNightCard()
    }

    private func duaCard(_ text: String) -> some View {
        VStack(spacing: 4) {
            Text(tr("دعاء الإفطار")).font(.system(size: 14, weight: .bold)).foregroundStyle(N.gold)
            Text(text)
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(N.cream)
                .multilineTextAlignment(.center)
                .lineSpacing(12)
                .fixedSize(horizontal: false, vertical: true)
            // المصدر يُعرض في «الحقوق والتراخيص» فقط (owner, 2026-11-04).
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .waqarRamadanNightCard()
        .accessibilityElement(children: .combine)
    }
}

/// The Ramadan night palette (D89, D226): a navy sky with gold, cream text and warm grey detail.
enum WaqarRamadanNightTheme {
    /// The sky from the top of the screen down, at 0 %, 38 % and 62 % of its height, then flat.
    static let sky = Color(hex: 0x1D2C62)
    static let navy2 = Color(hex: 0x141D42)
    static let navy = Color(hex: 0x0B1129)
    static let cream = Color(hex: 0xFFF6E2)
    static let soft = Color(hex: 0xC9C3B4)
    static let gold = Color(hex: 0xE9C97E)
    static let gold2 = Color(hex: 0xC9A25A)
    static let glow = Color(hex: 0xFFE3A6)
    static let moonLight = Color(hex: 0xFFF0C6)
    static let moonDeep = Color(hex: 0xCFA352)
    static let card = Color.white.opacity(0.06)
    static let edge = gold.opacity(0.2)
    static let well = Color.white.opacity(0.1)
}

private extension View {
    func waqarRamadanNightCard() -> some View {
        background(WaqarRamadanNightTheme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(WaqarRamadanNightTheme.edge, lineWidth: 1))
    }
}

private extension Path {
    /// An SVG «A r r 0 large sweep x y» arc of a circle from the current point (y grows downwards).
    mutating func addSVGArc(to end: CGPoint, radius: CGFloat, large: Bool, sweep: Bool) {
        guard let start = currentPoint else { return }
        let hx = (start.x - end.x) / 2, hy = (start.y - end.y) / 2
        let half = hx * hx + hy * hy
        guard half > 0 else { return }
        let r = max(radius, half.squareRoot())
        let k = (large == sweep ? -1 : 1) * max(0, (r * r - half) / half).squareRoot()
        let center = CGPoint(x: k * hy + (start.x + end.x) / 2, y: -k * hx + (start.y + end.y) / 2)
        let from = atan2(start.y - center.y, start.x - center.x)
        let to = atan2(end.y - center.y, end.x - center.x)
        var delta = to - from
        if sweep, delta < 0 { delta += 2 * .pi }
        if !sweep, delta > 0 { delta -= 2 * .pi }
        addRelativeArc(center: center, radius: r, startAngle: .radians(from), delta: .radians(delta))
    }
}

/// The design's large crescent on a 300-point grid round its centre, turned 30°: lit on the right
/// (a waxing crescent, as on the first nights of the month), with a soft gold glow.
struct WaqarRamadanCrescent: View {
    var side: CGFloat = 302
    private typealias N = WaqarRamadanNightTheme

    var body: some View {
        // The canvas is larger than the crescent so the glow is not cut off.
        Canvas { context, size in
            let unit = side / 300
            let place = CGAffineTransform(translationX: size.width / 2, y: size.height / 2)
                .scaledBy(x: unit, y: unit)
                .rotated(by: .pi / 6)
            var glow = context
            glow.addFilter(.blur(radius: 12 * unit))
            glow.fill(Self.crescent(outer: 137, inner: 146).applying(place), with: .color(N.gold.opacity(0.4)))
            context.fill(Self.crescent(outer: 136, inner: 143).applying(place),
                         with: .linearGradient(Gradient(colors: [N.moonLight, N.moonDeep]),
                                               startPoint: CGPoint(x: -34, y: -136).applying(place),
                                               endPoint: CGPoint(x: 135, y: 136).applying(place)))
        }
        .frame(width: side + 80, height: side + 80)
        .frame(width: side, height: side)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    /// Both horns at x −34, y ±132; the outer edge bulges to the right, the inner one less.
    private static func crescent(outer: CGFloat, inner: CGFloat) -> Path {
        let top = CGPoint(x: -34, y: -132), bottom = CGPoint(x: -34, y: 132)
        var path = Path()
        path.move(to: top)
        path.addSVGArc(to: bottom, radius: outer, large: true, sweep: true)
        path.addSVGArc(to: top, radius: inner, large: false, sweep: false)
        path.closeSubpath()
        return path
    }
}

/// The fast as a ring: it starts at the top and goes round towards the reading side as the day
/// passes, with a glowing dot at now while fasting.
struct WaqarFastRing: View {
    let fraction: Double
    let fasting: Bool
    @Environment(\.layoutDirection) private var direction
    private typealias N = WaqarRamadanNightTheme

    var body: some View {
        Canvas { context, size in
            let unit = size.width / 300
            let radius = 128 * unit, width = 13 * unit
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let done = min(1, max(0, fraction))
            context.stroke(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                           with: .color(.white.opacity(0.1)), lineWidth: width)
            if done > 0.002 {
                var arc = Path()
                arc.addRelativeArc(center: center, radius: radius, startAngle: .degrees(-90), delta: .degrees(-360 * done))
                context.stroke(arc, with: .linearGradient(Gradient(colors: [N.moonLight, N.moonDeep]),
                                                          startPoint: CGPoint(x: center.x + radius, y: center.y + radius),
                                                          endPoint: CGPoint(x: center.x - radius, y: center.y - radius)),
                               style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            if fasting {
                let angle = (-90 - 360 * done) * .pi / 180
                let dot = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
                func disc(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: dot.x - r, y: dot.y - r, width: r * 2, height: r * 2)) }
                context.fill(disc(20 * unit), with: .color(N.glow.opacity(0.25)))
                context.fill(disc(11 * unit), with: .color(Color(hex: 0xFFF3D2)))
            }
        }
        // Drawn as in Arabic (from the top towards the left); mirrored for a language read from the left.
        .scaleEffect(x: direction == .rightToLeft ? 1 : -1, y: 1)
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// The design's line icons for «يومك», on a 24-point grid.
struct WaqarRamadanTileIcon: Shape {
    enum Kind { case moon, prayer, book, tick }
    let kind: Kind

    func path(in rect: CGRect) -> Path {
        var p = Path()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        switch kind {
        case .moon:
            p.move(to: pt(14.5, 3.5))
            p.addSVGArc(to: pt(20.5, 15), radius: 8.5, large: true, sweep: false)
            p.addSVGArc(to: pt(14.5, 3.5), radius: 7, large: false, sweep: true)
            p.closeSubpath()
        case .prayer:
            p.move(to: pt(5, 20)); p.addLine(to: pt(19, 20))
            p.move(to: pt(7.5, 20)); p.addLine(to: pt(7.5, 17)); p.addLine(to: pt(11.5, 13.5)); p.addLine(to: pt(13.5, 8.5))
            p.move(to: pt(13.5, 8.5)); p.addLine(to: pt(17.5, 11.5)); p.addLine(to: pt(17.5, 14.5))
            p.move(to: pt(11.5, 13.5)); p.addLine(to: pt(15.5, 15)); p.addLine(to: pt(16.5, 20))
            p.addEllipse(in: CGRect(x: 12.7, y: 3.2, width: 3.6, height: 3.6))
        case .book:
            p.move(to: pt(12, 6.5))
            p.addCurve(to: pt(3.5, 4.8), control1: pt(10, 5), control2: pt(7, 4.5))
            p.addLine(to: pt(3.5, 17.8))
            p.addCurve(to: pt(12, 19.5), control1: pt(7, 17.5), control2: pt(10, 18))
            p.addCurve(to: pt(20.5, 17.8), control1: pt(14, 18), control2: pt(17, 17.5))
            p.addLine(to: pt(20.5, 4.8))
            p.addCurve(to: pt(12, 6.5), control1: pt(17, 4.5), control2: pt(14, 5))
            p.closeSubpath()
            p.move(to: pt(12, 6.5)); p.addLine(to: pt(12, 19.5))
        case .tick:
            p.move(to: pt(5, 12.5)); p.addLine(to: pt(9.5, 17)); p.addLine(to: pt(19, 7))
        }
        let scale = min(rect.width, rect.height) / 24
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale))
    }
}

/// The design's 40 stars (the same number sequence, seed 3, as on Android, so both skies match) on a
/// 390 × 480 sky; a quarter of them twinkle, each at its own time, unless Reduce Motion is on.
struct WaqarStarField: View {
    private struct Star { let x, y, r, opacity, delay: CGFloat; let warm, twinkles: Bool }
    private static let stars: [Star] = {
        var seed: Int64 = 3
        func next() -> CGFloat {
            seed = seed * 16_807 % 2_147_483_647
            return CGFloat(seed) / 2_147_483_647
        }
        return (0..<40).map { (i: Int) -> Star in
            let x = next() * 390, y = next() * 480, r = 0.6 + next(), opacity = 0.4 + next() * 0.5
            return Star(x: x, y: y, r: r, opacity: opacity, delay: CGFloat(i % 7) * 0.15, warm: i % 3 == 0, twinkles: i % 4 == 0)
        }
    }()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion)) { timeline in
            let phase = CGFloat(timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4) / 4)
            Canvas { context, size in
                let sx = size.width / 390
                for star in Self.stars {
                    var alpha = star.opacity
                    if star.twinkles, !reduceMotion {
                        let t = (phase + star.delay).truncatingRemainder(dividingBy: 1)
                        alpha += (0.25 - star.opacity) * (1 - cos(2 * .pi * t)) / 2
                    }
                    let rect = CGRect(x: star.x * sx - star.r, y: star.y - star.r, width: star.r * 2, height: star.r * 2)
                    context.fill(Path(ellipseIn: rect), with: .color((star.warm ? Color(hex: 0xF6E4B5) : .white).opacity(alpha)))
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
                            Text(tr("رمضان · اليوم {}", WaqarArabic.digits(day)))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color(hex: 0xE3C995))
                            if let phase {
                                Text(WaqarRamadan.countdown(to: phase.target, now: context.date))
                                    .font(WaqarBrandFont.numbers(size: 26, relativeTo: .title, weight: .bold,
                                                                 fallback: .title.weight(.bold)))
                                    .environment(\.layoutDirection, .leftToRight)
                                Text(phase.countdownLabel).font(.caption).opacity(0.9)
                            } else {
                                Text(tr("حدّد موقعك لعدّاد الإفطار")).font(.subheadline)
                            }
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).opacity(0.7)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(tr("يفتح صفحة رمضان"))
        .accessibilityIdentifier("home.ramadan")
    }
}
