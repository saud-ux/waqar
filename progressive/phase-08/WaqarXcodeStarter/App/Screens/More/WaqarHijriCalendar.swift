import SwiftUI
import WaqarPresentationCore
import WaqarWords

/// Umm al-Qura Hijri calendar (D24, 2026-11-03): month grid, occasions and white days, computed on
/// the device by iOS (`Calendar(identifier: .islamicUmmAlQura)`) in the prayer location's time zone.
/// Month starts can differ by a day from the moon-sighting announcement; the screen says so.
struct WaqarHijriCalendar {
    struct Day: Identifiable, Equatable {
        let date: Date
        let day: Int
        let month: Int
        let year: Int
        let gregorianDay: Int
        var id: Date { date }
        var isWhiteDay: Bool { (13...15).contains(day) }
        /// D243: the panel's occasions (`occasions`) when it has them, else the app's own.
        var occasion: String? { WaqarPanelOccasions.current.title(month * 100 + day) }
    }

    struct Month: Equatable {
        let year: Int
        let month: Int
        let days: [Day]
        /// Empty cells before the 1st in a week that starts on Sunday (0…6).
        let leadingBlanks: Int
    }

    /// Fixed Hijri dates only (month × 100 + day); nothing that depends on a sighting is invented.
    /// D243: the app's own; the calendar reads `WaqarPanelOccasions`, which starts from these.
    static let occasions: [Int: String] = [
        101: "رأس السنة الهجرية",
        110: "يوم عاشوراء",
        901: "بداية شهر رمضان",
        1001: "عيد الفطر",
        1209: "يوم عرفة",
        1210: "عيد الأضحى",
    ]

    let calendar: Calendar
    private let gregorian: Calendar
    /// The user's correction in days (D29): when the announced moon sighting differs from Umm al-Qura,
    /// every Hijri date in the app is read from the Gregorian day shifted by this many days.
    let dayOffset: Int

    static let offsetKey = "waqar.hijri.dayOffset"
    static let offsetRange = -2...2
    /// Always 0: every Hijri date follows the Umm al-Qura calendar. The manual «ضبط التاريخ الهجري»
    /// correction was removed (owner, 2026-11-19, D72), so a correction saved before is ignored.
    static var savedOffset: Int { 0 }

    init(timeZone: TimeZone, dayOffset: Int = WaqarHijriCalendar.savedOffset) {
        self.dayOffset = dayOffset
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = timeZone
        hijri.locale = WaqarArabic.locale
        calendar = hijri
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        self.gregorian = gregorian
    }

    /// The Gregorian instant whose Umm al-Qura date is shown for `date`, and back.
    private func shifted(_ date: Date) -> Date { gregorian.date(byAdding: .day, value: dayOffset, to: date) ?? date }
    private func unshifted(_ date: Date) -> Date { gregorian.date(byAdding: .day, value: -dayOffset, to: date) ?? date }

    func day(_ date: Date) -> Day {
        let c = calendar.dateComponents([.year, .month, .day], from: shifted(date))
        return Day(date: calendar.startOfDay(for: date), day: c.day ?? 1, month: c.month ?? 1, year: c.year ?? 1,
                   gregorianDay: gregorian.component(.day, from: date))
    }

    /// The Hijri month containing `date`, shifted by `offset` months.
    func month(containing date: Date, offset: Int = 0) -> Month {
        // Month arithmetic happens in the shifted space; each day is mapped back to its Gregorian date.
        let start = calendar.dateInterval(of: .month, for: shifted(date))?.start ?? calendar.startOfDay(for: shifted(date))
        let first = calendar.date(byAdding: .month, value: offset, to: start) ?? start
        let length = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let days = (0..<length).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
            .map { day(unshifted($0)) }
        let firstDay = unshifted(first)
        let blanks = (gregorian.component(.weekday, from: firstDay) - 1 + 7) % 7
        let head = day(firstDay)
        return Month(year: head.year, month: head.month, days: days, leadingBlanks: blanks)
    }

