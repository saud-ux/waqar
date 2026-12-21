import XCTest

/// D61: the Umrah step and round state machine behind «عمرتي». Every change is one user tap.
final class UmrahProgressTests: XCTestCase {
    private typealias Step = WaqarUmrahProgress.Step

    func testAFullUmrahTakesNineteenTapsAndEndsFinished() {
        var progress = WaqarUmrahProgress()
        XCTAssertEqual(progress.step, .ihram)
        XCTAssertNil(progress.currentRound)

        progress.advance()
        XCTAssertEqual(progress.step, .tawaf)
        XCTAssertEqual(progress.currentRound, 1)
        for round in 1...7 {
            XCTAssertEqual(progress.currentRound, round)
            progress.advance()
        }
        XCTAssertEqual(progress.step, .tawaf, "the seventh round does not leave the step by itself")
        XCTAssertTrue(progress.roundsComplete)
        XCTAssertNil(progress.currentRound)

        progress.advance()
        XCTAssertEqual(progress.step, .prayer)
        progress.advance()
        XCTAssertEqual(progress.step, .sai)
        for _ in 1...7 { progress.advance() }
        XCTAssertTrue(progress.roundsComplete)
        progress.advance()
        XCTAssertEqual(progress.step, .trim)
        XCTAssertFalse(progress.finished)
        progress.advance()
        XCTAssertTrue(progress.finished)
        XCTAssertTrue(Step.allCases.allSatisfy(progress.isDone))

        progress.advance()
        XCTAssertEqual(progress, WaqarUmrahProgress(), "a tap after the end starts a new Umrah")
    }

    func testSaiStartsTowardMarwaAndEndsThere() {
        var progress = WaqarUmrahProgress(step: .sai)
        var directions: [Bool] = []
        for _ in 1...7 {
            directions.append(progress.saiHeadsToMarwa)
            progress.advance()
        }
        XCTAssertEqual(directions, [true, false, true, false, true, false, true])
        XCTAssertEqual(progress.saiRounds, 7)
    }

    func testUndoTakesBackARoundThenTheStep() {
        var progress = WaqarUmrahProgress(step: .tawaf, tawafRounds: 2)
        progress.undo()
        XCTAssertEqual(progress.tawafRounds, 1)
        progress.undo()
        XCTAssertEqual(progress.tawafRounds, 0)
        XCTAssertEqual(progress.step, .tawaf)
        progress.undo()
        XCTAssertEqual(progress.step, .ihram)
        XCTAssertFalse(progress.canUndo)
        progress.undo()
        XCTAssertEqual(progress, WaqarUmrahProgress())

        var finished = WaqarUmrahProgress(step: .trim, tawafRounds: 7, saiRounds: 7, finished: true)
        finished.undo()
        XCTAssertFalse(finished.finished)
        XCTAssertEqual(finished.step, .trim)
        finished.undo()
        XCTAssertEqual(finished.step, .sai)
        finished.undo()
        XCTAssertEqual(finished.saiRounds, 6, "back on the sa'i, undo takes back its last round")
    }

    func testJumpKeepsTheConfirmedRounds() {
        var progress = WaqarUmrahProgress(step: .tawaf, tawafRounds: 4)
        progress.jump(to: .sai)
        XCTAssertEqual(progress.tawafRounds, 4)
        XCTAssertTrue(progress.isDone(.tawaf))
        XCTAssertEqual(progress.currentRound, 1)
        progress.jump(to: .tawaf)
        XCTAssertEqual(progress.currentRound, 5)
    }

    func testStoredTextRoundTripsAndRejectsDamage() {
        let progress = WaqarUmrahProgress(step: .sai, tawafRounds: 7, saiRounds: 3)
        XCTAssertEqual(progress.rawValue, "3,7,3,0,0,0")
        // D61's four-part form still reads (D228 added the way of counting and the walk to Safa).
        XCTAssertEqual(WaqarUmrahProgress(rawValue: "3,7,3,0"), progress)
        XCTAssertEqual(WaqarUmrahProgress(rawValue: "2,7,0,0,2,1")?.toSafa, true)
        XCTAssertEqual(WaqarUmrahProgress(rawValue: "2,7,0,0,2,1")?.mode, .manual)
        XCTAssertEqual(WaqarUmrahProgress(rawValue: "1,3,0,0,0,1")?.toSafa, false, "only on the two rak'ahs")
        XCTAssertEqual(WaqarUmrahProgress(rawValue: progress.rawValue), progress)
        XCTAssertEqual(WaqarUmrahProgress(rawValue: "4,7,7,1")?.finished, true)
        for damaged in ["", "3,7,3", "9,0,0,0", "1,8,0,0", "1,0,-1,0", "1,0,0,2", "a,b,c,d", "1,0,0,0,5,0", "1,0,0,0,0", "1,0,0,0,0,2"] {
            XCTAssertNil(WaqarUmrahProgress(rawValue: damaged), damaged)
        }
        XCTAssertEqual(WaqarUmrahProgress(step: .tawaf, tawafRounds: 12).tawafRounds, 7, "clamped")
    }
}
