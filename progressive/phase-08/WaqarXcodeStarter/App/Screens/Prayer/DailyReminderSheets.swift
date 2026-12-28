import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

// MARK: - الورد اليومي

/// D204 (owner, 2026-12-07): the «الورد اليومي» settings sheet, design «المسطرة»
/// (prototype: claude.ai/artifact/EQAV5Cbt8CRDtUgtZuo1Jh). A sky strip over the whole day on a
/// prayer-time scale (midnight, each prayer, midnight again, evenly spaced) with the sun or the moon
/// over the chosen time; the time, large, and how it sits among the prayers («بعد الشروق بساعة»);
/// a ruler of beads, one every five minutes and a gold one every hour; quick choices taken from the
/// day's prayers; the switch; and «حفظ التذكير».
struct WirdReminderSheet: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Minutes after midnight, in steps of five.
    @State private var clock = 8 * 60
    @State private var centered: Int?
    @State private var loaded = false

    private var zone: TimeZone { session.currentTimeZone }
    private var isOn: Bool { session.enabledNoticeKinds.contains(.dailyQuran) }
    private var marks: WirdDayMarks? { WirdDayMarks(days: session.days, zone: zone) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ReminderSheetHeader(title: tr("الورد اليومي"), subtitle: tr("تذكير كل يوم بقراءة وردك"))
                VStack(spacing: 14) {
                    WirdSkyStrip(clock: clock, marks: marks)
                    ReminderBigFigure(lead: marks?.relation(clock) ?? tr("التذكير الساعة"),
                                      figure: WirdDayMarks.clockText(clock),
                                      unit: WirdDayMarks.half(clock),
                                      value: clock, reduceMotion: reduceMotion)
                    BeadRuler(value: $clock, centered: $centered, maximum: 1435, step: 5, majorEvery: 60,
                              label: { v in
                                  if v % 60 == 0 { return WirdDayMarks.hourText(v / 60) }
                                  return v % 30 == 0 ? WirdDayMarks.clockText(v) : nil
                              },
                              accessibilityName: tr("وقت التذكير"),
                              accessibilityText: { WirdDayMarks.clockText($0) + " " + WirdDayMarks.half($0) },
                              reduceMotion: reduceMotion)
                        .padding(.horizontal, -18)
                    if let marks {
                        ReminderQuickChoices(options: marks.presets, selected: clock) { value in
                            withAnimation(reduceMotion ? nil : .snappy) { centered = value }
                        }
                    }
                }
                .opacity(isOn ? 1 : 0.35)
                .allowsHitTesting(isOn)
                ReminderSwitchRow(title: tr("التذكير القادم"),
                                  detail: tr("{} الساعة {}", ReminderWords.day(reminder, zone: zone), timeText),
                                  isOn: isOn, toggle: toggle)
                ReminderSaveButton(isOn: isOn, time: timeText, id: "notice.time.dailyQuran", action: save)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(WaqarPalette.cream)
        .foregroundStyle(WaqarPalette.ink)
        .environment(\.layoutDirection, .waqar)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            let options = session.reminderOptions.shown   // D243: the panel's time until the person picks one
            let saved = (options.dailyQuranHour ?? 8) * 60 + (options.dailyQuranMinute ?? 0)
            // An older time picked to the minute moves to the nearest bead.
            clock = min(1435, Int((Double(saved) / 5).rounded()) * 5)
            centered = clock
        }
        .accessibilityIdentifier("notice.wirdSheet")
    }

    private var timeText: String { WaqarDates.time(reminder, timeZone: zone) }

    /// The next time the clock comes round, today or tomorrow.
    private var reminder: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let now = Date()
        let today = calendar.date(bySettingHour: clock / 60, minute: clock % 60, second: 0, of: now) ?? now
        return today > now ? today : (calendar.date(byAdding: .day, value: 1, to: today) ?? today)
    }

    /// The wird sends nothing without a time, so turning it on also saves the one shown.
    private func toggle() {
        if !isOn { store() }
        session.toggleNotice(.dailyQuran)
    }

    private func store() {
        var options = session.reminderOptions
        options.dailyQuranHour = clock / 60
        options.dailyQuranMinute = clock % 60
        if options != session.reminderOptions { session.setReminderOptions(options) }
    }

    private func save() {
        store()
        dismiss()
    }
}

