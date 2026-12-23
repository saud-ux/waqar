import Foundation
import WaqarPrayerCore

/// A clock time «HH:MM» from the control panel.
struct WaqarClockTime: Equatable, Hashable {
    let hour: Int
    let minute: Int

    /// "07:30" or "7:30"; nil for anything else.
    static func parse(_ value: Any?) -> WaqarClockTime? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespaces),
              text.range(of: "^[0-9]{1,2}:[0-9]{2}$", options: .regularExpression) != nil else { return nil }
        let parts = text.split(separator: ":")
        guard let hour = Int(parts[0]), let minute = Int(parts[1]), (0...23).contains(hour), (0...59).contains(minute)
        else { return nil }
        return WaqarClockTime(hour: hour, minute: minute)
    }
}

/// D243 `reminders`: the panel's texts of each kind of notice and the defaults for people who never chose
/// (docs/backend/app-config/D243-apps.md, C). A missing key or a bad value leaves the app's own; each kind alone.
struct WaqarPanelReminders: Equatable {
    static let key = "reminders"
    static let titleLimit = 60
    static let bodyLimit = 400

    var texts: [WaqarNoticeKind: WaqarReminderText] = [:]
    /// Minutes 0–120 by kind (before the adhan, after Fajr or Asr, after the last third begins, the iqama's first offer).
    var minutes: [WaqarNoticeKind: Int] = [:]
    /// The time of the daily wird and of the Friday reminder.
    var times: [WaqarNoticeKind: WaqarClockTime] = [:]

    static func decode(_ value: Any?) -> WaqarPanelReminders {
        var result = WaqarPanelReminders()
        guard let kinds = value as? [String: Any] else { return result }
        for kind in WaqarNoticeKind.allCases {
            guard let fields = kinds[kind.rawValue] as? [String: Any] else { continue }
            let text = WaqarReminderText(title: line(fields["title"], limit: titleLimit), body: line(fields["body"], limit: bodyLimit))
            if text.title != nil || text.body != nil { result.texts[kind] = text }
            if let number = fields["minutes"] as? NSNumber, WaqarRemoteConfig.flag(number) == nil,
               let whole = Int(exactly: number.doubleValue), (0...120).contains(whole) {
                result.minutes[kind] = whole
            }
            if let time = WaqarClockTime.parse(fields["time"]) { result.times[kind] = time }
        }
        return result
    }

    /// A text shown as written: not empty, within its limit.
    private static func line(_ value: Any?, limit: Int) -> String? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty, text.count <= limit else { return nil }
        return text
    }

    /// The panel's minutes for `kind` when they are in `range`, else `fallback`.
    func defaultMinutes(_ kind: WaqarNoticeKind, in range: ClosedRange<Int>, else fallback: Int) -> Int {
        minutes[kind].flatMap { range.contains($0) ? $0 : nil } ?? fallback
    }

    /// The panel's time for `kind`, else the app's own.
    func defaultTime(_ kind: WaqarNoticeKind, else hour: Int, _ minute: Int) -> WaqarClockTime {
        times[kind] ?? WaqarClockTime(hour: hour, minute: minute)
    }

    @MainActor private static var cache: (data: Data?, value: WaqarPanelReminders) = (nil, WaqarPanelReminders())

    /// What the panel says now (read again only when the key changed).
    @MainActor static var current: WaqarPanelReminders {
        let data = WaqarPanel.shared.config.raw[key]
        if data != cache.data { cache = (data, decode(WaqarPanel.shared.config.value(key))) }
        return cache.value
    }
}
