import Foundation

/// Date keys are local Gregorian calendar days in the CURRENT prayer-location timezone.
/// Keep historical days; do not destroy yesterday when today's counters start at zero.
public enum WaqarDayKey {
    public static func make(_ date: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
}

public enum WaqarAdhkarPeriod: String, Codable { case morning, evening }

public struct WaqarAdhkarProgress: Codable, Equatable {
    /// Key: Gregorian YYYY-MM-DD in the prayer-location timezone; value: per-adhkar completed counts.
    public private(set) var morningByDay: [String: [String: Int]] = [:]
    public private(set) var eveningByDay: [String: [String: Int]] = [:]

    public init() {}

    public func value(for adhkarId: String, period: WaqarAdhkarPeriod, day: String) -> Int {
        (period == .morning ? morningByDay : eveningByDay)[day]?[adhkarId] ?? 0
    }

    public mutating func increment(adhkarId: String, period: WaqarAdhkarPeriod,
                                   day: String, targetRepetitions: Int) {
        guard !adhkarId.isEmpty, targetRepetitions > 0 else { return }
        if period == .morning {
            morningByDay[day, default: [:]][adhkarId] = min(targetRepetitions,
                (morningByDay[day]?[adhkarId] ?? 0) + 1)
        } else {
            eveningByDay[day, default: [:]][adhkarId] = min(targetRepetitions,
                (eveningByDay[day]?[adhkarId] ?? 0) + 1)
        }
    }
}

public struct WaqarQuranReadingPosition: Codable, Equatable {
    public let surahNumber: Int
    public let ayahNumber: Int
    public let pageNumber: Int
    /// A layout hint only: re-anchor at the ayah after text size/device changes.
    public let scrollAnchor: Double
    public let updatedAt: Date

    /// scrollAnchor is a normalized 0...1 reading-layout hint, not a pixel offset.
    /// Always re-anchor at surah/ayah when layout, font, or device size changes.
    public init(surahNumber: Int, ayahNumber: Int, pageNumber: Int, scrollAnchor: Double, updatedAt: Date) {
        self.surahNumber = surahNumber
        self.ayahNumber = ayahNumber
        self.pageNumber = pageNumber
        self.scrollAnchor = scrollAnchor
        self.updatedAt = updatedAt
    }
}

public struct WaqarKhatmaProgress: Codable, Equatable {
    public private(set) var confirmedPages: Set<Int> = []
    public init() {}

    /// Call ONLY from a deliberate user confirmation action. Never call from a scroll event.
    @discardableResult
    public mutating func confirmUserFinished(page: Int) -> Bool {
        guard (1...604).contains(page) else { return false }
        let (inserted, _) = confirmedPages.insert(page)
        return inserted
    }
    /// Undo of an accidental confirmation, again ONLY from a deliberate user action.
    @discardableResult
    public mutating func undoConfirmation(page: Int) -> Bool {
        confirmedPages.remove(page) != nil
    }
    public func isConfirmed(page: Int) -> Bool { confirmedPages.contains(page) }
    public var count: Int { confirmedPages.count }
    public var fraction: Double { Double(count) / 604.0 }
}

public struct WaqarPrayerPerformedLog: Codable, Equatable {
    /// Binary "performed" only; no timeliness, mosque, or congregational labels.
    public private(set) var performedByDay: [String: Set<String>] = [:]
    public init() {}

    public mutating func setPerformed(_ yes: Bool, prayer: String, day: String) {
        guard ["fajr", "dhuhr", "asr", "maghrib", "isha"].contains(prayer) else { return }
        if yes { performedByDay[day, default: []].insert(prayer) }
        else { performedByDay[day, default: []].remove(prayer) }
    }
    public func wasPerformed(prayer: String, day: String) -> Bool {
        performedByDay[day]?.contains(prayer) == true
    }
    /// Number of the five prayers recorded as performed on a local day (0...5).
    public func performedCount(day: String) -> Int {
        performedByDay[day]?.count ?? 0
    }
}
