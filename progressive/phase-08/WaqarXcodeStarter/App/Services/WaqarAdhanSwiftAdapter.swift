// Prayer-time calculation through the official Adhan Swift package (batoulapps/adhan-swift 1.5.0, MIT).
// Validated against the official KACST Umm al-Qura tables: docs/content/PRAYER_TIMETABLE_COMPARISON.md
// and AppTests/UmmAlQuraOfficialTimetableTests.swift.
import Foundation
import Adhan
import WaqarPrayerCore

public struct WaqarAdhanSwiftAdapter {
    public init() {}

    /// One local day of prayer times for `coordinates`, computed in `destinationTimeZone` (the
    /// location's own zone, never the device's). Returns nil when the sun does not rise or set
    /// that day (polar day/night) or the result is not a valid ordered day: nothing is invented.
    public func calculate(coordinates: WaqarCoordinates, date: Date, destinationTimeZone: TimeZone,
                          cityName: String?, method: WaqarCalculationMethod,
                          settings: WaqarCalculationSettings = .init()) -> WaqarDayCalculation? {
        let ramadan = method == .ummAlQura && Self.isRamadanUmmAlQura(date, timeZone: destinationTimeZone)
        guard let day = dayTimes(coordinates: coordinates, date: date, destinationTimeZone: destinationTimeZone,
                                 cityName: cityName, method: method, settings: settings,
                                 highLatitudeRule: settings.highLatitude, ramadanIsha: ramadan) else { return nil }
        return WaqarDayCalculation(day: day, method: method,
                                   highLatitudeApproximation: dependsOnHighLatitudeRule(coordinates: coordinates, date: date,
                                                                                        destinationTimeZone: destinationTimeZone,
                                                                                        method: method, settings: settings),
                                   ramadanIshaRule: ramadan)
    }

    /// Umm al-Qura with an explicit Ramadan flag (kept for the structural tests).
    public func calculate(coordinates: WaqarCoordinates, date: Date, destinationTimeZone: TimeZone,
                          cityName: String?, verifiedRamadanDay: Bool) -> WaqarPrayerDay? {
        dayTimes(coordinates: coordinates, date: date, destinationTimeZone: destinationTimeZone, cityName: cityName,
                 method: .ummAlQura, settings: .init(), highLatitudeRule: .automatic, ramadanIsha: verifiedRamadanDay)
    }

    /// Umm al-Qura's Ramadan rule (Isha = Maghrib + 120 min) follows the Umm al-Qura calendar month,
    /// exactly as the official tables do. This is a property of the METHOD, not proof that the user
    /// is fasting: iftar reminders still require the user's own fasting-day choice.
    public static func isRamadanUmmAlQura(_ date: Date, timeZone: TimeZone) -> Bool {
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.timeZone = timeZone
        return calendar.component(.month, from: localNoon(date, timeZone: timeZone)) == 9
    }

    // MARK: - Internals

    private func dayTimes(coordinates: WaqarCoordinates, date: Date, destinationTimeZone: TimeZone, cityName: String?,
                          method: WaqarCalculationMethod, settings: WaqarCalculationSettings,
                          highLatitudeRule: WaqarHighLatitudeRule, ramadanIsha: Bool) -> WaqarPrayerDay? {
        let noon = Self.localNoon(date, timeZone: destinationTimeZone)
        guard let computed = prayerTimes(coordinates: coordinates, noon: noon, timeZone: destinationTimeZone,
                                         method: method, settings: settings, highLatitudeRule: highLatitudeRule,
                                         ramadanIsha: ramadanIsha) else { return nil }
        let precautionary = method == .ummAlQura
        func entry(_ d: Date) -> Date { precautionary ? Self.roundedUp(d) : d }
        return WaqarPrayerDay(localDay: WaqarPrayerDay.dayString(for: noon, timeZone: destinationTimeZone),
                              timeZoneIdentifier: destinationTimeZone.identifier,
                              cityName: cityName,
                              times: [.fajr: entry(computed.fajr), .dhuhr: entry(computed.dhuhr), .asr: entry(computed.asr),
                                      .maghrib: entry(computed.maghrib), .isha: entry(computed.isha)],
                              sunrise: precautionary ? Self.roundedDown(computed.sunrise) : computed.sunrise)
    }

    private func prayerTimes(coordinates: WaqarCoordinates, noon: Date, timeZone: TimeZone,
                             method: WaqarCalculationMethod, settings: WaqarCalculationSettings,
                             highLatitudeRule: WaqarHighLatitudeRule, ramadanIsha: Bool) -> PrayerTimes? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: noon)
        var params = Self.adhanMethod(method).params
        params.madhab = settings.asr == .hanafi ? .hanafi : .shafi
        params.highLatitudeRule = Self.adhanRule(highLatitudeRule)
        if method == .ummAlQura {
            // The official KACST tables round prayer entries UP and sunrise DOWN (precaution: never
            // announce a prayer early or show the end of Fajr late). Adhan rounds to the nearest
            // minute, so take whole seconds here and round in `dayTimes`.
            params.rounding = .none
        }
        if ramadanIsha { params.adjustments.isha += 30 }
        return PrayerTimes(coordinates: Coordinates(latitude: coordinates.latitude, longitude: coordinates.longitude),
                           date: parts, calculationParameters: params)
    }

    /// True when Fajr or Isha changes with the high-latitude rule, i.e. twilight does not reach the
    /// method's angle at a normal time and the value is an approximation. Disclosed in the UI.
    private func dependsOnHighLatitudeRule(coordinates: WaqarCoordinates, date: Date, destinationTimeZone: TimeZone,
                                           method: WaqarCalculationMethod, settings: WaqarCalculationSettings) -> Bool {
        let noon = Self.localNoon(date, timeZone: destinationTimeZone)
        let results = [WaqarHighLatitudeRule.middleOfTheNight, .seventhOfTheNight, .twilightAngle].compactMap {
            prayerTimes(coordinates: coordinates, noon: noon, timeZone: destinationTimeZone, method: method,
                        settings: settings, highLatitudeRule: $0, ramadanIsha: false)
        }
        guard let first = results.first, results.count == 3 else { return true }
        return results.contains { $0.fajr != first.fajr || $0.isha != first.isha }
    }

    static func localNoon(_ date: Date, timeZone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
    }

    static func roundedUp(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded(.up) * 60)
    }

    static func roundedDown(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded(.down) * 60)
    }

    static func adhanMethod(_ method: WaqarCalculationMethod) -> CalculationMethod {
        switch method {
        case .ummAlQura: return .ummAlQura
        case .muslimWorldLeague: return .muslimWorldLeague
        case .egyptian: return .egyptian
        case .karachi: return .karachi
        case .dubai: return .dubai
        case .kuwait: return .kuwait
        case .qatar: return .qatar
        case .singapore: return .singapore
        case .turkey: return .turkey
        case .tehran: return .tehran
        case .northAmerica: return .northAmerica
        case .moonsightingCommittee: return .moonsightingCommittee
        }
    }

    static func adhanRule(_ rule: WaqarHighLatitudeRule) -> HighLatitudeRule? {
        switch rule {
        case .automatic: return nil   // Adhan's recommended rule for the latitude
        case .middleOfTheNight: return .middleOfTheNight
        case .seventhOfTheNight: return .seventhOfTheNight
        case .twilightAngle: return .twilightAngle
        }
    }
}
