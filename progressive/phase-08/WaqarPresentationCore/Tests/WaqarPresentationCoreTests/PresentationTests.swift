import XCTest
@testable import WaqarPresentationCore

final class PresentationTests: XCTestCase {
    func testWidgetDeepLinksOpenTheirTabs() {
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://quran")!), .quran)
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://adhkar")!), .adhkar)
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://prayer")!), .prayer)
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://qibla")!), .prayer)
    }
    func testUnknownWaqarHostFallsBackToHome() {
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://unknown")!), .home)
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar:")!), .home)
    }
    func testForeignSchemesAreIgnored() {
        XCTAssertNil(WaqarTab.forDeepLink(URL(string: "https://quran")!))
        XCTAssertNil(WaqarTab.forDeepLink(URL(string: "mailto:quran@example.org")!))
    }
    func testApprovedAppGroupIdentifier() {
        XCTAssertEqual(WaqarWidgetStorage.appGroup, "group.com.saudux.waqar")
    }
    func testFiveTabsAndLabels() {
        XCTAssertEqual(WaqarTab.allCases.map(\.arabicTitle), ["الرئيسية", "القرآن", "الأذكار", "الصلاة", "المزيد"])
        XCTAssertEqual(Set(WaqarTab.allCases.map(\.id)).count, 5)
    }
    func testUnknownPrayerRemainsUnknown() {
        let s = WaqarWidgetSnapshot(savedAt: .now)
        XCTAssertFalse(s.hasValidFuturePrayer(relativeTo: .now))
        XCTAssertNil(s.quranPage)
        XCTAssertNil(s.city)
    }
    func testNeverRenderExpiredPrayer() {
        let now = Date()
        let s = WaqarWidgetSnapshot(savedAt: now, nextPrayerArabicName: "الظهر", nextPrayerDate: now.addingTimeInterval(-60))
        XCTAssertFalse(s.hasValidFuturePrayer(relativeTo: now))
    }
    func testAcceptFuturePrayer() {
        let now = Date()
        let s = WaqarWidgetSnapshot(savedAt: now, nextPrayerArabicName: "العصر", nextPrayerDate: now.addingTimeInterval(600))
        XCTAssertTrue(s.hasValidFuturePrayer(relativeTo: now))
    }
    func testKhatmaProgressClamped() {
        XCTAssertEqual(WaqarWidgetSnapshot(savedAt: .now, khatmaPagesConfirmed: 605).khatmaPagesConfirmed, 604)
        XCTAssertEqual(WaqarWidgetSnapshot(savedAt: .now, khatmaPagesConfirmed: -1).khatmaPagesConfirmed, 0)
    }
    func testQuranPageNotInvented() {
        XCTAssertNil(WaqarWidgetSnapshot(savedAt: .now, quranPage: 605).quranPage)
        XCTAssertEqual(WaqarWidgetSnapshot(savedAt: .now, quranPage: 604).quranPage, 604)
    }
    func testSerializationRoundtrip() throws {
        let s = WaqarWidgetSnapshot(savedAt: Date(timeIntervalSince1970: 123), city: "الرياض", quranPage: 3, khatmaPagesConfirmed: 4)
        let encoded = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(WaqarWidgetSnapshot.self, from: encoded), s)
    }
    func testStorageWithIsolatedDefaults() {
        let suiteName = "test.waqar.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let s = WaqarWidgetSnapshot(savedAt: .now, city: "الرياض")
        XCTAssertTrue(WaqarWidgetStorage.save(s, to: defaults))
        XCTAssertEqual(WaqarWidgetStorage.load(from: defaults), s)
        XCTAssertFalse(WaqarWidgetStorage.save(s, to: nil))
    }
    func testDhikrCountsNeverNegative() {
        let s = WaqarWidgetSnapshot(savedAt: .now, morningDhikrCompleted: -2, eveningDhikrCompleted: -3)
        XCTAssertEqual(s.morningDhikrCompleted, 0)
        XCTAssertEqual(s.eveningDhikrCompleted, 0)
    }
}
