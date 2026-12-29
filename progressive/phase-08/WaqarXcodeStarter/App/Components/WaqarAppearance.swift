import os
import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

/// The user's appearance choice (D31): follow the iPhone, or always light, or always dark; and
/// since D129 «زيتوني», the dark appearance in a deep green-olive instead of warm charcoal.
enum WaqarAppearance: String, CaseIterable, Identifiable {
    case light, dark, olive, system
    /// Until the person chooses (owner, 2026-12-29: «اللون الاساسي للتطبيق الفاتح»): the phone's dark no longer darkens the app.
    static let standard = WaqarAppearance.light
    static let key = "waqar.appearance"
    var isOlive: Bool { self == .olive }
    /// Read by every dynamic colour each time it is drawn, from any thread: kept in memory, so drawing
    /// never goes to the saved settings.
    static var oliveIsChosen: Bool { oliveFlag.withLock { $0 } }
    private static let oliveFlag = OSAllocatedUnfairLock(
        initialState: UserDefaults.standard.string(forKey: key) == WaqarAppearance.olive.rawValue)
    /// Call just before a new choice is saved, so the colours drawn next are already the new ones.
    static func willChoose(_ raw: String) { oliveFlag.withLock { $0 = raw == WaqarAppearance.olive.rawValue } }
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return tr("تلقائي")
        case .light: return tr("فاتح")
        case .dark: return tr("داكن")
        case .olive: return tr("زيتوني")
        }
    }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark, .olive: return .dark
        }
    }
}

/// «داكن» and «زيتوني» are both the dark appearance, so going from one to the other changes nothing the
/// system knows about. This trait tells it: every dynamic colour is asked again, on the pages that are
/// already open. Until 2026-12-19 the whole app was rebuilt instead (D129): every tab was thrown away
/// and made again, the one thing «زيتوني» did that «داكن» did not (owner: only «زيتوني» feels heavy).
struct WaqarOliveTrait: UITraitDefinition {
    static let defaultValue = false
    static let affectsColorAppearance = true
    static let name = "WaqarOlive"
}

private struct WaqarOliveKey: EnvironmentKey {
    static let defaultValue = false
}

extension WaqarOliveKey: UITraitBridgedEnvironmentKey {
    static func read(from traitCollection: UITraitCollection) -> Bool { traitCollection[WaqarOliveTrait.self] }
    static func write(to mutableTraits: inout UIMutableTraits, value: Bool) { mutableTraits[WaqarOliveTrait.self] = value }
}

extension EnvironmentValues {
    var waqarOlive: Bool {
        get { self[WaqarOliveKey.self] }
        set { self[WaqarOliveKey.self] = newValue }
    }
}

/// D129 «زيتوني»: the dark appearance in the olive night of the settings pages (D126). Each warm
/// charcoal tone of «فحمي دافئ» has its olive counterpart; text and accents stay as they are, with
/// the cream text a touch warmer, so contrast holds.
enum WaqarOlive {
    static func night(for charcoal: UInt32) -> UInt32 {
        switch charcoal {
        case 0x121110: return 0x1C2620   // page
        case 0x1C1A17: return 0x252F28   // card
        case 0x1E1B17: return 0x18221C   // hero bottom
        case 0x24211D: return 0x29332B   // chip
        case 0x2A2620: return 0x2F3A31   // soft
        case 0x2B2722: return 0x2E382F   // track
        case 0x3A3226: return 0x33402F   // hero top, gold chip
        case 0x494237: return 0x3F4A3A
        case 0x4D3D34: return 0x46473A
        case 0x1A1407: return 0x1C2620   // text on the gold accent
        case 0xEEE8DF, 0xF2EBDF: return 0xF1EBDD
        case 0xABA294: return 0xB3AE9C   // muted, about 5:1 on the olive page
        case 0xC2B8A8: return 0xC5C0AE
        case 0x8A7A5E: return 0x8C8A62
        case 0x8C8476: return 0x8E9078
        case 0x0E1526: return 0x121B15   // D190: the Home hero's evening veil, an olive night
        default: return charcoal
        }
    }
}

extension Color {
    /// A colour for light and one for dark appearance (D31); dark follows «زيتوني» when chosen (D129).
    init(light: UInt32, dark: UInt32) {
        // Only the two numbers are captured, so the provider closure stays Sendable-clean.
        self.init(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let olive = isDark && WaqarAppearance.oliveIsChosen
            // D243: a token's own value draws the control panel's colour (never in «زيتوني»).
            let own = olive ? WaqarOlive.night(for: dark) : isDark ? dark : light
            let token = olive ? own : isDark ? WaqarPanelColors.shown.darkValue(dark, light: light) : WaqarPanelColors.shown.lightValue(light)
            // D267: any other colour of the app, in this look or in all of them; the four of `colors` come first.
            let hex = token != own ? token : WaqarLook.shown.color(own, in: olive ? .olive : isDark ? .dark : .light)
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }

    /// 0xRRGGBB in sRGB. D243: a token's own value follows the control panel's colour (never in «زيتوني»).
    /// D267: any other colour the panel changed in every look, from the opening after the change. The mushaf's paper asks
    /// for none (`takesLook`).
    init(hex: UInt32, takesLook: Bool = true) {
        if WaqarPanelColors.isToken(hex) || (takesLook && WaqarLook.shown.color(hex, in: nil) != hex) {
            self.init(uiColor: UIColor { _ in
                let token = WaqarAppearance.oliveIsChosen ? hex : WaqarPanelColors.shown.fixedValue(hex)
                let shown = token != hex || !takesLook ? token : WaqarLook.shown.color(hex, in: nil)
                return UIColor(red: CGFloat((shown >> 16) & 0xFF) / 255, green: CGFloat((shown >> 8) & 0xFF) / 255,
                               blue: CGFloat(shown & 0xFF) / 255, alpha: 1)
            })
            return
        }
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}
