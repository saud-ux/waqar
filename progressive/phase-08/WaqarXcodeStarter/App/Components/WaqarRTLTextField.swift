import SwiftUI
import UIKit
import WaqarWords

/// A search field that is right-aligned and right-to-left regardless of the active keyboard.
/// SwiftUI's TextField follows the keyboard language for alignment, so typed Arabic sat on the left
/// with an English keyboard (Phase 05 screenshot 13). Text is never rewritten: the system's
/// bidirectional algorithm still lays out mixed Arabic and English runs.
struct WaqarRTLTextField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    var identifier: String
    /// Opens the keyboard when the field first appears.
    var startsTyping = false
    var onSubmit: @MainActor () -> Void = {}

    /// The configuration under test (AppTests/QuranUIFixTests).
    static func configure(_ field: UITextField) {
        field.textAlignment = WaqarWords.isRightToLeft ? .right : .left
        field.semanticContentAttribute = WaqarWords.isRightToLeft ? .forceRightToLeft : .forceLeftToRight
        field.clearButtonMode = .whileEditing
        field.returnKeyType = .search
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.borderStyle = .none
        field.adjustsFontForContentSizeCategory = true
        field.font = UIFont.preferredFont(forTextStyle: .body)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        // One line high: without this SwiftUI stretches the field into any free height
        // (the index sheet's search box filled half the screen on build 48.1).
        field.setContentHuggingPriority(.required, for: .vertical)
    }

    /// Opens its keyboard once, when it reaches the screen.
    private final class Field: UITextField {
        var startsTyping = false

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard startsTyping, window != nil else { return }
            startsTyping = false
            DispatchQueue.main.async { [weak self] in self?.becomeFirstResponder() }
        }
    }

    func makeUIView(context: Context) -> UITextField {
        let field = Field()
        field.startsTyping = startsTyping
        Self.configure(field)
        field.placeholder = placeholder
        field.accessibilityIdentifier = identifier
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        if field.text != text { field.text = text }
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: WaqarRTLTextField
        init(parent: WaqarRTLTextField) { self.parent = parent }

        @objc func changed(_ field: UITextField) { parent.text = field.text ?? "" }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            field.resignFirstResponder()
            parent.onSubmit()
            return true
        }
    }
}
