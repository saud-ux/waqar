import SwiftUI
import UIKit
import UserNotifications
import WaqarPresentationCore
import WaqarWords

/// D266: «أسماء الله الحسنى» on this phone. The list is in `App/Resources/Names/waqar_names.json` with a photo for
/// each name, the same files Android reads.
@MainActor
enum WaqarNames {
    /// Nil while it must stay hidden: a build from the App Store shows it only after the scholar's review
    /// (`reviewed` in the file); Debug and TestFlight builds show it before, so the owner can try it.
    static let shown: WaqarNamesOfAllah? = {
        guard let url = Bundle.main.url(forResource: "waqar_names", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let names = try? WaqarNamesOfAllah(data: data) else { return nil }
        return names.reviewed || !WaqarShareTemplates.isAppStoreBuild ? names : nil
    }()

    /// Width over height, the same for every photo (1290 × 2027).
    nonisolated static let photoShape: CGFloat = 7.0 / 11.0

    private static let photos: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 6
        return cache
    }()

    static func cachedPhoto(_ name: WaqarNamesOfAllah.Name) -> UIImage? { photos.object(forKey: name.photo as NSString) }

    /// Read and decoded away from the main thread, so choosing a name never stops the page.
    static func photo(_ name: WaqarNamesOfAllah.Name) async -> UIImage? {
        if let known = cachedPhoto(name) { return known }
        guard let path = Bundle.main.path(forResource: name.photo, ofType: "webp") else { return nil }
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let image = UIImage(contentsOfFile: path) else { return nil }
            return image.preparingForDisplay() ?? image
        }.value
        if let image { photos.setObject(image, forKey: name.photo as NSString) }
        return image
    }
}

/// «ذكّرني باسم اليوم» (D266): one repeating notice at 8:00 on the phone's clock, off until the person turns it on.
@MainActor
final class WaqarNameReminder: ObservableObject {
    static let shared = WaqarNameReminder()
    nonisolated static let identifier = "waqar.names.daily"
    nonisolated static let hour = 8
    private static let key = "waqar.names.reminder"

    @Published private(set) var isOn = UserDefaults.standard.bool(forKey: key)

    func set(_ on: Bool) async {
        isOn = on
        UserDefaults.standard.set(on, forKey: Self.key)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
        guard on else { return }
        let content = UNMutableNotificationContent()
        content.title = tr("اسم اليوم")
        content.body = tr("تعرّف على اسم اليوم من أسماء الله الحسنى.")
        content.sound = .default
        content.threadIdentifier = Self.identifier
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: Self.hour, minute: 0), repeats: true)
        try? await center.add(UNNotificationRequest(identifier: Self.identifier, content: content, trigger: trigger))
    }
}
