import Foundation
import WaqarWords

public enum WaqarPrayer: String, CaseIterable, Codable, Hashable, Sendable {
    case fajr, dhuhr, asr, maghrib, isha

    /// Its name in the language on screen. `arabicName` is the one stored and compared.
    public var title: String { tr(arabicName) }

    public var arabicName: String {
        switch self {
        case .fajr: return "الفجر"
        case .dhuhr: return "الظهر"
        case .asr: return "العصر"
        case .maghrib: return "المغرب"
        case .isha: return "العشاء"
        }
    }
}

public struct WaqarCoordinates: Codable, Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public init?(latitude: Double, longitude: Double) {
        guard latitude.isFinite && longitude.isFinite && (-90...90).contains(latitude) && (-180...180).contains(longitude) else { return nil }
        self.latitude = latitude
        self.longitude = longitude
    }

    public func distanceMeters(to other: WaqarCoordinates) -> Double {
        let r = 6_371_000.0
        let p1 = latitude * .pi / 180
        let p2 = other.latitude * .pi / 180
        let dp = (other.latitude - latitude) * .pi / 180
        let dl = (other.longitude - longitude) * .pi / 180
        let a = pow(sin(dp / 2), 2) + cos(p1) * cos(p2) * pow(sin(dl / 2), 2)
        return 2 * r * asin(min(1, sqrt(a)))
    }
}

public struct WaqarPrayerDay: Sendable {
    public let localDay: String // Gregorian YYYY-MM-DD in location's time zone
    public let timeZoneIdentifier: String
    public let cityName: String?
    public let times: [WaqarPrayer: Date]
    public let sunrise: Date?

    public init?(localDay: String, timeZoneIdentifier: String, cityName: String?, times: [WaqarPrayer: Date], sunrise: Date? = nil) {
        guard let tz = TimeZone(identifier: timeZoneIdentifier), Self.validDay(localDay), times.count == WaqarPrayer.allCases.count else { return nil }
        guard WaqarPrayer.allCases.allSatisfy({ times[$0] != nil }) else { return nil }
        let ordered = WaqarPrayer.allCases.compactMap { times[$0] }
        guard zip(ordered, ordered.dropFirst()).allSatisfy({ $0 < $1 }) else { return nil }
        guard ordered.allSatisfy({ Self.dayString(for: $0, timeZone: tz) == localDay }) else { return nil }
        if let sunrise = sunrise {
            guard sunrise > ordered[0] && sunrise < ordered[1] else { return nil }
        }
        self.localDay = localDay
        self.timeZoneIdentifier = timeZoneIdentifier
        self.cityName = cityName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? cityName!.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        self.times = times
        self.sunrise = sunrise
    }

    private static func validDay(_ value: String) -> Bool {
        guard value.count == 10 else { return false }
        let parts = value.split(separator: "-")
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return false }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let dc = DateComponents(year: y, month: m, day: d)
        guard let date = cal.date(from: dc) else { return false }
        return cal.dateComponents([.year, .month, .day], from: date) == dc
    }

    public static func dayString(for date: Date, timeZone: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    public var isFriday: Bool {
        guard let tz = TimeZone(identifier: timeZoneIdentifier), let date = times[.dhuhr] else { return false }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.component(.weekday, from: date) == 6
    }
}
