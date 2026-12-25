import SwiftUI
import UIKit
import XCTest

/// D256: the mushaf being read follows the app's look. «فاتح» is the cream paper exactly as it was; «داكن» and
/// «زيتوني» are their own pages with light ink, and the control panel's colours (D243) never reach those two.
@MainActor
final class ReaderInkTests: XCTestCase {
    func testTheLookChoosesThePage() {
        XCTAssertEqual(WaqarReaderInk.of(scheme: .light, olive: false), .paper)
        XCTAssertEqual(WaqarReaderInk.of(scheme: .light, olive: true), .paper, "olive is a dark look only")
        XCTAssertEqual(WaqarReaderInk.of(scheme: .dark, olive: false), .charcoal)
        XCTAssertEqual(WaqarReaderInk.of(scheme: .dark, olive: true), .olive)
    }

    /// As a page of the app reads it: the look around it decides.
    func testAPageReadsItsLooksColours() {
        var environment = EnvironmentValues()
        environment.colorScheme = .light
        XCTAssertEqual(environment.waqarReaderInk, .paper)
        environment.colorScheme = .dark
        XCTAssertEqual(environment.waqarReaderInk, .charcoal)
        environment.waqarOlive = true
        XCTAssertEqual(environment.waqarReaderInk, .olive)
    }

    func testTheLightLookIsThePaperAsItWas() {
        let ink = WaqarReaderInk.paper
        XCTAssertEqual(ink.look, .paper)
        XCTAssertEqual(ink.page, 0xFBF6E9)
        XCTAssertEqual(ink.verse, 0x1C2924)
        XCTAssertEqual(ink.mark, 0x9A6F26)
        XCTAssertEqual(ink.plaque, 0xF3EAD0)
        XCTAssertEqual(ink.plaqueTitle, 0x254D32)
        XCTAssertEqual(ink.gold, 0xB5873F)
        XCTAssertEqual(ink.accent, 0x254D32)
        XCTAssertEqual(ink.title, 0x25372B)
        XCTAssertEqual(ink.muted, 0x6B6459)
        XCTAssertEqual(ink.number, 0x4E4637)
        XCTAssertEqual(ink.card, 0xFFFAF3)
        XCTAssertEqual(ink.track, 0xEFE6D3)
        XCTAssertEqual(ink.edge, 0xE3D2A6)
        XCTAssertEqual(ink.highlight, 0xC4923A)
        XCTAssertEqual(ink.highlightAlpha, 0.27, accuracy: 0.0001)
        XCTAssertEqual(ink.onGold, 0xFFFFFF)
        XCTAssertEqual(ink.toast, 0x1C2924)
        XCTAssertEqual(ink.toastText, 0xFAF6EC)
        XCTAssertEqual(ink.pill, 0x1F4A35)
        XCTAssertEqual(ink.pillText, 0xFFF8EA)
        XCTAssertEqual(ink.tajweedOn, 0xE2EEE5)
    }

    func testTheCharcoalPage() {
        let ink = WaqarReaderInk.charcoal
        XCTAssertEqual(ink.look, .charcoal)
        XCTAssertEqual(ink.page, 0x121110)
        XCTAssertEqual(ink.verse, 0xEEE8DF)
        XCTAssertEqual(ink.mark, 0xD9B56E)
        XCTAssertEqual(ink.plaque, 0x24211D)
        XCTAssertEqual(ink.plaqueTitle, 0xE3C995)
        XCTAssertEqual(ink.gold, 0xD9B56E)
        XCTAssertEqual(ink.accent, 0xD9B56E)
        XCTAssertEqual(ink.title, 0xEEE8DF)
        XCTAssertEqual(ink.muted, 0xABA294)
        XCTAssertEqual(ink.number, 0xEEE8DF)
        XCTAssertEqual(ink.card, 0x1C1A17)
        XCTAssertEqual(ink.track, 0x2B2722)
        XCTAssertEqual(ink.edge, 0x494237)
        XCTAssertEqual(ink.highlight, 0xD9B56E)
        XCTAssertEqual(ink.highlightAlpha, 0.20, accuracy: 0.0001)
        XCTAssertEqual(ink.onGold, 0x1A1407)
        XCTAssertEqual(ink.toast, 0x2B2722)
        XCTAssertEqual(ink.toastText, 0xEEE8DF)
    }

    func testTheOlivePage() {
        let ink = WaqarReaderInk.olive
        XCTAssertEqual(ink.look, .olive)
        XCTAssertEqual(ink.page, 0x1C2620)
        XCTAssertEqual(ink.verse, 0xF1EBDD)
        XCTAssertEqual(ink.mark, 0xD9B56E)
        XCTAssertEqual(ink.plaque, 0x29332B)
        XCTAssertEqual(ink.plaqueTitle, 0xE3C995)
        XCTAssertEqual(ink.gold, 0xD9B56E)
        XCTAssertEqual(ink.accent, 0xD9B56E)
        XCTAssertEqual(ink.title, 0xF1EBDD)
        XCTAssertEqual(ink.muted, 0xB3AE9C)
        XCTAssertEqual(ink.number, 0xF1EBDD)
        XCTAssertEqual(ink.card, 0x252F28)
        XCTAssertEqual(ink.track, 0x2E382F)
        XCTAssertEqual(ink.edge, 0x3F4A3A)
        XCTAssertEqual(ink.highlight, 0xD9B56E)
        XCTAssertEqual(ink.highlightAlpha, 0.20, accuracy: 0.0001)
        XCTAssertEqual(ink.onGold, 0x1C2620)
        XCTAssertEqual(ink.toast, 0x2E382F)
        XCTAssertEqual(ink.toastText, 0xF1EBDD)
    }

