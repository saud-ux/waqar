import WaqarPresentationCore
import XCTest

/// D296: two pages have a space between them as they move, and a page's number stands on its outer side.
final class EdgePullTests: XCTestCase {
    func testTheSpaceBetweenPagesIsTheApprovedOne() {
        XCTAssertEqual(WaqarEdgePull.gap, 32)
        XCTAssertEqual(WaqarEdgePull.edgeWidth, 44)
    }

    func testTheNumberStandsOnTheRightOfAnOddPage() {
        XCTAssertTrue(WaqarEdgePull.isNumberOnTheRight(page: 1))
        XCTAssertFalse(WaqarEdgePull.isNumberOnTheRight(page: 2))
        XCTAssertTrue(WaqarEdgePull.isNumberOnTheRight(page: 417))
        XCTAssertFalse(WaqarEdgePull.isNumberOnTheRight(page: 604))
    }
}

/// The verse's tools come out around the finger (owner, 2026-12-19, «ز», D214), and never off the screen.
final class VerseRingTests: XCTestCase {
    func testTheCirclesStandAboveTheFingerAndBelowItNearTheTop() {
        let width: CGFloat = 390, height: CGFloat = 700, half = WaqarVerseRingPlaces.circle / 2
        for finger in [CGPoint(x: 200, y: 400), CGPoint(x: 5, y: 10), CGPoint(x: 385, y: 695)] {
            let places = WaqarVerseRingPlaces.places(finger: finger, width: width, height: height)
            XCTAssertEqual(places.count, WaqarVerseTool.allCases.count)
            XCTAssertEqual(places.map(\.x), places.map(\.x).sorted(), "from left to right")
            for place in places {
                XCTAssertTrue((half...(width - half)).contains(place.x), "\(finger) \(place)")
                XCTAssertTrue((half...(height - half)).contains(place.y), "\(finger) \(place)")
            }
        }
        XCTAssertTrue(WaqarVerseRingPlaces.places(finger: CGPoint(x: 200, y: 400), width: width, height: height).allSatisfy { $0.y < 400 })
        XCTAssertTrue(WaqarVerseRingPlaces.places(finger: CGPoint(x: 200, y: 40), width: width, height: height).allSatisfy { $0.y > 40 })
    }
}