    /// The next occasions on or after `date`, with how many days away each one is.
    func upcomingOccasions(from date: Date, count: Int = 5) -> [(day: Day, daysAway: Int)] {
        var result: [(day: Day, daysAway: Int)] = []
        let today = calendar.startOfDay(for: date)
        for offset in 0..<400 where result.count < count {
            guard let next = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let d = day(next)
            if d.occasion != nil { result.append((d, offset)) }
        }
        return result
    }

    /// Days until the next white day (13th) on or after `date`.
    func daysToNextWhiteDays(from date: Date) -> Int? {
        let today = calendar.startOfDay(for: date)
        return (0..<40).first { offset in
            calendar.date(byAdding: .day, value: offset, to: today).map { day($0).day == 13 } ?? false
        }
    }

    /// The Sunday-to-Saturday week around `date`.
    func week(of date: Date) -> [Day] {
        let today = calendar.startOfDay(for: date)
        let back = gregorian.component(.weekday, from: today) - 1
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0 - back, to: today) }.map(day)
    }

    func monthName(_ day: Day) -> String { WaqarArabic.hijriMonth(day.month) ?? format(shifted(day.date), "MMMM", hijri: true) }
    func weekdayName(_ date: Date) -> String { format(date, "EEEE", hijri: false) }
    /// Arabic and English as they were; another language in its own order (D282).
    func gregorianText(_ date: Date) -> String {
        if WaqarWords.language == .arabic || WaqarWords.language == .english {
            return tr("{} {} م", format(date, "d", hijri: false), format(date, "MMMM y", hijri: false))
        }
        return WaqarArabic.fullDay(date, timeZone: calendar.timeZone)
    }
    /// «نوفمبر 2026» for the leaf's Gregorian box.
    func gregorianMonthYear(_ day: Day) -> String { WaqarArabic.monthAndYear(day.date, timeZone: calendar.timeZone) }
    func gregorianMonths(_ month: Month) -> String {
        guard let first = month.days.first?.date, let last = month.days.last?.date else { return "" }
        let a = WaqarArabic.monthAlone(first, timeZone: calendar.timeZone), b = WaqarArabic.monthAlone(last, timeZone: calendar.timeZone)
        return tr("{} {} م", a == b ? a : "\(a) – \(b)", format(last, "y", hijri: false))
    }
    func fullText(_ day: Day) -> String {
        tr("{} {} {} {} هـ", weekdayName(day.date), WaqarArabic.digits(day.day), monthName(day), WaqarArabic.digits(day.year))
    }
    /// One-letter weekday headers, Sunday first.
    var weekdayLetters: [String] {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        return formatter.veryShortStandaloneWeekdaySymbols ?? []
    }

    private func format(_ date: Date, _ pattern: String, hijri: Bool) -> String {
        let formatter = DateFormatter()
        formatter.calendar = hijri ? calendar : gregorian
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

    /// «اليوم», «غدًا», «بعد يومين», «بعد 5 أيام», «بعد 97 يومًا».
    static func distance(_ days: Int) -> String {
        switch days {
        case 0: return tr("اليوم")
        case 1: return tr("غدًا")
        default: return tr("بعد {}", WaqarArabic.days(days))
        }
    }
}

/// The calendar screen opened from «المزيد»: the month as a sheet of a wall calendar on its wire (D221).
/// Another month turns the sheet over the wire, by the arrows, a drag or the folded corner.
struct WaqarHijriCalendarView: View {
    @EnvironmentObject private var session: WaqarSession
    /// D243: the panel's occasions show at once.
    @ObservedObject private var panel = WaqarPanel.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var offset = 0
    @State private var selected: WaqarHijriCalendar.Day?
    /// The month the sheet turns from, while it turns.
    @State private var leaving: Int?
    @ScaledMetric(relativeTo: .footnote) private var cardWidth: CGFloat = 112

