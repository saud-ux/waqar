import Foundation

public enum WaqarTab: String, CaseIterable, Codable, Identifiable, Sendable {
    case home, quran, adhkar, prayer, more
    public var id: String { rawValue }
    public var arabicTitle: String {
        switch self {
        case .home: return "الرئيسية"
        case .quran: return "القرآن"
        case .adhkar: return "الأذكار"
        case .prayer: return "الصلاة"
        case .more: return "المزيد"
        }
    }
    public var systemImage: String {
        switch self {
        case .home: return "house"
        case .quran: return "book.closed"
        case .adhkar: return "hands.sparkles"
        case .prayer: return "moon.stars"
        case .more: return "square.grid.2x2"
        }
    }
}

public extension WaqarTab {
    /// Tab opened by a `waqar://` deep link (used by the widgets): `quran`, `adhkar`,
    /// `prayer` and `qibla` (qibla lives on the prayer tab). Any other host opens Home.
    /// Returns nil for URLs that are not `waqar://`, which leaves the current tab unchanged.
    static func forDeepLink(_ url: URL) -> WaqarTab? {
        guard url.scheme == "waqar" else { return nil }
        switch url.host {
        case "quran": return .quran
        case "adhkar": return .adhkar
        case "prayer", "qibla": return .prayer
        default: return .home
        }
    }
}

/// Codable snapshot passed from the app to WidgetKit only when an App Group is provisioned.
/// Missing prayer/Quran fields mean UNKNOWN, not a license to show made-up values.
public struct WaqarPrayerWidgetTime: Codable, Equatable, Sendable {
    public let name: String
    public let time: Date
    public init(name: String, time: Date) { self.name = name; self.time = time }
}

public struct WaqarWidgetSnapshot: Codable, Equatable, Sendable {
    public var savedAt: Date
    public var city: String?
    public var nextPrayerArabicName: String?
    public var nextPrayerDate: Date?
    public var prayerTimes: [WaqarPrayerWidgetTime]
    public var quranPage: Int?
    public var khatmaPagesConfirmed: Int
    public var morningDhikrCompleted: Int
    public var eveningDhikrCompleted: Int

    public init(savedAt: Date, city: String? = nil, nextPrayerArabicName: String? = nil,
                nextPrayerDate: Date? = nil, prayerTimes: [WaqarPrayerWidgetTime] = [], quranPage: Int? = nil,
                khatmaPagesConfirmed: Int = 0, morningDhikrCompleted: Int = 0,
                eveningDhikrCompleted: Int = 0) {
        self.savedAt = savedAt
        self.city = city?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? city : nil
        self.nextPrayerArabicName = nextPrayerArabicName
        self.nextPrayerDate = nextPrayerDate
        self.prayerTimes = prayerTimes
        self.quranPage = quranPage.flatMap { (1...604).contains($0) ? $0 : nil }
        self.khatmaPagesConfirmed = min(604, max(0, khatmaPagesConfirmed))
        self.morningDhikrCompleted = max(0, morningDhikrCompleted)
        self.eveningDhikrCompleted = max(0, eveningDhikrCompleted)
    }
    public func hasValidFuturePrayer(relativeTo now: Date) -> Bool {
        nextPrayerArabicName?.isEmpty == false && (nextPrayerDate.map { $0 > now } ?? false)
    }
    public var confirmedKhatmaFraction: Double { Double(khatmaPagesConfirmed) / 604 }
}

public enum WaqarWidgetStorage {
    /// Must equal the App Group in App/Waqar.entitlements and Widgets/WaqarWidgets.entitlements.
    /// Data sharing works only after the group is registered with Apple and both targets are signed.
    public static let appGroup = "group.com.saudux.waqar"
    public static let snapshotKey = "waqar.widget.snapshot.v1"

    public static func load(from defaults: UserDefaults?) -> WaqarWidgetSnapshot? {
        guard let data = defaults?.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WaqarWidgetSnapshot.self, from: data)
    }
    @discardableResult
    public static func save(_ snapshot: WaqarWidgetSnapshot, to defaults: UserDefaults?) -> Bool {
        guard let defaults = defaults, let data = try? JSONEncoder().encode(snapshot) else { return false }
        defaults.set(data, forKey: snapshotKey)
        return true
    }
}
