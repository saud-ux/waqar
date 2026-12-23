// iOS UserNotifications adapter. Local notifications only, no push server.
// The adhan notice plays the clip the user chose (D59, D60, or a recording from the panel, D242); the reminder before Fajr plays the
// imam's recording (D170); every other notice uses the system sound. iOS plays at most 30 seconds
// of a custom notification sound.
import Foundation
import UserNotifications
import WaqarPrayerCore
import WaqarWords

/// The sound of the adhan notice (D60). Each recording is a clip of at most 30 seconds, pinned by
/// checksum in config/WAQAR_CONTENT_SOURCES.json; no other recording may be offered here.
public enum WaqarAdhanSound: String, CaseIterable, Sendable {
    /// The owner's own recording (D59).
    case first
    /// The owner's brother's recording (D60).
    case second
    /// The iOS notification sound.
    case system

    public static let fallback = WaqarAdhanSound.first

    /// Its name in the language on screen.
    public var title: String { tr(arabicName) }

    public var arabicName: String {
        switch self {
        case .first: return "الأذان الأول"
        case .second: return "الأذان الثاني"
        case .system: return "صوت تنبيه النظام"
        }
    }

    public var arabicDetail: String {
        switch self {
        case .first: return tr("مقطع من أول الأذان، نحو 24 ثانية")
        case .second: return tr("مقطع من أول الأذان، نحو 21 ثانية")
        case .system: return tr("بدون أذان")
        }
    }

    /// The bundled clip, without its extension; nil for the system sound.
    /// Length of the bundled clip in seconds (0 for the system sound), for the «0:06 / 0:24» label.
    public var clipLength: Double {
        switch self {
        case .first: return 24.3
        case .second: return 20.75
        case .system: return 0
        }
    }

    public var resourceName: String? {
        switch self {
        case .first: return "waqar_adhan"
        case .second: return "waqar_adhan_2"
        case .system: return nil
        }
    }

    public var bundledURL: URL? {
        resourceName.flatMap { Bundle.main.url(forResource: $0, withExtension: "caf") }
    }
}

/// D170 (owner, 2026-11-30): the «قبل الصلاة» reminder before Fajr plays a recording by the imam of
/// the owner's mosque (17.7 s, pinned as `fajr_alert_owner_mosque_imam`); the other prayers' reminders
/// keep the system sound. How long before Fajr follows the user's «قبل الأذان بـ» setting.
enum WaqarFajrAlertSound {
    static let resourceName = "waqar_fajr_alert"

    static var bundledURL: URL? { Bundle.main.url(forResource: resourceName, withExtension: "caf") }

    /// The bundled clip a notice plays, without its extension; nil means the system sound (or, for the adhan,
    /// a recording from the panel, D242, which `sound` finds in Library/Sounds).
    static func clipName(kind: WaqarNoticeKind, prayer: WaqarPrayer?, adhanSound: WaqarAdhanChoice) -> String? {
        switch kind {
        case .adhan: return adhanSound.builtIn?.resourceName
        case .beforePrayer where prayer == .fajr: return resourceName
        default: return nil
        }
    }

    /// The notice's sound; the system sound when the build does not ship the clip.
    static func sound(kind: WaqarNoticeKind, prayer: WaqarPrayer?, adhanSound: WaqarAdhanChoice) -> UNNotificationSound {
        // D242: a muezzin's recording from the panel, saved in Library/Sounds where iOS finds it by its name;
        // «الأذان الأول» while it is not on the phone.
        if kind == .adhan, let file = adhanSound.file {
            guard FileManager.default.fileExists(atPath: WaqarRemoteAdhanSounds.url(for: file).path) else {
                return sound(kind: kind, prayer: prayer, adhanSound: .first)
            }
            return UNNotificationSound(named: UNNotificationSoundName(file))
        }
        guard let name = clipName(kind: kind, prayer: prayer, adhanSound: adhanSound),
              Bundle.main.url(forResource: name, withExtension: "caf") != nil else { return .default }
        return UNNotificationSound(named: UNNotificationSoundName(name + ".caf"))
    }
}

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

    /// Replaces only WAQAR-owned pending requests (other apps' and other features' are untouched).
    /// Identifiers are deterministic (day, kind, prayer), so a replan never duplicates a reminder.
    /// Returns the number scheduled; 0 when permission is missing (then nothing of ours stays pending).
    /// D242: `adhanSound` is the sound the adhan notices play now (the app's own or a recording on the phone).
    @discardableResult
    func replacePlan(_ plan: [WaqarPlannedNotice], zone: TimeZone,
                     adhanSound: WaqarAdhanChoice = .fallback) async throws -> Int {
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
            // The adhan notice carries the chosen adhan clip (D59, D60), the reminder before Fajr the
            // imam's recording (D170); every other notice the system sound.
            body.sound = WaqarFajrAlertSound.sound(kind: item.kind, prayer: item.prayer, adhanSound: adhanSound)
            body.threadIdentifier = "waqar.\(item.kind.rawValue)"
            // D110: the Friday reminder offers «شارك بطاقة الجمعة» and «افتح سورة الكهف».
            if item.kind == .friday { body.categoryIdentifier = WaqarNotificationIDs.fridayCategory }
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

/// Identifiers of the notification buttons (D110). The app registers them at launch.
enum WaqarNotificationIDs {
    static let fridayCategory = "waqar.friday"
    static let shareFridayCard = "waqar.friday.share"
    static let openKahf = "waqar.friday.kahf"
}
