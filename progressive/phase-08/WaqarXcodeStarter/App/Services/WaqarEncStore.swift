import Combine
import CryptoKit
import Foundation
import WaqarPresentationCore

/// D282: the published texts a person may add: the meanings of the Quran in any language, the tafsirs, and the meanings
/// of the adhkar and the names of Allah. The list `index.json` is kept on the phone. A file is fetched only after a tap,
/// is used only when its size and SHA-256 are the listed ones and it can be read whole, and then stays in Application
/// Support (not backed up) and works without the network until it is deleted. Nothing about the person is sent. The
/// list, the checks and the names of the files are `WaqarEncIndex` in WaqarPresentationCore. Android's `EncStore` is
/// the same.
@MainActor
final class WaqarEncStore: ObservableObject {
    /// Where the files are, for both apps.
    nonisolated static let baseURL = URL(string: "https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/panel-files/enc/")!

    static let shared = WaqarEncStore()

    enum Work: Equatable {
        /// 0…1.
        case downloading(Double)
        case failed
    }

    enum Listing: Equatable { case idle, loading, failed }

    @Published private(set) var index: WaqarEncIndex?
    @Published private(set) var installed: WaqarEncInstalled
    @Published private(set) var work: [WaqarEncRef: Work] = [:]
    @Published private(set) var listing = Listing.idle

    private let folder: URL
    private let session: URLSession
    private let reachesNetwork: Bool
    private var jobs: [WaqarEncRef: Task<Void, Never>] = [:]
    private var refreshed: Date?
    private var refreshing: Task<Void, Never>?
    /// The records are written one after the other, so the last one is what stays.
    private var saving: Task<Void, Never>?

    /// UI tests run with `-waqar.uitest.*` launch arguments; they never reach the network.
    private static var isUITest: Bool {
        UserDefaults.standard.string(forKey: "waqar.uitest.resetPrayerSettings") != nil
    }

