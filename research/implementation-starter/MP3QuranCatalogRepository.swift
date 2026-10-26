import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Live MP3Quran V3 catalog with local last-known-good fallback.
/// A catalog is *not* permission to stream/download any specific recording.
/// The caller must pass a separate, reviewed license gate before audio actions.
public enum WaqarCatalogSource: String { case network, cached }
public struct WaqarCatalogResult {
    public let catalog: MP3QuranCatalog
    public let source: WaqarCatalogSource
}
public enum WaqarCatalogError: Error {
    case badHTTPStatus(Int)
    case emptyData
    case oversizedResponse
    case unexpectedContentType(String)
    case noCachedCatalog
}

public actor MP3QuranCatalogRepository {
    private let session: URLSession
    private let cacheURL: URL
    public static let endpoint = URL(string: "https://www.mp3quran.net/api/v3/reciters?language=ar")!

    public init(cacheURL: URL, session: URLSession = .shared) {
        self.cacheURL = cacheURL
        self.session = session
    }

    public func load() async throws -> WaqarCatalogResult {
        do {
            var request = URLRequest(url: Self.endpoint)
            request.timeoutInterval = 20
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw WaqarCatalogError.badHTTPStatus(0) }
            guard (200...299).contains(http.statusCode) else { throw WaqarCatalogError.badHTTPStatus(http.statusCode) }
            guard !data.isEmpty else { throw WaqarCatalogError.emptyData }
            guard data.count <= 8_000_000 else { throw WaqarCatalogError.oversizedResponse }
            // Some endpoints return JSON with a charset or no declared type.
            if let mime = http.mimeType, mime != "application/json" && !mime.hasSuffix("+json") {
                throw WaqarCatalogError.unexpectedContentType(mime)
            }
            let decoded = try JSONDecoder().decode(MP3QuranCatalog.self, from: data)
            guard !decoded.reciters.isEmpty else { throw WaqarCatalogError.emptyData }
            // Atomic write prevents partially written JSON being treated as valid cache.
            try FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(),
                                                     withIntermediateDirectories: true)
            try data.write(to: cacheURL, options: .atomic)
            return WaqarCatalogResult(catalog: decoded, source: .network)
        } catch {
            // Offline support: stored catalog is only a list of possible audio, not cached tracks.
            guard let cached = try? Data(contentsOf: cacheURL),
                  let decoded = try? JSONDecoder().decode(MP3QuranCatalog.self, from: cached),
                  !decoded.reciters.isEmpty else { throw error }
            return WaqarCatalogResult(catalog: decoded, source: .cached)
        }
    }
}
