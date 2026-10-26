import Foundation

/// Policy-only code. CoreLocation permission prompts must run in the native app
/// and follow Apple's progressive permission flow.
public enum WaqarLocationMode: String, Codable { case notChosen, manual, whileUsing, always }
public enum WaqarLocationEvent { case foreground, significantChangeInBackground, manualSelection }

public struct WaqarPrayerCity: Codable, Equatable {
    public let cityName: String
    public let latitude: Double
    public let longitude: Double
    public let timeZoneID: String
    public init(cityName: String, latitude: Double, longitude: Double, timeZoneID: String) {
        self.cityName = cityName; self.latitude = latitude; self.longitude = longitude; self.timeZoneID = timeZoneID
    }
    public var isValid: Bool {
        !cityName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        (-90...90).contains(latitude) && (-180...180).contains(longitude) &&
        TimeZone(identifier: timeZoneID) != nil
    }
}

public struct WaqarLocationDecision {
    public static func shouldAcceptLocation(mode: WaqarLocationMode, event: WaqarLocationEvent,
                                            candidate: WaqarPrayerCity?) -> Bool {
        guard candidate?.isValid == true else { return false }
        switch (mode, event) {
        case (.manual, .manualSelection), (.whileUsing, .foreground),
             (.always, .foreground), (.always, .significantChangeInBackground),
             (.always, .manualSelection), (.whileUsing, .manualSelection),
             (.notChosen, .manualSelection):
            return true
        default: return false
        }
    }

    public static func requiresPrayerRecalculation(previous: WaqarPrayerCity?,
                                                   next: WaqarPrayerCity) -> Bool {
        guard next.isValid else { return false }
        guard let old = previous else { return true }
        // Coordinate change > ~1km OR changed timezone/name. Avoid minute GPS jitter.
        return old.cityName != next.cityName || old.timeZoneID != next.timeZoneID ||
            abs(old.latitude - next.latitude) > 0.009 ||
            abs(old.longitude - next.longitude) > 0.012
    }
}