    private typealias P = WaqarHorizonPalette
    private static let paper = Color(hex: 0xFFFDF6)
    private static let rule = Color(hex: 0xE2D6BD)
    private static let warmShade = Color(hex: 0x3C280A)
    private static let sheetShape = UnevenRoundedRectangle(topLeadingRadius: WaqarLook.corner(4), bottomLeadingRadius: WaqarLook.corner(20),
                                                           bottomTrailingRadius: WaqarLook.corner(20), topTrailingRadius: WaqarLook.corner(4), style: .continuous)

    var body: some View {
        let model = WaqarHijriCalendar(timeZone: session.currentTimeZone)
        let today = model.day(.now)
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 0) {
                        header(model, today: today)
                        sheets(model, today: today)
                            .padding(.bottom, 10)
                            .background(alignment: .bottom) { thickness }
                            .padding(.top, -4)
                            .zIndex(1)
                    }
                    .padding(.horizontal, 14)
                    .id("calendar.sheet")
                    upcoming(model, today: today) { day in
                        show((day.year - today.year) * 12 + day.month - today.month, day)
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { scroll.scrollTo("calendar.sheet", anchor: .top) }
                    }
                }
                .foregroundStyle(P.ink)
                .padding(.vertical, 12)
            }
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle(tr("التقويم الهجري"))
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: offset)
    }

    // MARK: - Turning

    private func show(_ month: Int, _ day: WaqarHijriCalendar.Day?) {
        selected = day
        guard month != offset else { return }
        leaving = reduceMotion ? nil : offset
        offset = month
    }

    private func move(_ step: Int) { show(offset + step, nil) }

    /// A sheet that was overtaken by another turn ends nothing.
    private func finish(_ month: Int) { if month == offset { leaving = nil } }

    /// The month on show. While it turns, the sheet that lifts (to a later month) or comes down (to an
    /// earlier one) is drawn over the other, and the taller of the two keeps the room.
    private func sheets(_ model: WaqarHijriCalendar, today: WaqarHijriCalendar.Day) -> some View {
        let goesBack = leaving.map { offset < $0 } ?? false
        let shown = offset
        return ZStack(alignment: .top) {
            sheet(model, offset: offset, today: today, pick: selected)
                .opacity(goesBack ? 0 : 1)
            if let leaving {
                let old = sheet(model, offset: leaving, today: today, pick: nil)
                ZStack(alignment: .top) {
                    if goesBack {
                        old
                        WaqarTurningSheet(lifts: false, shape: Self.sheetShape, done: { finish(shown) }) {
                            sheet(model, offset: offset, today: today, pick: selected)
                        }
                    } else {
                        WaqarTurningSheet(lifts: true, shape: Self.sheetShape, done: { finish(shown) }) { old }
                    }
                }
                .id(offset)
                .transition(.identity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
            .contentShape(Rectangle())
            .simultaneousGesture(
                // The same distances as the day's leaf, so the page still scrolls.
                DragGesture(minimumDistance: 24, coordinateSpace: .global)
                    .onEnded { value in
                        let dx = value.translation.width * (WaqarWords.isRightToLeft ? 1 : -1), dy = value.translation.height
                        guard abs(dx) > 40, abs(dx) > abs(dy) * 1.5 else { return }
                        move(dx > 0 ? 1 : -1)
                    })
    }

    // MARK: - Header and wire

    private func header(_ model: WaqarHijriCalendar, today: WaqarHijriCalendar.Day) -> some View {
        let month = model.month(containing: .now, offset: offset)
        let isAway = offset != 0 || (selected ?? today) != today
        return HStack(spacing: 8) {
            arrow("chevron.backward", label: tr("الشهر السابق")) { move(-1) }
            VStack(spacing: 2) {
                Text(month.days.first.map { tr("{} {} هـ", model.monthName($0), WaqarArabic.digits(month.year)) } ?? "")
                    .font(.title3.weight(.bold))
                    .accessibilityIdentifier("calendar.month")
                if isAway {
                    Button { show(0, nil) } label: {
                        Text(tr("عودة لليوم"))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color(hex: 0xF3D999))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 3)
                            .background(P.onHero.opacity(0.16), in: Capsule())
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("calendar.today")
                } else {
                    Text(model.gregorianMonths(month))
                        .font(.caption)
                        .opacity(0.86)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 54)
            arrow("chevron.forward", label: tr("الشهر التالي")) { move(1) }
        }
        .foregroundStyle(P.onHero)
        .padding(.horizontal, 12)
        .padding(.top, 14)
        .padding(.bottom, 22)
        .background(
            LinearGradient(colors: [P.heroTop, P.heroBottom], startPoint: .top, endPoint: .bottom),
            in: UnevenRoundedRectangle(topLeadingRadius: WaqarLook.corner(22), bottomLeadingRadius: WaqarLook.corner(6), bottomTrailingRadius: WaqarLook.corner(6),
                                       topTrailingRadius: WaqarLook.corner(22), style: .continuous))
        .overlay(alignment: .bottom) { wire }
        .shadow(color: Color(hex: 0x173B32).opacity(0.25), radius: 6, y: 3)
        .zIndex(2)
    }

    private var wire: some View {
        HStack(spacing: 0) {
            ForEach(0..<14, id: \.self) { index in
                if index > 0 { Spacer(minLength: 0) }
                Capsule()
                    .fill(LinearGradient(colors: [Color(hex: 0x7F796C), Color(hex: 0xF6F1E6), Color(hex: 0x8A8375)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: 7, height: 24)
                    .shadow(color: .black.opacity(0.22), radius: 1, y: 1)
            }
        }
        .padding(.horizontal, 16)
        .offset(y: 11)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func arrow(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(P.onHero.opacity(0.14), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// The sheets still under this one.
    private var thickness: some View {
        let edge = UnevenRoundedRectangle(bottomLeadingRadius: WaqarLook.corner(18), bottomTrailingRadius: WaqarLook.corner(18), style: .continuous)
        return ZStack(alignment: .bottom) {
            edge.fill(Color(hex: 0xE9E0CB)).frame(height: 40).padding(.horizontal, 12)
                .shadow(color: Self.warmShade.opacity(0.12), radius: 8, y: 6)
            edge.fill(Color(hex: 0xF1EADA)).frame(height: 40).padding(.horizontal, 6).padding(.bottom, 5)
        }
        .accessibilityHidden(true)
    }

    // MARK: - One month

    /// Cream paper in every look (D31). Under the month is the chosen day: today, or the 1st of another month.
    private func sheet(_ model: WaqarHijriCalendar, offset: Int, today: WaqarHijriCalendar.Day, pick: WaqarHijriCalendar.Day?) -> some View {
        let month = model.month(containing: .now, offset: offset)
        let day = pick ?? (offset == 0 ? today : month.days.first ?? today)
        return VStack(spacing: 0) {
            grid(model, month, today: today, pick: day)
            Rectangle().fill(Self.rule).frame(height: 1).padding(.top, 8).padding(.bottom, 12)
            dayInfo(model, day, today: today)
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 12)
        .padding(.top, 24)
        .padding(.bottom, 44)
        .frame(maxWidth: .infinity)
        .background(Self.paper, in: Self.sheetShape)
        .overlay(alignment: .bottomTrailing) {
            WaqarFoldedCorner()
                .frame(width: 48, height: 48)
                .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: WaqarLook.corner(20), style: .continuous))
                .contentShape(Rectangle())
                .onTapGesture { move(1) }
                // The arrow above says the same, so the corner is silent.
                .accessibilityHidden(true)
        }
        .shadow(color: Self.warmShade.opacity(0.10), radius: 8, y: 4)
        .environment(\.colorScheme, .light)
        .brightness(scheme == .dark ? -0.08 : 0)
    }

    private func grid(_ model: WaqarHijriCalendar, _ month: WaqarHijriCalendar.Month, today: WaqarHijriCalendar.Day,
                      pick: WaqarHijriCalendar.Day) -> some View {
        // Plain rows, not a lazy grid: a turning sheet is drawn whole from its first frame.
        let cells: [WaqarHijriCalendar.Day?] = Array(repeating: nil, count: month.leadingBlanks) + month.days
        let weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
        return VStack(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(Array(model.weekdayLetters.enumerated()), id: \.offset) { _, letter in
                    Text(letter).font(.caption2).foregroundStyle(P.muted).frame(maxWidth: .infinity)
                }
            }
            ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                HStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { index in
                        if index < week.count, let day = week[index] {
                            dayCell(model, day, isToday: day == today, isPicked: day == pick && day != today)
                        } else {
                            Color.clear.frame(maxWidth: .infinity).frame(height: 50)
                        }
                    }
                }
            }
        }
    }

    private func dayCell(_ model: WaqarHijriCalendar, _ day: WaqarHijriCalendar.Day, isToday: Bool, isPicked: Bool) -> some View {
        Button { selected = day } label: {
            VStack(spacing: 1) {
                Text(WaqarArabic.digits(day.day)).font(.subheadline.weight(.bold))
                Text(WaqarArabic.digits(day.gregorianDay)).font(.system(size: WaqarLook.text(10, .calendar)))
                    .foregroundStyle(isToday ? P.onAccent.opacity(0.85) : P.muted)
                Circle()
                    .fill(isToday ? Color(hex: 0xE3C995) : P.gold)
                    .frame(width: 5, height: 5)
                    .opacity(day.occasion == nil ? 0 : 1)
            }
            .foregroundStyle(isToday ? P.onAccent : P.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(isToday ? P.accent : (day.isWhiteDay ? P.goldSoft : Color.clear),
                        in: RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous)
                .strokeBorder(P.accent, lineWidth: isPicked ? 2 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.fullText(day))
        .accessibilityValue([day.occasion, day.isWhiteDay ? tr("من الأيام البيض") : nil, isToday ? tr("اليوم") : nil]
            .compactMap { $0 }.joined(separator: tr("، ")))
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private func dayInfo(_ model: WaqarHijriCalendar, _ day: WaqarHijriCalendar.Day, today: WaqarHijriCalendar.Day) -> some View {
        let away = model.calendar.dateComponents([.day], from: today.date, to: day.date).day ?? 0
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.fullText(day)).font(.callout.weight(.bold))
                Text(model.gregorianText(day.date)).font(.footnote).foregroundStyle(P.muted)
                if let note = day.occasion ?? (day.isWhiteDay ? tr("من الأيام البيض") : nil) {
                    Text(note).font(.footnote.weight(.bold)).foregroundStyle(P.goldInk)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(away >= 0 ? WaqarHijriCalendar.distance(away) : tr("قبل {}", WaqarArabic.days(-away)))
                .font(.footnote.weight(.bold))
                .foregroundStyle(P.goldInk)
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(P.goldSoft, in: Capsule())
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Occasions

    /// The occasions ahead as small sheets of their own; a tap opens the month of one.
    private func upcoming(_ model: WaqarHijriCalendar, today: WaqarHijriCalendar.Day,
                          open: @escaping (WaqarHijriCalendar.Day) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("المناسبات القادمة")).font(.headline).padding(.horizontal, 18)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("calendar.upcoming")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(model.upcomingOccasions(from: .now).enumerated()), id: \.offset) { _, item in
                        Button { open(item.day) } label: { occasionCard(model, item.day, away: item.daysAway) }
                            .buttonStyle(.plain)
                            .accessibilityLabel([item.day.occasion ?? "", model.fullText(item.day), model.gregorianText(item.day.date),
                                                 WaqarHijriCalendar.distance(item.daysAway)].joined(separator: tr("، ")))
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
            .scrollClipDisabled()
        }
    }

    private func occasionCard(_ model: WaqarHijriCalendar, _ day: WaqarHijriCalendar.Day, away: Int) -> some View {
        VStack(spacing: 0) {
            Text(model.monthName(day))
                .font(.footnote.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(P.onHero)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(LinearGradient(colors: [P.heroTop, P.heroBottom], startPoint: .top, endPoint: .bottom))
            Text(WaqarArabic.digits(day.day))
                .font(.system(size: WaqarLook.text(34, .calendar), weight: .bold))
                .padding(.top, 4)
            Text(shortOccasion(model, day))
                .font(.footnote.weight(.bold))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)
            Spacer(minLength: 2)
            Text(WaqarHijriCalendar.distance(away))
                .font(.footnote.weight(.bold))
                .multilineTextAlignment(.center)
                .foregroundStyle(P.goldInk)
                .padding(.horizontal, 6)
                .padding(.bottom, 11)
        }
        .foregroundStyle(P.ink)
        .frame(width: min(cardWidth, 190))
        .frame(maxHeight: .infinity)
        .background(Self.paper)
        .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
        .shadow(color: Self.warmShade.opacity(0.16), radius: 5, y: 3)
        .contentShape(Rectangle())
        .environment(\.colorScheme, .light)
    }

    /// The month stands above it, so «بداية شهر رمضان» is only «رمضان».
    private func shortOccasion(_ model: WaqarHijriCalendar, _ day: WaqarHijriCalendar.Day) -> String {
        // D243: only the app's own name, alone on its day, is shortened; the panel's is shown as written.
        let shown = WaqarPanelOccasions.current.on(day.month * 100 + day.day)
        guard shown.count == 1, shown[0].title == nil, shown[0].ownName != nil else { return day.occasion ?? "" }
        switch shown[0].id {
        case "ramadan_start": return model.monthName(day)
        case "hijri_new_year": return tr("رأس السنة")
        default: return day.occasion ?? ""
        }
    }
}

/// A sheet that lifts over the wire at its top, or comes down again, once, as soon as it appears.
private struct WaqarTurningSheet<Content: View>: View {
    let lifts: Bool
    let shape: UnevenRoundedRectangle
    let done: () -> Void
    let content: Content
    /// 0 lies flat, 1 stands on its edge.
    @State private var turned: Double

    init(lifts: Bool, shape: UnevenRoundedRectangle, done: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.lifts = lifts
        self.shape = shape
        self.done = done
        self.content = content()
        _turned = State(initialValue: lifts ? 0 : 1)
    }

    var body: some View {
        content
            .overlay(shape.fill(Color.black).opacity(0.22 * turned))
            .rotation3DEffect(.degrees(90 * turned), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.35)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.55)) { turned = lifts ? 1 : 0 } completion: { done() }
            }
    }
}

/// The corner folded up where the next page is, with a glimpse of the sheet under it. Drawn for a corner
/// at the left; a language read from left to right mirrors it.
private struct WaqarFoldedCorner: View {
    var body: some View {
        Canvas { context, size in
            let s = size.width
            let middle = CGPoint(x: s / 2, y: s / 2)
            let under = Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: s, y: s)); $0.addLine(to: CGPoint(x: 0, y: s)); $0.closeSubpath() }
            context.fill(under, with: .linearGradient(
                Gradient(stops: [.init(color: Color(hex: 0xA8966F), location: 0), .init(color: Color(hex: 0xE4D9C1), location: 0.22),
                                 .init(color: Color(hex: 0xEFE7D5), location: 1)]),
                startPoint: middle, endPoint: CGPoint(x: 0, y: s)))
            let fold = Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: s, y: 0)); $0.addLine(to: CGPoint(x: s, y: s)); $0.closeSubpath() }
            context.fill(fold, with: .linearGradient(
                Gradient(stops: [.init(color: Color(hex: 0xE2D5B8), location: 0), .init(color: Color(hex: 0xFFFEFA), location: 0.55),
                                 .init(color: Color(hex: 0xF3EBDA), location: 1)]),
                startPoint: middle, endPoint: CGPoint(x: s, y: 0)))
            let edge = Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: s, y: 0)); $0.addLine(to: CGPoint(x: s, y: s)) }
            context.stroke(edge, with: .color(Color(hex: 0x3C280A).opacity(0.10)), lineWidth: 1)
        }
        .scaleEffect(x: WaqarWords.isRightToLeft ? 1 : -1, y: 1)
        // The drawing is turned by hand above, never a second time by the screen's direction.
        .environment(\.layoutDirection, .leftToRight)
    }
}
