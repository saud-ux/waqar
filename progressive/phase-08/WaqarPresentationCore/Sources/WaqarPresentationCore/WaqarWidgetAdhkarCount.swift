import Foundation
import WaqarWords

/// D238: one dhikr of the counting widget («ذكر ذكر», «29» and «32»): its released words, exactly as the
/// adhkar page shows them (never cut), and how many times it is said.
public struct WaqarWidgetDhikr: Codable, Equatable, Sendable {
    public let id: String
    public let text: String
    public let count: Int

    public init(id: String, text: String, count: Int) {
        self.id = id
        self.text = text
        self.count = max(1, count)
    }
}

/// The widget's adhkar of a section, and how many the section has in all, for «وباقي N في التطبيق».
public struct WaqarWidgetAdhkarList: Codable, Equatable, Sendable {
    public let items: [WaqarWidgetDhikr]
    public let total: Int

    public init(items: [WaqarWidgetDhikr], total: Int) {
        self.items = items
        self.total = max(total, items.count)
    }

    public var rest: Int { max(0, total - items.count) }
}

/// The two sections the counting widget follows.
public enum WaqarWidgetAdhkarSection: String, Codable, CaseIterable, Sendable {
    case morning
    case evening

    public var title: String { self == .morning ? tr("أذكار الصباح") : tr("أذكار المساء") }
    /// The adhkar page the widget opens.
    public var lockSection: WaqarLockAdhkarSection { self == .morning ? .morning : .evening }
}

/// The counting widget's own count (D238), kept in the App Group apart from the app's adhkar pages.
/// `period` names the morning or the evening it belongs to; a new period starts again from the first.
/// The same logic as Android's `WidgetAdhkarCount` (android/core/.../WidgetData.kt).
public struct WaqarWidgetAdhkarCount: Codable, Equatable, Sendable {
    public static let storageKey = "waqar.widget.adhkarCount.v1"

    public var period: String
    public var left: [Int]
    public var at: Int

    public init(period: String, left: [Int], at: Int = 0) {
        self.period = period
        self.left = left
        self.at = at
    }

    public var done: Bool { !left.isEmpty && left.allSatisfy { $0 <= 0 } }

    /// One tap on the big button. At zero it moves on to the next one not finished, after it in order.
    public func counted() -> WaqarWidgetAdhkarCount {
        guard !left.isEmpty, !done else { return self }
        var now = left
        let i = min(max(at, 0), now.count - 1)
        if now[i] > 0 { now[i] -= 1 }
        if now[i] > 0 { return WaqarWidgetAdhkarCount(period: period, left: now, at: i) }
        let next = (1...now.count).map { (i + $0) % now.count }.first { now[$0] > 0 } ?? i
        return WaqarWidgetAdhkarCount(period: period, left: now, at: next)
    }

    /// The arrows. A finished dhikr that is reached this way starts again.
    public func moved(_ step: Int, counts: [Int]) -> WaqarWidgetAdhkarCount {
        guard !left.isEmpty else { return self }
        let n = left.count
        let i = (((at + step) % n) + n) % n
        var now = left
        if now[i] <= 0 { now[i] = counts.indices.contains(i) ? counts[i] : 1 }
        return WaqarWidgetAdhkarCount(period: period, left: now, at: i)
    }

    /// Morning from Fajr until Asr, evening from Asr until the next Fajr, in the prayer location's zone
    /// (before Fajr belongs to the evening of the day before). Without the day's times the clock decides:
    /// morning from 4 am to 3 pm.
    public static func section(at now: Date, snapshot: WaqarWidgetSnapshot?) -> (section: WaqarWidgetAdhkarSection, period: String) {
        let zone = snapshot.flatMap(WaqarWidgetTimeline.timeZone(of:)) ?? .current
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = snapshot.flatMap { WaqarWidgetTimeline.today(in: $0, at: now) }
        let fajr = day?.prayers.first { $0.name == "الفجر" }?.time
        let asr = day?.prayers.first { $0.name == "العصر" }?.time
        let morning: Bool
        let beforeDawn: Bool
        if let fajr, let asr {
            morning = now >= fajr && now < asr
            beforeDawn = now < fajr
        } else {
            let hour = calendar.component(.hour, from: now)
            morning = (4...14).contains(hour)
            beforeDawn = hour < 4
        }
        let dayDate = beforeDawn ? (calendar.date(byAdding: .day, value: -1, to: now) ?? now) : now
        let section: WaqarWidgetAdhkarSection = morning ? .morning : .evening
        return (section, section.rawValue + "/" + WaqarWidgetTimeline.dayString(dayDate, timeZone: zone))
    }

