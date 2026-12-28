import Foundation

/// D243 `custom_reminders`: one reminder the owner adds from the control panel. Shown as written.
struct WaqarCustomReminder: Equatable, Identifiable {
    let id: String
    let title: String
    let body: String
    let time: WaqarClockTime
    /// 0 = Sunday … 6 = Saturday, sorted; empty = every day.
    let days: [Int]
    /// D267: this day only (`yyyy-MM-dd`), in place of `days`.
    var date: String?
}

/// One repeating local notice: a reminder at its time, on one weekday (1 = Sunday, as Calendar counts) or every day.
struct WaqarCustomReminderTrigger: Equatable {
    let reminder: WaqarCustomReminder
    let weekday: Int?

    var identifier: String { WaqarCustomReminders.prefix + reminder.id + "." + (weekday.map(String.init) ?? "all") }
}

/// D243: the panel's own reminders (docs/backend/app-config/D243-apps.md, C). A missing key or a bad value
/// leaves none; inside the list a bad item is skipped.
enum WaqarCustomReminders {
    static let key = "custom_reminders"
    static let maxCount = 10
    /// The prayer notices keep 48 of iOS's 64 waiting notices; these take at most 14 of the rest.
    static let maxPending = 14
    static let prefix = "waqar.custom."

    static func decode(_ value: Any?) -> [WaqarCustomReminder] {
        guard let list = value as? [Any] else { return [] }
        var result: [WaqarCustomReminder] = []
        for item in list where result.count < maxCount {
            guard let fields = item as? [String: Any],
                  let id = (fields["id"] as? String)?.trimmingCharacters(in: .whitespaces),
                  id.range(of: "^c-[a-z0-9-]{1,40}$", options: .regularExpression) != nil,
                  !result.contains(where: { $0.id == id }),
                  WaqarRemoteConfig.flag(fields["active"]) != false,
                  let title = text(fields["title"], limit: WaqarPanelReminders.titleLimit),
                  let body = text(fields["body"], limit: WaqarPanelReminders.bodyLimit),
                  let time = WaqarClockTime.parse(fields["time"]) else { continue }
            // A day that cannot be read is a mistake, not «every day».
            let date = fields["date"].map { ($0 as? String) ?? "" }
            if let date, Self.parts(of: date) == nil { continue }
            var days = Set<Int>()
            if let listed = fields["days"] {
                guard let numbers = listed as? [Any] else { continue }
                for number in numbers {
                    guard let value = number as? NSNumber, WaqarRemoteConfig.flag(value) == nil,
                          let day = Int(exactly: value.doubleValue), (0...6).contains(day) else { continue }
                    days.insert(day)
                }
            }
            // Every day of the week is every day.
            result.append(WaqarCustomReminder(id: id, title: title, body: body, time: time,
                                              days: days.count == 7 ? [] : days.sorted(), date: date))
        }
        return result
    }

    /// The year, month and day of `yyyy-MM-dd`, or nil when there is no such day.
    static func parts(of date: String) -> DateComponents? {
        let numbers = date.split(separator: "-", omittingEmptySubsequences: false).compactMap { Int($0) }
        guard date.count == 10, numbers.count == 3 else { return nil }
        let parts = DateComponents(year: numbers[0], month: numbers[1], day: numbers[2])
        return parts.isValidDate(in: Calendar(identifier: .gregorian)) ? parts : nil
    }

    private static func text(_ value: Any?, limit: Int) -> String? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty, text.count <= limit else { return nil }
        return text
    }

    /// The notices to keep waiting: the reminders not switched off, in the panel's order, each whole or not at all.
    static func triggers(_ reminders: [WaqarCustomReminder], off: Set<String>) -> [WaqarCustomReminderTrigger] {
        var result: [WaqarCustomReminderTrigger] = []
        for reminder in reminders where !off.contains(reminder.id) {
            let needed = reminder.days.isEmpty || reminder.date != nil ? [nil] : reminder.days.map { Optional($0 + 1) }
            guard result.count + needed.count <= maxPending else { continue }
            result += needed.map { WaqarCustomReminderTrigger(reminder: reminder, weekday: $0) }
        }
        return result
    }

    @MainActor private static var cache: (data: Data?, value: [WaqarCustomReminder]) = (nil, [])

    /// What the panel lists now (read again only when the key changed).
    @MainActor static var current: [WaqarCustomReminder] {
        let data = WaqarPanel.shared.config.raw[key]
        if data != cache.data { cache = (data, decode(WaqarPanel.shared.config.value(key))) }
        return cache.value
    }
}
