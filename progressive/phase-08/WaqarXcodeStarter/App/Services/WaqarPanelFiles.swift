import Combine
import Foundation
import UIKit

/// D243: files the owner puts in the public bucket `panel-files` (pictures; other areas may fetch other files with
/// `download`). A field `image`/`file` holds the path; nothing about the person is sent. Kept in Caches, so a
/// picture shows at once on the next visit; until it is on the phone the item shows without it.
enum WaqarPanelFiles {
    static let base = WaqarRemoteBackgrounds.base + "/storage/v1/object/public/panel-files/"
    static let imageBytes = 5 * 1024 * 1024

    /// 1–120 of A–Z a–z 0–9 . _ - /, no `..`, no empty folder.
    static func isPath(_ text: String) -> Bool {
        text.range(of: "^[A-Za-z0-9._/-]{1,120}$", options: .regularExpression) != nil
            && !text.contains("..") && !text.hasPrefix("/") && !text.hasSuffix("/") && !text.contains("//")
    }

    /// A JSON field as a path, or nil.
    static func path(_ value: Any?) -> String? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), isPath(text) else { return nil }
        return text
    }

    static func url(_ path: String) -> URL? { isPath(path) ? URL(string: base + path) : nil }

    /// JPEG, PNG or WebP, by their first bytes.
    static func isImage(_ data: Data) -> Bool {
        let bytes = [UInt8](data.prefix(12))
        guard bytes.count >= 4 else { return false }
        if bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF { return true }
        if bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47 { return true }
        return bytes.count == 12 && bytes[0...3] == [0x52, 0x49, 0x46, 0x46] && bytes[8...11] == [0x57, 0x45, 0x42, 0x50]
    }

    static var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("PanelFiles", isDirectory: true)
    }

    static func file(_ path: String) -> URL { folder.appendingPathComponent(path) }

    static func cached(_ path: String) -> Data? {
        guard isPath(path) else { return nil }
        return try? Data(contentsOf: file(path))
    }

    /// The file from the phone, or downloaded once and kept; nil when it is missing, too big or fails `check`.
    static func download(_ path: String, maxBytes: Int, check: @escaping (Data) -> Bool,
                         session: URLSession = .shared) async -> Data? {
        if let kept = cached(path) { return kept }
        guard let url = url(path) else { return nil }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200, !data.isEmpty, data.count <= maxBytes, check(data) else { return nil }
        let target = file(path)
        try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: target, options: .atomic)
        return data
    }
}

/// D243: the owner's pictures for the screens. `image(_:)` answers at once from memory or the phone, and asks for a
/// missing one in the background; the screens that watch this draw again when it arrives.
@MainActor
final class WaqarPanelImages: ObservableObject {
    static let shared = WaqarPanelImages()
    /// Bumped when a picture has arrived.
    @Published private(set) var revision = 0
    private var memory: [String: UIImage] = [:]
    /// When each missing picture was last asked for; a failed one is asked again after a minute.
    private var asked: [String: Date] = [:]

    func image(_ path: String) -> UIImage? {
        if let shown = memory[path] { return shown }
        if let data = WaqarPanelFiles.cached(path), let image = UIImage(data: data) {
            memory[path] = image
            return image
        }
        fetch(path)
        return nil
    }

    private func fetch(_ path: String) {
        guard WaqarPanelFiles.isPath(path) else { return }
        if let last = asked[path], Date().timeIntervalSince(last) < 60 { return }
        asked[path] = Date()
        Task {
            guard let data = await WaqarPanelFiles.download(path, maxBytes: WaqarPanelFiles.imageBytes, check: WaqarPanelFiles.isImage),
                  let image = UIImage(data: data) else { return }
            memory[path] = image
            revision += 1
        }
    }
}
