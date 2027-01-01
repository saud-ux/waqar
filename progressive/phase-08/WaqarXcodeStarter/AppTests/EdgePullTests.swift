import WaqarPresentationCore
import XCTest

/// D296: the page follows the finger; a flick or half the way turns it, and it comes to rest without a bounce.
final class EdgePullTests: XCTestCase {
    func testAFlickOrHalfTheWayTurnsOnePage() {
        XCTAssertEqual(WaqarEdgePull.target(moved: 0.1, speed: 2), 1)
        XCTAssertEqual(WaqarEdgePull.target(moved: 0.1, speed: -2), -1)
        XCTAssertEqual(WaqarEdgePull.target(moved: 0.4, speed: 0), 0)
        XCTAssertEqual(WaqarEdgePull.target(moved: 0.6, speed: 0), 1)
        XCTAssertEqual(WaqarEdgePull.target(moved: -1.8, speed: 0.1), -1, "one page for one pull")
    }

    func testOnlyASidewaysDragPulls() {
        XCTAssertTrue(WaqarEdgePull.isSideways(CGSize(width: 12, height: 5)))
        XCTAssertFalse(WaqarEdgePull.isSideways(CGSize(width: 12, height: 10)))
        XCTAssertFalse(WaqarEdgePull.isSideways(CGSize(width: 3, height: -40)))
    }

    func testTheFirstAndLastPagesOnlyGive() {
        XCTAssertEqual(WaqarEdgePull.give(0), 0)
        XCTAssertLessThan(WaqarEdgePull.give(1), 0.4)
        XCTAssertEqual(WaqarEdgePull.give(-0.5), -WaqarEdgePull.give(0.5), accuracy: 0.0001)
        XCTAssertEqual(WaqarEdgePull.taken(WaqarEdgePull.give(-0.5)), -0.5, accuracy: 0.0001)
    }

    func testAPageComesToRestWithoutABounce() {
        XCTAssertEqual(WaqarEdgePull.resting(from: -0.7, speed: 6, time: 0), -0.7, accuracy: 0.0001)
        let way = stride(from: 0.0, through: 0.6, by: 1.0 / 60).map { WaqarEdgePull.resting(from: -0.7, speed: 6, time: $0) }
        XCTAssertEqual(way, way.sorted(), "always nearer")
        XCTAssertEqual(way.last ?? 1, 0, accuracy: 0.001)
        XCTAssertEqual([WaqarEdgePull.gap, WaqarEdgePull.edgeWidth], [32, 44])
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
