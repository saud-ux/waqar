import SwiftUI
import WaqarPresentationCore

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
        var occasion: String? { WaqarHijriCalendar.occasions[month * 100 + day] }
    }

    struct Month: Equatable {
        let year: Int
        let month: Int
        let days: [Day]
        /// Empty cells before the 1st in a week that starts on Sunday (0…6).
        let leadingBlanks: Int
    }

    /// Fixed Hijri dates only (month × 100 + day); nothing that depends on a sighting is invented.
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
    /// The saved correction, clamped; 0 means «حسب تقويم أم القرى».
    static var savedOffset: Int {
        min(max(UserDefaults.standard.integer(forKey: offsetKey), offsetRange.lowerBound), offsetRange.upperBound)
    }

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

    func monthName(_ day: Day) -> String { format(shifted(day.date), "MMMM", hijri: true) }
    func weekdayName(_ date: Date) -> String { format(date, "EEEE", hijri: false) }
    func gregorianText(_ date: Date) -> String { format(date, "d MMMM y", hijri: false) + " م" }
    /// «نوفمبر ٢٠٢٦» for the leaf's Gregorian box.
    func gregorianMonthYear(_ day: Day) -> String { format(day.date, "MMMM y", hijri: false) }
    func gregorianMonths(_ month: Month) -> String {
        guard let first = month.days.first?.date, let last = month.days.last?.date else { return "" }
        let a = format(first, "MMMM", hijri: false), b = format(last, "MMMM", hijri: false)
        return (a == b ? a : "\(a) – \(b)") + " " + format(last, "y", hijri: false) + " م"
    }
    func fullText(_ day: Day) -> String {
        "\(weekdayName(day.date)) \(WaqarArabic.digits(day.day)) \(monthName(day)) \(WaqarArabic.digits(day.year)) هـ"
    }
    /// One-letter weekday headers, Sunday first.
    var weekdayLetters: [String] {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        return formatter.veryShortStandaloneWeekdaySymbols ?? ["ح", "ن", "ث", "ر", "خ", "ج", "س"]
    }

    private func format(_ date: Date, _ pattern: String, hijri: Bool) -> String {
        let formatter = DateFormatter()
        formatter.calendar = hijri ? calendar : gregorian
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

    /// «اليوم», «غدًا», «بعد يومين», «بعد ٥ أيام», «بعد ٩٧ يومًا».
    static func distance(_ days: Int) -> String {
        switch days {
        case 0: return "اليوم"
        case 1: return "غدًا"
        case 2: return "بعد يومين"
        case 3...10: return "بعد \(WaqarArabic.digits(days)) أيام"
        default: return "بعد \(WaqarArabic.digits(days)) يومًا"
        }
    }
}

/// The calendar screen opened from «المزيد».
struct WaqarHijriCalendarView: View {
    @EnvironmentObject private var session: WaqarSession
    @State private var offset = 0
    @State private var selected: WaqarHijriCalendar.Day?
    @AppStorage(WaqarHijriCalendar.offsetKey) private var hijriOffset = 0
    private typealias P = WaqarHorizonPalette

    var body: some View {
        let model = WaqarHijriCalendar(timeZone: session.currentTimeZone, dayOffset: hijriOffset)
        let today = model.day(.now)
        let month = model.month(containing: .now, offset: offset)
        let pick = selected ?? today
        ScrollView {
            VStack(spacing: 14) {
                monthHeader(model, month)
                grid(model, month, today: today)
                dayInfo(model, pick, today: today)
                upcoming(model)
                adjustment
                Text("وفق تقويم أم القرى. قد تختلف بداية الشهر بيوم عن إعلان رؤية الهلال، خصوصًا رمضان والعيدين.")
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
            }
            .foregroundStyle(P.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle("التقويم الهجري")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.easeOut(duration: 0.25), value: offset)
    }

    /// D29: one correction for every Hijri date in the app, for when the announced sighting differs.
    private var adjustment: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ضبط التاريخ الهجري").font(.headline).accessibilityAddTraits(.isHeader)
            Picker("ضبط التاريخ الهجري", selection: Binding(
                get: { min(max(hijriOffset, -1), 1) },
                set: { value in withAnimation(.easeOut(duration: 0.25)) { hijriOffset = value; selected = nil } })) {
                Text("يوم قبل").tag(-1)
                Text("أم القرى").tag(0)
                Text("يوم بعد").tag(1)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("calendar.offset")
            Text(hijriOffset == 0
                 ? "إذا أُعلنت رؤية الهلال بخلاف تقويم أم القرى، عدّل التاريخ هنا. يُطبَّق على كل التطبيق."
                 : "التاريخ معدّل \(hijriOffset > 0 ? "بيوم بعد" : "بيوم قبل") تقويم أم القرى في كل التطبيق. أرجعه إلى «أم القرى» بعد نهاية الشهر إن لزم.")
                .font(.caption)
                .foregroundStyle(P.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .waqarHorizonCard(radius: 22)
    }

    private func monthHeader(_ model: WaqarHijriCalendar, _ month: WaqarHijriCalendar.Month) -> some View {
        HStack {
            arrow("chevron.right", label: "الشهر السابق") { offset -= 1; selected = nil }
            Spacer(minLength: 8)
            VStack(spacing: 2) {
                Text(month.days.first.map { "\(model.monthName($0)) \(WaqarArabic.digits(month.year)) هـ" } ?? "")
                    .font(.title3.weight(.bold))
                    .accessibilityIdentifier("calendar.month")
                Text(model.gregorianMonths(month))
                    .font(.caption)
                    .foregroundStyle(P.muted)
            }
            Spacer(minLength: 8)
            arrow("chevron.left", label: "الشهر التالي") { offset += 1; selected = nil }
        }
    }

    private func arrow(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(P.accent)
                .frame(width: 44, height: 44)
                .background(P.card, in: Circle())
                .overlay(Circle().stroke(P.track))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func grid(_ model: WaqarHijriCalendar, _ month: WaqarHijriCalendar.Month, today: WaqarHijriCalendar.Day) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        return VStack(spacing: 6) {
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(model.weekdayLetters.enumerated()), id: \.offset) { _, letter in
                    Text(letter).font(.caption2).foregroundStyle(P.muted)
                }
                ForEach(0..<month.leadingBlanks, id: \.self) { _ in Color.clear.frame(height: 50) }
                ForEach(month.days) { day in dayCell(model, day, isToday: day == today) }
            }
            HStack(spacing: 14) {
                legend(P.accent, "اليوم")
                legend(P.gold, "مناسبة")
                legend(Color(hex: 0xF3EAD6), "الأيام البيض")
            }
            .font(.caption2)
            .foregroundStyle(P.muted)
            .accessibilityHidden(true)
        }
        .padding(10)
        .waqarHorizonCard(radius: 22)
    }

