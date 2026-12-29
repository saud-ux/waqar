import WaqarPresentationCore
import XCTest

/// Option «و» with «سريع» (D211): a fifth of the screen turns the page; less than that goes back.
final class EdgePullTests: XCTestCase {
    func testAFifthOfTheWidthTurnsThePage() {
        XCTAssertGreaterThanOrEqual(WaqarEdgePull.filled(by: 89, forward: true, width: 390), 1)
        XCTAssertLessThan(WaqarEdgePull.filled(by: 80, forward: true, width: 390), 1)
        XCTAssertGreaterThanOrEqual(WaqarEdgePull.filled(by: -89, forward: false, width: 390), 1)
        XCTAssertEqual(WaqarEdgePull.filled(by: -200, forward: true, width: 390), 0, "pulled back the other way")
        XCTAssertEqual(WaqarEdgePull.filled(by: 200, forward: true, width: 0), 0)
    }

    func testOnlyASidewaysDragPulls() {
        XCTAssertTrue(WaqarEdgePull.isSideways(CGSize(width: 12, height: 5)))
        XCTAssertFalse(WaqarEdgePull.isSideways(CGSize(width: 12, height: 10)))
        XCTAssertFalse(WaqarEdgePull.isSideways(CGSize(width: 3, height: -40)))
    }

    func testThePageResistsWhileItIsHeld() {
        XCTAssertEqual(WaqarEdgePull.shift(filled: 0), 0)
        XCTAssertLessThan(WaqarEdgePull.shift(filled: 5), 0.12)
        XCTAssertLessThan(WaqarEdgePull.give(filled: 5, width: 390) * 390, 26)
    }

    func testTheNextPageComesFromTheLeft() {
        let here = WaqarLeaf(page: 42), after = WaqarLeaf(page: 43), before = WaqarLeaf(page: 41, start: 120)
        let next = WaqarPageTurn(from: here, to: after, forward: true, isTap: true)
        XCTAssertEqual(next.leaves, [here, after])
        XCTAssertEqual([next.place(of: here, shift: 0), next.place(of: after, shift: 0)], [0, -1])
        XCTAssertEqual([next.place(of: here, shift: 1), next.place(of: after, shift: 1)], [1, 0])
        let previous = WaqarPageTurn(from: here, to: before, forward: false, isTap: false)
        XCTAssertEqual(previous.leaves, [here, before])
        XCTAssertEqual(previous.place(of: before, shift: 0), 1)
        XCTAssertEqual(previous.place(of: before, shift: 1), 0)
        XCTAssertEqual(WaqarPageTurn(from: WaqarLeaf(page: 604), to: nil, forward: true, isTap: false).leaves, [WaqarLeaf(page: 604)])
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
