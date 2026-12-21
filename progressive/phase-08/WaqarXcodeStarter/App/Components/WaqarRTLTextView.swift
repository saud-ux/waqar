import SwiftUI
import UIKit
import WaqarWords

/// A multi-line text box that stays right-aligned and right-to-left whatever the keyboard
/// language, like `WaqarRTLTextField` (SwiftUI's editors follow the keyboard for alignment).
/// The placeholder is drawn by the caller behind it, so it matches the app's typography.
struct WaqarRTLTextView: UIViewRepresentable {
    @Binding var text: String
    var identifier: String
    var accessibilityLabel: String
    /// Applied to every edit, e.g. to cap the length.
    var transform: (String) -> String = { $0 }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.textAlignment = WaqarWords.isRightToLeft ? .right : .left
        view.semanticContentAttribute = WaqarWords.isRightToLeft ? .forceRightToLeft : .forceLeftToRight
        view.backgroundColor = .clear
        view.adjustsFontForContentSizeCategory = true
        view.font = UIFont.preferredFont(forTextStyle: .body)
        view.textContainerInset = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        view.textContainer.lineFragmentPadding = 0
        view.isScrollEnabled = true
        view.accessibilityIdentifier = identifier
        view.accessibilityLabel = accessibilityLabel
        view.delegate = context.coordinator
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        if view.text != text { view.text = text }
        view.textColor = UIColor(WaqarHorizonPalette.ink)
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: WaqarRTLTextView
        init(parent: WaqarRTLTextView) { self.parent = parent }

        func textViewDidChange(_ view: UITextView) {
            let value = parent.transform(view.text ?? "")
            if view.text != value { view.text = value }
            parent.text = value
        }
    }
}
