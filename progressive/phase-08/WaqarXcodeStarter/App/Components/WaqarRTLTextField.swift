import SwiftUI
import UIKit

/// A search field that is right-aligned and right-to-left regardless of the active keyboard.
/// SwiftUI's TextField follows the keyboard language for alignment, so typed Arabic sat on the left
/// with an English keyboard (Phase 05 screenshot 13). Text is never rewritten: the system's
/// bidirectional algorithm still lays out mixed Arabic and English runs.
struct WaqarRTLTextField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    var identifier: String
    var onSubmit: @MainActor () -> Void = {}

    /// The configuration under test (AppTests/QuranUIFixTests).
    static func configure(_ field: UITextField) {
        field.textAlignment = .right
        field.semanticContentAttribute = .forceRightToLeft
        field.clearButtonMode = .whileEditing
        field.returnKeyType = .search
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.borderStyle = .none
        field.adjustsFontForContentSizeCategory = true
        field.font = UIFont.preferredFont(forTextStyle: .body)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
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
