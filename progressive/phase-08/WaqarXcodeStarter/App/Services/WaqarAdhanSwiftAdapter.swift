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
        if method == .morocco {
            let t = Self.moroccoTimes(computed, coordinates: coordinates, noon: noon, timeZone: destinationTimeZone)
            return WaqarPrayerDay(localDay: WaqarPrayerDay.dayString(for: noon, timeZone: destinationTimeZone),
                                  timeZoneIdentifier: destinationTimeZone.identifier, cityName: cityName,
                                  times: [.fajr: t.fajr, .dhuhr: t.dhuhr, .asr: t.asr, .maghrib: t.maghrib, .isha: t.isha],
                                  sunrise: t.sunrise)
        }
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
        var params = method == .morocco ? Self.moroccoParameters : Self.adhanMethod(method).params
        params.madhab = settings.asr == .hanafi ? .hanafi : .shafi
        params.highLatitudeRule = Self.adhanRule(highLatitudeRule)
        if method == .ummAlQura || method == .morocco {
            // Morocco: whole seconds too; `moroccoTimes` applies the ministry's rules and rounds.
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
        // D179: the Moonsighting Committee method ignores the high-latitude rule. Below 55° it uses its
        // own seasonal twilight model (observation-based, not a latitude fallback); from 55° north
        // (most of Scotland) Fajr and Isha are always one seventh of the night, an approximation.
        if method == .moonsightingCommittee { return coordinates.latitude >= 55 }   // exactly Adhan's own test
        let noon = Self.localNoon(date, timeZone: destinationTimeZone)
        func times(_ rule: WaqarHighLatitudeRule) -> PrayerTimes? {
            prayerTimes(coordinates: coordinates, noon: noon, timeZone: destinationTimeZone, method: method,
                        settings: settings, highLatitudeRule: rule, ramadanIsha: false)
        }
        guard let active = times(settings.highLatitude), let middle = times(.middleOfTheNight),
              let seventh = times(.seventhOfTheNight), let angle = times(.twilightAngle) else { return true }
        // Middle of the night is the loosest limit, so it keeps the twilight-angle time whenever one exists.
        // The other rules can bind even in Saudi summers (seventh of the night ≈ 88 min < Fajr ≈ 90 min before
        // sunrise), so only the ACTIVE rule may count. With no angle time at all, all three rules disagree.
        let movedByActiveRule = active.fajr != middle.fajr || active.isha != middle.isha
        let noTwilightTime = (middle.fajr != seventh.fajr && middle.fajr != angle.fajr)
            || (middle.isha != seventh.isha && middle.isha != angle.isha)
        return movedByActiveRule || noTwilightTime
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

    // MARK: - Morocco (D147)

    /// Morocco's Ministry of Habous publishes tables, not its method. The rules below were checked
    /// against the ministry's own published tables for October and November 2026 (habous.gov.ma,
    /// 41 cities × 61 days, 2501 days) with the same arithmetic in Python (Adhan's algorithm):
    /// Fajr 19°, Isha 17°, Dhuhr at transit + 5 min, Asr standard, and sunrise and Maghrib at a horizon
    /// that deepens with the ground's height. Seconds are added so that NO time is ever earlier than
    /// the ministry's (and sunrise never later): Fajr, Dhuhr, Asr and Isha are on the minute or
    /// 1 minute later; Maghrib 0–3 minutes later; sunrise 0–3 minutes earlier.
    static var moroccoParameters: CalculationParameters {
        // Adhan 1.5.0 has no public angle initialiser: start from `.other` and set the angles.
        var params = CalculationMethod.other.params
        params.fajrAngle = 19
        params.ishaAngle = 17
        return params
    }

    static let moroccoDhuhrSeconds: TimeInterval = 5 * 60 + 20
    static let moroccoAsrSeconds: TimeInterval = 60
    static let moroccoIshaSeconds: TimeInterval = 23
    /// Depression of the ministry's horizon in arc minutes: base + factor × √(height in metres).
    /// Adhan computes sunrise and sunset at 50′.
    static let moroccoSunriseHorizon = (base: 102.0, perRootMetre: 1.48)
    static let moroccoMaghribHorizon = (base: 110.0, perRootMetre: 1.28)

    /// Ground height for a place in Morocco, in metres (GPS altitude, else the nearest bundled place).
    /// Set by `WaqarSession`; 0 when unknown.
    static var moroccoElevation: (WaqarCoordinates) -> Double = { _ in 0 }
    /// The last accurate GPS altitude and where it was measured (set by `WaqarSession`).
    static var moroccoGPSAltitude: (coordinates: WaqarCoordinates, metres: Double)?

    static func moroccoTimes(_ t: PrayerTimes, coordinates: WaqarCoordinates, noon: Date, timeZone: TimeZone)
        -> (fajr: Date, sunrise: Date, dhuhr: Date, asr: Date, maghrib: Date, isha: Date) {
        let transit = t.dhuhr   // Adhan's Dhuhr is the transit itself (no adjustment, no rounding here)
        let height = max(0, moroccoElevation(coordinates))
        let declination = solarDeclination(noon: noon, timeZone: timeZone)
        func moved(_ time: Date, horizon: (base: Double, perRootMetre: Double), later: Bool) -> Date {
            let depression = horizon.base + horizon.perRootMetre * height.squareRoot()
            let hourAngle = abs(time.timeIntervalSince(transit)) / 3600 * 15 * .pi / 180
            // How fast the sun's altitude changes there, in degrees per minute.
            let rate = 0.25 * cos(coordinates.latitude * .pi / 180) * cos(declination) * sin(hourAngle)
            guard rate > 0 else { return time }
            let minutes = min(max((depression - 50) / 60 / rate, 0), 15)
            return time.addingTimeInterval((later ? 1 : -1) * minutes * 60)
        }
        return (fajr: nearestMinute(t.fajr),
                sunrise: nearestMinute(moved(t.sunrise, horizon: moroccoSunriseHorizon, later: false)),
                dhuhr: nearestMinute(transit.addingTimeInterval(moroccoDhuhrSeconds)),
                asr: nearestMinute(t.asr.addingTimeInterval(moroccoAsrSeconds)),
                maghrib: nearestMinute(moved(t.maghrib, horizon: moroccoMaghribHorizon, later: true)),
                isha: nearestMinute(t.isha.addingTimeInterval(moroccoIshaSeconds)))
    }

    /// The sun's declination at local noon, in radians (low-precision solar formula, ±0.01°).
    static func solarDeclination(noon: Date, timeZone: TimeZone) -> Double {
        let n = noon.timeIntervalSince1970 / 86400 + 2440587.5 - 2451545.0
        let g = (357.529 + 0.98560028 * n).truncatingRemainder(dividingBy: 360) * .pi / 180
        let q = (280.459 + 0.98564736 * n).truncatingRemainder(dividingBy: 360)
        let l = (q + 1.915 * sin(g) + 0.020 * sin(2 * g)) * .pi / 180
        let e = (23.439 - 0.00000036 * n) * .pi / 180
        return asin(sin(e) * sin(l))
    }

    static func nearestMinute(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded() * 60)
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
        case .morocco: return .other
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
