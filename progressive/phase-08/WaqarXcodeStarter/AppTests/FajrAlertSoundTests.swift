import XCTest
import WaqarPrayerCore

/// D170: which bundled clip each notice plays. Only the reminder before Fajr plays the imam's
/// recording; the adhan keeps the user's chosen adhan; everything else the system sound.
final class FajrAlertSoundTests: XCTestCase {
    func testOnlyTheReminderBeforeFajrPlaysTheImamsRecording() {
        XCTAssertEqual(WaqarFajrAlertSound.clipName(kind: .beforePrayer, prayer: .fajr, adhanSound: .second), "waqar_fajr_alert")
        for prayer in [WaqarPrayer.dhuhr, .asr, .maghrib, .isha] {
            XCTAssertNil(WaqarFajrAlertSound.clipName(kind: .beforePrayer, prayer: prayer, adhanSound: .second), "\(prayer)")
        }
    }

    func testTheFajrAdhanStillPlaysTheChosenAdhan() {
        XCTAssertEqual(WaqarFajrAlertSound.clipName(kind: .adhan, prayer: .fajr, adhanSound: .second), "waqar_adhan_2")
        XCTAssertEqual(WaqarFajrAlertSound.clipName(kind: .adhan, prayer: .fajr, adhanSound: .first), "waqar_adhan")
        XCTAssertNil(WaqarFajrAlertSound.clipName(kind: .adhan, prayer: .fajr, adhanSound: .system))
    }

    func testOtherFajrNoticesKeepTheSystemSound() {
        for kind in [WaqarNoticeKind.iqama, .afterPrayer, .morningAdhkar, .lastThird] {
            XCTAssertNil(WaqarFajrAlertSound.clipName(kind: kind, prayer: .fajr, adhanSound: .first), kind.rawValue)
        }
    }
}
