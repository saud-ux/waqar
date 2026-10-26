import Foundation

/// How the user's prayer location is chosen. Manual selection is kept while travelling until the
/// user switches back to automatic (decision D10; WaqarLocationPolicy.ignoreManualMode).
public enum WaqarLocationMode: Codable, Equatable, Sendable {
    case automatic
    case manualCity(id: Int)
}

public enum WaqarPlaceSource: String, Codable, Sendable {
    case manualCity       // a bundled city chosen by the user
    case geocoder         // GPS + Apple reverse geocoding (needs network)
    case nearestCity      // GPS + nearest bundled city (offline fallback)
}

/// Where prayer times are calculated: coordinates plus the location's own IANA time zone.
public struct WaqarResolvedPlace: Codable, Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let timeZoneIdentifier: String
    public let countryCode: String?
    /// Name used in the UI and in notifications. nil when it is not reliable, so notifications
    /// use the approved unknown-city wording (decision D5) instead of a guessed name.
    public let cityName: String?
    public let source: WaqarPlaceSource
    public let resolvedAt: Date

    public init(latitude: Double, longitude: Double, timeZoneIdentifier: String, countryCode: String?,
                cityName: String?, source: WaqarPlaceSource, resolvedAt: Date) {
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneIdentifier = timeZoneIdentifier
        self.countryCode = countryCode
        self.cityName = cityName
        self.source = source
        self.resolvedAt = resolvedAt
    }

    public var coordinates: WaqarCoordinates? { WaqarCoordinates(latitude: latitude, longitude: longitude) }
    public var timeZone: TimeZone? { TimeZone(identifier: timeZoneIdentifier) }

    /// A GPS place is stored for relaunch at about 1 km precision only (privacy; no history).
    public func roundedForStorage() -> WaqarResolvedPlace {
        func round2(_ v: Double) -> Double { (v * 100).rounded() / 100 }
        guard source != .manualCity else { return self }
        return WaqarResolvedPlace(latitude: round2(latitude), longitude: round2(longitude),
                                  timeZoneIdentifier: timeZoneIdentifier, countryCode: countryCode,
                                  cityName: cityName, source: source, resolvedAt: resolvedAt)
    }

    public static func manual(_ city: WaqarCity, at date: Date) -> WaqarResolvedPlace {
        WaqarResolvedPlace(latitude: city.latitude, longitude: city.longitude,
                           timeZoneIdentifier: city.timeZoneIdentifier, countryCode: city.countryCode,
                           cityName: city.displayName, source: .manualCity, resolvedAt: date)
    }
}

public enum WaqarPlaceUnavailableReason: String, Equatable, Sendable {
    /// No geocoder answer (offline) and no bundled city close enough to borrow its zone.
    case timeZoneUnknown
    case invalidCoordinates
}

public enum WaqarPlaceResolution: Equatable, Sendable {
    case resolved(WaqarResolvedPlace)
    case unavailable(WaqarPlaceUnavailableReason)
}

/// Decides the time zone for GPS coordinates WITHOUT ever substituting the device's zone.
/// 1. Apple's reverse geocoder (accurate, needs network).
/// 2. Offline: the nearest bundled city within `nearestCityMaximumKm` lends its IANA zone and
///    country. Its name is used only within `nearestCityNameMaximumKm`; otherwise the name is
///    unknown and notifications use the approved fallback (D5).
/// 3. Otherwise unavailable: the app asks for a manual city instead of showing times.
/// Known limit: near a time-zone border the nearest city can be across it (documented in
/// docs/content/LOCATION_PRIVACY_REVIEW.md). The geocoder result replaces it when online.
public enum WaqarTimeZoneResolver {
    public static let nearestCityMaximumKm = 75.0
    public static let nearestCityNameMaximumKm = 15.0

    public static func resolve(latitude: Double, longitude: Double,
                               geocodedTimeZone: String?, geocodedCountry: String?, geocodedName: String?,
                               nearestCity: (city: WaqarCity, distanceKm: Double)?,
                               now: Date) -> WaqarPlaceResolution {
        guard WaqarCoordinates(latitude: latitude, longitude: longitude) != nil else { return .unavailable(.invalidCoordinates) }
        if let zone = geocodedTimeZone, TimeZone(identifier: zone) != nil {
            let name = geocodedName?.trimmingCharacters(in: .whitespacesAndNewlines)
            return .resolved(WaqarResolvedPlace(latitude: latitude, longitude: longitude, timeZoneIdentifier: zone,
                                                countryCode: geocodedCountry?.uppercased(),
                                                cityName: name?.isEmpty == false ? name : nil,
                                                source: .geocoder, resolvedAt: now))
        }
        if let near = nearestCity, near.distanceKm.isFinite, near.distanceKm <= nearestCityMaximumKm,
           TimeZone(identifier: near.city.timeZoneIdentifier) != nil {
            return .resolved(WaqarResolvedPlace(latitude: latitude, longitude: longitude,
                                                timeZoneIdentifier: near.city.timeZoneIdentifier,
                                                countryCode: near.city.countryCode,
                                                cityName: near.distanceKm <= nearestCityNameMaximumKm ? near.city.displayName : nil,
                                                source: .nearestCity, resolvedAt: now))
        }
        return .unavailable(.timeZoneUnknown)
    }
}