    /// The olive page is the app's own olive night: each charcoal tone's counterpart (D129).
    func testTheOlivePageIsTheOliveNightOfTheCharcoalOne() {
        let charcoal = WaqarReaderInk.charcoal, olive = WaqarReaderInk.olive
        let roles: [KeyPath<WaqarReaderInk, UInt32>] = [\.page, \.verse, \.mark, \.plaque, \.gold, \.accent, \.title, \.muted,
                                                        \.number, \.card, \.track, \.edge, \.onGold, \.toast, \.toastText]
        for role in roles {
            XCTAssertEqual(olive[keyPath: role], WaqarOlive.night(for: charcoal[keyPath: role]))
        }
    }

    /// What the printer draws with is each look's own number.
    func testThePrinterGetsEachLooksOwnColours() {
        XCTAssertEqual(hex(WaqarReaderInk.paper.ui(\.page)), 0xFBF6E9)
        XCTAssertEqual(hex(WaqarReaderInk.paper.ui(\.verse)), 0x1C2924)
        XCTAssertEqual(hex(WaqarReaderInk.charcoal.ui(\.page)), 0x121110)
        XCTAssertEqual(hex(WaqarReaderInk.charcoal.ui(\.verse)), 0xEEE8DF)
        XCTAssertEqual(hex(WaqarReaderInk.olive.ui(\.page)), 0x1C2620)
        XCTAssertEqual(hex(WaqarReaderInk.olive.ui(\.verse)), 0xF1EBDD)
    }

    /// D243: the panel may recolour the app, and the light reader with it as before, but never the two dark pages,
    /// though their page, ink and gold are the very numbers the panel replaces elsewhere.
    func testThePanelsColoursNeverReachTheDarkPages() {
        WaqarAppearance.willChoose(WaqarAppearance.dark.rawValue)
        WaqarPanelColors.show(WaqarPanelColors(
            light: .init(accent: 0x102030, gold: 0x405060, page: 0xFFFFFF, ink: 0x000000),
            dark: .init(accent: 0x112233, gold: 0x445566, page: 0x000000, ink: 0xFFFFFF)))
        defer {
            WaqarPanelColors.show(WaqarPanelColors())
            WaqarAppearance.willChoose(WaqarAppearance.system.rawValue)
        }

        let charcoal = WaqarReaderInk.charcoal
        XCTAssertEqual(shown(charcoal[\.page], dark: true), 0x121110)
        XCTAssertEqual(shown(charcoal[\.verse], dark: true), 0xEEE8DF)
        XCTAssertEqual(shown(charcoal[\.title], dark: true), 0xEEE8DF)
        XCTAssertEqual(shown(charcoal[\.accent], dark: true), 0xD9B56E)
        XCTAssertEqual(shown(charcoal[\.gold], dark: true), 0xD9B56E)
        let olive = WaqarReaderInk.olive
        XCTAssertEqual(shown(olive[\.page], dark: true), 0x1C2620)
        XCTAssertEqual(shown(olive[\.accent], dark: true), 0xD9B56E)

        // The light reader is as it was before D256: its green, gold and title follow the panel, its paper does not.
        let paper = WaqarReaderInk.paper
        XCTAssertEqual(shown(paper[\.page], dark: false), 0xFBF6E9)
        XCTAssertEqual(shown(paper[\.accent], dark: false), shown(Color(hex: 0x254D32), dark: false))
        XCTAssertEqual(shown(paper[\.gold], dark: false), shown(Color(hex: 0xB5873F), dark: false))
        XCTAssertEqual(shown(paper[\.title], dark: false), shown(Color(hex: 0x25372B), dark: false))
        XCTAssertEqual(shown(paper[\.accent], dark: false), 0x102030)
    }

    /// A page drawn in one look is never shown in another: the look is in the name it is kept under.
    func testADrawnPageIsKeptUnderItsLook() {
        let leaf = WaqarLeaf(page: 2)
        let keys = [WaqarReaderInk.paper, .charcoal, .olive].map {
            WaqarMushafPages.imageKey(leaf, focus: nil, displayScale: 3, colours: $0)
        }
        XCTAssertEqual(Set(keys).count, 3)
        XCTAssertEqual(keys[0], WaqarMushafPages.imageKey(leaf, focus: nil, displayScale: 3, colours: .paper))
    }

    /// The colour as a page of that appearance shows it, as 0xRRGGBB.
    private func shown(_ colour: Color, dark: Bool) -> UInt32 {
        var environment = EnvironmentValues()
        environment.colorScheme = dark ? .dark : .light
        let resolved = colour.resolve(in: environment)
        func byte(_ value: Float) -> UInt32 { UInt32((min(max(value, 0), 1) * 255).rounded()) }
        return byte(resolved.red) << 16 | byte(resolved.green) << 8 | byte(resolved.blue)
    }

    private func hex(_ colour: UIColor) -> UInt32 {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        colour.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        func byte(_ value: CGFloat) -> UInt32 { UInt32((min(max(value, 0), 1) * 255).rounded()) }
        return byte(red) << 16 | byte(green) << 8 | byte(blue)
    }
}
