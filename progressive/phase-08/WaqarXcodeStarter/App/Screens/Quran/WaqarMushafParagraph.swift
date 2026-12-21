import SwiftUI
import UIKit

/// A run of verses set as one justified right-to-left paragraph, the way a printed Mushaf page reads
/// (owner-approved reader design «أ», 2026-11-02). SwiftUI `Text` cannot justify, so this wraps a
/// read-only TextKit 1 `UITextView` that also maps taps, long presses and horizontal swipes to verses.
/// Line breaks follow the screen width; they are not the printed page's fifteen lines.
struct WaqarMushafParagraph: UIViewRepresentable {
    struct Run: Equatable {
        let key: WaqarVerseKey
        let text: String
    }

    let runs: [Run]
    let focus: WaqarVerseKey?
    /// Changes with Dynamic Type so the paragraph is re-set at the new size.
    let typeSize: DynamicTypeSize
    /// Reader's own text-size choice, multiplied on top of Dynamic Type.
    var fontScale: CGFloat = 1
    let accessibilityText: String
    let accessibilityDetail: String
    var onTap: (WaqarVerseKey) -> Void
    var onLongPress: (WaqarVerseKey) -> Void
    /// `true` = next page. In Arabic books the page turns forward when the finger moves right.
    var onSwipe: (Bool) -> Void

    static let ink = UIColor(red: 0.11, green: 0.16, blue: 0.14, alpha: 1)
    static let highlight = UIColor(red: 0.71, green: 0.53, blue: 0.25, alpha: 0.22)

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView(usingTextLayoutManager: false)
        view.isEditable = false
        view.isSelectable = false
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.semanticContentAttribute = .forceRightToLeft
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.isAccessibilityElement = true
        view.accessibilityTraits = .staticText
        let coordinator = context.coordinator
        view.addGestureRecognizer(UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tapped(_:))))
        view.addGestureRecognizer(UILongPressGestureRecognizer(target: coordinator, action: #selector(Coordinator.pressed(_:))))
        for direction in [UISwipeGestureRecognizer.Direction.left, .right] {
            let swipe = UISwipeGestureRecognizer(target: coordinator, action: #selector(Coordinator.swiped(_:)))
            swipe.direction = direction
            swipe.delegate = coordinator   // turn pages without blocking the page's vertical scrolling
            view.addGestureRecognizer(swipe)
        }
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        // Set again only when it looks different: the reader redraws whenever a page turns.
        let look = Coordinator.Look(runs: runs, focus: focus, typeSize: typeSize, fontScale: fontScale)
        guard context.coordinator.look != look else { return }
        context.coordinator.look = look
        let base = UIFont(name: WaqarQuranLibrary.fontName, size: 22 * fontScale) ?? UIFont.systemFont(ofSize: 22 * fontScale)
        let font = UIFontMetrics(forTextStyle: .title2).scaledFont(for: base, compatibleWith: view.traitCollection)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .justified
        paragraph.baseWritingDirection = .rightToLeft
        paragraph.lineSpacing = font.pointSize * 0.55
        let plain: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: Self.ink, .paragraphStyle: paragraph]
        let text = NSMutableAttributedString()
        var ranges: [(range: NSRange, key: WaqarVerseKey)] = []
        for (index, run) in runs.enumerated() {
            if index > 0 { text.append(NSAttributedString(string: " ", attributes: plain)) }
            var attributes = plain
            if run.key == focus { attributes[.backgroundColor] = Self.highlight }
            let start = text.length
            text.append(NSAttributedString(string: run.text, attributes: attributes))
            ranges.append((NSRange(location: start, length: text.length - start), run.key))
        }
        view.attributedText = text
        view.accessibilityLabel = accessibilityText
        view.accessibilityValue = accessibilityDetail
        context.coordinator.ranges = ranges
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(fitted.height))
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        struct Look: Equatable {
            let runs: [Run]
            let focus: WaqarVerseKey?
            let typeSize: DynamicTypeSize
            let fontScale: CGFloat
        }

        var parent: WaqarMushafParagraph?
        /// What the text view shows now.
        var look: Look?
        var ranges: [(range: NSRange, key: WaqarVerseKey)] = []

        /// The verse under the finger, or nil when the touch is not on text.
        private func verse(at recognizer: UIGestureRecognizer) -> WaqarVerseKey? {
            guard let view = recognizer.view as? UITextView, view.textStorage.length > 0 else { return nil }
            let point = recognizer.location(in: view)
            let manager = view.layoutManager
            let glyph = manager.glyphIndex(for: point, in: view.textContainer)
            let box = manager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: view.textContainer)
            guard box.insetBy(dx: -10, dy: -10).contains(point) else { return nil }
            let character = manager.characterIndexForGlyph(at: glyph)
            return ranges.first { NSLocationInRange(character, $0.range) }?.key
        }

        @objc func tapped(_ recognizer: UITapGestureRecognizer) {
            if let key = verse(at: recognizer) { parent?.onTap(key) }
        }

        @objc func pressed(_ recognizer: UILongPressGestureRecognizer) {
            guard recognizer.state == .began, let key = verse(at: recognizer) else { return }
            parent?.onLongPress(key)
        }

        @objc func swiped(_ recognizer: UISwipeGestureRecognizer) {
            parent?.onSwipe(recognizer.direction == .right)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            gestureRecognizer is UISwipeGestureRecognizer
        }
    }
}
