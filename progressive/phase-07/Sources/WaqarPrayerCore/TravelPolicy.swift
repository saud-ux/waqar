import Foundation

public enum WaqarLocationAuthorization: String, Codable, Sendable {
    case notDetermined, whenInUse, always, denied, restricted
}
public enum WaqarLocationEvent: Sendable {
    case openedApp, significantChangeBackground, manualSelection
}
public struct WaqarLocationFix: Sendable {
    public let coordinates: WaqarCoordinates
    public let timestamp: Date
    public let accuracyMeters: Double
    public let timeZoneIdentifier: String?
    public let cityName: String?
    public init(coordinates: WaqarCoordinates, timestamp: Date, accuracyMeters: Double, timeZoneIdentifier: String? = nil, cityName: String? = nil) {
        self.coordinates = coordinates
        self.timestamp = timestamp
        self.accuracyMeters = accuracyMeters
        self.timeZoneIdentifier = timeZoneIdentifier
        self.cityName = cityName
    }
}
public enum WaqarLocationUpdateDecision: Equatable, Sendable {
    case acceptAndRecalculate
    case ignoreNoPermission
    case ignoreBackgroundNotAllowed
    case ignoreStaleOrInaccurate
    case ignoreSmallChange
    case ignoreManualMode
}

public struct WaqarLocationPolicy: Sendable {
    public var travelThresholdMeters: Double = 10_000
    public var maximumFixAgeSeconds: TimeInterval = 15 * 60
    public var maximumAccuracyMeters: Double = 5_000
    public init() {}

    public func decide(authorization: WaqarLocationAuthorization,
                       event: WaqarLocationEvent,
                       manualCitySelected: Bool,
                       previous: WaqarLocationFix?,
                       candidate: WaqarLocationFix,
                       now: Date) -> WaqarLocationUpdateDecision {
        if case .manualSelection = event { return .acceptAndRecalculate }
        if manualCitySelected { return .ignoreManualMode }
        guard authorization == .always || authorization == .whenInUse else { return .ignoreNoPermission }
        if case .significantChangeBackground = event, authorization != .always { return .ignoreBackgroundNotAllowed }
        guard candidate.accuracyMeters.isFinite, candidate.accuracyMeters >= 0,
              candidate.accuracyMeters <= maximumAccuracyMeters,
              candidate.timestamp <= now.addingTimeInterval(60),
              now.timeIntervalSince(candidate.timestamp) <= maximumFixAgeSeconds else { return .ignoreStaleOrInaccurate }
        guard let previous else { return .acceptAndRecalculate }
        if let oldTZ = previous.timeZoneIdentifier, let newTZ = candidate.timeZoneIdentifier,
           oldTZ != newTZ { return .acceptAndRecalculate }
        return previous.coordinates.distanceMeters(to: candidate.coordinates) >= travelThresholdMeters ? .acceptAndRecalculate : .ignoreSmallChange
    }
}
