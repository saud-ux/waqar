import XCTest
import Foundation
@testable import WaqarLocalStateCore

final class WaqarLocalStateTests: XCTestCase {
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!
    private let dubai = TimeZone(identifier: "Asia/Dubai")!
    private let newYork = TimeZone(identifier: "America/New_York")!

    private func tempDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WAQAR-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        return directory
    }

    private func date(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }

    private func pos(page: Int = 293, anchor: Double = 0.42) -> WaqarQuranReadingPosition {
        .init(surahNumber: 18, ayahNumber: 18, pageNumber: page,
              scrollAnchor: anchor, updatedAt: date("2026-10-26T09:42:00Z"))
    }

    func testReadingPositionSurvivesAppRestartAndBookmarksAreMultiple() async throws {
        let dir = try tempDirectory()
        let id1: UUID
        let id2: UUID
        do {
            let store = try WaqarLocalStateStore(directory: dir)
            try await store.saveReadingPosition(pos())
            id1 = try await store.addBookmark(label: "الكهف", position: pos(), now: date("2026-10-26T10:00:00Z"))
            id2 = try await store.addBookmark(label: "الدعاء", position: pos(page: 294, anchor: 0.62))
            XCTAssertNotEqual(id1, id2)
        }
        let restored = try WaqarLocalStateStore(directory: dir)
        let data = await restored.snapshot()
        XCTAssertEqual(data.readingPosition, pos())
        XCTAssertEqual(data.bookmarks.count, 2)
        XCTAssertEqual(data.bookmarks[0].position.scrollAnchor, 0.42)
        XCTAssertEqual(data.bookmarks[1].position.pageNumber, 294)
        try await restored.removeBookmark(id: id1)
        let reopened = try WaqarLocalStateStore(directory: dir)
        let afterRemoval = await reopened.snapshot()
        XCTAssertEqual(afterRemoval.bookmarks.map(\.id), [id2])
    }

    func testARemovedBookmarkComesBackToItsPlaceOnce() async throws {
        let store = try WaqarLocalStateStore(directory: try tempDirectory())
        for ayah in 1...3 {
            let place = WaqarQuranReadingPosition(surahNumber: 2, ayahNumber: ayah, pageNumber: 2, scrollAnchor: 0, updatedAt: date("2026-10-26T09:42:00Z"))
            _ = try await store.addBookmark(label: "البقرة", position: place)
        }
        let saved = await store.snapshot().bookmarks
        try await store.removeBookmark(id: saved[1].id)
        try await store.restoreBookmark(saved[1], at: 1)
        try await store.restoreBookmark(saved[1], at: 1)
        let restored = await store.snapshot().bookmarks
        XCTAssertEqual(restored, saved)
    }

    func testInvalidReadingPositionCannotOverwriteSavedPosition() async throws {
        let store = try WaqarLocalStateStore(directory: tempDirectory())
        try await store.saveReadingPosition(pos())
        let invalid = pos(page: 605)
        do {
            try await store.saveReadingPosition(invalid)
            XCTFail("Expected validation error")
        } catch WaqarPersistenceError.invalidReadingPosition { }
        let snapshot = await store.snapshot()
        XCTAssertEqual(snapshot.readingPosition, pos())
        do {
            try await store.saveReadingPosition(pos(anchor: .nan))
            XCTFail("NaN must be rejected")
        } catch WaqarPersistenceError.invalidReadingPosition { }
    }

    func testDailyDhikrAutomaticallyStartsAtZeroAfterLocalMidnightAndKeepsHistory() async throws {
        let store = try WaqarLocalStateStore(directory: tempDirectory())
        let yesterday = date("2026-10-26T20:59:59Z") // Riyadh: 23:59:59
        let today = date("2026-10-26T21:00:00Z") // Riyadh: midnight, Oct 27
        try await store.incrementAdhkar(id: "morning-1", period: .morning, targetRepetitions: 3,
                                        at: yesterday, timeZone: riyadh)
        let nextDayCount = await store.adhkarCount(id: "morning-1", period: .morning,
                                                  at: today, timeZone: riyadh)
        let previousCount = await store.adhkarCount(id: "morning-1", period: .morning,
                                                   at: yesterday, timeZone: riyadh)
        XCTAssertEqual(nextDayCount, 0)
        XCTAssertEqual(previousCount, 1)
        let snapshot = await store.snapshot()
        XCTAssertEqual(snapshot.adhkar.morningByDay["2026-10-26"]?["morning-1"], 1)
    }

    func testDhikrCapsRepetitionsSeparatesMorningEveningAndPersists() async throws {
        let dir = try tempDirectory()
        let t = date("2026-10-26T10:00:00Z")
        let store = try WaqarLocalStateStore(directory: dir)
        for _ in 0..<6 {
            try await store.incrementAdhkar(id: "a", period: .morning,
                                            targetRepetitions: 3, at: t, timeZone: riyadh)
        }
        let morning = await store.adhkarCount(id: "a", period: .morning, at: t, timeZone: riyadh)
        let evening = await store.adhkarCount(id: "a", period: .evening, at: t, timeZone: riyadh)
        XCTAssertEqual(morning, 3)
        XCTAssertEqual(evening, 0)
        let reopened = try WaqarLocalStateStore(directory: dir)
        let countAfterRestart = await reopened.adhkarCount(id: "a", period: .morning, at: t, timeZone: riyadh)
        XCTAssertEqual(countAfterRestart, 3)
    }

    func testTravelSameLocalDatePreservesCounter() async throws {
        let store = try WaqarLocalStateStore(directory: tempDirectory())
        let t = date("2026-10-26T11:00:00Z") // Oct 26 Riyadh & Dubai
        try await store.incrementAdhkar(id: "a", period: .evening,
                                        targetRepetitions: 3, at: t, timeZone: riyadh)
        let resumed = await store.adhkarCount(id: "a", period: .evening, at: t, timeZone: dubai)
        XCTAssertEqual(resumed, 1)
    }

    func testTravelDifferentLocalDateRetainsSeparateDayEntries() async throws {
        let store = try WaqarLocalStateStore(directory: tempDirectory())
        let t = date("2026-10-26T22:00:00Z") // Oct 27 Riyadh, Oct 26 New York
        try await store.incrementAdhkar(id: "a", period: .evening, targetRepetitions: 3,
                                        at: t, timeZone: riyadh)
        let ny = await store.adhkarCount(id: "a", period: .evening, at: t, timeZone: newYork)
        XCTAssertEqual(ny, 0)
        try await store.incrementAdhkar(id: "a", period: .evening, targetRepetitions: 3,
                                        at: t, timeZone: newYork)
        let original = await store.adhkarCount(id: "a", period: .evening, at: t, timeZone: riyadh)
        let history = await store.snapshot()
        XCTAssertEqual(original, 1)
        XCTAssertEqual(history.adhkar.eveningByDay.count, 2)
    }

    func testDayKeyRespectsDaylightSavingBoundaries() {
        let before = date("2026-11-01T05:30:00Z")
        let after = date("2026-11-01T06:30:00Z")
        XCTAssertEqual(WaqarDayKey.make(before, timeZone: newYork), "2026-11-01")
        XCTAssertEqual(WaqarDayKey.make(after, timeZone: newYork), "2026-11-01")
    }

    func testKhatmaDoesNotCountScrollingRequiresExplicitConfirmationAndIsIdempotent() async throws {
        let dir = try tempDirectory()
        let store = try WaqarLocalStateStore(directory: dir)
        for page in 1...4 { try await store.saveReadingPosition(pos(page: page)) }
        let before = await store.snapshot()
        XCTAssertEqual(before.khatma.count, 0)
        let first = try await store.confirmKhatmaPage(4)
        let duplicate = try await store.confirmKhatmaPage(4)
        let invalid = try await store.confirmKhatmaPage(605)
        XCTAssertTrue(first)
        XCTAssertFalse(duplicate)
        XCTAssertFalse(invalid)
        let reopened = try WaqarLocalStateStore(directory: dir)
        let after = await reopened.snapshot()
        XCTAssertEqual(after.khatma.count, 1)
        XCTAssertEqual(after.khatma.fraction, 1.0/604.0, accuracy: 1e-12)
    }

    func testKhatmaUndoRemovesOnlyThatPageAndPersists() async throws {
        let dir = try tempDirectory()
        let store = try WaqarLocalStateStore(directory: dir)
        try await store.saveReadingPosition(pos(page: 12))
        _ = try await store.addBookmark(label: "علامة", position: pos(page: 12))
        _ = try await store.confirmKhatmaPage(11)
        _ = try await store.confirmKhatmaPage(12)
        let undone = try await store.undoKhatmaPage(12)
        let undoAgain = try await store.undoKhatmaPage(12)
        let neverConfirmed = try await store.undoKhatmaPage(300)
        let outOfRange = try await store.undoKhatmaPage(0)
        XCTAssertTrue(undone)
        XCTAssertFalse(undoAgain, "undo is idempotent")
        XCTAssertFalse(neverConfirmed)
        XCTAssertFalse(outOfRange)

        let reopened = try WaqarLocalStateStore(directory: dir)
        let state = await reopened.snapshot()
        XCTAssertEqual(state.khatma.confirmedPages, [11])
        XCTAssertTrue(state.khatma.isConfirmed(page: 11))
        XCTAssertFalse(state.khatma.isConfirmed(page: 12))
        XCTAssertEqual(state.readingPosition, pos(page: 12), "khatma changes never touch the reading position")
        XCTAssertEqual(state.bookmarks.count, 1, "khatma changes never touch bookmarks")
    }

    func testKhatmaNeverExceedsTheMushafPageRange() async throws {
        let store = try WaqarLocalStateStore(directory: tempDirectory())
        for page in [0, -1, 605, Int.max] {
            let accepted = try await store.confirmKhatmaPage(page)
            XCTAssertFalse(accepted, "page \(page) must be rejected")
        }
        for page in 1...604 { _ = try await store.confirmKhatmaPage(page) }
        let duplicate = try await store.confirmKhatmaPage(604)
        XCTAssertFalse(duplicate)
        let state = await store.snapshot()
        XCTAssertEqual(state.khatma.count, 604)
        XCTAssertEqual(state.khatma.fraction, 1.0, accuracy: 1e-12)
    }

    func testPerformedPrayerCountIsPerLocalDay() async throws {
        let store = try WaqarLocalStateStore(directory: tempDirectory())
        let lateEvening = date("2026-10-26T20:59:00Z") // 23:59 in Riyadh
        let nextMorning = date("2026-10-26T21:01:00Z") // 00:01 the next day in Riyadh
        try await store.setPrayerPerformed(true, prayer: .fajr, at: lateEvening, timeZone: riyadh)
        try await store.setPrayerPerformed(true, prayer: .isha, at: lateEvening, timeZone: riyadh)
        try await store.setPrayerPerformed(true, prayer: .isha, at: lateEvening, timeZone: riyadh)
        let today = await store.performedPrayerCount(at: lateEvening, timeZone: riyadh)
        let tomorrow = await store.performedPrayerCount(at: nextMorning, timeZone: riyadh)
        XCTAssertEqual(today, 2, "re-recording the same prayer does not double count")
        XCTAssertEqual(tomorrow, 0)
    }

    func testPrayerPerformedOnlyAndDoesNotLeakAcrossDays() async throws {
        let dir = try tempDirectory()
        let store = try WaqarLocalStateStore(directory: dir)
        let day1 = date("2026-10-26T10:00:00Z")
        let day2 = date("2026-10-27T10:00:00Z")
        try await store.setPrayerPerformed(true, prayer: .asr, at: day1, timeZone: riyadh)
        let done = await store.wasPrayerPerformed(.asr, at: day1, timeZone: riyadh)
        let nextDay = await store.wasPrayerPerformed(.asr, at: day2, timeZone: riyadh)
        XCTAssertTrue(done)
        XCTAssertFalse(nextDay)
        try await store.setPrayerPerformed(false, prayer: .asr, at: day1, timeZone: riyadh)
        let restored = try WaqarLocalStateStore(directory: dir)
        let undone = await restored.wasPrayerPerformed(.asr, at: day1, timeZone: riyadh)
        XCTAssertFalse(undone)
    }

    func testV1CompatibilityMigrationToV2() async throws {
        let dir = try tempDirectory()
        let url = dir.appendingPathComponent("waqar-local-state.json")
        let legacy = """
        {"schemaVersion":1,"readingPosition":{"surahNumber":18,"ayahNumber":18,"pageNumber":293,"scrollAnchor":0.4,"updatedAt":"2026-10-26T09:42:00Z"}}
        """
        try Data(legacy.utf8).write(to: url)
        let store = try WaqarLocalStateStore(directory: dir)
        let snapshot = await store.snapshot()
        XCTAssertEqual(snapshot.schemaVersion, 2)
        XCTAssertEqual(snapshot.readingPosition?.ayahNumber, 18)
        XCTAssertEqual(snapshot.bookmarks, [])
        let text = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(text.contains("\"schemaVersion\" : 2"))
        let again = try WaqarLocalStateStore(directory: dir)
        let after = await again.snapshot()
        XCTAssertEqual(after.readingPosition?.pageNumber, 293)
    }

    func testCorruptJSONQuarantinedWithAllOriginalBytesAndRecoveryNotice() async throws {
        let dir = try tempDirectory()
        let url = dir.appendingPathComponent("waqar-local-state.json")
        let bytes = Data("{garbled: \u{00ff}\n".utf8)
        try bytes.write(to: url)
        let store = try WaqarLocalStateStore(directory: dir)
        let notice = await store.recoveryNotice
        XCTAssertNotNil(notice, "Caller must show a recovery notice to the user")
        let recoveredBytes = try Data(contentsOf: try XCTUnwrap(notice?.quarantinedFile))
        XCTAssertEqual(recoveredBytes, bytes)
        let snapshot = await store.snapshot()
        XCTAssertNil(snapshot.readingPosition)
        try await store.saveReadingPosition(pos())
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: try XCTUnwrap(notice?.quarantinedFile.path)))
    }

    func testUnsupportedFutureSchemaDoesNotDestroyFile() throws {
        let dir = try tempDirectory()
        let url = dir.appendingPathComponent("waqar-local-state.json")
        let raw = Data("{\"schemaVersion\":999}".utf8)
        try raw.write(to: url)
        XCTAssertThrowsError(try WaqarLocalStateStore(directory: dir)) { error in
            XCTAssertEqual(error as? WaqarPersistenceError, .unsupportedSchemaVersion(999))
        }
        XCTAssertEqual(try Data(contentsOf: url), raw)
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        XCTAssertEqual(leftovers, ["waqar-local-state.json"])
    }

    func testInvalidAdhkarRequestDoesNotCreateState() async throws {
        let store = try WaqarLocalStateStore(directory: tempDirectory())
        do {
            try await store.incrementAdhkar(id: " ", period: .morning, targetRepetitions: 0,
                                            at: Date(), timeZone: riyadh)
            XCTFail("Expected error")
        } catch WaqarPersistenceError.invalidAdhkarInput { }
        let snapshot = await store.snapshot()
        XCTAssertTrue(snapshot.adhkar.morningByDay.isEmpty)
    }

    func testInvalidPersistedReadingPositionIsQuarantinedRatherThanLoaded() async throws {
        let dir = try tempDirectory()
        let store = try WaqarLocalStateStore(directory: dir)
        try await store.saveReadingPosition(pos())
        let url = dir.appendingPathComponent("waqar-local-state.json")
        let original = try Data(contentsOf: url)
        let tampered = Data(String(decoding: original, as: UTF8.self)
            .replacingOccurrences(of: "\"pageNumber\" : 293", with: "\"pageNumber\" : 999").utf8)
        XCTAssertNotEqual(tampered, original)
        try tampered.write(to: url)
        let recovered = try WaqarLocalStateStore(directory: dir)
        let snapshot = await recovered.snapshot()
        let notice = await recovered.recoveryNotice
        XCTAssertNil(snapshot.readingPosition)
        XCTAssertNotNil(notice)
        XCTAssertEqual(try Data(contentsOf: try XCTUnwrap(notice?.quarantinedFile)), tampered)
    }
}
