import XCTest
import WaqarLocalStateCore
import WaqarPresentationCore

/// Local persistence and day boundaries on the iOS Simulator file system and time-zone data.
final class LocalStateOnDeviceTests: XCTestCase {
    private var directory: URL!
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("waqar-tests-\(UUID().uuidString)")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func date(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }

    func testRiyadhDayBoundaryAtLocalMidnight() {
        XCTAssertEqual(WaqarDayKey.make(date("2026-11-10T20:59:59Z"), timeZone: riyadh), "2026-11-10")
        XCTAssertEqual(WaqarDayKey.make(date("2026-11-10T21:00:00Z"), timeZone: riyadh), "2026-11-11")
        XCTAssertEqual(WaqarDayKey.make(date("2026-11-10T21:00:00Z"), timeZone: TimeZone(identifier: "UTC")!), "2026-11-10")
    }

    func testKhatmaAndPrayerStatePersistAcrossStoreReopen() async throws {
        let lastMinute = date("2026-11-10T20:59:59Z")
        let store = try WaqarLocalStateStore(directory: directory)
        let confirmed = try await store.confirmKhatmaPage(5)
        XCTAssertTrue(confirmed)
        let confirmedTwice = try await store.confirmKhatmaPage(5)
        XCTAssertFalse(confirmedTwice, "a page is counted once")
        try await store.setPrayerPerformed(true, prayer: .fajr, at: lastMinute, timeZone: riyadh)

        let reopened = try WaqarLocalStateStore(directory: directory)
        let state = await reopened.snapshot()
        XCTAssertEqual(state.khatma.count, 1)
        let sameDay = await reopened.wasPrayerPerformed(.fajr, at: lastMinute, timeZone: riyadh)
        let nextDay = await reopened.wasPrayerPerformed(.fajr, at: lastMinute.addingTimeInterval(1), timeZone: riyadh)
        XCTAssertTrue(sameDay)
        XCTAssertFalse(nextDay, "a new local day starts with nothing recorded")
        let recovery = await reopened.recoveryNotice
        XCTAssertNil(recovery)
    }

    func testWidgetSnapshotRoundTripsThroughUserDefaults() throws {
        let suite = "waqar.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let snapshot = WaqarWidgetSnapshot(savedAt: date("2026-11-10T09:00:00Z"), city: "مدينة الاختبار",
                                           quranPage: 12, khatmaPagesConfirmed: 3)
        XCTAssertTrue(WaqarWidgetStorage.save(snapshot, to: defaults))
        XCTAssertEqual(WaqarWidgetStorage.load(from: defaults), snapshot)
        XCTAssertNil(WaqarWidgetStorage.load(from: UserDefaults(suiteName: suite + ".empty")), "missing data stays unknown")
    }

    func testKhatmaUndoOnDeviceKeepsOtherPagesAndPersists() async throws {
        let store = try WaqarLocalStateStore(directory: directory)
        _ = try await store.confirmKhatmaPage(1)
        _ = try await store.confirmKhatmaPage(2)
        let undone = try await store.undoKhatmaPage(1)
        XCTAssertTrue(undone)
        let reopened = try WaqarLocalStateStore(directory: directory)
        let state = await reopened.snapshot()
        XCTAssertEqual(state.khatma.confirmedPages, [2])
    }

    func testArabicIndicDigitsAndTimesOnDevice() {
        XCTAssertEqual(WaqarArabic.digits(604), "٦٠٤")
        XCTAssertEqual(WaqarArabic.pages(3), "٣ صفحات")
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = riyadh
        formatter.dateFormat = "HH:mm"
        XCTAssertEqual(formatter.string(from: date("2026-11-10T09:10:00Z")), "١٢:١٠")
    }

    func testDeepLinkRoutingOnDevice() {
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://qibla")!), .prayer)
        XCTAssertNil(WaqarTab.forDeepLink(URL(string: "https://example.org")!))
    }
}
