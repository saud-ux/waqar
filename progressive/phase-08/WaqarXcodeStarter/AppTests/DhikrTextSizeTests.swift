import XCTest

/// D182: a long dhikr is drawn smaller, step by step, until all of it fits; «أ+» picks a larger size.
final class DhikrTextSizeTests: XCTestCase {
    private typealias S = WaqarDhikrTextSize

    func testFittingStartsAtTheNormalSizeAndOnlyGetsSmaller() {
        XCTAssertEqual(S.fitScales.first, 1, "a dhikr that fits keeps the normal size")
        XCTAssertEqual(S.fitScales, S.fitScales.sorted(by: >), "largest first, so the largest that fits wins")
        XCTAssertEqual(Set(S.fitScales).count, S.fitScales.count)
        XCTAssertEqual(S.minimumScale, 0.6, "never below 60% of the normal size")
        XCTAssertTrue(S.fitScales.allSatisfy { $0 >= S.minimumScale && $0 <= 1 })
    }

    func testFittingStepsAreSmallEnoughNotToWasteSpace() {
        for (larger, smaller) in zip(S.fitScales, S.fitScales.dropFirst()) {
            XCTAssertLessThanOrEqual(larger - smaller, 0.06 + 1e-9, "\(larger) → \(smaller)")
        }
    }

    func testTheLargerSizesGrowAndStartWithFitting() {
        XCTAssertEqual(S.levels.first, 1)
        XCTAssertEqual(S.fitLevel, 0)
        XCTAssertEqual(S.levels, S.levels.sorted())
        XCTAssertEqual(Set(S.levels).count, S.levels.count)
        XCTAssertEqual(S.largestLevel, 3)
        XCTAssertNil(S.percent(forLevel: 0), "level 0 reads «تكبير», not a size")
        XCTAssertEqual(S.percent(forLevel: 1), 112)
        XCTAssertEqual(S.percent(forLevel: 2), 125)
        XCTAssertEqual(S.percent(forLevel: 3), 145)
    }

    func testAStoredLevelOutOfRangeIsClamped() {
        XCTAssertEqual(S.clamped(-2), 0)
        XCTAssertEqual(S.clamped(9), S.largestLevel)
        XCTAssertEqual(S.scale(forLevel: 9), 1.45)
        XCTAssertEqual(S.scale(forLevel: -1), 1)
    }
}
