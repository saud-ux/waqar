import UIKit

/// D186 (owner, 2026-12-06): share-card backgrounds the owner adds on the feedback page
/// (waqar-feedback.vercel.app) reach the app without an update or a TestFlight build.
///
/// The list lives in the Supabase table `share_backgrounds` and the photos in the public bucket
/// `share-backgrounds` (docs/backend/2026-12-06-share-backgrounds-D186.sql). The app's key can read
/// the active rows only; it cannot add, change or delete any. Nothing about the user is sent: the
/// request carries no identifier, only the key every copy of the app ships with.
///
/// Photos are kept in Caches, with the list beside them, so they show offline and at once on the next
/// visit. Each visit to «شارك» refreshes the list; a photo is downloaded once and removed when the
/// owner deletes or hides it.
struct WaqarRemoteBackground: Codable, Equatable {
    let id: String
    let name: String
    let path: String
    let rightsConfirmed: Bool
    /// The section of «شارك» the owner put it in: "waqar" is «ثيم وقار», anything else «صور عامة».
    var kind: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, name, path, kind
        case rightsConfirmed = "rights_confirmed"
    }

    /// The paths the bucket accepts (the table's check): no slashes, no dots before the extension.
    var hasSafePath: Bool {
        path.range(of: "^[a-z0-9-]+\\.(jpg|png|webp)$", options: .regularExpression) != nil
    }
}

enum WaqarRemoteBackgrounds {
    static let base = "https://oirphxkoynjmqwaloexa.supabase.co"
    static let listURL = URL(string: base + "/rest/v1/share_backgrounds"
        + "?select=id,name,path,rights_confirmed,kind&active=is.true&order=position.asc,created_at.asc")!
    static func photoURL(_ path: String) -> URL? {
        URL(string: base + "/storage/v1/object/public/share-backgrounds/" + path)
    }

    /// At most this many backgrounds are kept, so a mistake on the page cannot fill the phone.
    static let limit = 40

    static var folder: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent("ShareBackgrounds", isDirectory: true)
    }
    private static var listFile: URL { folder.appendingPathComponent("list.json") }
    static func file(for background: WaqarRemoteBackground) -> URL { folder.appendingPathComponent(background.path) }

    /// UI tests run with `-waqar.uitest.*` launch arguments; they never reach the network.
    private static var isUITest: Bool {
        UserDefaults.standard.string(forKey: "waqar.uitest.resetPrayerSettings") != nil
            || UserDefaults.standard.string(forKey: WaqarFeedbackService.uiTestKey) != nil
    }

    /// Decoded photos, so the share screen does not read a file on every redraw.
    private static let images = NSCache<NSString, UIImage>()
    static func image(at url: URL) -> UIImage? {
        if let hit = images.object(forKey: url.path as NSString) { return hit }
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        images.setObject(image, forKey: url.path as NSString)
        return image
    }

    /// The backgrounds whose photo is on the phone, in the owner's order.
    static func cached() -> [WaqarRemoteBackground] {
        guard let data = try? Data(contentsOf: listFile),
              let list = try? JSONDecoder().decode([WaqarRemoteBackground].self, from: data) else { return [] }
        return list.filter { $0.hasSafePath && FileManager.default.fileExists(atPath: file(for: $0).path) }
    }

    static func decode(_ data: Data) -> [WaqarRemoteBackground] {
        guard let list = try? JSONDecoder().decode([WaqarRemoteBackground].self, from: data) else { return [] }
        return Array(list.filter(\.hasSafePath).prefix(limit))
    }

    /// Fetches the list, downloads new photos and removes old ones. Returns true when what the share
    /// screen should show has changed. Any failure keeps what is already on the phone.
    @discardableResult
    static func refresh(session: URLSession = .shared) async -> Bool {
        guard !isUITest else { return false }
        var request = URLRequest(url: listURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue(WaqarFeedbackService.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let reply = try? await session.data(for: request),
              (reply.1 as? HTTPURLResponse)?.statusCode == 200 else { return false }
        let list = decode(reply.0)
        let before = cached()

        let manager = FileManager.default
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        for background in list where !manager.fileExists(atPath: file(for: background).path) {
            guard let url = photoURL(background.path),
                  let download = try? await session.data(from: url),
                  (download.1 as? HTTPURLResponse)?.statusCode == 200, !download.0.isEmpty else { continue }
            try? download.0.write(to: file(for: background), options: .atomic)
        }
        // Photos the owner deleted or hid.
        let keep = Set(list.map(\.path) + ["list.json"])
        for name in (try? manager.contentsOfDirectory(atPath: folder.path)) ?? [] where !keep.contains(name) {
            try? manager.removeItem(at: folder.appendingPathComponent(name))
        }
        if let encoded = try? JSONEncoder().encode(list) { try? encoded.write(to: listFile, options: .atomic) }
        return cached() != before
    }
}
