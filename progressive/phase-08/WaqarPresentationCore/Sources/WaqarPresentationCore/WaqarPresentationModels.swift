import Foundation
import WaqarWords

public enum WaqarTab: String, CaseIterable, Codable, Identifiable, Sendable {
    /// D23 (2026-11-03): Qibla took the Prayer tab's place; prayer times live on Home.
    case home, quran, adhkar, qibla, more
    public var id: String { rawValue }
    public var arabicTitle: String {
        switch self {
        case .home: return tr("الرئيسية")
        case .quran: return tr("القرآن")
        case .adhkar: return tr("الأذكار")
        case .qibla: return tr("القبلة")
        case .more: return tr("المزيد")
        }
    }
    public var systemImage: String {
        switch self {
        case .home: return "house"
        case .quran: return "book.closed"
        case .adhkar: return "hands.sparkles"
        case .qibla: return "location.north.circle"
        case .more: return "square.grid.2x2"
        }
    }
}

public extension WaqarTab {
    /// Tab opened by a `waqar://` deep link (used by the widgets): `quran`, `adhkar`, `qibla`
    /// and `more`; `prayer` opens Home, where the prayer times are (D23). Any other host opens Home.
    /// A waqarapp.com dhikr link (D230) opens the adhkar tab. Returns nil for any other URL, which leaves
    /// the current tab unchanged.
    static func forDeepLink(_ url: URL) -> WaqarTab? {
        WaqarDeepLink.parse(url)?.tab
    }
}

/// Codable snapshot passed from the app to WidgetKit only when an App Group is provisioned.
/// Missing prayer/Quran fields mean UNKNOWN, not a license to show made-up values.
public struct WaqarPrayerWidgetTime: Codable, Equatable, Sendable {
    public let name: String
    public let time: Date
    public init(name: String, time: Date) { self.name = name; self.time = time }
    /// `name` is the stored Arabic one, which every language keeps and compares; this one is shown.
    public var title: String { tr(name) }
}

/// One computed local day of the five obligatory prayers (in order) plus sunrise, which is a time
/// marker only. Phase 07: lets widgets move to the next prayer on their own between app launches.
/// One day's dua and verse for the «دعاء اليوم» and «آية اليوم» widgets (2026-11-03). The app writes
/// a week ahead so the widgets change at midnight without the app running. Every text is copied
/// from approved content only: the bundled official mushaf, or adhkar that passed the release gate.
public struct WaqarWidgetDailyText: Codable, Equatable, Sendable {
    public let localDay: String              // YYYY-MM-DD in the prayer location's time zone
    public let dua: String?
    public let duaReference: String?
    /// True when `dua` is an ayah from the official mushaf (shown in the mushaf font).
    public let duaIsQuran: Bool
    public let verse: String?
    public let verseReference: String?
    public init(localDay: String, dua: String?, duaReference: String?, duaIsQuran: Bool,
                verse: String?, verseReference: String?) {
        self.localDay = localDay
        self.dua = dua?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? dua : nil
        self.duaReference = duaReference
        self.duaIsQuran = duaIsQuran
        self.verse = verse?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? verse : nil
        self.verseReference = verseReference
    }
}

public struct WaqarWidgetPrayerDay: Codable, Equatable, Sendable {
    public let localDay: String              // YYYY-MM-DD in the prayer location's time zone
    public let prayers: [WaqarPrayerWidgetTime]
    public let sunrise: Date?
    public init(localDay: String, prayers: [WaqarPrayerWidgetTime], sunrise: Date?) {
        self.localDay = localDay
        self.prayers = prayers
        self.sunrise = sunrise
    }
}

