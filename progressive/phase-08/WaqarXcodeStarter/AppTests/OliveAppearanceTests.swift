import SwiftUI
import UIKit
import XCTest

/// «زيتوني» reaches the colours already made: the same colour, never made again, is the olive night after
/// the choice and the charcoal one after going back. This bundle has no host app, so there is no window to
/// draw in: the colour is resolved as SwiftUI resolves it for a dark page.
@MainActor
final class OliveAppearanceTests: XCTestCase {
    /// The app's page colour (0x121110 / 0x1C2620).
    private static let page = Color(light: 0xF5F0E8, dark: 0x121110)

    func testTheOpenPageChangesColourWithoutBeingRebuilt() {
        WaqarAppearance.willChoose("dark")
        defer { WaqarAppearance.willChoose(WaqarAppearance.system.rawValue) }

        XCTAssertEqual(colour(Self.page, olive: false), 0x121110, "charcoal first")
        WaqarAppearance.willChoose("olive")
        XCTAssertEqual(colour(Self.page, olive: true), 0x1C2620, "olive")
        WaqarAppearance.willChoose("dark")
        XCTAssertEqual(colour(Self.page, olive: false), 0x121110, "and back")
    }

    func testEveryCharcoalToneHasAnOliveOne() {
        XCTAssertEqual(WaqarOlive.night(for: 0x121110), 0x1C2620)
        XCTAssertEqual(WaqarOlive.night(for: 0xD9B56E), 0xD9B56E, "gold stays")
    }

    /// The colour on a dark page, as 0xRRGGBB.
    private func colour(_ colour: Color, olive: Bool) -> UInt32 {
        var environment = EnvironmentValues()
        environment.colorScheme = .dark
        environment.waqarOlive = olive
        let resolved = colour.resolve(in: environment)
        func byte(_ value: Float) -> UInt32 { UInt32((min(max(value, 0), 1) * 255).rounded()) }
        return byte(resolved.red) << 16 | byte(resolved.green) << 8 | byte(resolved.blue)
    }
}
