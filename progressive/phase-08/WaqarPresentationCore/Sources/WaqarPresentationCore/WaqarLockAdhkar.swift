import Foundation
import WaqarWords

/// D185: which adhkar the Lock Screen circle, card and control point to at a given moment.
///
/// The owner approved this day, judged in the prayer location's time zone:
///
///     adhan … +30 min           أذكار بعد الصلاة (after each of the five prayers)
///     Fajr + 30 … Dhuhr          أذكار الصباح
///     Dhuhr + 30 … Asr           أذكار اليوم (no section: the adhkar page as it is)
///     Asr + 30 … 11 pm           أذكار المساء (Maghrib and Isha windows excepted)
///     11 pm … Fajr               أذكار النوم
///
/// The thirty minutes after an adhan win over every other window. Without stored prayer times for
/// the day (old snapshot, travel before the app reopened) the clock decides instead: morning from
/// 4 am to noon, evening from 3 pm, sleep from 11 pm, never a guessed adhan.
public enum WaqarLockAdhkarSection: String, CaseIterable, Sendable, Codable {
    case morning
    case afterPrayer
    case evening
    case sleep

    /// The small line above the name in the circle: «أذكار» or «أذكار بعد».
    public var lead: String { self == .afterPrayer ? tr("أذكار بعد") : tr("أذكار") }
    /// The big word in the circle (D185: the name must read at a glance).
    public var name: String {
        switch self {
        case .morning: return tr("الصباح")
        case .afterPrayer: return tr("الصلاة")
        case .evening: return tr("المساء")
        case .sleep: return tr("النوم")
        }
    }
    public var title: String {
        switch self {
        case .morning: return tr("أذكار الصباح")
        case .afterPrayer: return tr("أذكار بعد الصلاة")
        case .evening: return tr("أذكار المساء")
        case .sleep: return tr("أذكار النوم")
        }
    }
}

public struct WaqarLockAdhkarMoment: Equatable, Sendable {
    /// nil between Dhuhr + 30 and Asr: the link opens the adhkar page without choosing a section.
    public let section: WaqarLockAdhkarSection?

    public init(section: WaqarLockAdhkarSection?) { self.section = section }

    public var lead: String { section?.lead ?? tr("أذكار") }
    public var name: String { section?.name ?? tr("اليوم") }
    public var title: String { section?.title ?? tr("أذكار اليوم") }
    public var deepLink: WaqarDeepLink { section.map { .adhkarSection($0) } ?? .tab(.adhkar) }
}

public enum WaqarLockAdhkar {
    public static let afterPrayerWindow: TimeInterval = 30 * 60
    /// 11 pm in the prayer location's zone.
    public static let sleepHour = 23

    static let fajr = "الفجر", dhuhr = "الظهر", asr = "العصر"

    public static func moment(snapshot: WaqarWidgetSnapshot?, at date: Date) -> WaqarLockAdhkarMoment {
        WaqarLockAdhkarMoment(section: section(snapshot: snapshot, at: date))
    }

    public static func section(snapshot: WaqarWidgetSnapshot?, at date: Date) -> WaqarLockAdhkarSection? {
        let zone = snapshot.flatMap(WaqarWidgetTimeline.timeZone(of:)) ?? .current
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let hour = calendar.component(.hour, from: date)

        if let snapshot, let adhan = WaqarWidgetTimeline.previousPrayer(in: snapshot, at: date),
           date.timeIntervalSince(adhan.time) < afterPrayerWindow {
            return .afterPrayer
        }
        if hour >= sleepHour { return .sleep }

        guard let snapshot, let today = WaqarWidgetTimeline.today(in: snapshot, at: date),
              let fajrTime = time(fajr, index: 0, in: today), let dhuhrTime = time(dhuhr, index: 1, in: today),
              let asrTime = time(asr, index: 2, in: today) else {
            if hour < 4 { return .sleep }
            if hour < 12 { return .morning }
            return hour >= 15 ? .evening : nil
        }
        if date < fajrTime { return .sleep }
        if date < dhuhrTime { return .morning }
        if date < asrTime { return nil }
        return .evening
    }

    /// The moments the answer can change in the next two days, for widget timelines: every adhan,
    /// thirty minutes after it, 11 pm and midnight in the location's zone. Sorted, unique, after `now`.
    public static func changeDates(snapshot: WaqarWidgetSnapshot?, now: Date, horizon: TimeInterval = 48 * 3600) -> [Date] {
        let end = now.addingTimeInterval(horizon)
        var dates: Set<Date> = []
        let prayers = (snapshot?.days ?? []).flatMap(\.prayers) + (snapshot?.prayerTimes ?? [])
        for prayer in prayers {
            dates.insert(prayer.time)
            dates.insert(prayer.time.addingTimeInterval(afterPrayerWindow))
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = snapshot.flatMap(WaqarWidgetTimeline.timeZone(of:)) ?? .current
        var day = calendar.startOfDay(for: now)
        while day <= end {
            dates.insert(day)
            for hour in [4, 12, 15, sleepHour] {
                if let time = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) { dates.insert(time) }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return dates.filter { $0 > now && $0 <= end }.sorted()
    }

    /// Prefers the Arabic name; falls back to the position in the day's ordered list.
    private static func time(_ name: String, index: Int, in day: WaqarWidgetPrayerDay) -> Date? {
        if let match = day.prayers.first(where: { $0.name == name }) { return match.time }
        return day.prayers.count == 5 ? day.prayers[index].time : nil
    }
}
