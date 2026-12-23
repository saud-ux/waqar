import Combine
import Foundation
import WaqarWords

/// D215: which language the app speaks: the one chosen here or in the phone's own settings for the app,
/// and before any choice the phone's language on a new install. Who used the app before it had
/// languages stays in Arabic.
@MainActor
final class WaqarLanguages: ObservableObject {
    static let shared = WaqarLanguages()

    /// The language on screen. The root view is rebuilt when it changes.
    @Published private(set) var current: WaqarLanguage = .arabic
    /// False until the user chooses, so the first launch asks.
    @Published private(set) var isChosen = false

    private let defaults: UserDefaults

    private enum Key {
        static let language = WaqarLanguageStore.key
        static let other = "waqar.language.other"
        static let system = "AppleLanguages"
        static let usedBefore = "waqar.didShowLocationChoice"
        static let uiTestReset = "waqar.uitest.resetPrayerSettings"
    }

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // D243: the panel's languages already on the phone, so a saved choice of one of them is found.
        WaqarLanguageStore.registerDownloaded()
        if defaults.bool(forKey: Key.uiTestReset) {
            for key in [Key.language, Key.other, Key.system] { defaults.removeObject(forKey: key) }
        }
        if let saved = WaqarLanguage.of(defaults.string(forKey: Key.language)) {
            current = saved
            isChosen = true
        } else if defaults.bool(forKey: Key.usedBefore) {
            // Also tells the phone, whose own words in the app (permissions, for one) would otherwise
            // turn to English on an English phone.
            remember(.arabic)
        } else {
            current = Self.ofPhone ?? .english
        }
        followSettings()
        use(current)
    }

    /// The two on the card: the current one and the one used before it.
    var pair: [WaqarLanguage] {
        let saved = WaqarLanguage.of(defaults.string(forKey: Key.other))
        let other = saved.flatMap { $0 == current ? nil : $0 } ?? (current == .arabic ? .english : .arabic)
        return WaqarLanguage.allCases.filter { $0 == current || $0 == other }
    }

    /// The welcome's choices: the phone's own language, then Arabic and English.
    var offered: [WaqarLanguage] {
        [current, .arabic, .english].reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    func choose(_ language: WaqarLanguage) {
        // The words first: what redraws on the change must already find them.
        if language != current { use(language) }
        remember(language)
    }

    /// The first of the phone's languages that the app has; nil when it has none of them.
    private static var ofPhone: WaqarLanguage? {
        Locale.preferredLanguages.lazy.compactMap { WaqarLanguage.of($0) }.first
    }

    /// The phone's Settings write the app's own language list and iOS then restarts the app, so a list
    /// that differs from the saved choice was chosen there.
    private func followSettings() {
        guard let domain = Bundle.main.bundleIdentifier,
              let list = defaults.persistentDomain(forName: domain)?[Key.system] as? [String],
              let chosen = list.lazy.compactMap({ WaqarLanguage.of($0) }).first,
              chosen != current || !isChosen else { return }
        remember(chosen)
    }

    private func remember(_ language: WaqarLanguage) {
        if language != current { defaults.set(current.code, forKey: Key.other) }
        defaults.set(language.code, forKey: Key.language)
        defaults.set([language.code], forKey: Key.system)
        isChosen = true
        if language != current { current = language }
    }

    /// D243: the panel's languages changed or a file arrived. A language that is gone gives way to Arabic; the
    /// one on screen takes its new words; the language card lists the new ones.
    func downloadedChanged(reloadCurrent: Bool) {
        if !WaqarLanguage.allCases.contains(current) {
            choose(.arabic)
        } else if reloadCurrent, !current.isBuiltIn {
            use(WaqarLanguage(rawValue: current.code) ?? current)
        }
        objectWillChange.send()
    }

    private func use(_ language: WaqarLanguage) {
        WaqarLanguageStore.use(language)
        WaqarLanguageStore.group?.set(language.code, forKey: WaqarLanguageStore.key)
    }
}
