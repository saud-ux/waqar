// iOS UserNotifications adapter. Must be called after checking user consent per category.
// Works without push server. Uses default alert only until a licensed <30 sec sound is packaged.
import Foundation
import UserNotifications
import WaqarPrayerCore

@MainActor
public final class WaqarLocalNotificationAdapter {
    private let center = UNUserNotificationCenter.current()
    public init() {}

    public func requestOSPermissionFromUserAction() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .badge, .sound])
    }

    /// Replace only WAQAR-owned pending requests; no other app categories are altered.
    /// Plan should be generated from VERIFIED, current location/day data.
    public func replacePlan(_ plan: [WaqarPlannedNotice], zone: TimeZone) async throws {
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            return
        }
        let pending = await center.pendingNotificationRequests()
        let ours = pending.filter { $0.identifier.hasPrefix(WaqarNoticePlanner.ownedPrefix) }.map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ours)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        for item in plan.prefix(WaqarNoticePlanner.maximumPending) {
            let body = UNMutableNotificationContent()
            body.title = item.title
            body.body = item.body
            body.sound = .default // No unauthorised adhan or >30s custom sounds.
            var components = cal.dateComponents([.year,.month,.day,.hour,.minute,.second], from: item.date)
            components.timeZone = zone
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try await center.add(UNNotificationRequest(identifier: item.id, content: body, trigger: trigger))
        }
    }

    public func removeWaqarPending() async {
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.filter {
            $0.identifier.hasPrefix(WaqarNoticePlanner.ownedPrefix)
        }.map(\.identifier))
    }
}
