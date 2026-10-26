// iOS/Xcode integration example. Requires the official SPM dependency:
// https://github.com/batoulapps/adhan-swift.git (product: Adhan, MIT)
// NOT compiled by Linux Swift Package tests; compile and validate in Xcode.
import Foundation
import Adhan
import WaqarPrayerCore

public struct WaqarAdhanSwiftAdapter {
    public init() {}

    /// External code must supply the actual destination time zone and VERIFIED Ramadan dates.
    /// Validate against published local tables before distributing to users.
    public func calculate(coordinates: WaqarCoordinates, date: Date,
                          destinationTimeZone: TimeZone, cityName: String?,
                          verifiedRamadanDay: Bool) -> WaqarPrayerDay? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = destinationTimeZone
        let dateParts = cal.dateComponents([.year, .month, .day], from: date)
        var params = CalculationMethod.ummAlQura.params
        // Adhan-Swift docs: Isha 90 min after Maghrib, +30 min adjustment in Ramadan.
        // Ramadan status MUST be verified in the local Islamic calendar, never inferred from month number.
        if verifiedRamadanDay { params.adjustments.isha += 30 }
        guard let computed = PrayerTimes(coordinates: Coordinates(latitude: coordinates.latitude,
                                                                  longitude: coordinates.longitude),
                                         date: dateParts, calculationParameters: params) else { return nil }
        return WaqarPrayerDay(localDay: WaqarPrayerDay.dayString(for: date, timeZone: destinationTimeZone),
                              timeZoneIdentifier: destinationTimeZone.identifier,
                              cityName: cityName,
                              times: [.fajr: computed.fajr, .dhuhr: computed.dhuhr, .asr: computed.asr,
                                      .maghrib: computed.maghrib, .isha: computed.isha],
                              sunrise: computed.sunrise)
    }
}
