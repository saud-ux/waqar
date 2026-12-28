import CoreText
import CryptoKit
import Foundation

/// D261: the 604 page fonts of the 1421 print (KFGQPC QPC V2, p1.ttf … p604.ttf, 208 MB in all) are not in the app.
/// A page's font is fetched from `baseURL` when the page is first shown, with the two pages on each side of it;
/// it is kept only if its size and SHA-256 are the ones in waqar_madinah_1421_fonts.json, then stored in Application
/// Support (not backed up) and opened for drawing from its data, never registered for the whole app. Until a page's
/// font is here — no network, a failed fetch, the hosting not live yet — the reader draws that page as before (D253),
/// and a failure says nothing. «تنزيل المصحف كاملًا» fetches every missing font with a plain task while the app is
/// open, three at a time, without Low Data Mode's network (not a background session: leaving the app pauses it, and
/// it is started again from the menu); «حذف الخطوط» frees the space. Android's `PageFonts` does the same.
@MainActor
final class WaqarPageFonts: ObservableObject {
    /// Where the fonts are served, as pN.ttf with N from 1 to 604.
    nonisolated static let baseURL = URL(string: "https://pub-b65956e3c4e0418b9abaa394bc1072b8.r2.dev/qpc-v2/")!

    /// A font as waqar_madinah_1421_fonts.json lists it.
    struct Entry: Decodable, Equatable, Sendable {
        let bytes: Int
        let sha256: String
    }

    struct Manifest: Decodable, Sendable {
        let pages: Int
        /// By file name, "p1.ttf" to "p604.ttf".
        let files: [String: Entry]

        func entry(_ page: Int) -> Entry? { files[WaqarPageFonts.fileName(page)] }
        var totalBytes: Int { files.values.reduce(0) { $0 + $1.bytes } }
    }

    nonisolated static func fileName(_ page: Int) -> String { "p\(page).ttf" }
    nonisolated static func url(_ page: Int) -> URL { baseURL.appendingPathComponent(fileName(page)) }

    static let shared = WaqarPageFonts()

    /// The pages whose font is on the phone and was checked.
    @Published private(set) var stored: Set<Int> = []
    /// The pages being fetched now.
    @Published private(set) var fetching: Set<Int> = []
    /// While «تنزيل المصحف كاملًا» runs.
    @Published private(set) var isFetchingAll = false
    /// Changes whenever a font arrives or the fonts are deleted, so the pages drawn before are drawn again.
    @Published private(set) var revision = 0

    let manifest: Manifest?
    let directory: URL
    private let session: URLSession
    private var descriptors: [Int: CTFontDescriptor] = [:]
    /// When a page's fetch last failed: it is not asked again for a minute.
    private var failed: [Int: Date] = [:]
    private var all: Task<Void, Never>?

