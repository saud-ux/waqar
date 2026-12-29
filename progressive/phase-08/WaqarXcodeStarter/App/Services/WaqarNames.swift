import SwiftUI
import UIKit
import UserNotifications
import WaqarPresentationCore
import WaqarWords

/// «أسماء الله الحسنى» as shown now (D266, D267): the owner's list from the panel once it is on the phone, else the
/// bundled one (`App/Resources/Names`, the same files Android reads). A new list is a new file on the panel; until it
/// arrives and passes its checks, the last good one stays.
@MainActor
final class WaqarNames: ObservableObject {
    static let shared = WaqarNames()

    /// The panel's choices for the pages.
    @Published private(set) var panel = WaqarPanelNames()
    @Published private var owners: WaqarNamesOfAllah?
    private var ownersPath: String?
    private var working: String?
    /// D268: a list arrived after the app opened; the app hands it to the widget.
    var changed: (() -> Void)?
    private let bundled: WaqarNamesOfAllah?

    private init() {
        bundled = Bundle.main.url(forResource: "waqar_names", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }.flatMap { try? WaqarNamesOfAllah(data: $0) }
        follow(WaqarPanel.shared.config)
    }

    /// The list on the phone, shown or not.
    var list: WaqarNamesOfAllah? { owners ?? bundled }

    /// Nil while it must stay hidden: a build from the App Store shows it when the owner says so on the panel, or, with
    /// nothing said there, after the scholar's review (`reviewed`). Debug and TestFlight builds always show it.
    var shown: WaqarNamesOfAllah? {
        guard let list = owners ?? bundled else { return nil }
        return !WaqarShareTemplates.isAppStoreBuild || (panel.visible ?? list.reviewed) ? list : nil
    }

    /// «اسم اليوم» is on the page of widgets while the names are shown, in builds that have the widget (project.yml).
    static var listsWidget: Bool {
        #if WAQAR_NAMES_WIDGET
        return shared.shown != nil
        #else
        return false
        #endif
    }

    /// The owner's list may have been made before the names had `latin`; the bundled one says it then.
    func latin(_ name: WaqarNamesOfAllah.Name) -> String? { name.latin ?? bundled?.names.first { $0.name == name.name }?.latin }

    // MARK: - The panel

    /// Not the caches folder: a corrected text must not go back to the old one when the phone frees space.
    private static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Names", isDirectory: true)
    }
    private static func file(_ path: String) -> URL { folder.appendingPathComponent(path.replacingOccurrences(of: "/", with: "~")) }

    /// Takes the panel's row now, and its list when it changed. Safe to call often.
    func follow(_ config: WaqarAppConfig) {
        let new = WaqarPanelNames(json: config.value(WaqarPanelNames.key))
        if new != panel {
            let reminderChanged = new.reminderTitle != panel.reminderTitle || new.reminderBody != panel.reminderBody
                || new.reminderHour != panel.reminderHour || new.reminderMinute != panel.reminderMinute
            panel = new
            if reminderChanged { Task { await WaqarNameReminder.shared.renew() } }
        }
        guard new.file != ownersPath else { return }
        guard let path = new.file else {
            owners = nil
            ownersPath = nil
            try? FileManager.default.removeItem(at: Self.folder)
            return
        }
        if let kept = (try? Data(contentsOf: Self.file(path))).flatMap({ try? WaqarNamesOfAllah(data: $0) }) {
            use(kept, path)
        } else if working != path {
            working = path
            Task { await download(path) }
        }
    }

    private func download(_ path: String) async {
        defer { if working == path { working = nil } }
        guard let url = WaqarPanelFiles.url(path) else { return }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200, data.count <= WaqarNamesOfAllah.maxBytes,
              let list = try? WaqarNamesOfAllah(data: data), panel.file == path else { return }
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try? data.write(to: Self.file(path), options: .atomic)
        use(list, path)
    }

    private func use(_ list: WaqarNamesOfAllah, _ path: String) {
        owners = list
        ownersPath = path
        // D268: the «اسم اليوم» widget takes the new list.
        changed?()
        let kept = Self.file(path).lastPathComponent
        for old in (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? []
        where old.lastPathComponent != kept {
            try? FileManager.default.removeItem(at: old)
        }
    }

    // MARK: - The photos

    /// Width over height, the same for every photo (1290 × 2027).
    nonisolated static let photoShape: CGFloat = 7.0 / 11.0

    private static let photos: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 6
        return cache
    }()

    static func cachedPhoto(_ name: WaqarNamesOfAllah.Name) -> UIImage? { photos.object(forKey: (name.image ?? name.photo) as NSString) }

    /// The owner's photo when the name has one and it can be downloaded, else the app's own; nil for neither. Read and
    /// decoded away from the main thread, so choosing a name never stops the page.
    static func photo(_ name: WaqarNamesOfAllah.Name) async -> UIImage? {
        if let known = cachedPhoto(name) { return known }
        if let path = name.image,
           let data = await WaqarPanelFiles.download(path, maxBytes: WaqarPanelFiles.imageBytes, check: WaqarPanelFiles.isImage),
           let image = await decoded({ UIImage(data: data) }) {
            photos.setObject(image, forKey: path as NSString)
            return image
        }
        guard !name.photo.isEmpty, let file = Bundle.main.path(forResource: name.photo, ofType: "webp") else { return nil }
        let image = await decoded { UIImage(contentsOfFile: file) }
        if let image, name.image == nil { photos.setObject(image, forKey: name.photo as NSString) }
        return image
    }

    private static func decoded(_ read: @escaping @Sendable () -> UIImage?) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let image = read() else { return nil }
            return image.preparingForDisplay() ?? image
        }.value
    }
}

/// «ذكّرني باسم اليوم» (D266): one repeating notice on the phone's clock, off until the person turns it on. The panel may
/// change its words and its time (D267); 8:00 without it. The time the person picks is theirs (D276): the panel's no longer
/// moves it.
@MainActor
final class WaqarNameReminder: ObservableObject {
    static let shared = WaqarNameReminder()
    nonisolated static let identifier = "waqar.names.daily"
    private static let key = "waqar.names.reminder"

    private static let timeKey = "waqar.names.reminderMinutes"

    @Published private(set) var isOn = UserDefaults.standard.bool(forKey: key)
    /// Minutes of the day, once the person picked a time.
    @Published private var chosen = UserDefaults.standard.object(forKey: timeKey) as? Int

    var minutes: Int {
        if let chosen, (0..<1440).contains(chosen) { return chosen }
        let panel = WaqarNames.shared.panel
        return panel.reminderHour * 60 + panel.reminderMinute
    }

    func setTime(_ minutes: Int) async {
        chosen = minutes
        UserDefaults.standard.set(minutes, forKey: Self.timeKey)
        await renew()
    }

    /// The panel changed the notice: the waiting one is made again.
    func renew() async {
        if isOn { await set(true) }
    }

    func set(_ on: Bool) async {
        isOn = on
        UserDefaults.standard.set(on, forKey: Self.key)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
        guard on else { return }
        let panel = WaqarNames.shared.panel
        let content = UNMutableNotificationContent()
        content.title = panel.reminderTitle ?? tr("اسم اليوم")
        content.body = panel.reminderBody ?? tr("تعرّف على اسم اليوم من أسماء الله الحسنى.")
        content.sound = .default
        content.threadIdentifier = Self.identifier
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: minutes / 60, minute: minutes % 60), repeats: true)
        try? await center.add(UNNotificationRequest(identifier: Self.identifier, content: content, trigger: trigger))
    }
}