/// The day's prayers and sunrise as minutes after local midnight, from the same computed days the
/// notifications are planned from (today's, or the first one there is).
struct WirdDayMarks {
    let fajr, sunrise, dhuhr, asr, maghrib, isha: Int

    init?(days: [WaqarPrayerDay], zone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = days.first { $0.times[.fajr].map { calendar.isDateInToday($0) } ?? false } ?? days.first
        guard let day, let sunriseDate = day.sunrise else { return nil }
        func minute(_ date: Date?) -> Int? {
            guard let date else { return nil }
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
        guard let f = minute(day.times[.fajr]), let s = minute(sunriseDate), let d = minute(day.times[.dhuhr]),
              let a = minute(day.times[.asr]), let m = minute(day.times[.maghrib]), let i = minute(day.times[.isha]),
              0 < f, f < s, s < d, d < a, a < m, m < i, i < 1440 else { return nil }
        fajr = f; sunrise = s; dhuhr = d; asr = a; maghrib = m; isha = i
    }

    struct Event: Hashable {
        /// The name on the strip, and the one used in a sentence.
        let name: String
        let minute: Int
        let spoken: String
    }

    var events: [Event] {
        [Event(name: tr("الفجر"), minute: fajr, spoken: tr("أذان {}", tr("الفجر"))),
         Event(name: tr("الشروق"), minute: sunrise, spoken: tr("الشروق")),
         Event(name: tr("الظهر"), minute: dhuhr, spoken: tr("أذان {}", tr("الظهر"))),
         Event(name: tr("العصر"), minute: asr, spoken: tr("أذان {}", tr("العصر"))),
         Event(name: tr("المغرب"), minute: maghrib, spoken: tr("أذان {}", tr("المغرب"))),
         Event(name: tr("العشاء"), minute: isha, spoken: tr("أذان {}", tr("العشاء")))]
    }

    /// Midnight, each prayer and sunrise, midnight again.
    var anchors: [Int] { [0, fajr, sunrise, dhuhr, asr, maghrib, isha, 1440] }

    /// 0 at the first midnight, 1 at the next, each gap between anchors the same width.
    func position(_ t: Int) -> Double {
        let a = anchors
        for i in 0..<(a.count - 1) where t <= a[i + 1] {
            let f = Double(t - a[i]) / Double(max(1, a[i + 1] - a[i]))
            return (Double(i) + f) / Double(a.count - 1)
        }
        return 1
    }

    private static func round5(_ m: Int) -> Int { min(1435, Int((Double(m) / 5).rounded()) * 5) }

    var presets: [ReminderChoice] {
        [ReminderChoice(label: tr("بعد الفجر"), value: Self.round5(fajr + 30)),
         ReminderChoice(label: tr("الضحى"), value: Self.round5(sunrise + (dhuhr - sunrise) / 2)),
         ReminderChoice(label: tr("بعد العصر"), value: Self.round5(asr + 30)),
         ReminderChoice(label: tr("بعد العشاء"), value: Self.round5(isha + 30))]
    }

    /// «مع أذان الظهر»، «بعد الشروق بساعة و25 دقيقة»، «قبل أذان المغرب بـ 20 دقيقة»، «قبل أذان الفجر بـ 3 ساعات».
    func relation(_ t: Int) -> String {
        if let same = events.first(where: { $0.minute == t }) { return tr("مع {}", same.spoken) }
        guard let last = events.last(where: { $0.minute < t }) else {
            return tr("قبل أذان الفجر {}", ReminderWords.by(fajr - t))
        }
        if let next = events.first(where: { $0.minute > t }), next.minute - t < t - last.minute, next.minute - t <= 60 {
            return tr("قبل {} {}", next.spoken, ReminderWords.by(next.minute - t))
        }
        return tr("بعد {} {}", last.spoken, ReminderWords.by(t - last.minute))
    }

    /// The day lit: between sunrise and maghrib.
    func isDay(_ t: Int) -> Bool { t >= sunrise && t <= maghrib }

    /// 1 in full night, 0 in full day, between around dawn and dusk.
    func nightness(_ t: Int) -> Double {
        if t < fajr || t > isha { return 1 }
        if t < sunrise { return Double(sunrise - t) / Double(sunrise - fajr) }
        if t > maghrib { return Double(t - maghrib) / Double(isha - maghrib) }
        return 0
    }

    private static let night: [UInt32] = [0x0C142C, 0x1E244A, 0x34325C, 0x4E4268]

    /// The sky at `t`, from key colours through the day.
    func skyStops(_ t: Int) -> [Gradient.Stop] {
        let keys: [(Int, [UInt32])] = [
            (0, Self.night),
            (fajr - 30, [0x0E1836, 0x2C3060, 0x6E5C82, 0xAA828C]),
            (sunrise, [0x264A78, 0x6080AA, 0xDEA08C, 0xFAD6A8]),
            (min(sunrise + 120, dhuhr), [0x2A6896, 0x5B9AC3, 0xA6CDE1, 0xE2EEF1]),
            (asr, [0x2E608C, 0x7098B2, 0xE2C086, 0xF8DEA4]),
            (maghrib - 10, [0x2A2A4E, 0x7A4A64, 0xD7775A, 0xF2B36E]),
            (min(maghrib + 40, isha), [0x14303A, 0x3C6470, 0x96786E, 0xC8A082]),
            (min(isha + 30, 1439), Self.night),
            (1440, Self.night),
        ]
        for i in 0..<(keys.count - 1) where t >= keys[i].0 && t <= keys[i + 1].0 {
            let span = max(1, keys[i + 1].0 - keys[i].0)
            return ReminderSky.stops(keys[i].1, keys[i + 1].1, Double(t - keys[i].0) / Double(span))
        }
        return ReminderSky.stops(Self.night, Self.night, 0)
    }

    // MARK: Clock words

    static func clockText(_ t: Int) -> String {
        let hour = (t / 60) % 12 == 0 ? 12 : (t / 60) % 12
        return String(format: "%d:%02d", hour, t % 60)
    }

    static func half(_ t: Int) -> String { WaqarArabic.half(hour: t % 1440 / 60) }

    static func hourText(_ hour: Int) -> String {
        let h = hour % 12 == 0 ? 12 : hour % 12
        return "\(h) " + WaqarArabic.half(hour: hour % 24)
    }
}

/// Midnight on the right, midnight again on the left, the prayers between them evenly spaced on
/// the horizon; the sun rides an arc over the chosen time by day, the moon by night.
private struct WirdSkyStrip: View {
    let clock: Int
    let marks: WirdDayMarks?

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let railY = h - 39
            ZStack(alignment: .topLeading) {
                if let marks {
                    let x = Self.x(marks.position(clock), w)
                    let day = marks.isDay(clock)
                    let arc = sin(Double.pi * Double(clock - marks.sunrise) / Double(marks.maghrib - marks.sunrise))
                    let lift = CGFloat(day ? 6 + arc * 36 : 30)
                    LinearGradient(stops: marks.skyStops(clock), startPoint: .top, endPoint: .bottom)
                    ReminderSky.stars().opacity(min(1, marks.nightness(clock)))
                    Group {
                        if day {
                            ZStack {
                                ReminderSky.sun().scaleEffect(0.92)
                                Circle().fill(Color(hex: 0xFFF1CF)).frame(width: 22, height: 22)
                                    .shadow(color: Color(hex: 0xFFECBE).opacity(0.9), radius: 7)
                            }
                        } else {
                            ReminderSky.moon()
                        }
                    }
                    .position(x: x, y: h - 38 - lift)
                    ReminderSky.land(w: w, h: h)
                    Capsule().fill(ReminderSky.cream.opacity(0.35))
                        .frame(width: w * 0.92, height: 2)
                        .position(x: w / 2, y: railY)
                    ForEach(marks.events.filter { $0.minute != marks.sunrise }, id: \.minute) { event in
                        let ex = Self.x(marks.position(event.minute), w)
                        let now = abs(event.minute - clock) <= 30
                        Circle()
                            .strokeBorder(now ? AdhkarSheetColors.pin : ReminderSky.cream.opacity(0.9), lineWidth: 2)
                            .background(Circle().fill(now ? AdhkarSheetColors.pin : .clear))
                            .frame(width: 10, height: 10)
                            .position(x: ex, y: railY)
                        Text(event.name)
                            .font(.system(size: WaqarLook.text(10.5, .settings), weight: now ? .bold : .regular))
                            .foregroundStyle(ReminderSky.cream.opacity(now ? 1 : 0.8))
                            .fixedSize()
                            .position(x: ex, y: h - 13)
                    }
                    ReminderSky.chip(WirdDayMarks.clockText(clock))
                        .position(x: min(w * 0.86, max(w * 0.14, x)), y: h - min(94, 38 + lift + 16) - 10)
                } else {
                    LinearGradient(stops: ReminderSky.stops([0x2E608C, 0x7098B2, 0xE2C086, 0xF8DEA4],
                                                            [0x2E608C, 0x7098B2, 0xE2C086, 0xF8DEA4], 0),
                                   startPoint: .top, endPoint: .bottom)
                    ReminderSky.land(w: w, h: h)
                    ReminderSky.chip(WirdDayMarks.clockText(clock) + " " + WirdDayMarks.half(clock))
                        .position(x: w / 2, y: h / 2 - 12)
                }
            }
            .animation(.snappy(duration: 0.25), value: clock)
        }
        .frame(height: 124)
        .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(24), style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(marks?.relation(clock) ?? tr("اختر مدينتك لتظهر المواقيت"))
    }

    /// The prototype counts from where reading begins: 5% for the first midnight, 95% for the next.
    private static func x(_ position: Double, _ width: CGFloat) -> CGFloat {
        width * ReminderSky.side(1 - (0.05 + position * 0.9))
    }
}

