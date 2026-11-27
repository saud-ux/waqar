import Photos
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Where a story card can go (owner, 2026-11-21, D101). Nothing on the card says how to get the app:
/// the link travels next to the image where the platform allows it.
enum WaqarShareLinks {
    /// The App Store page (live since 2026-11-25, D119). Sent with the image where the platform allows.
    static let appStoreURL: URL? = URL(string: "https://apps.apple.com/app/id6827076271")
    /// The Meta App ID that Instagram has required for sharing to Stories since January 2023.
    /// nil until the owner registers «وقار» with Meta; the Instagram button stays hidden until then.
    static let facebookAppID: String? = nil
}

/// Instagram Stories through the documented `instagram-stories://share` URL scheme
/// (developers.facebook.com/docs/instagram-platform/sharing-to-stories, read 2026-11-21).
/// Instagram cannot attach a link to a story for other apps, so the App Store link is put on the
/// pasteboard with the image for the user to paste into a link sticker.
@MainActor
enum WaqarInstagramStories {
    private static let scheme = "instagram-stories://share"

    static var isAvailable: Bool {
        guard WaqarShareLinks.facebookAppID != nil, let url = URL(string: scheme) else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    /// Returns false when Instagram could not be opened.
    static func share(_ image: UIImage) -> Bool {
        guard let appID = WaqarShareLinks.facebookAppID,
              let url = URL(string: scheme + "?source_application=" + appID),
              let data = image.pngData() else { return false }
        var item: [String: Any] = ["com.instagram.sharedSticker.backgroundImage": data]
        if let link = WaqarShareLinks.appStoreURL {
            item[UTType.plainText.identifier] = link.absoluteString
        }
        UIPasteboard.general.setItems([item], options: [.expirationDate: Date().addingTimeInterval(5 * 60)])
        UIApplication.shared.open(url)
        return true
    }
}

/// Snapchat through Creative Kit Lite (owner, 2026-11-27, D148): no SDK, the card goes on the
/// pasteboard under Creative Kit's keys and Snapchat opens its Preview screen with it
/// (github.com/Snapchat/creative-kit, README and ios/CKLiteSample, read 2026-11-27).
/// Snap Kit project «waqar»: the Staging client ID works only for the Demo Users listed in the
/// portal; switch `approved` to true once Snap approves the project, to use the Production ID.
@MainActor
enum WaqarSnapchatCreativeKit {
    static let approved = false
    static let productionClientID = "8ddadff9-7418-4e8a-aa5e-a19daae87bc0"
    static let stagingClientID = "196de0fa-01c8-4cbe-ba9e-a88552c1f838"
    static var clientID: String { approved ? productionClientID : stagingClientID }

    private static let previewURL = "snapchat://creativekit/preview/1"
    /// Shown under the card in Snapchat's editor (Creative Kit allows up to 250 characters).
    static let caption = "من تطبيق وقار"

    static var isAvailable: Bool {
        guard let url = URL(string: previewURL) else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    /// Returns false when Snapchat could not be opened (not installed, or the image failed).
    static func share(_ image: UIImage) -> Bool {
        guard var components = URLComponents(string: previewURL),
              let data = image.jpegData(compressionQuality: 0.92) else { return false }
        let item: [String: Any] = [
            "com.snapchat.creativekit.clientID": clientID,
            "com.snapchat.creativekit.backgroundImage": data,
            "com.snapchat.creativekit.captionText": caption,
        ]
        // Expires in 5 minutes; Snapchat clears it as soon as it reads it.
        UIPasteboard.general.setItems([item], options: [.expirationDate: Date().addingTimeInterval(5 * 60)])
        let name = (Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String) ?? "Waqar"
        components.queryItems = [
            URLQueryItem(name: "checkcount", value: String(UIPasteboard.general.changeCount)),
            URLQueryItem(name: "clientId", value: clientID),
            URLQueryItem(name: "appDisplayName", value: name),
        ]
        guard let url = components.url, UIApplication.shared.canOpenURL(url) else { return false }
        UIApplication.shared.open(url)
        return true
    }
}

enum WaqarPhotoSaver {
    enum Outcome { case saved, denied, failed }

    /// Adds the image to Photos, asking only for add-only access.
    static func save(_ image: UIImage) async -> Outcome {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }
            return .saved
        } catch {
            return .failed
        }
    }
}

/// The system share sheet (WhatsApp, X, Snapchat, Messages…) with the image and, once published,
/// the App Store link.
struct WaqarActivitySheet: UIViewControllerRepresentable {
    let image: UIImage

    func makeUIViewController(context: Context) -> UIActivityViewController {
        var items: [Any] = [image]
        if let link = WaqarShareLinks.appStoreURL { items.append(link) }
        return UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