/// Fields added in Phase 07 are optional and stored under the SAME key, so a snapshot written by an
/// earlier build still decodes (missing fields mean "unknown", never invented values).
public struct WaqarWidgetSnapshot: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 2

    public var savedAt: Date
    public var city: String?
    public var nextPrayerArabicName: String?
    public var nextPrayerDate: Date?
    public var prayerTimes: [WaqarPrayerWidgetTime]
    public var quranPage: Int?
    public var khatmaPagesConfirmed: Int
    public var morningDhikrCompleted: Int
    public var eveningDhikrCompleted: Int
    // Phase 07 (schema 2)
    public var schemaVersion: Int?
    /// IANA zone of the prayer location; all widget times are shown in it, never the device's zone.
    public var timeZoneIdentifier: String?
    public var days: [WaqarWidgetPrayerDay]?
    /// Arabic names of prayers recorded as performed (أُدّيت) on `performedLocalDay` only.
    public var performedLocalDay: String?
    public var performedPrayerNames: [String]?
    public var quranSurahName: String?
    public var quranAyah: Int?
    /// false while no adhkar text has passed review and rights: widgets show the gate, not counters.
    public var adhkarReleased: Bool?
    // 2026-11-03: «دعاء اليوم» and «آية اليوم» texts, and the Hijri correction (D29) for the date widgets.
    public var dailyTexts: [WaqarWidgetDailyText]?
    public var hijriDayOffset: Int?
    /// 2026-11-28 (D159): the saved ayah's official Uthmani text, with its end-of-ayah mark, so
    /// «متابعة القرآن» can show where the reader stopped. Copied from the bundled mushaf only.
    public var quranAyahText: String?
    /// D185: the opening of the first released dhikr of each Lock Screen section, keyed by
    /// `WaqarLockAdhkarSection.rawValue`, for the «بطاقة أول ذكر» card. Copied from approved adhkar
    /// only; a section with nothing released is simply missing.
    public var adhkarOpeners: [String: String]?
    /// D238: the five adhkar of the morning and of the evening that the counting widget counts, keyed by
    /// `WaqarWidgetAdhkarSection.rawValue`. Copied from released adhkar only; a section with none is missing.
    public var widgetAdhkar: [String: WaqarWidgetAdhkarList]?

    public init(savedAt: Date, city: String? = nil, nextPrayerArabicName: String? = nil,
                nextPrayerDate: Date? = nil, prayerTimes: [WaqarPrayerWidgetTime] = [], quranPage: Int? = nil,
                khatmaPagesConfirmed: Int = 0, morningDhikrCompleted: Int = 0,
                eveningDhikrCompleted: Int = 0, timeZoneIdentifier: String? = nil,
                days: [WaqarWidgetPrayerDay]? = nil, performedLocalDay: String? = nil,
                performedPrayerNames: [String]? = nil, quranSurahName: String? = nil, quranAyah: Int? = nil,
                adhkarReleased: Bool? = nil, dailyTexts: [WaqarWidgetDailyText]? = nil,
                hijriDayOffset: Int? = nil, quranAyahText: String? = nil,
                adhkarOpeners: [String: String]? = nil, widgetAdhkar: [String: WaqarWidgetAdhkarList]? = nil) {
        self.savedAt = savedAt
        self.city = city?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? city : nil
        self.nextPrayerArabicName = nextPrayerArabicName
        self.nextPrayerDate = nextPrayerDate
        self.prayerTimes = prayerTimes
        self.quranPage = quranPage.flatMap { (1...604).contains($0) ? $0 : nil }
        self.khatmaPagesConfirmed = min(604, max(0, khatmaPagesConfirmed))
        self.morningDhikrCompleted = max(0, morningDhikrCompleted)
        self.eveningDhikrCompleted = max(0, eveningDhikrCompleted)
        self.schemaVersion = Self.currentSchemaVersion
        self.timeZoneIdentifier = timeZoneIdentifier.flatMap { TimeZone(identifier: $0) == nil ? nil : $0 }
        self.days = days
        self.performedLocalDay = performedLocalDay
        self.performedPrayerNames = performedPrayerNames
        self.quranSurahName = quranSurahName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? quranSurahName : nil
        self.quranAyah = quranAyah.flatMap { (1...286).contains($0) ? $0 : nil }
        self.adhkarReleased = adhkarReleased
        self.dailyTexts = dailyTexts
        self.hijriDayOffset = hijriDayOffset.map { min(2, max(-2, $0)) }
        self.quranAyahText = quranAyahText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? quranAyahText : nil
        let openers = (adhkarOpeners ?? [:]).filter {
            WaqarLockAdhkarSection(rawValue: $0.key) != nil && !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        self.adhkarOpeners = openers.isEmpty ? nil : openers
        let counted = (widgetAdhkar ?? [:]).filter { WaqarWidgetAdhkarSection(rawValue: $0.key) != nil && !$0.value.items.isEmpty }
        self.widgetAdhkar = counted.isEmpty ? nil : counted
    }

    /// D238: the counting widget's adhkar of `section`, if any were released.
    public func countedAdhkar(_ section: WaqarWidgetAdhkarSection) -> WaqarWidgetAdhkarList? { widgetAdhkar?[section.rawValue] }

    /// D185: the stored opening for `section`, if one was released.
    public func adhkarOpener(_ section: WaqarLockAdhkarSection) -> String? { adhkarOpeners?[section.rawValue] }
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
