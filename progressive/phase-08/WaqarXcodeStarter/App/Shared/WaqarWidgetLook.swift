import SwiftUI
import WidgetKit
import WaqarPresentationCore

// Design 96 (owner, 2026-12-23): «اذا حطيت دارك الوديجت يصير دارك واذا حطيت زيتوني يصير زيتوني». The
// widgets follow «المظهر» chosen in the app. This source is compiled in BOTH the Waqar app and its
// WidgetKit extension (see project.yml): the app keeps a copy of its choice in the App Group, the
// widgets read it. «تلقائي» follows the iPhone; nothing saved yet is light, as the
// app itself starts (D276).

/// The app's appearance as the widgets see it.
enum WaqarWidgetLook: String {
    case system, light, dark, olive

    static let key = "waqar.widget.appearance"

    static var stored: WaqarWidgetLook {
        UserDefaults(suiteName: WaqarWidgetStorage.appGroup)?.string(forKey: key).flatMap(Self.init(rawValue:)) ?? .light
    }

    /// The app calls this as it starts and whenever the choice changes; widgets are drawn again only on a change.
    static func save(_ raw: String) {
        guard let group = UserDefaults(suiteName: WaqarWidgetStorage.appGroup) else { return }
        let value = (Self(rawValue: raw) ?? .system).rawValue
        guard group.string(forKey: key) != value else { return }
        group.set(value, forKey: key)
        WidgetCenter.shared.reloadAllTimelines()
    }

    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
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
        if !accessory, let scheme = look.scheme {
            environment(\.colorScheme, scheme).environment(\.waqarWidgetOlive, look == .olive)
        } else {
            self
        }
    }

    /// The widget's ground in the same look as its words. The system takes a container background out of the widget and
    /// draws it in the phone's own light or dark, so a look put around the widget does not reach it: with a light app on a
    /// dark phone the words were dark on a dark ground (owner, 2026-12-29).
    func waqarWidgetGround<Ground: View>(accessory: Bool = false, @ViewBuilder _ ground: () -> Ground) -> some View {
        containerBackground(for: .widget) { ground().waqarWidgetLook(accessory: accessory) }
    }
}