    init(folder: URL? = nil, session: URLSession = .shared) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = folder ?? support.appendingPathComponent("WaqarEnc", isDirectory: true)
        self.folder = folder
        self.session = session
        reachesNetwork = !Self.isUITest
        // Two small files, read once.
        let written = (try? Data(contentsOf: folder.appendingPathComponent(Self.installedName)))
            .flatMap { try? JSONDecoder().decode(WaqarEncInstalled.self, from: $0) } ?? WaqarEncInstalled()
        installed = written.kept { name in
            let values = try? folder.appendingPathComponent(name).resourceValues(forKeys: [.fileSizeKey])
            return values?.fileSize
        }
        index = (try? Data(contentsOf: folder.appendingPathComponent(WaqarEncIndex.fileName))).flatMap { try? WaqarEncIndex(data: $0) }
    }

    nonisolated private static let installedName = "installed.json"

    func isOnPhone(_ ref: WaqarEncRef) -> Bool { installed.item(ref) != nil }

    /// A newer version of what is on the phone, or of what came with the app.
    func update(_ ref: WaqarEncRef) -> WaqarEncItem? {
        if isOnPhone(ref) { return installed.update(ref, in: index) }
        guard let version = WaqarEncBundled.version(ref), let listed = index?.item(ref.kind, id: ref.id), listed.version != version else { return nil }
        return listed
    }

    // MARK: - The list

    /// Asks for the list again, at most once in half a day unless `force`d. The kept one stays when that fails.
    func refresh(force: Bool = false) async {
        if let refreshing { return await refreshing.value }
        guard reachesNetwork else { return }
        if !force, index != nil, let refreshed, Date().timeIntervalSince(refreshed) < 12 * 3600 { return }
        listing = .loading
        let task = Task { await fetchList() }
        refreshing = task
        await task.value
        refreshing = nil
    }

    private func fetchList() async {
        let request = Self.request(WaqarEncIndex.fileName)
        guard let (data, response) = try? await session.data(for: request), (response as? HTTPURLResponse)?.statusCode == 200,
              data.count <= WaqarEncIndex.maxBytes, let new = try? WaqarEncIndex(data: data) else {
            listing = .failed
            return
        }
        refreshed = Date()
        listing = .idle
        if new != index { index = new }
        let folder = self.folder
        await Task.detached(priority: .utility) { try? Self.keep(data, WaqarEncIndex.fileName, in: folder) }.value
    }

    nonisolated private static func request(_ path: String) -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent(path), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        // The file is asked for as it lies there: the size and the SHA-256 are of the zipped file.
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        return request
    }

    // MARK: - Downloading

    /// Starts, or starts again after a failure. A second tap while it runs does nothing.
    func download(_ kind: WaqarEncKind, _ item: WaqarEncItem) {
        let ref = WaqarEncRef(kind, item.id)
        guard jobs[ref] == nil, reachesNetwork else { return }
        work[ref] = .downloading(0)
        jobs[ref] = Task {
            let came = await fetch(kind, item)
            // Cancelled: `cancel` has cleaned up, and another download may have started since.
            guard !Task.isCancelled else { return }
            jobs[ref] = nil
            work[ref] = came ? nil : .failed
        }
    }

    /// The file listed for `ref`, if there is one.
    func download(_ ref: WaqarEncRef) {
        if let item = index?.item(ref.kind, id: ref.id) { return download(ref.kind, item) }
        guard jobs[ref] == nil, reachesNetwork else { return }
        // The list has not come yet: it is asked for first.
        work[ref] = .downloading(0)
        jobs[ref] = Task {
            await refresh(force: true)
            guard !Task.isCancelled else { return }
            jobs[ref] = nil
            guard let item = index?.item(ref.kind, id: ref.id) else {
                work[ref] = .failed
                return
            }
            download(ref.kind, item)
        }
    }

    func cancel(_ ref: WaqarEncRef) {
        jobs[ref]?.cancel()
        jobs[ref] = nil
        work[ref] = nil
    }

    private func fetch(_ kind: WaqarEncKind, _ item: WaqarEncItem) async -> Bool {
        let ref = WaqarEncRef(kind, item.id)
        let watch = WaqarEncProgress { part in
            Task { @MainActor [weak self] in self?.progressed(ref, part) }
        }
        guard let (file, response) = try? await session.download(for: Self.request(item.file), delegate: watch) else { return false }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            try? FileManager.default.removeItem(at: file)
            return false
        }
        let folder = self.folder
        let kept = await Task.detached(priority: .userInitiated) { () -> Bool in
            defer { try? FileManager.default.removeItem(at: file) }
            guard let data = try? Data(contentsOf: file), item.isGenuine(data, digest: Self.sha256),
                  let json = WaqarEncGzip.unpack(data), kind.canRead(json) else { return false }
            return (try? Self.keep(data, WaqarEncInstalled.fileName(item), in: folder)) != nil
        }.value
        guard kept, !Task.isCancelled else { return false }
        var now = installed
        now.put(kind, item)
        await save(now, by: ref)
        return true
    }

    private func progressed(_ ref: WaqarEncRef, _ part: Double) {
        guard case .downloading(let before)? = work[ref], part >= before + 0.01 || part >= 1, part > before else { return }
        work[ref] = .downloading(min(part, 1))
    }

    nonisolated private static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - What is on the phone

    func delete(_ ref: WaqarEncRef) {
        cancel(ref)
        guard isOnPhone(ref) else { return }
        var now = installed
        now.remove(ref)
        Task { await save(now) }
    }

    /// The JSON of what is on the phone, unpacked away from the main thread; nil when it is not here or was damaged.
    func json(_ ref: WaqarEncRef) async -> Data? {
        guard let item = installed.item(ref) else { return nil }
        let file = folder.appendingPathComponent(WaqarEncInstalled.fileName(item))
        return await Task.detached(priority: .userInitiated) { () -> Data? in
            guard let data = try? Data(contentsOf: file) else { return nil }
            return WaqarEncGzip.unpack(data)
        }.value
    }

    /// The record first, then the files it no longer speaks of.
    private func save(_ now: WaqarEncInstalled, by own: WaqarEncRef? = nil) async {
        installed = now
        let folder = self.folder
        let before = saving
        let writing = Task.detached(priority: .utility) {
            await before?.value
            guard let data = try? JSONEncoder().encode(now) else { return }
            try? Self.keep(data, Self.installedName, in: folder)
        }
        saving = writing
        await writing.value
        // Another change may have come while this was written, or a file may be arriving: the last one cleans up.
        guard installed == now, jobs.keys.allSatisfy({ $0 == own }) else { return }
        for name in now.strays(in: (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    /// Written whole or not at all, in a folder kept out of the phone's backups.
    nonisolated private static func keep(_ data: Data, _ name: String, in folder: URL) throws {
        let manager = FileManager.default
        if !manager.fileExists(atPath: folder.path) {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var marked = folder
            try? marked.setResourceValues(values)
        }
        try data.write(to: folder.appendingPathComponent(name), options: .atomic)
    }
}

/// How much of a download has come. The task's own progress is watched, as the async download has no other word of it.
private final class WaqarEncProgress: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let onPart: @Sendable (Double) -> Void
    /// Set once, before the task starts.
    private var watch: NSKeyValueObservation?

    init(onPart: @escaping @Sendable (Double) -> Void) { self.onPart = onPart }

    func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
        let onPart = self.onPart
        watch = task.progress.observe(\.fractionCompleted) { progress, _ in onPart(progress.fractionCompleted) }
    }
}
