import Foundation
import os
import WaqarPresentationCore

/// D243 `colors`: the control panel's four central colours for light and dark ("#RRGGBB"). Compiled into the
/// app and the widgets. A colour drawn with the app's own value of a token (in WaqarHorizonPalette, WaqarPalette
/// or a screen's own copy of it) draws the panel's instead; a mode whose ink on page is under 4.5:1 is ignored
/// whole. The olive mode stays as it is. Missing or bad: the app's own colours.
struct WaqarPanelColors: Equatable, Codable, Sendable {
    struct Tones: Equatable, Codable, Sendable {
        var accent: UInt32?
        var gold: UInt32?
        var page: UInt32?
        var ink: UInt32?

        var isEmpty: Bool { accent == nil && gold == nil && page == nil && ink == nil }
    }

    static let key = "colors"
    static let minimumContrast = 4.5

    /// The app's own values of the four tokens (WaqarHorizonPalette).
    enum Own {
        static let lightAccent: UInt32 = 0x254D32, lightGold: UInt32 = 0xB5873F
        static let lightPage: UInt32 = 0xF5F0E8, lightInk: UInt32 = 0x25372B
        /// In dark the accent and the gold are the same gold.
        static let darkAccent: UInt32 = 0xD9B56E, darkGold: UInt32 = 0xD9B56E
        static let darkPage: UInt32 = 0x121110, darkInk: UInt32 = 0xEEE8DF
    }

    var light = Tones()
    var dark = Tones()

    var isEmpty: Bool { light.isEmpty && dark.isEmpty }

    static func decode(_ value: Any?) -> WaqarPanelColors {
        guard let fields = value as? [String: Any] else { return WaqarPanelColors() }
        return WaqarPanelColors(light: tones(fields["light"], ownPage: Own.lightPage, ownInk: Own.lightInk),
                                dark: tones(fields["dark"], ownPage: Own.darkPage, ownInk: Own.darkInk))
    }

    private static func tones(_ value: Any?, ownPage: UInt32, ownInk: UInt32) -> Tones {
        guard let fields = value as? [String: Any] else { return Tones() }
        let found = Tones(accent: hex(fields["accent"]), gold: hex(fields["gold"]), page: hex(fields["page"]), ink: hex(fields["ink"]))
        // Ink on page must stay readable, the app's own colour standing in for a missing one.
        return contrast(found.ink ?? ownInk, found.page ?? ownPage) >= minimumContrast ? found : Tones()
    }

    /// "#RRGGBB" only.
    static func hex(_ value: Any?) -> UInt32? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespaces),
              text.range(of: "^#[0-9A-Fa-f]{6}$", options: .regularExpression) != nil else { return nil }
        return UInt32(text.dropFirst(), radix: 16)
    }

    /// The WCAG contrast ratio of two sRGB colours (1…21).
    static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func luminance(_ hex: UInt32) -> Double {
            func channel(_ shift: UInt32) -> Double {
                let c = Double((hex >> shift) & 0xFF) / 255
                return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
        }
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    // MARK: - What a colour draws

    /// A light value of `Color(light:dark:)`.
    func lightValue(_ value: UInt32) -> UInt32 {
        switch value {
        case Own.lightAccent: return light.accent ?? value
        case Own.lightGold: return light.gold ?? value
        case Own.lightPage: return light.page ?? value
        case Own.lightInk: return light.ink ?? value
        default: return value
        }
    }

    /// A dark value of `Color(light:dark:)`; the shared gold is the accent only beside the light accent.
    func darkValue(_ value: UInt32, light partner: UInt32?) -> UInt32 {
        switch value {
        case Own.darkAccent: return (partner == Own.lightAccent ? dark.accent : dark.gold) ?? value
        case Own.darkPage: return dark.page ?? value
        case Own.darkInk: return dark.ink ?? value
        default: return value
        }
    }

    /// A fixed colour (`Color(hex:)`, a widget's hex): the light tokens' values and the dark ones' (the dark gold is gold).
    func fixedValue(_ value: UInt32) -> UInt32 {
        let shown = lightValue(value)
        return shown != value ? shown : darkValue(value, light: nil)
    }

    /// True when `value` is one of the tokens' own values (only those colours need to be asked again).
    static func isToken(_ value: UInt32) -> Bool {
        [Own.lightAccent, Own.lightGold, Own.lightPage, Own.lightInk, Own.darkAccent, Own.darkPage, Own.darkInk].contains(value)
    }

    // MARK: - Shared with the widgets

    static let storeKey = "waqar.panel.colors"

    static func load(from defaults: UserDefaults?) -> WaqarPanelColors {
        defaults?.data(forKey: storeKey).flatMap { try? JSONDecoder().decode(WaqarPanelColors.self, from: $0) } ?? WaqarPanelColors()
    }

    /// True when the stored colours changed.
    @discardableResult
    static func save(_ colors: WaqarPanelColors, to defaults: UserDefaults?) -> Bool {
        guard let defaults, load(from: defaults) != colors else { return false }
        if colors.isEmpty { defaults.removeObject(forKey: storeKey) }
        else if let data = try? JSONEncoder().encode(colors) { defaults.set(data, forKey: storeKey) }
        return true
    }

    /// The colours being drawn, from any thread: kept in memory (the app sets them; the widgets read the shared copy).
    static var shown: WaqarPanelColors { state.withLock { $0 } }
    static func show(_ colors: WaqarPanelColors) { state.withLock { $0 = colors } }
    private static let state = OSAllocatedUnfairLock(initialState: load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)))

    /// The widgets' copy, read again from the shared defaults at most every half minute (the extension stays alive).
    static var forWidgets: WaqarPanelColors {
        widgetState.withLock { kept in
            if Date().timeIntervalSince(kept.read) > 30 {
                kept = (Date(), load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)))
            }
            return kept.colors
        }
    }
    private static let widgetState = OSAllocatedUnfairLock(initialState: (read: Date.distantPast, colors: WaqarPanelColors()))

    /// A widget's fixed colour.
    static func widget(_ value: UInt32) -> UInt32 { isToken(value) ? forWidgets.fixedValue(value) : value }
}
