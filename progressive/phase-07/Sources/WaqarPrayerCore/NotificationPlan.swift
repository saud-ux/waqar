import Foundation
import WaqarWords

public enum WaqarNoticeKind: String, CaseIterable, Codable, Hashable, Sendable {
    case adhan, beforePrayer = "before_prayer", iqama, afterPrayer = "after_prayer"
    case morningAdhkar = "morning_adhkar", eveningAdhkar = "evening_adhkar"
    case dailyQuran = "daily_quran", lastThird = "last_third", friday, iftar
}

public struct WaqarQuranResume: Sendable {
    public let surah: String
    public let page: Int
    public init(surah: String, page: Int) { self.surah = surah; self.page = page }
}

public struct WaqarReminderPreferences: Sendable {
    /// Explicit opt-in per category. OS-level notification permission is checked separately.
    public var enabledKinds: Set<WaqarNoticeKind> = []
    public var preAdhanMinutes: Int = 10
    /// Each prayer's own time before its adhan (owner, 2026-12-06, D188): set per prayer, so one can
    /// change without moving the others. A prayer that is not in it follows `preAdhanMinutes`.
    public var preAdhanMinutesByPrayer: [WaqarPrayer: Int] = [:]
    /// Minutes before `prayer`'s adhan that its «قبل الصلاة» reminder comes.
    public func minutesBefore(_ prayer: WaqarPrayer?) -> Int {
        prayer.flatMap { preAdhanMinutesByPrayer[$0] } ?? preAdhanMinutes
    }
    public var afterAdhanMinutes: Int = 10
    /// Manual offset after adhan, NOT an official mosque iqama time.
    public var iqamaOffsetsMinutes: [WaqarPrayer: Int] = [:]
    /// Per-prayer user-entered iqama rule (offset or fixed local time). Takes precedence over
    /// `iqamaOffsetsMinutes` for the same prayer.
    public var iqamaRules: [WaqarPrayer: WaqarIqamaRule] = [:]
    public var morningAdhkarMinutesAfterFajr: Int = 15
    public var eveningAdhkarMinutesAfterAsr: Int = 15
    /// Minutes after the last third of the night begins that its reminder comes (owner, 2026-12-07, D191).
    public var lastThirdMinutesAfterStart: Int = 0
    public var dailyQuranHour: Int? = nil
    public var dailyQuranMinute: Int? = nil
    public var fridayHour: Int? = nil
    public var fridayMinute: Int? = nil
    /// Only externally VERIFIED local Ramadan/fasting dates, never guessed.
    public var iftarEligibleLocalDays: Set<String> = []
    public var quranResume: WaqarQuranResume? = nil
    /// When false, the adhan and iftar bodies use the approved no-city wording (D5) even if the city
    /// is known. The app turns it off (owner decision D32).
    public var includeCityName: Bool = true
    /// D243: the control panel's texts by kind; a kind not in it keeps the app's own.
    public var panelTexts: [WaqarNoticeKind: WaqarReminderText] = [:]
    public init() {}
}

public struct WaqarPlannedNotice: Equatable, Sendable {
    public let id: String
    public let kind: WaqarNoticeKind
    public let date: Date
    public let title: String
    public let body: String
    public let prayer: WaqarPrayer?
}

public struct WaqarNoticePlanner: Sendable {
    public static let ownedPrefix = "waqar.phase07."
    public static let maximumPending = 48 // Conservatively below Apple's pending-notification limit.
    public init() {}

