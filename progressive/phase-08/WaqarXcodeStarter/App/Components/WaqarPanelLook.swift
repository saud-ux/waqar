import SwiftUI
import UIKit

/// D243: the control panel's colours changed while pages are open. Like «زيتوني» (WaqarOliveTrait), a new value
/// of this trait makes every dynamic colour be asked again where it is, without rebuilding any page.
struct WaqarPanelLookTrait: UITraitDefinition {
    static let defaultValue = 0
    static let affectsColorAppearance = true
    static let name = "WaqarPanelLook"
}

private struct WaqarPanelLookKey: EnvironmentKey {
    static let defaultValue = 0
}

extension WaqarPanelLookKey: UITraitBridgedEnvironmentKey {
    static func read(from traitCollection: UITraitCollection) -> Int { traitCollection[WaqarPanelLookTrait.self] }
    static func write(to mutableTraits: inout UIMutableTraits, value: Int) { mutableTraits[WaqarPanelLookTrait.self] = value }
}

extension EnvironmentValues {
    /// Bumped each time the panel's colours change.
    var waqarPanelLook: Int {
        get { self[WaqarPanelLookKey.self] }
        set { self[WaqarPanelLookKey.self] = newValue }
    }
}
