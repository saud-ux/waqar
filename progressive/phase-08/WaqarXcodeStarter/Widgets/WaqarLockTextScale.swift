import SwiftUI
import WaqarPresentationCore

/// D206: the user's «حجم خط شاشة القفل», as a factor of each Lock Screen widget's D199 sizes.
/// Set once on every widget's root view; only the Lock Screen (accessory) layouts read it.
private struct WaqarLockTextScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    var waqarLockTextScale: CGFloat {
        get { self[WaqarLockTextScaleKey.self] }
        set { self[WaqarLockTextScaleKey.self] = newValue }
    }
}

extension WaqarLockWidgetTextSize {
    /// The choice saved by the app in the shared App Group.
    static var stored: WaqarLockWidgetTextSize {
        current(in: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
    }
}
