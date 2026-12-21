import Foundation

/// Persistence for private, offline-first WAQAR state. No analytics, CloudKit or backend is used.
/// Files live in Application Support unless the app explicitly provides a different directory.
public enum WaqarPersistenceError: Error, Equatable {
    case unsupportedSchemaVersion(Int)
    case invalidReadingPosition
    case invalidAdhkarInput
    case invalidPersistedState
}

public struct WaqarQuranBookmark: Codable, Equatable, Identifiable {
    public let id: UUID
    public let label: String
    public let position: WaqarQuranReadingPosition
    public let createdAt: Date

    public init(id: UUID = UUID(), label: String, position: WaqarQuranReadingPosition, createdAt: Date) {
        self.id = id
        self.label = label
        self.position = position
        self.createdAt = createdAt
    }
}

public struct WaqarLocalState: Codable, Equatable {
    public static let currentSchemaVersion = 2
    public let schemaVersion: Int
    public fileprivate(set) var readingPosition: WaqarQuranReadingPosition?
    public fileprivate(set) var bookmarks: [WaqarQuranBookmark]
    public fileprivate(set) var adhkar: WaqarAdhkarProgress
    public fileprivate(set) var khatma: WaqarKhatmaProgress
    public fileprivate(set) var prayers: WaqarPrayerPerformedLog

    public init() {
        schemaVersion = Self.currentSchemaVersion
        readingPosition = nil
        bookmarks = []
        adhkar = WaqarAdhkarProgress()
        khatma = WaqarKhatmaProgress()
        prayers = WaqarPrayerPerformedLog()
    }

    fileprivate init(legacy: LegacyStateV1) {
        schemaVersion = Self.currentSchemaVersion
        readingPosition = legacy.readingPosition
        bookmarks = [] // V1 had no bookmarks; do not invent user data.
        adhkar = legacy.adhkar ?? WaqarAdhkarProgress()
        khatma = legacy.khatma ?? WaqarKhatmaProgress()
        prayers = legacy.prayers ?? WaqarPrayerPerformedLog()
    }
}

/// Version 1 is a compatibility envelope for an early, non-production snapshot format.
/// There was no persisted v1 release, so missing keys migrate to empty state.
fileprivate struct LegacyStateV1: Decodable {
    let schemaVersion: Int
    let readingPosition: WaqarQuranReadingPosition?
    let adhkar: WaqarAdhkarProgress?
    let khatma: WaqarKhatmaProgress?
    let prayers: WaqarPrayerPerformedLog?
}

public enum WaqarPrayerID: String, Codable, CaseIterable {
    case fajr, dhuhr, asr, maghrib, isha
}

public struct WaqarStoreRecoveryNotice: Equatable {
    /// Original invalid bytes were preserved at this path; surface a recovery notice in the UI.
    public let quarantinedFile: URL
}

