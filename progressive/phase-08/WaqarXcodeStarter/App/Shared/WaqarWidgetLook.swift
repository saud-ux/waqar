import SwiftUI
import WidgetKit
import WaqarPresentationCore

// Design 96 (owner, 2026-12-23): «اذا حطيت دارك الوديجت يصير دارك واذا حطيت زيتوني يصير زيتوني». The
// widgets follow «المظهر» chosen in the app. This source is compiled in BOTH the Waqar app and its
// WidgetKit extension (see project.yml): the app keeps a copy of its choice in the App Group, the
// widgets read it. D252: «تلقائي» is gone; where it was saved, or nothing is yet, the widgets are «فاتح».

/// The app's appearance as the widgets see it.
enum WaqarWidgetLook: String {
    case light, dark, olive

    static let key = "waqar.widget.appearance"

    static var stored: WaqarWidgetLook {
        UserDefaults(suiteName: WaqarWidgetStorage.appGroup)?.string(forKey: key).flatMap(Self.init(rawValue:)) ?? .light
    }

    /// The app calls this as it starts and whenever the choice changes; widgets are drawn again only on a change.
    static func save(_ raw: String) {
        guard let group = UserDefaults(suiteName: WaqarWidgetStorage.appGroup) else { return }
        let value = (Self(rawValue: raw) ?? .light).rawValue
        guard group.string(forKey: key) != value else { return }
        group.set(value, forKey: key)
        WidgetCenter.shared.reloadAllTimelines()
    }

    var scheme: ColorScheme {
        switch self {
        case .light: return .light
        case .dark, .olive: return .dark
        }
    }
}

private struct WaqarWidgetOliveKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// «زيتوني» in the app: the olive night instead of warm charcoal, in the widgets that have it.
    var waqarWidgetOlive: Bool {
        get { self[WaqarWidgetOliveKey.self] }
        set { self[WaqarWidgetOliveKey.self] = newValue }
    }
}

extension View {
    /// A Home Screen widget in the app's look. Lock Screen widgets are tinted by the system and keep its look.
    @ViewBuilder func waqarWidgetLook(_ look: WaqarWidgetLook = .stored, accessory: Bool = false) -> some View {
        if !accessory {
            environment(\.colorScheme, look.scheme).environment(\.waqarWidgetOlive, look == .olive)
        } else {
            self
        }
    }
}
