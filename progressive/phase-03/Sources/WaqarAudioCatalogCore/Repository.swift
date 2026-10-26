import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum WaqarCatalogError: Error, Equatable {
    case badHTTPStatus(Int), badContentType, badPayload, tooLarge, emptyCatalog, missingCache, invalidCache
}
public struct CatalogFetchResponse {
    public let data: Data
    public let statusCode: Int
    public let contentType: String?
    public init(data: Data, statusCode: Int, contentType: String?) {
        self.data = data; self.statusCode = statusCode; self.contentType = contentType
    }
}

/// Injection keeps unit tests network-independent. Only catalog JSON is fetched here.
public protocol CatalogHTTPClient {
    func fetch(_ url: URL) async throws -> CatalogFetchResponse
}
public struct URLSessionCatalogClient: CatalogHTTPClient {
    public init() {}
    public func fetch(_ url: URL) async throws -> CatalogFetchResponse {
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        let http = response as? HTTPURLResponse
        return CatalogFetchResponse(data: data, statusCode: http?.statusCode ?? 0, contentType: http?.mimeType)
    }
}
public struct CatalogSnapshot: Codable {
    public let schemaVersion: Int
    public let sourceURL: String
    public let fetchedAt: Date
    public let catalog: ProviderCatalog
}
public enum CatalogOrigin: String { case network, localCache }
public struct CatalogLoadResult {
    public let catalog: ProviderCatalog
    public let source: CatalogOrigin
    public let fetchedAt: Date
    public var ownerReciters: [ResolvedReciter] { WaqarReciterResolver.resolve(catalog) }
}

public actor WaqarAudioCatalogRepository {
    private let cacheURL: URL
    private let client: any CatalogHTTPClient
    public init(cacheURL: URL, client: any CatalogHTTPClient = URLSessionCatalogClient()) {
        self.cacheURL = cacheURL; self.client = client
    }
    private func validated(_ response: CatalogFetchResponse) throws -> ProviderCatalog {
        guard (200...299).contains(response.statusCode) else { throw WaqarCatalogError.badHTTPStatus(response.statusCode) }
        guard !response.data.isEmpty else { throw WaqarCatalogError.badPayload }
        guard response.data.count <= 8_000_000 else { throw WaqarCatalogError.tooLarge }
        if let ct = response.contentType?.lowercased(), !ct.contains("application/json") && !ct.contains("+json") {
            throw WaqarCatalogError.badContentType
        }
        guard let data = try? JSONDecoder().decode(ProviderCatalog.self, from: response.data) else { throw WaqarCatalogError.badPayload }
        guard !data.reciters.isEmpty else { throw WaqarCatalogError.emptyCatalog }
        // Reject nonsensical response rather than caching it as last-known-good.
        guard data.reciters.allSatisfy({ $0.id > 0 && !$0.name.isEmpty }) else { throw WaqarCatalogError.badPayload }
        return data
    }
    public func loadCached() throws -> CatalogLoadResult {
        guard FileManager.default.fileExists(atPath: cacheURL.path) else { throw WaqarCatalogError.missingCache }
        guard let bytes = try? Data(contentsOf: cacheURL), bytes.count <= 8_000_000,
              let snapshot = try? JSONDecoder().decode(CatalogSnapshot.self, from: bytes),
              snapshot.schemaVersion == 1, snapshot.sourceURL == WaqarApprovedAudio.endpoint.absoluteString,
              !snapshot.catalog.reciters.isEmpty else { throw WaqarCatalogError.invalidCache }
        return CatalogLoadResult(catalog: snapshot.catalog, source: .localCache, fetchedAt: snapshot.fetchedAt)
    }
    public func refresh(at date: Date = Date()) async throws -> CatalogLoadResult {
        do {
            let response = try await client.fetch(WaqarApprovedAudio.endpoint)
            let catalog = try validated(response)
            let snapshot = CatalogSnapshot(schemaVersion: 1, sourceURL: WaqarApprovedAudio.endpoint.absoluteString,
                                           fetchedAt: date, catalog: catalog)
            let bytes = try JSONEncoder().encode(snapshot)
            try FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try bytes.write(to: cacheURL, options: .atomic)
            return CatalogLoadResult(catalog: catalog, source: .network, fetchedAt: date)
        } catch {
            if let saved = try? loadCached() { return saved }
            throw error
        }
    }
}
