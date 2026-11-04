import Foundation

/// A user-entered iqama reminder for one prayer. Never a mosque's official schedule: the app only
/// knows what the user typed. Either minutes after the adhan, or a fixed local clock time.
public enum WaqarIqamaRule: Codable, Equatable, Hashable, Sendable {
    case minutesAfterAdhan(Int)
    case fixedTime(hour: Int, minute: Int)

    public static let offsetRange = 1...180
    /// A fixed iqama time must fall after that day's adhan and no more than 3 hours later.
    public static let maximumMinutesAfterAdhan = 180

    public var isValid: Bool {
        switch self {
        case .minutesAfterAdhan(let m): return Self.offsetRange.contains(m)
        case .fixedTime(let h, let m): return (0...23).contains(h) && (0...59).contains(m)
        }
    }

    /// The iqama moment for one day's adhan, in the prayer location's time zone. nil when the rule
    /// is invalid, or when a fixed time is not after the adhan or is more than 3 hours later that day.
    public func time(adhan: Date, timeZone: TimeZone) -> Date? {
        guard isValid else { return nil }
        switch self {
        case .minutesAfterAdhan(let m):
            return adhan.addingTimeInterval(Double(m) * 60)
        case .fixedTime(let hour, let minute):
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            let day = calendar.dateComponents([.year, .month, .day], from: adhan)
            guard let at = calendar.date(from: DateComponents(timeZone: timeZone, year: day.year, month: day.month,
                                                              day: day.day, hour: hour, minute: minute)),
                  at > adhan, at.timeIntervalSince(adhan) <= Double(Self.maximumMinutesAfterAdhan) * 60 else { return nil }
            return at
        }
    }
}

/// The system's notification permission, read from UNUserNotificationCenter on every launch and
/// return to the foreground (fixes F1: a stored Boolean is never treated as the OS permission).
public enum WaqarNotificationAuthorization: String, Codable, Sendable {
    case notDetermined, denied, authorized, provisional, ephemeral

    public var allowsScheduling: Bool { self == .authorized || self == .provisional || self == .ephemeral }
}

/// F2: after the user grants notification permission, only the three prayer-time categories the owner
/// chose (D26) start enabled: ten minutes before, the adhan, and the iqama. The iqama is sent only for
/// prayers whose iqama time the user entered; none is invented. A user who has saved any choice keeps
/// it; permission is never treated as consent to every kind.
public enum WaqarReminderDefaults {
    public static let afterFirstGrant: Set<WaqarNoticeKind> = [.beforePrayer, .adhan, .iqama]

    /// The categories to persist now, or nil when nothing should change.
    /// `saved` is nil only when the user has never saved a reminder choice.
    public static func kindsAfterAuthorizationCheck(saved: Set<WaqarNoticeKind>?,
                                                    authorization: WaqarNotificationAuthorization) -> Set<WaqarNoticeKind>? {
        guard saved == nil, authorization.allowsScheduling else { return nil }
        return afterFirstGrant
    }
}

/// The night runs from Maghrib to the FOLLOWING day's Fajr (not to midnight, not to that day's
/// Fajr). Its last third starts two thirds of the way through. Absolute time intervals are used,
/// so daylight-saving changes during the night are handled. Implausible nights are rejected.
public enum WaqarNight {
    public static let plausibleDuration: ClosedRange<TimeInterval> = (3 * 3600)...(20 * 3600)

    public static func lastThirdStart(maghrib: Date, nextFajr: Date) -> Date? {
        let night = nextFajr.timeIntervalSince(maghrib)
        guard plausibleDuration.contains(night) else { return nil }
        return maghrib.addingTimeInterval(night * 2 / 3)
    }
}

/// Today's schedule and the next prayer, always judged in the PRAYER LOCATION's time zone.
public enum WaqarPrayerTimeline {
    public static func today(in days: [WaqarPrayerDay], now: Date) -> WaqarPrayerDay? {
        days.first { day in
            guard let zone = TimeZone(identifier: day.timeZoneIdentifier) else { return false }
            return WaqarPrayerDay.dayString(for: now, timeZone: zone) == day.localDay
        }
    }

    /// The earliest of the five prayers strictly after `now` across the computed days.
    public static func next(in days: [WaqarPrayerDay], now: Date) -> (prayer: WaqarPrayer, time: Date)? {
        var best: (prayer: WaqarPrayer, time: Date)?
        for day in days {
            for prayer in WaqarPrayer.allCases {
                guard let time = day.times[prayer], time > now else { continue }
                if best == nil || time < best!.time { best = (prayer, time) }
            }
        }
        return best
    }

    /// The latest of the five prayers whose time is at or before `now` across the computed days: the
    /// prayer whose time has most recently entered. nil before the earliest computed prayer (e.g.
    /// before today's Fajr, when no earlier day is in the data).
    public static func current(in days: [WaqarPrayerDay], now: Date) -> (prayer: WaqarPrayer, time: Date)? {
        var best: (prayer: WaqarPrayer, time: Date)?
        for day in days {
            for prayer in WaqarPrayer.allCases {
                guard let time = day.times[prayer], time <= now else { continue }
                if best == nil || time > best!.time { best = (prayer, time) }
            }
        }
        return best
    }

    /// The local days (in `timeZone`) a schedule must cover from `now`: today and the next `count - 1`.
    public static func localDays(from now: Date, count: Int, timeZone: TimeZone) -> [Date] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let start = calendar.startOfDay(for: now)
        return (0..<max(0, count)).compactMap { offset in
            // Noon of each local day: never ambiguous around daylight-saving changes.
            calendar.date(byAdding: DateComponents(day: offset, hour: 12), to: start)
        }
    }
}