// MARK: - الثلث الأخير

/// D204 (owner, 2026-12-07): the «الثلث الأخير من الليل» settings sheet, design «المسطرة»
/// (prototype: claude.ai/artifact/Bsv3yFWJoa97YdGY3zKkDc). The night from maghrib (right) to fajr
/// (left) in three, the last lit, under a crescent and stars, with the reminder's pin in it; the
/// minutes after the last third begins, large; the bead ruler from 0 to 120; quick choices; the
/// switch; and «حفظ التذكير». The third moves every night with the times, as the planner computes it.
struct LastThirdReminderSheet: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var minutes = 0
    @State private var centered: Int?
    @State private var loaded = false

    private static let quick = [0, 15, 30, 60, 90]
    private var zone: TimeZone { session.currentTimeZone }
    private var isOn: Bool { session.enabledNoticeKinds.contains(.lastThird) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ReminderSheetHeader(title: tr("الثلث الأخير من الليل"), subtitle: tr("تذكير كل ليلة بوقت القيام والدعاء"))
                VStack(spacing: 14) {
                    LastThirdSkyStrip(minutes: minutes, night: night, zone: zone)
                    ReminderBigFigure(lead: minutes == 0 ? tr("التذكير") : tr("بعد بداية الثلث الأخير بـ"),
                                      figure: minutes > 2 ? "\(minutes)" : nil,
                                      unit: minutes == 0 ? tr("مع بدايته") : ReminderWords.minutesUnit(minutes),
                                      value: minutes, reduceMotion: reduceMotion)
                    BeadRuler(value: $minutes, centered: $centered, maximum: 120,
                              label: { $0 % 10 == 0 ? "\($0)" : nil },
                              accessibilityName: tr("الدقائق بعد بداية الثلث الأخير"),
                              reduceMotion: reduceMotion)
                        .padding(.horizontal, -18)
                    ReminderQuickChoices(options: Self.quick.map { ReminderChoice(label: $0 == 0 ? tr("مع بدايته") : tr("{} د", $0), value: $0) },
                                         selected: minutes) { value in
                        withAnimation(reduceMotion ? nil : .snappy) { centered = value }
                    }
                }
                .opacity(isOn ? 1 : 0.35)
                .allowsHitTesting(isOn)
                ReminderSwitchRow(title: tr("يصلك التذكير"), detail: whenText, isOn: isOn) {
                    session.toggleNotice(.lastThird)
                }
                ReminderSaveButton(isOn: isOn, time: reminder.map { WaqarDates.time($0, timeZone: zone) },
                                   id: "notice.offset.lastThird", action: save)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(WaqarPalette.cream)
        .foregroundStyle(WaqarPalette.ink)
        .environment(\.layoutDirection, .waqar)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            minutes = min(120, max(0, session.reminderOptions.shown.lastThirdMinutesAfterStart ?? 0))   // D243
            centered = minutes
        }
        .accessibilityIdentifier("notice.lastThirdSheet")
    }

    /// The next night whose reminder is still ahead: maghrib, the next fajr and the third's start,
    /// worked out as the planner does (D: phase-07 `WaqarNight.lastThirdStart`).
    private var night: (maghrib: Date, fajr: Date, start: Date)? {
        let now = Date()
        for (day, following) in zip(session.days, session.days.dropFirst()) {
            guard let maghrib = day.times[.maghrib], let fajr = following.times[.fajr],
                  let start = WaqarNight.lastThirdStart(maghrib: maghrib, nextFajr: fajr) else { continue }
            if start.addingTimeInterval(TimeInterval(minutes * 60)) > now { return (maghrib, fajr, start) }
        }
        return nil
    }

    private var reminder: Date? { night.map { $0.start.addingTimeInterval(TimeInterval(minutes * 60)) } }

    private var whenText: String? {
        guard let night, let reminder else { return nil }
        return tr("{} الساعة {} · يبدأ الثلث {}", ReminderWords.day(reminder, zone: zone, tonight: true),
                  WaqarDates.time(reminder, timeZone: zone), WaqarDates.time(night.start, timeZone: zone))
    }

    private func save() {
        var options = session.reminderOptions
        if options.lastThirdMinutesAfterStart != minutes {
            options.lastThirdMinutesAfterStart = minutes
            session.setReminderOptions(options)
        }
        dismiss()
    }
}