    /// The count for `period`: the saved one, or a new one from the first dhikr.
    public static func current(stored: WaqarWidgetAdhkarCount?, period: String, list: WaqarWidgetAdhkarList) -> WaqarWidgetAdhkarCount {
        let counts = list.items.map(\.count)
        if let stored, stored.period == period, stored.left.count == counts.count { return stored }
        return WaqarWidgetAdhkarCount(period: period, left: counts, at: 0)
    }

    public static func load(from defaults: UserDefaults?) -> WaqarWidgetAdhkarCount? {
        guard let data = defaults?.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(WaqarWidgetAdhkarCount.self, from: data)
    }

    @discardableResult
    public static func save(_ count: WaqarWidgetAdhkarCount, to defaults: UserDefaults?) -> Bool {
        guard let defaults, let data = try? JSONEncoder().encode(count) else { return false }
        defaults.set(data, forKey: storageKey)
        return true
    }
}

/// D238: what the listening widgets («قرّاؤك» and the small one) show, written by the app to the App
/// Group whenever the recitation starts, pauses or changes. Names are in the language on screen.
public struct WaqarWidgetListening: Codable, Equatable, Sendable {
    public static let storageKey = "waqar.widget.listening.v1"
    /// The five reciters of the approved design, in its order.
    public static let reciters = ["yasser_aldossary", "maher_almuaiqly", "badr_alturki", "ali_jaber", "muhammad_alminshawi"]
    /// Al-Kahf, Ya-Sin and Al-Mulk when fewer favourites are kept.
    public static let defaultFavorites = [18, 36, 67]

    public struct Surah: Codable, Equatable, Sendable {
        public let number: Int
        public let name: String
        public init(number: Int, name: String) { self.number = number; self.name = name }
    }

    public var reciterKey: String
    public var reciterName: String
    public var surah: Int
    public var surahName: String
    public var playing: Bool
    /// Something was listened to before (the label says «كمّل الاستماع» rather than «ابدأ الاستماع»).
    public var started: Bool
    public var position: Double
    public var duration: Double
    public var measuredAt: Date
    public var favorites: [Surah]
    /// The full names of the five reciters, by key, for VoiceOver.
    public var reciterNames: [String: String]
    /// D243: the five in the control panel's order, without the ones it hides; nil is the design's order.
    public var order: [String]? = nil

    public init(reciterKey: String, reciterName: String, surah: Int, surahName: String, playing: Bool, started: Bool,
                position: Double, duration: Double, measuredAt: Date, favorites: [Surah], reciterNames: [String: String]) {
        self.reciterKey = reciterKey
        self.reciterName = reciterName
        self.surah = surah
        self.surahName = surahName
        self.playing = playing
        self.started = started
        self.position = max(0, position)
        self.duration = max(0, duration)
        self.measuredAt = measuredAt
        self.favorites = favorites
        self.reciterNames = reciterNames
    }

    /// Where the recitation is at `date`: it moves on by itself while playing.
    public func position(at date: Date) -> Double {
        guard playing, duration > 0 else { return min(position, duration > 0 ? duration : position) }
        return min(duration, position + max(0, date.timeIntervalSince(measuredAt)))
    }

    public func fraction(at date: Date) -> Double { duration > 0 ? min(1, max(0, position(at: date) / duration)) : 0 }

    /// When the surah ends, while it plays.
    public var endsAt: Date? {
        guard playing, duration > 0 else { return nil }
        return measuredAt.addingTimeInterval(max(0, duration - position))
    }

    public static func load(from defaults: UserDefaults?) -> WaqarWidgetListening? {
        guard let data = defaults?.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(WaqarWidgetListening.self, from: data)
    }

    @discardableResult
    public static func save(_ state: WaqarWidgetListening, to defaults: UserDefaults?) -> Bool {
        guard let defaults, let data = try? JSONEncoder().encode(state) else { return false }
        defaults.set(data, forKey: storageKey)
        return true
    }
}