/// Use ONE store instance per storage URL for serialized updates and to avoid stale writes.
/// Each mutation is persisted atomically before it becomes visible in memory.
public actor WaqarLocalStateStore {
    public let fileURL: URL
    public let recoveryNotice: WaqarStoreRecoveryNotice?
    private var state: WaqarLocalState

    public static func defaultStorageDirectory() throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory,
                                                in: .userDomainMask, appropriateFor: nil, create: true)
        return base.appendingPathComponent("WAQAR", isDirectory: true)
    }

    public init(directory: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("waqar-local-state.json")
        self.fileURL = url

        var loaded = WaqarLocalState()
        var notice: WaqarStoreRecoveryNotice? = nil
        if fm.fileExists(atPath: url.path) {
            let existingBytes = try Data(contentsOf: url)
            var migrationNeeded = false
            do {
                (loaded, migrationNeeded) = try Self.readState(existingBytes)
                guard Self.isValidStoredState(loaded) else {
                    throw WaqarPersistenceError.invalidPersistedState
                }
            } catch let error as WaqarPersistenceError {
                if case .unsupportedSchemaVersion = error { throw error }
                notice = try Self.quarantine(url, fileManager: fm)
                loaded = WaqarLocalState()
                migrationNeeded = false
            } catch {
                notice = try Self.quarantine(url, fileManager: fm)
                loaded = WaqarLocalState()
                migrationNeeded = false
            }
            if migrationNeeded {
                try Self.persist(loaded, at: url)
            }
        }
        self.state = loaded
        self.recoveryNotice = notice
    }

    public func snapshot() -> WaqarLocalState { state }

    public func saveReadingPosition(_ position: WaqarQuranReadingPosition) throws {
        guard Self.isValid(position) else { throw WaqarPersistenceError.invalidReadingPosition }
        try update { $0.readingPosition = position }
    }

    @discardableResult
    public func addBookmark(label: String, position: WaqarQuranReadingPosition, now: Date = Date()) throws -> UUID {
        guard Self.isValid(position) else { throw WaqarPersistenceError.invalidReadingPosition }
        let readableLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let bookmark = WaqarQuranBookmark(label: readableLabel.isEmpty ? "علامة مرجعية" : readableLabel,
                                          position: position, createdAt: now)
        try update { $0.bookmarks.append(bookmark) }
        return bookmark.id
    }

    public func removeBookmark(id: UUID) throws {
        try update { $0.bookmarks.removeAll(where: { $0.id == id }) }
    }

    /// Puts back a bookmark just removed, where it was; nothing when its verse has one again.
    public func restoreBookmark(_ bookmark: WaqarQuranBookmark, at index: Int) throws {
        guard !state.bookmarks.contains(where: {
            $0.id == bookmark.id || ($0.position.surahNumber == bookmark.position.surahNumber && $0.position.ayahNumber == bookmark.position.ayahNumber)
        }) else { return }
        try update { $0.bookmarks.insert(bookmark, at: min(max(index, 0), $0.bookmarks.count)) }
    }

    /// A new local Gregorian day begins with zero progress automatically, while older days remain intact.
    /// Date keys intentionally match across timezones if the LOCAL calendar date is identical.
    public func adhkarCount(id: String, period: WaqarAdhkarPeriod, at date: Date,
                            timeZone: TimeZone) -> Int {
        state.adhkar.value(for: id, period: period, day: WaqarDayKey.make(date, timeZone: timeZone))
    }

    public func incrementAdhkar(id: String, period: WaqarAdhkarPeriod,
                                targetRepetitions: Int, at date: Date, timeZone: TimeZone) throws {
        guard !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              targetRepetitions > 0 else { throw WaqarPersistenceError.invalidAdhkarInput }
        let day = WaqarDayKey.make(date, timeZone: timeZone)
        try update { $0.adhkar.increment(adhkarId: id, period: period,
                                         day: day, targetRepetitions: targetRepetitions) }
    }

    /// Explicit user confirmation ONLY. Browsing/scrolling must never call this method.
    @discardableResult
    public func confirmKhatmaPage(_ page: Int) throws -> Bool {
        guard (1...604).contains(page), !state.khatma.confirmedPages.contains(page) else { return false }
        try update { _ = $0.khatma.confirmUserFinished(page: page) }
        return true
    }

    /// Explicit user correction ONLY: removes one confirmed page. Reading position, bookmarks
    /// and other progress are untouched. Returns false when the page was not confirmed.
    @discardableResult
    public func undoKhatmaPage(_ page: Int) throws -> Bool {
        guard (1...604).contains(page), state.khatma.confirmedPages.contains(page) else { return false }
        try update { _ = $0.khatma.undoConfirmation(page: page) }
        return true
    }

    public func performedPrayerCount(at date: Date, timeZone: TimeZone) -> Int {
        state.prayers.performedCount(day: WaqarDayKey.make(date, timeZone: timeZone))
    }

    public func setPrayerPerformed(_ performed: Bool, prayer: WaqarPrayerID,
                                   at date: Date, timeZone: TimeZone) throws {
        let day = WaqarDayKey.make(date, timeZone: timeZone)
        try update { $0.prayers.setPerformed(performed, prayer: prayer.rawValue, day: day) }
    }

    public func wasPrayerPerformed(_ prayer: WaqarPrayerID, at date: Date, timeZone: TimeZone) -> Bool {
        state.prayers.wasPerformed(prayer: prayer.rawValue,
                                   day: WaqarDayKey.make(date, timeZone: timeZone))
    }

    private func update(_ edit: (inout WaqarLocalState) -> Void) throws {
        var candidate = state
        edit(&candidate)
        try Self.persist(candidate, at: fileURL)
        state = candidate
    }

    private static func isValid(_ position: WaqarQuranReadingPosition) -> Bool {
        (1...114).contains(position.surahNumber) && position.ayahNumber > 0 &&
        (1...604).contains(position.pageNumber) && position.scrollAnchor.isFinite &&
        (0...1).contains(position.scrollAnchor)
    }

    private static func isValidStoredState(_ state: WaqarLocalState) -> Bool {
        if let position = state.readingPosition, !isValid(position) { return false }
        let ids = Set(state.bookmarks.map(\.id))
        guard ids.count == state.bookmarks.count,
              state.bookmarks.allSatisfy({ isValid($0.position) }) else { return false }
        guard state.khatma.confirmedPages.allSatisfy({ (1...604).contains($0) }) else { return false }
        let dhikrBuckets = Array(state.adhkar.morningByDay.values) + Array(state.adhkar.eveningByDay.values)
        guard dhikrBuckets.allSatisfy({ bucket in bucket.values.allSatisfy({ $0 >= 0 }) }) else { return false }
        let allowed = Set(WaqarPrayerID.allCases.map(\.rawValue))
        guard state.prayers.performedByDay.values.allSatisfy({ $0.isSubset(of: allowed) }) else { return false }
        return true
    }

    private static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    private static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }

    private static func readState(_ data: Data) throws -> (WaqarLocalState, Bool) {
        let root = try JSONSerialization.jsonObject(with: data)
        guard let dictionary = root as? [String: Any],
              let version = dictionary["schemaVersion"] as? Int else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Missing schemaVersion"))
        }
        switch version {
        case WaqarLocalState.currentSchemaVersion:
            return (try decoder().decode(WaqarLocalState.self, from: data), false)
        case 1:
            let legacy = try decoder().decode(LegacyStateV1.self, from: data)
            return (WaqarLocalState(legacy: legacy), true)
        default:
            throw WaqarPersistenceError.unsupportedSchemaVersion(version)
        }
    }

    private static func persist(_ state: WaqarLocalState, at url: URL) throws {
        let data = try encoder().encode(state)
        try data.write(to: url, options: [.atomic])
    }

    private static func quarantine(_ url: URL, fileManager: FileManager) throws -> WaqarStoreRecoveryNotice {
        let backup = url.deletingLastPathComponent().appendingPathComponent(
            "waqar-local-state.corrupt-\(UUID().uuidString).json")
        try fileManager.moveItem(at: url, to: backup)
        return WaqarStoreRecoveryNotice(quarantinedFile: backup)
    }
}
