import XCTest

/// D206: one «حجم خط شاشة القفل» for all of Waqar's Lock Screen widgets, chosen on «المزيد».
final class LockWidgetTextSizeTests: XCTestCase {
    private typealias S = WaqarLockWidgetTextSize

    func testLargeIsTheCurrentSizeAndTheDefault() {
        XCTAssertEqual(S.standard, .large)
        XCTAssertEqual(S.large.scale, 1, "«كبير» is the D199 size, unchanged")
        XCTAssertEqual(S.current(in: nil), .large)
    }

    func testChoicesReadSmallToLargeAndOnlyShrink() {
        XCTAssertEqual(S.allCases, [.small, .medium, .large], "the order the picker shows")
        XCTAssertEqual(S.allCases.map(\.title), ["صغير", "متوسط", "كبير"])
        let scales = S.allCases.map(\.scale)
        XCTAssertEqual(scales, scales.sorted())
        XCTAssertTrue(scales.allSatisfy { $0 > 0.7 && $0 <= 1 }, "never larger than the Lock Screen allows")
    }

    func testSavedChoiceIsReadBackAndUnknownValuesFallBack() throws {
        let name = "waqar.tests.lockWidgetTextSize"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(S.current(in: defaults), .large)
        defaults.set(S.small.rawValue, forKey: S.storageKey)
        XCTAssertEqual(S.current(in: defaults), .small)
        defaults.set("huge", forKey: S.storageKey)
        XCTAssertEqual(S.current(in: defaults), .large)
    }
}
