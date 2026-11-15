// iOS UserNotifications adapter. Local notifications only, no push server.
// Uses the system sound: no adhan recording is licensed yet (decision record: docs/DECISIONS.md),
// and iOS plays at most 30 seconds of a custom notification sound anyway.
import Foundation
import UserNotifications
import WaqarPrayerCore

@MainActor
public final class WaqarLocalNotificationAdapter {
    private let center = UNUserNotificationCenter.current()
    public init() {}

    /// The real OS permission (F1). Read on every launch and on every return to the foreground,
    /// so a change made in iOS Settings is reflected; nothing persisted is trusted instead.
    public func currentAuthorization() async -> WaqarNotificationAuthorization {
        Self.map(await center.notificationSettings().authorizationStatus)
    }

    public nonisolated static func map(_ status: UNAuthorizationStatus) -> WaqarNotificationAuthorization {
        switch status {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        case .authorized: return .authorized
        case .provisional: return .provisional
        case .ephemeral: return .ephemeral
        @unknown default: return .denied
        }
    }

    /// Only after the user's deliberate tap. iOS shows its prompt once; after a denial it returns
    /// false immediately and the app points to iOS Settings instead of asking again.
    public func requestOSPermissionFromUserAction() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .badge, .sound])
    }

    /// The adhan notice plays `waqar_adhan.caf` only when a build ships that file; otherwise, and
    /// for every other notice, the system sound. **No recording is bundled today:** the rights
    /// gate for adhan audio (config/WAQAR_CONTENT_SOURCES.json, `adhan_voices`) is still closed and
    /// the CI preflights reject bundled recordings. iOS caps a notification sound at 30 seconds.
    private static let adhanSound: UNNotificationSound = {
        guard Bundle.main.url(forResource: "waqar_adhan", withExtension: "caf") != nil else { return .default }
        return UNNotificationSound(named: UNNotificationSoundName("waqar_adhan.caf"))
    }()

    /// Replaces only WAQAR-owned pending requests (other apps' and other features' are untouched).
    /// Identifiers are deterministic (day, kind, prayer), so a replan never duplicates a reminder.
    /// Returns the number scheduled; 0 when permission is missing (then nothing of ours stays pending).
    @discardableResult
    public func replacePlan(_ plan: [WaqarPlannedNotice], zone: TimeZone) async throws -> Int {
        let pending = await center.pendingNotificationRequests()
        let ours = pending.filter { $0.identifier.hasPrefix(WaqarNoticePlanner.ownedPrefix) }.map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ours)
        guard await currentAuthorization().allowsScheduling else { return 0 }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        var added = 0
        for item in plan.prefix(WaqarNoticePlanner.maximumPending) {
            let body = UNMutableNotificationContent()
            body.title = item.title
            body.body = item.body
            body.sound = item.kind == .adhan ? Self.adhanSound : .default
            body.threadIdentifier = "waqar.\(item.kind.rawValue)"
            // Absolute moment, expressed in the prayer location's zone. iOS delivers it close to
            // that time but does not guarantee to-the-second delivery in every system state.
            var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: item.date)
            components.timeZone = zone
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try await center.add(UNNotificationRequest(identifier: item.id, content: body, trigger: trigger))
            added += 1
        }
        return added
    }

    public func removeWaqarPending() async {
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.filter {
            $0.identifier.hasPrefix(WaqarNoticePlanner.ownedPrefix)
        }.map(\.identifier))
    }
}