    public func plan(days: [WaqarPrayerDay], preferences: WaqarReminderPreferences,
                     notificationsAuthorized: Bool, now: Date) -> [WaqarPlannedNotice] {
        guard notificationsAuthorized else { return [] }
        let days = days.sorted { $0.localDay < $1.localDay }
        guard !days.isEmpty else { return [] }
        var notices: [WaqarPlannedNotice] = []
        func push(_ kind: WaqarNoticeKind, day: WaqarPrayerDay, when: Date?, prayer: WaqarPrayer? = nil) {
            guard preferences.enabledKinds.contains(kind), let date = when, date > now else { return }
            let rendered = Self.render(kind: kind, day: day, prayer: prayer, preferences: preferences)
            let suffix = prayer?.rawValue ?? "daily"
            let identifier = Self.ownedPrefix + "\(day.localDay).\(kind.rawValue).\(suffix)"
            notices.append(.init(id: identifier, kind: kind, date: date,
                                 title: rendered.title, body: rendered.body, prayer: prayer))
        }
        for day in days {
            for prayer in WaqarPrayer.allCases {
                guard let time = day.times[prayer] else { continue }
                push(.adhan, day: day, when: time, prayer: prayer)
                let before = preferences.minutesBefore(prayer)
                if (1...60).contains(before) {
                    push(.beforePrayer, day: day, when: time.addingTimeInterval(-Double(before) * 60), prayer: prayer)
                }
                if let rule = preferences.iqamaRules[prayer] ?? preferences.iqamaOffsetsMinutes[prayer].map(WaqarIqamaRule.minutesAfterAdhan),
                   let zone = TimeZone(identifier: day.timeZoneIdentifier) {
                    push(.iqama, day: day, when: rule.time(adhan: time, timeZone: zone), prayer: prayer)
                }
                if (1...90).contains(preferences.afterAdhanMinutes) {
                    push(.afterPrayer, day: day, when: time.addingTimeInterval(Double(preferences.afterAdhanMinutes) * 60), prayer: prayer)
                }
            }
            if let fajr = day.times[.fajr], (0...180).contains(preferences.morningAdhkarMinutesAfterFajr) {
                push(.morningAdhkar, day: day, when: fajr.addingTimeInterval(Double(preferences.morningAdhkarMinutesAfterFajr) * 60))
            }
            if let asr = day.times[.asr], (0...180).contains(preferences.eveningAdhkarMinutesAfterAsr) {
                push(.eveningAdhkar, day: day, when: asr.addingTimeInterval(Double(preferences.eveningAdhkarMinutesAfterAsr) * 60))
            }
            if let h = preferences.dailyQuranHour, let m = preferences.dailyQuranMinute {
                push(.dailyQuran, day: day, when: Self.localClock(day: day, hour: h, minute: m))
            }
            if day.isFriday, let h = preferences.fridayHour, let m = preferences.fridayMinute {
                push(.friday, day: day, when: Self.localClock(day: day, hour: h, minute: m))
            }
            if preferences.iftarEligibleLocalDays.contains(day.localDay) {
                push(.iftar, day: day, when: day.times[.maghrib])
            }
        }
        // Last third = Maghrib to next day's Fajr, never from Isha to sunrise.
        for i in 0..<(max(0, days.count - 1)) {
            let current = days[i], following = days[i + 1]
            guard current.timeZoneIdentifier == following.timeZoneIdentifier,
                  let sunset = current.times[.maghrib], let nextFajr = following.times[.fajr],
                  let start = WaqarNight.lastThirdStart(maghrib: sunset, nextFajr: nextFajr) else { continue }
            guard (0...120).contains(preferences.lastThirdMinutesAfterStart) else { continue }
            push(.lastThird, day: following, when: start.addingTimeInterval(Double(preferences.lastThirdMinutesAfterStart) * 60))
        }
        // Unique and chronologically earliest events win. No stale city events should coexist after replace.
        let ordered = notices.sorted { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
        var ids = Set<String>()
        return Array(ordered.filter { ids.insert($0.id).inserted }.prefix(Self.maximumPending))
    }

    private static func localClock(day: WaqarPrayerDay, hour: Int, minute: Int) -> Date? {
        guard (0...23).contains(hour), (0...59).contains(minute),
              let zone = TimeZone(identifier: day.timeZoneIdentifier), let reference = day.times[.dhuhr] else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let local = cal.dateComponents([.year, .month, .day], from: reference)
        return cal.date(from: DateComponents(timeZone: zone, year: local.year, month: local.month, day: local.day,
                                             hour: hour, minute: minute, second: 0))
    }

    private static func render(kind: WaqarNoticeKind, day: WaqarPrayerDay, prayer: WaqarPrayer?, preferences: WaqarReminderPreferences) -> (title: String, body: String) {
        // Dhuhr on Friday is the Jumu'ah prayer (owner, 2026-11-21, D110).
        let p = prayer == .dhuhr && day.isFriday ? tr("الجمعة") : (prayer?.title ?? "")
        let city = preferences.includeCityName ? day.cityName : nil
        // D243: the panel's text where it has the same places as the app's own; otherwise the app's own.
        let panel = preferences.panelTexts[kind]
        func head(_ key: String, _ arguments: String...) -> String { WaqarReminderText.say(panel?.title, key, arguments) }
        func text(_ key: String, _ arguments: String...) -> String { WaqarReminderText.say(panel?.body, key, arguments) }
        switch kind {
        case .adhan:
            return (head("حان وقت صلاة {}", p), city.map { text("دخل وقت الصلاة في {}. تقبّل الله طاعتك.", $0) } ?? text("دخل وقت صلاة {}. تقبّل الله طاعتك.", p))
        case .beforePrayer:
            return (head("اقترب وقت صلاة {}", p), text("تبقّى {} على الأذان.", duration(preferences.minutesBefore(prayer))))
        case .iqama:
            return (head("إقامة صلاة {}", p), text("حان موعد إقامة الصلاة"))
        case .afterPrayer:
            return (head("أذكار بعد الصلاة"), text("تذكير بأذكار ما بعد صلاة {}.", p))
        case .morningAdhkar:
            return (head("أذكار الصباح"), text("ابدأ يومك بذكر الله وقراءة أذكار الصباح."))
        case .eveningAdhkar:
            return (head("أذكار المساء"), text("خصّص وقتًا لذكر الله هذا المساء."))
        case .dailyQuran:
            if let r = preferences.quranResume, (1...604).contains(r.page), !r.surah.isEmpty {
                return (head("وردك اليومي من القرآن"), text("تابع القراءة من سورة {}، صفحة {}.", r.surah, arabicDigits(r.page)))
            }
            return (head("وردك اليومي من القرآن"), text("حان وقت وردك اليومي من القرآن."))
        case .lastThird:
            return (head("الثلث الأخير من الليل"), text("وقت للدعاء والاستغفار."))
        case .friday:
            return (head("يوم الجمعة"), text("اقرأ سورة الكهف، وأكثر من الصلاة على النبي ﷺ."))
        case .iftar:
            return (head("حان وقت الإفطار"), city.map { text("دخل وقت المغرب في {}. تقبّل الله صيامك.", $0) } ?? text("دخل وقت المغرب. تقبّل الله صيامك."))
        }
    }

    private static func duration(_ m: Int) -> String {
        guard WaqarWords.isArabic else { return arabicDigits(m) + " " + tr(m == 1 ? "دقيقة" : "دقائق") }
        if m == 1 { return "دقيقة واحدة" }
        if m == 2 { return "دقيقتان" }
        if (3...10).contains(m) { return "\(arabicDigits(m)) دقائق" }
        return "\(arabicDigits(m)) دقيقة"
    }

    /// Digits of dynamic values. Western digits since the owner's decision of 2026-11-10 (D46,
    /// replaces D6); the name is kept so callers and tests stay as they are.
    public static func arabicDigits(_ value: Int) -> String { String(value) }
}