    init(bundle: Bundle = .main, directory: URL? = nil, session: URLSession = .shared) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = directory ?? support.appendingPathComponent("WaqarMushaf1421", isDirectory: true)
        let manifest = bundle.url(forResource: "waqar_madinah_1421_fonts", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(Manifest.self, from: $0) }
        self.directory = folder
        self.manifest = manifest
        self.session = session
        stored = Self.scan(folder, manifest: manifest)
    }

    var pageCount: Int { manifest?.pages ?? WaqarMadinah1421.pages }
    var isComplete: Bool { manifest != nil && stored.count >= pageCount }
    /// The whole mushaf's fonts in megabytes (1,000,000 bytes), as the menu says it.
    var totalMegabytes: Int { Int((Double(manifest?.totalBytes ?? 0) / 1_000_000).rounded()) }

    func fileURL(_ page: Int) -> URL { directory.appendingPathComponent(Self.fileName(page)) }

    func isFetching(_ page: Int) -> Bool { fetching.contains(page) }

    /// The page's font at `size`, or nil while it is not on the phone.
    func font(page: Int, size: CGFloat) -> CTFont? {
        guard stored.contains(page) else { return nil }
        if let descriptor = descriptors[page] { return CTFontCreateWithFontDescriptor(descriptor, size, nil) }
        guard let data = try? Data(contentsOf: fileURL(page)),
              let descriptor = CTFontManagerCreateFontDescriptorFromData(data as CFData) else {
            // Damaged since it was checked: fetched again next time. Not while a view is being drawn.
            Task { @MainActor in self.forget(page) }
            return nil
        }
        if descriptors.count >= 8 { descriptors.removeAll() }
        descriptors[page] = descriptor
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    /// A page is on the screen: its font, then those of the pages beside it, are fetched if they are not here.
    func want(_ page: Int) {
        for near in [page, page + 1, page - 1, page + 2, page - 2] where (1...pageCount).contains(near) {
            guard manifest?.entry(near) != nil, !stored.contains(near), !fetching.contains(near) else { continue }
            if let at = failed[near], Date().timeIntervalSince(at) < 60 { continue }
            Task { await load(near, constrained: true) }
        }
    }

    /// «تنزيل المصحف كاملًا»: every font that is not here yet, three at a time. Stops by itself after a run of
    /// failures (no network, or the hosting not live), and keeps what came.
    func fetchAll() {
        guard !isFetchingAll, manifest != nil else { return }
        isFetchingAll = true
        let missing = (1...pageCount).filter { !stored.contains($0) }
        all = Task {
            await withTaskGroup(of: Bool.self) { group in
                var queue = missing.makeIterator()
                for _ in 0..<3 {
                    if let page = queue.next() { group.addTask { await self.load(page, constrained: false) } }
                }
                var failures = 0
                for await fetched in group {
                    failures = fetched ? 0 : failures + 1
                    if Task.isCancelled || failures >= 6 {
                        group.cancelAll()
                        break
                    }
                    if let page = queue.next() { group.addTask { await self.load(page, constrained: false) } }
                }
            }
            isFetchingAll = false
            all = nil
        }
    }

    func cancelFetchAll() {
        all?.cancel()
    }

    /// «حذف الخطوط»: every page is drawn as before until its font is fetched again.
    func deleteAll() {
        all?.cancel()
        try? FileManager.default.removeItem(at: directory)
        descriptors.removeAll()
        failed.removeAll()
        stored.removeAll()
        revision += 1
    }

    // MARK: - Fetching

    /// True when the page's font is here at the end, fetched now or before.
    @discardableResult
    private func load(_ page: Int, constrained: Bool) async -> Bool {
        if stored.contains(page) { return true }
        guard let entry = manifest?.entry(page), !fetching.contains(page) else { return false }
        fetching.insert(page)
        defer { fetching.remove(page) }
        var request = URLRequest(url: Self.url(page), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.allowsConstrainedNetworkAccess = constrained
        do {
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let target = fileURL(page), folder = directory
            try await Task.detached(priority: .utility) {
                guard Self.isGenuine(data, entry) else { throw URLError(.cannotDecodeContentData) }
                try Self.keep(data, at: target, in: folder)
            }.value
            failed[page] = nil
            stored.insert(page)
            revision += 1
            return true
        } catch {
            // A cancelled fetch is not a failure: the page may be asked for again at once.
            if !(error is CancellationError), (error as? URLError)?.code != .cancelled { failed[page] = Date() }
            return false
        }
    }

    private func forget(_ page: Int) {
        try? FileManager.default.removeItem(at: fileURL(page))
        descriptors[page] = nil
        if stored.remove(page) != nil { revision += 1 }
    }

    /// The font is exactly the one listed: its size, then its SHA-256.
    nonisolated static func isGenuine(_ data: Data, _ entry: Entry) -> Bool {
        guard data.count == entry.bytes else { return false }
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return digest == entry.sha256.lowercased()
    }

    /// Written whole or not at all, in a folder kept out of the phone's backups.
    nonisolated static func keep(_ data: Data, at url: URL, in folder: URL) throws {
        let manager = FileManager.default
        if !manager.fileExists(atPath: folder.path) {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var marked = folder
            try? marked.setResourceValues(values)
        }
        try data.write(to: url, options: .atomic)
    }

    /// The fonts already on the phone, as they were checked when they came: each file has its listed size.
    nonisolated static func scan(_ folder: URL, manifest: Manifest?) -> Set<Int> {
        guard let manifest else { return [] }
        let manager = FileManager.default
        var found = Set<Int>()
        for page in 1...max(manifest.pages, 1) {
            guard let entry = manifest.entry(page),
                  let size = (try? manager.attributesOfItem(atPath: folder.appendingPathComponent(fileName(page)).path))?[.size] as? NSNumber,
                  size.intValue == entry.bytes else { continue }
            found.insert(page)
        }
        return found
    }
}
