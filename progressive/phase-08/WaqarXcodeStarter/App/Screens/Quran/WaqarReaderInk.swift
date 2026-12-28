import SwiftUI
import UIKit

/// D256 (owner, 2026-12-25, «ابي القران يتغير على حسب المظهر»): the mushaf being read follows the app's look. In
/// «فاتح» it is the cream paper it always was; in «داكن» and «زيتوني» it is that look's page with light ink.
/// Only the reader: the small pages drawn as books (the shelf, Home, the khatma) stay cream paper, which is why
/// the printer takes these colours and uses `.paper` when given none. Every colour is 0xRRGGBB. Android's
/// `ReaderInk` has the same values.
struct WaqarReaderInk: Equatable {
    enum Look: String {
        case paper, charcoal, olive
    }

    let look: Look
    /// The page itself, and the Quran's words and basmala on it.
    let page: UInt32
    let verse: UInt32
    /// The verse marks; also the meaning's title and the circle of a verse tool just used.
    let mark: UInt32
    /// The surah's plaque: its fill, and its name with the line inside its border.
    let plaque: UInt32
    let plaqueTitle: UInt32
    /// The plaque's border and ornaments, the arrows, the page number's border and wipe, the slider.
    let gold: UInt32
    /// The icons of the bar and the capsule, and the surah's name in the line above the page.
    let accent: UInt32
    let title: UInt32
    let muted: UInt32
    /// The page's number under it.
    let number: UInt32
    /// The capsule, a verse's circles, the slider, the meaning and the number's own fill.
    let card: UInt32
    /// The circle behind «⋯».
    let track: UInt32
    let edge: UInt32
    /// Behind the chosen verse, at `highlightAlpha`.
    let highlight: UInt32
    let highlightAlpha: CGFloat
    /// Words on a gold fill.
    let onGold: UInt32
    let toast: UInt32
    let toastText: UInt32
    /// The recitation's pill before iOS 26.1; its round button is these two the other way round.
    let pill: UInt32
    let pillText: UInt32
    /// Behind the tajweed button's dots while the colours are on.
    let tajweedOn: UInt32

    /// The cream paper, exactly as before D256 (D31, D53).
    static let paper = WaqarReaderInk(
        look: .paper, page: 0xFBF6E9, verse: 0x1C2924, mark: 0x9A6F26, plaque: 0xF3EAD0, plaqueTitle: 0x254D32,
        gold: 0xB5873F, accent: 0x254D32, title: 0x25372B, muted: 0x6B6459, number: 0x4E4637, card: 0xFFFAF3,
        track: 0xEFE6D3, edge: 0xE3D2A6, highlight: 0xC4923A, highlightAlpha: 0.27, onGold: 0xFFFFFF,
        toast: 0x1C2924, toastText: 0xFAF6EC, pill: 0x1F4A35, pillText: 0xFFF8EA, tajweedOn: 0xE2EEE5)

    /// «داكن»: the warm charcoal page.
    static let charcoal = WaqarReaderInk(
        look: .charcoal, page: 0x121110, verse: 0xEEE8DF, mark: 0xD9B56E, plaque: 0x24211D, plaqueTitle: 0xE3C995,
        gold: 0xD9B56E, accent: 0xD9B56E, title: 0xEEE8DF, muted: 0xABA294, number: 0xEEE8DF, card: 0x1C1A17,
        track: 0x2B2722, edge: 0x494237, highlight: 0xD9B56E, highlightAlpha: 0.20, onGold: 0x1A1407,
        toast: 0x2B2722, toastText: 0xEEE8DF, pill: 0x2B2722, pillText: 0xEEE8DF, tajweedOn: 0x2B2722)

    /// «زيتوني»: the olive night's page.
    static let olive = WaqarReaderInk(
        look: .olive, page: 0x1C2620, verse: 0xF1EBDD, mark: 0xD9B56E, plaque: 0x29332B, plaqueTitle: 0xE3C995,
        gold: 0xD9B56E, accent: 0xD9B56E, title: 0xF1EBDD, muted: 0xB3AE9C, number: 0xF1EBDD, card: 0x252F28,
        track: 0x2E382F, edge: 0x3F4A3A, highlight: 0xD9B56E, highlightAlpha: 0.20, onGold: 0x1C2620,
        toast: 0x2E382F, toastText: 0xF1EBDD, pill: 0x2E382F, pillText: 0xF1EBDD, tajweedOn: 0x2E382F)

    /// The look's colours: light is the paper, dark is «زيتوني» when it is chosen and the charcoal otherwise.
    /// «تلقائي» comes here as the phone's own light or dark.
    static func of(scheme: ColorScheme, olive: Bool) -> WaqarReaderInk {
        guard scheme == .dark else { return .paper }
        return olive ? .olive : .charcoal
    }

    /// A role's colour on the screen, as in `ink[\.accent]`. The paper is drawn as it always was, with
    /// `Color(hex:)`. The two dark pages are fixed: they are made from their own numbers, so the control panel's
    /// colours (D243) never change the Quran's page.
    subscript(role: KeyPath<WaqarReaderInk, UInt32>) -> Color {
        let hex = self[keyPath: role]
        if look == .paper { return Color(hex: hex, takesLook: false) }
        return Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                     blue: Double(hex & 0xFF) / 255, opacity: 1)
    }

    /// A role's colour for the printer: its own number in every look, never asked again.
    func ui(_ role: KeyPath<WaqarReaderInk, UInt32>) -> UIColor {
        let hex = self[keyPath: role]
        return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                       blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension EnvironmentValues {
    /// The reader's colours for the look around it (D256).
    var waqarReaderInk: WaqarReaderInk { WaqarReaderInk.of(scheme: colorScheme, olive: waqarOlive) }
}
