import SwiftUI
import WaqarPresentationCore

private struct WaqarOwnTypeSizeKey: EnvironmentKey { static let defaultValue: DynamicTypeSize? = nil }

extension EnvironmentValues {
    /// The phone's own text size, before a page's own is put over it.
    var waqarOwnTypeSize: DynamicTypeSize? {
        get { self[WaqarOwnTypeSizeKey.self] }
        set { self[WaqarOwnTypeSizeKey.self] = newValue }
    }
}

/// D267: the named text styles of a page at the panel's size: the nearest of the phone's own steps. Nil is the phone's size.
private struct WaqarPageText: ViewModifier {
    let page: WaqarPanelLook.Page?
    @Environment(\.dynamicTypeSize) private var current
    @Environment(\.waqarOwnTypeSize) private var own
    /// Read so the page draws again when the panel changes.
    @Environment(\.waqarPanelLook) private var look

    /// The size of the body style at each step.
    private static let steps: [(DynamicTypeSize, CGFloat)] = [
        (.xSmall, 14), (.small, 15), (.medium, 16), (.large, 17), (.xLarge, 19), (.xxLarge, 21), (.xxxLarge, 23),
        (.accessibility1, 28), (.accessibility2, 33), (.accessibility3, 40), (.accessibility4, 47), (.accessibility5, 53),
    ]

    func body(content: Content) -> some View {
        let phone = own ?? current
        content
            .dynamicTypeSize(sized(phone))
            .environment(\.waqarOwnTypeSize, phone)
    }

    private func sized(_ phone: DynamicTypeSize) -> DynamicTypeSize {
        guard let page, WaqarLook.factor(page) != 1, let body = Self.steps.first(where: { $0.0 == phone })?.1 else { return phone }
        let wanted = body * WaqarLook.factor(page)
        return Self.steps.min { abs($0.1 - wanted) < abs($1.1 - wanted) }?.0 ?? phone
    }
}

extension View {
    /// The page's name in the panel's `look`; nil for the mushaf being read, which the panel never sizes.
    func waqarPage(_ page: WaqarPanelLook.Page?) -> some View { modifier(WaqarPageText(page: page)) }
}
