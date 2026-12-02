import XCTest

/// D180: a dhikr that fits above the full counter keeps the 140 pt circle; a longer one gets the bar.
final class AdhkarCounterLayoutTests: XCTestCase {
    private typealias L = WaqarAdhkarCounterLayout

    func testTheFullCounterKeepsItsHeightFromBeforeD180() {
        XCTAssertEqual(L.fullClearance, 206)
        XCTAssertEqual(L.barClearance, 84)
        XCTAssertEqual(L.fullClearance - L.barClearance, 122, "the bar gives a long dhikr 122 pt more")
    }

    func testOnlyADhikrTallerThanTheSpaceAboveTheFullCounterGetsTheBar() {
        let page: CGFloat = 583   // iPhone 15 pager height under the header
        let room = page - L.fullClearance
        XCTAssertFalse(L.usesBar(contentHeight: 120, pageHeight: page), "«سبحان الله وبحمده» keeps the circle")
        XCTAssertFalse(L.usesBar(contentHeight: room, pageHeight: page), "exactly fitting keeps the circle")
        XCTAssertTrue(L.usesBar(contentHeight: room + 1, pageHeight: page))
        XCTAssertTrue(L.usesBar(contentHeight: 900, pageHeight: page), "the longest dhikr gets the bar")
    }

    func testTheCounterScalesFromTheFullCircle() {
        XCTAssertEqual(L.scale(for: L.fullRing), 1)
        XCTAssertEqual(L.scale(for: L.barRing), 68.0 / 140.0, accuracy: 0.0001)
    }
}
