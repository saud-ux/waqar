import Foundation
import SwiftUI
import WaqarPresentationCore
import WaqarWords

/// D215: the chosen language, saved in the App Group so the widgets speak it too. Compiled in both
/// the app and the widget extension.
enum WaqarLanguageStore {
    static let key = "waqar.language"
    static var group: UserDefaults? { UserDefaults(suiteName: WaqarWidgetStorage.appGroup) }

    /// The widget extension has no app to ask: it reads the saved choice before it draws anything.
    /// Until the app has run once, the widgets stay in Arabic.
    static func loadForWidgets() {
        registerDownloaded()
        let saved = WaqarLanguage.of(group?.string(forKey: key)) ?? .arabic
        guard saved != WaqarWords.language else { return }
        use(saved)
    }

    /// D243: a built-in language from the bundle, a downloaded one from its file. A file that is gone keeps Arabic.
    @discardableResult
    static func use(_ language: WaqarLanguage) -> Bool {
        guard !language.isBuiltIn else { return WaqarWords.use(language, from: .main) }
        guard let data = try? Data(contentsOf: downloadedFile(language.code)),
              let table = WaqarWords.table(fromFile: data) else { WaqarWords.use(.arabic); return false }
        // A word it lacks shows in English, as for the languages inside the app (D282).
        WaqarWords.use(language, table: table, english: WaqarWords.table(of: .english, in: .main) ?? [:])
        return true
    }

    // MARK: - D243: languages downloaded from the control panel, shared with the widgets

    static let downloadedKey = "waqar.language.downloaded.v1"

    struct Downloaded: Codable, Equatable {
        let code: String
        let name: String
        let rtl: Bool
        /// The panel's path of the file, so a new file is downloaded again.
        let file: String
    }

    /// In the App Group, so the widgets read the same words.
    static var downloadedFolder: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WaqarWidgetStorage.appGroup)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("PanelLanguages", isDirectory: true)
    }

    static func downloadedFile(_ code: String) -> URL { downloadedFolder.appendingPathComponent(code + ".json") }

    static var downloaded: [Downloaded] {
        get {
            guard let data = group?.data(forKey: downloadedKey),
                  let list = try? JSONDecoder().decode([Downloaded].self, from: data) else { return [] }
            return list
        }
        set { group?.set(try? JSONEncoder().encode(newValue), forKey: downloadedKey) }
    }

    /// The downloaded languages whose files are on the phone become choices.
    static func registerDownloaded() {
        WaqarWords.register(downloaded.filter { FileManager.default.fileExists(atPath: downloadedFile($0.code).path) }
            .map { WaqarLanguage(code: $0.code, ownName: $0.name, isRightToLeft: $0.rtl) })
    }
}

extension LayoutDirection {
    /// The direction of the language on screen.
    static var waqar: LayoutDirection { WaqarWords.isRightToLeft ? .rightToLeft : .leftToRight }
}

extension View {
    /// Quran, adhkar and duas are Arabic in every language, so they always run right to left.
    func arabicContent() -> some View { environment(\.layoutDirection, .rightToLeft) }
}
