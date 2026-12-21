import UIKit

/// D223 (owner, 2026-12-21): the Home photo, one for the light look and one for the dark look, chosen on the
/// feedback page (waqar-feedback.vercel.app), reaches the app without an update or a TestFlight build.
///
/// The list lives in the Supabase table `home_backgrounds` and the photos in the public bucket
/// `home-backgrounds` (docs/backend/2026-12-21-home-backgrounds-D223.sql). The app's key reads the shown rows
/// only. The page uploads the scene ready-made: the photo as the owner placed it, with its own sky above it,
/// 1170 px wide, its bottom edge where the photo ends on Home. Home adds its own veil and fade, as for its own
/// photo. With no photo for a look, Home keeps the app's own. Nothing about the user is sent.
struct WaqarRemoteHomePhoto: Codable, Equatable {
    let id: String
    let path: String
    /// "light" or "dark".
    let look: String
    /// The colour along the photo's top, for the space above it when Home is pulled down.
    /// Optional, so a row without it still decodes.
    var sky: String? = nil
    let rightsConfirmed: Bool

    enum CodingKeys: String, CodingKey {
        case id, path, look, sky
        case rightsConfirmed = "rights_confirmed"
    }

    var hasSafePath: Bool {
        path.range(of: "^[a-z0-9-]+\\.(jpg|png|webp)$", options: .regularExpression) != nil
    }

    /// The sky as 0xRRGGBB, or nil when it is not a colour.
    var skyHex: UInt32? {
        guard let sky, sky.range(of: "^#[0-9a-fA-F]{6}$", options: .regularExpression) != nil else { return nil }
        return UInt32(sky.dropFirst(), radix: 16)
    }
}

enum WaqarRemoteHomePhotos {
    static let listURL = URL(string: WaqarRemoteBackgrounds.base + "/rest/v1/home_backgrounds"
        + "?select=id,path,look,sky,rights_confirmed&active=is.true&order=created_at.desc")!
    static func photoURL(_ path: String) -> URL? {
        URL(string: WaqarRemoteBackgrounds.base + "/storage/v1/object/public/home-backgrounds/" + path)
    }

    static var folder: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent("HomePhotos", isDirectory: true)
    }
    private static var listFile: URL { folder.appendingPathComponent("list.json") }
    static func file(for photo: WaqarRemoteHomePhoto) -> URL { folder.appendingPathComponent(photo.path) }

    /// UI tests run with `-waqar.uitest.*` launch arguments; they never reach the network.
    private static var isUITest: Bool {
        UserDefaults.standard.string(forKey: "waqar.uitest.resetPrayerSettings") != nil
            || UserDefaults.standard.string(forKey: WaqarFeedbackService.uiTestKey) != nil
    }

    /// At most one per look: the newest the page shows.
    static func decode(_ data: Data) -> [WaqarRemoteHomePhoto] {
        guard let list = try? JSONDecoder().decode([WaqarRemoteHomePhoto].self, from: data) else { return [] }
        var seen = Set<String>()
        return list.filter { $0.hasSafePath && ["light", "dark"].contains($0.look) && seen.insert($0.look).inserted }
    }

    private static let images = NSCache<NSString, UIImage>()

    /// As `WaqarShareTemplates.isAppStoreBuild`, kept here so the unit tests compile this file alone.
    private static var isAppStoreBuild: Bool {
        #if DEBUG
        return false
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "receipt"
        #endif
    }

    /// The photo for this look and its sky colour, if it is on the phone. App Store builds show only photos
    /// whose rights the owner has confirmed (D96/D118).
    static func current(dark: Bool) -> (image: UIImage, sky: UInt32)? {
        guard let data = try? Data(contentsOf: listFile) else { return nil }
        let look = dark ? "dark" : "light"
        guard let photo = decode(data).first(where: {
            $0.look == look && ($0.rightsConfirmed || !isAppStoreBuild)
        }) else { return nil }
        let url = file(for: photo)
        let image = images.object(forKey: url.path as NSString) ?? UIImage(contentsOfFile: url.path)
        guard let image else { return nil }
        images.setObject(image, forKey: url.path as NSString)
        return (image, photo.skyHex ?? 0xE9D4CC)
    }

    /// Fetches the list, downloads new photos and removes old ones. Returns true when Home should look again.
    /// Any failure keeps what is already on the phone.
    @discardableResult
    static func refresh(session: URLSession = .shared) async -> Bool {
        guard !isUITest else { return false }
        var request = URLRequest(url: listURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue(WaqarFeedbackService.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let reply = try? await session.data(for: request),
              (reply.1 as? HTTPURLResponse)?.statusCode == 200,
              (try? JSONSerialization.jsonObject(with: reply.0)) is [Any] else { return false }
        let list = decode(reply.0)
        let before = try? Data(contentsOf: listFile)

        let manager = FileManager.default
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        var downloaded = false
        for photo in list where !manager.fileExists(atPath: file(for: photo).path) {
            guard let url = photoURL(photo.path),
                  let download = try? await session.data(from: url),
                  (download.1 as? HTTPURLResponse)?.statusCode == 200, !download.0.isEmpty else { continue }
            try? download.0.write(to: file(for: photo), options: .atomic)
            downloaded = true
        }
        let keep = Set(list.map(\.path) + ["list.json"])
        for name in (try? manager.contentsOfDirectory(atPath: folder.path)) ?? [] where !keep.contains(name) {
            try? manager.removeItem(at: folder.appendingPathComponent(name))
        }
        let encoded = try? JSONEncoder().encode(list)
        if let encoded { try? encoded.write(to: listFile, options: .atomic) }
        return downloaded || encoded != before
    }
}
