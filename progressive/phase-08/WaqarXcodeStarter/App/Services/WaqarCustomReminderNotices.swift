import Foundation
import UserNotifications

/// D243: the control panel's own reminders (`custom_reminders`) on this phone: which the person switched off,
/// and their local notices. Each is a repeating notice at its time on the phone's clock, with the system sound,
/// so it comes even when the app stays closed. On by default once notifications are allowed.
@MainActor
final class WaqarCustomReminderNotices: ObservableObject {
    static let shared = WaqarCustomReminderNotices()
    private static let offKey = "waqar.customReminders.off"

    /// The ids the person switched off.
    @Published private(set) var off: Set<String>
    private let defaults = UserDefaults.standard
    /// What is waiting now, so an unchanged list is not planned again.
    private var scheduled: [String]?

    private init() {
        off = Set(defaults.stringArray(forKey: Self.offKey) ?? [])
    }

    /// The reminders the panel lists now, in its order.
    var reminders: [WaqarCustomReminder] { WaqarCustomReminders.current }

    func isOn(_ reminder: WaqarCustomReminder) -> Bool { !off.contains(reminder.id) }

    /// The person's switch on the notifications page.
    func set(_ on: Bool, for reminder: WaqarCustomReminder, allowed: Bool) {
        if on { off.remove(reminder.id) } else { off.insert(reminder.id) }
        // Ids the panel no longer lists are forgotten.
        let listed = Set(reminders.map(\.id))
        off = off.intersection(listed)
        defaults.set(off.sorted(), forKey: Self.offKey)
        Task { await replace(allowed: allowed) }
    }

    /// Plans the notices again when what should wait differs from what waits; with no permission, none wait.
    func replace(allowed: Bool) async {
        let triggers = allowed ? WaqarCustomReminders.triggers(reminders, off: off) : []
        let wanted = triggers.map { "\($0.identifier)|\($0.reminder.time.hour):\($0.reminder.time.minute)|\($0.reminder.date ?? "")|\($0.reminder.title)|\($0.reminder.body)" }
        guard wanted != scheduled else { return }
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(WaqarCustomReminders.prefix) })
        for trigger in triggers {
            let content = UNMutableNotificationContent()
            content.title = trigger.reminder.title
            content.body = trigger.reminder.body
            content.sound = .default
            content.threadIdentifier = "waqar.custom"
            var when = DateComponents(hour: trigger.reminder.time.hour, minute: trigger.reminder.time.minute)
            when.weekday = trigger.weekday
            // D267: one day only; iOS drops a notice whose day has passed.
            if let day = trigger.reminder.date.flatMap(WaqarCustomReminders.parts) {
                when.calendar = Calendar(identifier: .gregorian)
                (when.year, when.month, when.day) = (day.year, day.month, day.day)
            }
            let request = UNNotificationRequest(identifier: trigger.identifier, content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: trigger.reminder.date == nil))
            try? await center.add(request)
        }
        scheduled = wanted
    }
}
