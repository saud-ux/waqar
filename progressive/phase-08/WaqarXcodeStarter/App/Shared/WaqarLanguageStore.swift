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
        let saved = WaqarLanguage.of(group?.string(forKey: key)) ?? .arabic
        guard saved != WaqarWords.language else { return }
        WaqarWords.use(saved, from: .main)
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
