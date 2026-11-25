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
