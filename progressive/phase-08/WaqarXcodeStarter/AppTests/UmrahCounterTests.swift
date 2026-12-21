import XCTest

/// D228: the Umrah counter counts a round alone only when it is certain, asks otherwise, counts from the
/// Black Stone line and reports a start after it. The full simulated walks (noise, stops, steps back,
/// 2,000+ runs) are in Android's `UmrahCounterTest.kt` on the same engine; these are the iPhone copy's
/// own checks with clean and poor walks.
final class UmrahCounterTests: XCTestCase {
    private let degree = Double.pi / 180

    /// Walks `rounds` of tawaf at `radius` metres, from `start` radians past the Black Stone line, with a
    /// fix of `accuracy` metres every second and the body turning with the walk.
    @discardableResult
    private func walk(_ counter: WaqarTawafCounter, rounds: Double, start: Double? = nil, angle: inout Double,
                      radius: Double = 28, accuracy: Double = 5, motion: Bool = true) -> [WaqarRoundEvent] {
        if let start { angle = WaqarHaram.lineAngle(radius) + start }
        var events: [WaqarRoundEvent] = []
        let previous = counter.onEvent
        counter.onEvent = { events.append($0); previous?($0) }
        let step = 0.55, turn = step / radius
        for tick in 0..<Int(rounds * 2 * .pi / turn) {
            angle += turn
            let fix = tick % 2 == 0 ? WaqarUmrahFix(x: radius * cos(angle), y: radius * sin(angle), accuracy: accuracy) : nil
            counter.update(dt: 0.5, reading: WaqarUmrahReading(step: motion ? step : 0.55, turn: motion ? turn : 0, fix: fix))
            while counter.pending > 0 { counter.yes() }
        }
        counter.onEvent = previous
        return events
    }

    func testThePlacesAreWhereTheMapsSay() {
        XCTAssertEqual(WaqarHaram.kaaba.0, 21.42252, accuracy: 1e-5)
        XCTAssertEqual(WaqarHaram.kaaba.1, 39.82618, accuracy: 1e-5)
        XCTAssertEqual(WaqarHaram.stoneAngle / degree, -15.4, accuracy: 1)
        XCTAssertEqual(WaqarHaram.saiLength, 375, accuracy: 5)
        let marwa = WaqarHaram.saiPoint(lat: WaqarHaram.marwa.0, lon: WaqarHaram.marwa.1)
        XCTAssertEqual(marwa.x, WaqarHaram.saiLength, accuracy: 1e-6)
        XCTAssertEqual(marwa.y, 0, accuracy: 1e-6)
    }

    func testCleanRoundsCountByThemselvesFromTheLine() {
        let counter = WaqarTawafCounter()
        var angle = 0.0
        let events = walk(counter, rounds: 7.4, start: -60 * degree, angle: &angle)
        XCTAssertEqual(counter.count, 7)
        XCTAssertEqual(events.filter { $0 == .auto }.count, 7)
        XCTAssertFalse(events.contains(.ask))
        XCTAssertFalse(events.contains(.lateStart))
    }

    func testNotYetAtTheLineIsNotARound() {
        let counter = WaqarTawafCounter()
        var angle = 0.0
        walk(counter, rounds: 0.1, start: -60 * degree, angle: &angle)
        XCTAssertTrue(counter.beforeFirstLine)
        // A whole circle from the button is not yet a round: 60° of it came before the line.
        walk(counter, rounds: 0.92, angle: &angle)
        XCTAssertEqual(counter.count, 0)
    }

    func testAStartAfterTheLineIsReportedAndThatRoundIsNotCounted() {
        let counter = WaqarTawafCounter()
        var angle = 0.0
        let first = walk(counter, rounds: 0.02, start: 60 * degree, angle: &angle)
        XCTAssertTrue(first.contains(.lateStart))
        XCTAssertNotNil(counter.lateBy)
        // The rest of that round and a whole one from the next line: one round.
        walk(counter, rounds: 300.0 / 360 + 1.2, angle: &angle)
        XCTAssertEqual(counter.count, 1)
    }

