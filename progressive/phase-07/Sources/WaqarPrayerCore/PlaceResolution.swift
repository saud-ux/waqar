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

    /// The same place called `name` (the language changed, D215).
    public func named(_ name: String?) -> WaqarResolvedPlace {
        WaqarResolvedPlace(latitude: latitude, longitude: longitude, timeZoneIdentifier: timeZoneIdentifier,
                           countryCode: countryCode, cityName: name, source: source, resolvedAt: resolvedAt)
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
    /// Offline near a time-zone border (or the device's zone disagrees): the zone is not guessed.
    case timeZoneAmbiguous
    case invalidCoordinates
}

public enum WaqarPlaceResolution: Equatable, Sendable {
    case resolved(WaqarResolvedPlace)
    case unavailable(WaqarPlaceUnavailableReason)
}

/// Decides the time zone for GPS coordinates WITHOUT ever substituting the device's zone.
/// 1. Apple's reverse geocoder (accurate, needs network).
/// 2. Offline: the nearest bundled city within `nearestCityMaximumKm` lends its IANA zone, but only
///    when that cannot be a border mistake:
///    - every bundled city up to `borderMarginKm` farther away keeps the same clock (same UTC
///      offset now and the same next daylight-saving change), and
///    - the device's own zone, when known, does not contradict it. The device zone can only VETO a
///      guess; it is never used as the answer.
///    Otherwise the result is `.timeZoneAmbiguous` and the app asks for a city (or a connection).
///    The country is kept only when all those neighbours share it or the user is in the town itself;
///    otherwise it is unknown, so no country's default method is applied by mistake.
///    The city name is used only within `nearestCityNameMaximumKm` (else the approved D5 wording).
/// 3. Otherwise unavailable: the app asks for a manual city instead of showing times.
public enum WaqarTimeZoneResolver {
    public static let nearestCityMaximumKm = 75.0
    public static let nearestCityNameMaximumKm = 15.0
    public static let borderMarginKm = 100.0
    /// The radius the caller should search for `nearbyCities`.
    public static var searchRadiusKm: Double { nearestCityMaximumKm + borderMarginKm }

    public static func resolve(latitude: Double, longitude: Double,
                               geocodedTimeZone: String?, geocodedCountry: String?, geocodedName: String?,
                               nearbyCities: [(city: WaqarCity, distanceKm: Double)],
                               deviceTimeZone: TimeZone?, now: Date) -> WaqarPlaceResolution {
        guard WaqarCoordinates(latitude: latitude, longitude: longitude) != nil else { return .unavailable(.invalidCoordinates) }
        if let zone = geocodedTimeZone, TimeZone(identifier: zone) != nil {
            let name = geocodedName?.trimmingCharacters(in: .whitespacesAndNewlines)
            return .resolved(WaqarResolvedPlace(latitude: latitude, longitude: longitude, timeZoneIdentifier: zone,
                                                countryCode: geocodedCountry?.uppercased(),
                                                cityName: name?.isEmpty == false ? name : nil,
                                                source: .geocoder, resolvedAt: now))
        }
        let sorted = nearbyCities.filter { $0.distanceKm.isFinite && $0.distanceKm >= 0 }.sorted { $0.distanceKm < $1.distanceKm }
        guard let nearest = sorted.first, nearest.distanceKm <= nearestCityMaximumKm,
              let zone = TimeZone(identifier: nearest.city.timeZoneIdentifier) else { return .unavailable(.timeZoneUnknown) }
        let neighbours = sorted.filter { $0.distanceKm <= nearest.distanceKm + borderMarginKm }
        for neighbour in neighbours {
            guard let other = TimeZone(identifier: neighbour.city.timeZoneIdentifier),
                  sameClock(zone, other, at: now) else { return .unavailable(.timeZoneAmbiguous) }
        }
        if let device = deviceTimeZone, !sameClock(zone, device, at: now) { return .unavailable(.timeZoneAmbiguous) }
        let inTown = nearest.distanceKm <= nearestCityNameMaximumKm
        let oneCountry = Set(neighbours.map { $0.city.countryCode }).count == 1
        return .resolved(WaqarResolvedPlace(latitude: latitude, longitude: longitude,
                                            timeZoneIdentifier: nearest.city.timeZoneIdentifier,
                                            countryCode: oneCountry || inTown ? nearest.city.countryCode : nil,
                                            cityName: inTown ? nearest.city.displayName : nil,
                                            source: .nearestCity, resolvedAt: now))
    }

    /// Two zones give the same local clock for the next days: same identifier, or the same UTC
    /// offset now and the same next daylight-saving transition.
    public static func sameClock(_ a: TimeZone, _ b: TimeZone, at now: Date) -> Bool {
        a.identifier == b.identifier
            || (a.secondsFromGMT(for: now) == b.secondsFromGMT(for: now)
                && a.nextDaylightSavingTimeTransition(after: now) == b.nextDaylightSavingTimeTransition(after: now))
    }
}