    private func dayCell(_ model: WaqarHijriCalendar, _ day: WaqarHijriCalendar.Day, isToday: Bool) -> some View {
        let isSelected = selected == day
        return Button { selected = isSelected ? nil : day } label: {
            VStack(spacing: 1) {
                Text(WaqarArabic.digits(day.day)).font(.subheadline.weight(.bold))
                Text(WaqarArabic.digits(day.gregorianDay)).font(.system(size: 10))
                    .foregroundStyle(isToday ? P.onAccent.opacity(0.85) : P.muted)
                Circle()
                    .fill(isToday ? Color(hex: 0xE3C995) : P.gold)
                    .frame(width: 5, height: 5)
                    .opacity(day.occasion == nil ? 0 : 1)
            }
            .foregroundStyle(isToday ? P.onAccent : P.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(isToday ? P.accent : (day.isWhiteDay ? Color(hex: 0xF3EAD6) : Color.clear),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(P.accent, lineWidth: isSelected ? 2 : 0))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.fullText(day))
        .accessibilityValue([day.occasion, day.isWhiteDay ? "من الأيام البيض" : nil, isToday ? "اليوم" : nil]
            .compactMap { $0 }.joined(separator: "، "))
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) { Circle().fill(color).frame(width: 9, height: 9); Text(text) }
    }

    private func dayInfo(_ model: WaqarHijriCalendar, _ day: WaqarHijriCalendar.Day, today: WaqarHijriCalendar.Day) -> some View {
        let away = model.calendar.dateComponents([.day], from: today.date, to: day.date).day ?? 0
        return VStack(alignment: .leading, spacing: 4) {
            Text(model.fullText(day)).font(.headline)
            Text(model.gregorianText(day.date)).font(.subheadline).foregroundStyle(P.muted)
            if let occasion = day.occasion {
                Label(occasion, systemImage: "sparkles").font(.subheadline.weight(.semibold)).foregroundStyle(P.gold)
            }
            if day.isWhiteDay {
                Text("من الأيام البيض").font(.subheadline).foregroundStyle(P.muted)
            }
            if away != 0 {
                Text(away > 0 ? WaqarHijriCalendar.distance(away) : "قبل \(WaqarArabic.digits(-away)) يومًا")
                    .font(.footnote).foregroundStyle(P.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .waqarHorizonCard(radius: 22)
        .accessibilityElement(children: .combine)
    }

    private func upcoming(_ model: WaqarHijriCalendar) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("المناسبات القادمة").font(.headline).padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("calendar.upcoming")
            VStack(spacing: 0) {
                ForEach(Array(model.upcomingOccasions(from: .now).enumerated()), id: \.offset) { index, item in
                    if index > 0 { Divider().padding(.leading, 16) }
                    HStack(spacing: 12) {
                        VStack(spacing: 0) {
                            Text(WaqarArabic.digits(item.day.day)).font(.title3.weight(.bold)).foregroundStyle(P.accent)
                            Text(model.monthName(item.day)).font(.caption2).foregroundStyle(P.muted)
                        }
                        .frame(width: 64)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.day.occasion ?? "").font(.subheadline.weight(.semibold))
                            Text("\(model.weekdayName(item.day.date)) · \(model.gregorianText(item.day.date))")
                                .font(.caption).foregroundStyle(P.muted)
                        }
                        Spacer(minLength: 6)
                        Text(WaqarHijriCalendar.distance(item.daysAway))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color(hex: 0x6E5530))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color(hex: 0xF3EAD6), in: Capsule())
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                }
            }
            .waqarHorizonCard(radius: 22)
        }
    }
}