    func testAPoorSignalAsks() {
        let counter = WaqarTawafCounter()
        var angle = 0.0
        let events = walk(counter, rounds: 3.2, start: -60 * degree, angle: &angle, accuracy: 30)
        XCTAssertFalse(events.contains(.auto))
        XCTAssertTrue(events.contains(.ask))
    }

    func testConfirmModeAndNoMotionAlwaysAsk() {
        let confirm = WaqarTawafCounter()
        confirm.mode = .confirm
        var angle = 0.0
        XCTAssertFalse(walk(confirm, rounds: 2.4, start: -60 * degree, angle: &angle).contains(.auto))
        XCTAssertEqual(confirm.count, 2)

        let still = WaqarTawafCounter()
        still.motion = false
        XCTAssertFalse(walk(still, rounds: 2.4, start: -60 * degree, angle: &angle, motion: false).contains(.auto))
    }

    func testANoTakesTheQuestionBack() {
        let counter = WaqarTawafCounter()
        counter.mode = .confirm
        var asked = false
        counter.onEvent = { if $0 == .ask { asked = true } }
        var angle = WaqarHaram.lineAngle(28) - 60 * degree
        for tick in 0..<500 where !asked {
            angle += 0.55 / 28
            counter.update(dt: 0.5, reading: WaqarUmrahReading(step: 0.55, turn: 0.55 / 28,
                                                                fix: tick % 2 == 0 ? WaqarUmrahFix(x: 28 * cos(angle), y: 28 * sin(angle), accuracy: 5) : nil))
        }
        XCTAssertTrue(asked)
        counter.no()
        XCTAssertEqual(counter.count, 0)
        XCTAssertEqual(counter.pending, 0)
    }

    func testTheRunGoesThroughTheSteps() {
        var saved: [String] = []
        let run = WaqarUmrahRun(WaqarUmrahProgress()) { saved.append($0.rawValue) }
        XCTAssertFalse(run.wantsSensors)
        run.start(.confirm)
        XCTAssertEqual(saved.last, "1,0,0,0,1,0")
        XCTAssertTrue(run.wantsSensors)
        for _ in 0..<7 { run.plus() }
        XCTAssertTrue(run.progress.roundsComplete)
        XCTAssertEqual(run.cue, .seven)
        run.completeStep()
        XCTAssertEqual(run.progress.step, .prayer)
        run.walkToSafa()
        XCTAssertTrue(run.progress.toSafa)
        run.tick(dt: 0.5, reading: WaqarUmrahReading(step: 0, turn: 0, fix: WaqarUmrahFix(x: 5, y: 3, accuracy: 8)))
        XCTAssertEqual(run.cue, .atSafa)
        run.startSai()
        XCTAssertTrue(run.counter is WaqarSaiCounter)
        for _ in 0..<7 { run.plus() }
        run.completeStep()
        XCTAssertEqual(run.progress.step, .trim)
        run.trim()
        XCTAssertTrue(run.progress.finished)
        run.newUmrah()
        XCTAssertEqual(run.progress, WaqarUmrahProgress(step: .ihram, mode: .confirm))
    }

    func testASavedCountCarriesOnAndAsksAboutTheNextRound() {
        let run = WaqarUmrahRun(WaqarUmrahProgress(step: .tawaf, tawafRounds: 3))
        XCTAssertEqual(run.counter?.count, 3)
        XCTAssertEqual(run.counter?.refused, true)
        XCTAssertNil(WaqarUmrahRun(WaqarUmrahProgress(step: .tawaf, tawafRounds: 7)).counter)
    }

    func testTheMotionFeedDropsTurnsWhileStanding() {
        var feed = WaqarMotionFeed()
        feed.turned(0.3)
        XCTAssertEqual(feed.take(now: 1, dt: 0.5).turn, 0)
        feed.steps(2.5, now: 2, speed: 1)
        feed.turned(0.1)
        let first = feed.take(now: 2.5, dt: 0.5)
        XCTAssertEqual(first.step, 0.625, accuracy: 1e-9)
        XCTAssertEqual(first.turn, 0.1, accuracy: 1e-9)
    }
}