/// Maghrib on the right, fajr on the left, the night in three with the last lit; the sky lightens a
/// little toward fajr as the pin moves on.
private struct LastThirdSkyStrip: View {
    let minutes: Int
    let night: (maghrib: Date, fajr: Date, start: Date)?
    let zone: TimeZone

    private var length: Double {
        guard let night else { return 660 }
        return max(1, night.fajr.timeIntervalSince(night.maghrib) / 60)
    }
    private var third: Double { length / 3 }
    /// 0 at the start of the last third, 1 at fajr.
    private var progress: Double { min(1, Double(minutes) / third) }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let railY = h - 39
            // From where reading begins: maghrib at 5%, the thirds' cuts at 35% and 65%, fajr at 95%.
            let x = { (fromStart: Double) -> CGFloat in w * ReminderSky.side(1 - fromStart) }
            let pinX = x(0.65 + 0.3 * progress)
            ZStack(alignment: .topLeading) {
                LinearGradient(stops: ReminderSky.stops([0x0A1028, 0x1A2046, 0x2C2C56, 0x423A62],
                                                        [0x101A3A, 0x2C3060, 0x6E5C82, 0xAA828C], progress * 0.8),
                               startPoint: .top, endPoint: .bottom)
                ReminderSky.stars(count: 40)
                LinearGradient(stops: [.init(color: Color(hex: 0xFFECBE).opacity(0), location: 0),
                                       .init(color: Color(hex: 0xFFECBE).opacity(0.10), location: 0.55),
                                       .init(color: Color(hex: 0xFFE2AA).opacity(0.22), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .overlay(alignment: WaqarWords.isRightToLeft ? .leading : .trailing) { Rectangle().fill(Color(hex: 0xFFECBE).opacity(0.12)).frame(width: 1) }
                    .overlay(alignment: WaqarWords.isRightToLeft ? .trailing : .leading) { Rectangle().fill(Color(hex: 0xFFECBE).opacity(0.35)).frame(width: 1) }
                    .frame(width: w * 0.3)
                    .offset(x: min(x(0.65), x(0.95)))
                ReminderSky.moon().position(x: x(0.12) + ReminderSky.inward * 11, y: 25)
                ReminderSky.land(w: w, h: h)
                ReminderSky.rail(from: x(0.95), to: x(0.05), litFrom: pinX, litTo: x(0.65), y: railY)
                ForEach([0.35, 0.65], id: \.self) { cut in
                    Capsule().fill(ReminderSky.cream.opacity(0.7)).frame(width: 2, height: 12).position(x: x(cut), y: railY)
                }
                ForEach(Array([tr("الأول"), tr("الثاني"), tr("الأخير")].enumerated()), id: \.offset) { index, name in
                    let at = 0.2 + 0.3 * Double(index)
                    let last = index == 2
                    Text(name)
                        .font(.system(size: WaqarLook.text(11, .settings), weight: last ? .bold : .regular))
                        .foregroundStyle(last ? Color(hex: 0xFFF1CF) : ReminderSky.cream.opacity(0.6))
                        .fixedSize()
                        .position(x: x(at), y: h - 54)
                }
                ReminderSky.ring.position(x: x(0.05), y: railY)
                ReminderSky.ring.position(x: x(0.95), y: railY)
                ReminderSky.endLabel(tr("المغرب"), clock(night?.maghrib))
                    .frame(width: w * 0.46, alignment: WaqarWords.isRightToLeft ? .trailing : .leading)
                    .position(x: x(0.27), y: h - 15)
                ReminderSky.endLabel(tr("الفجر"), clock(night?.fajr))
                    .frame(width: w * 0.46, alignment: WaqarWords.isRightToLeft ? .leading : .trailing)
                    .position(x: x(0.73), y: h - 15)
                ReminderSky.pin(at: pinX, railY: railY, width: w,
                                time: clock(night.map { $0.start.addingTimeInterval(TimeInterval(minutes * 60)) }))
                if let left = leftText {
                    Text(left)
                        .font(.caption)
                        .foregroundStyle(ReminderSky.cream.opacity(0.8))
                        .environment(\.layoutDirection, .waqar)
                        .padding(.top, 10).padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, alignment: WaqarWords.isRightToLeft ? .leading : .trailing)
                }
            }
            .animation(.snappy(duration: 0.2), value: minutes)
        }
        .frame(height: 124)
        .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(24), style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func clock(_ date: Date?) -> String { date.map { WaqarDates.time($0, timeZone: zone) } ?? "—" }

    /// «قبل الفجر بـ 3 ساعات و58 دقيقة».
    private var leftText: String? {
        guard night != nil else { return nil }
        return tr("قبل الفجر {}", ReminderWords.by(max(0, Int(third.rounded()) - minutes)))
    }

    private var accessibilityText: String {
        guard let night else { return tr("اختر مدينتك لتظهر المواقيت") }
        return tr("المغرب {}، يبدأ الثلث الأخير {}، الفجر {}", clock(night.maghrib), clock(night.start), clock(night.fajr))
            + (leftText.map { tr("، ") + $0 } ?? "")
    }
}
