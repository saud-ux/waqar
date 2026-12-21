import XCTest

/// One swipe turns one page, whichever of its two listeners speaks first.
final class PageTurnGateTests: XCTestCase {
    private let touch = CGPoint(x: 80, y: 400)
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private func later(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    func testTheDragDecidesWhileItIsUnderWay() {
        let gate = WaqarPageTurnGate()
        gate.dragMoved(from: touch, at: start)
        XCTAssertFalse(gate.textSwiped(whileDragging: true, at: later(0.05)))
        XCTAssertTrue(gate.dragEnded(from: touch, at: later(0.2)))
    }

    func testASwipeHeardFirstIsNotCountedAgainByItsDrag() {
        let gate = WaqarPageTurnGate()
        XCTAssertTrue(gate.textSwiped(whileDragging: false, at: start))
        gate.dragMoved(from: touch, at: later(0.02))
        XCTAssertFalse(gate.dragEnded(from: touch, at: later(3)), "also when the finger stays down")
    }

    func testTheNextSwipeTurnsAgain() {
        let gate = WaqarPageTurnGate()
        XCTAssertTrue(gate.textSwiped(whileDragging: false, at: start))
        XCTAssertFalse(gate.dragEnded(from: touch, at: later(0.05)))
        let next = CGPoint(x: 90, y: 410)
        gate.dragMoved(from: next, at: later(0.4))
        XCTAssertTrue(gate.dragEnded(from: next, at: later(0.6)))
    }

    func testASwipeWithoutADragDoesNotStopALaterDrag() {
        let gate = WaqarPageTurnGate()
        XCTAssertTrue(gate.textSwiped(whileDragging: false, at: start))
        gate.dragMoved(from: touch, at: later(1))
        XCTAssertTrue(gate.dragEnded(from: touch, at: later(1.2)))
    }
}

/// Option «و» with «سريع»: a fifth of the screen fills the ring; less than that goes back.
final class EdgePullTests: XCTestCase {
    func testAFifthOfTheWidthFillsTheRing() {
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
        let next = WaqarPageTurn(from: 42, forward: true, isTap: true)
        XCTAssertEqual(next.pages, [42, 43])
        XCTAssertEqual([next.place(of: 42, shift: 0), next.place(of: 43, shift: 0)], [0, -1])
        XCTAssertEqual([next.place(of: 42, shift: 1), next.place(of: 43, shift: 1)], [1, 0])
        let previous = WaqarPageTurn(from: 42, forward: false, isTap: false)
        XCTAssertEqual(previous.pages, [42, 41])
        XCTAssertEqual(previous.place(of: 41, shift: 0), 1)
        XCTAssertEqual(previous.place(of: 41, shift: 1), 0)
    }

    func testTheMushafEndsAtItsFirstAndLastPages() {
        XCTAssertNil(WaqarPageTurn(from: 604, forward: true, isTap: true).to)
        XCTAssertNil(WaqarPageTurn(from: 1, forward: false, isTap: true).to)
        XCTAssertEqual(WaqarPageTurn(from: 604, forward: true, isTap: false).pages, [604])
    }
}
