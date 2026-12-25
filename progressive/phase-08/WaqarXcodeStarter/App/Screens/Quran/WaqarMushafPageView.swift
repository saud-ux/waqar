import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// One screenful of a page as in a mushaf in the hand: all of it on the paper, without scrolling (owner, 2026-12-19,
/// look «أ», D212), in the colours of the app's look (D256). `onTap` gets nil beside the verses; both tell where the
/// finger is, in points from the top left.
struct WaqarMushafPageView: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @Environment(\.displayScale) private var displayScale
    @Environment(\.waqarReaderInk) private var ink
    let pages: WaqarMushafPages
    let leaf: WaqarLeaf
    let focus: WaqarVerseKey?
    let onTap: (WaqarVerseKey?, CGPoint) -> Void
    let onLongPress: (WaqarVerseKey, CGPoint) -> Void

    var body: some View {
        let screen = pages.screen(leaf)
        ZStack(alignment: .topLeading) {
            Image(uiImage: pages.image(leaf, focus: focus, displayScale: displayScale, colours: ink))
                .resizable()
                .frame(width: pages.width, height: pages.height)
                .accessibilityHidden(true)
            WaqarPageTouches(
                onTap: { point in onTap(verse(at: point, on: screen), point) },
                onLongPress: { point in
                    if let key = verse(at: point, on: screen) { onLongPress(key, point) }
                })
                .frame(width: pages.width, height: pages.height)
                .accessibilityHidden(true)
            if let screen {
                ForEach(spoken(screen)) { part in
                    spokenView(part)
                }
            }
        }
        .frame(width: pages.width, height: pages.height, alignment: .topLeading)
    }

    private func verse(at point: CGPoint, on screen: WaqarMushaf.Screen?) -> WaqarVerseKey? {
        let x = Double(point.x - WaqarMushafPages.margin), y = Double(point.y - WaqarMushafPages.band)
        guard let key = screen?.verse(atX: x, y: y, reach: 10) else { return nil }
        return WaqarVerseKey(surah: key.surah, ayah: key.ayah)
    }

    // MARK: - What a screen reader finds on the page

    /// A surah's heading, a basmala, or a surah's verses on this screen, in everyday spelling.
    private struct Spoken: Identifiable {
        let id: String
        let top: CGFloat
        let height: CGFloat
        let label: String
        var value = ""
        var isHeading = false
        /// The first of the verses, whose tools a screen reader's double tap opens.
        var verse: WaqarVerseKey?
    }

    private func spoken(_ screen: WaqarMushaf.Screen) -> [Spoken] {
        let half = CGFloat(screen.pitch / 2)
        let band = WaqarMushafPages.band
        var parts: [Spoken] = []
        for heading in screen.headings {
            parts.append(Spoken(id: "heading-\(heading.surah)", top: band + CGFloat(heading.middle - heading.height / 2),
                                height: CGFloat(heading.height), label: library.surahTitle(heading.surah), isHeading: true))
        }
        for (index, middle) in screen.basmalas.enumerated() {
            parts.append(Spoken(id: "basmala-\(index)", top: band + CGFloat(middle) - half, height: 2 * half,
                                label: "بسم الله الرحمن الرحيم"))
        }
        let verses = Dictionary(library.page(leaf.page).map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        var surahs: [Int] = []
        for piece in screen.pieces where !surahs.contains(piece.key.surah) { surahs.append(piece.key.surah) }
        for surah in surahs {
            let run = screen.pieces.filter { $0.key.surah == surah }
            var keys: [WaqarVerseKey] = []
            for piece in run {
                let key = WaqarVerseKey(surah: piece.key.surah, ayah: piece.key.ayah)
                if !keys.contains(key) { keys.append(key) }
            }
            guard let first = run.first, let last = run.last, let firstKey = keys.first, let lastKey = keys.last else { continue }
            let from = CGFloat(first.middle) - half
            parts.append(Spoken(
                id: "verses-\(surah)", top: band + from, height: CGFloat(last.middle) + half - from,
                label: keys.compactMap { verses[$0]?.imlaeiText }.joined(separator: tr("، ")),
                value: tr("{}، الآيات {} إلى {}", library.surahTitle(surah), WaqarArabic.digits(firstKey.ayah), WaqarArabic.digits(lastKey.ayah)),
                verse: firstKey))
        }
        return parts.sorted { $0.top < $1.top }
    }

    /// Clear, so the finger still reaches the page under it.
    @ViewBuilder private func spokenView(_ part: Spoken) -> some View {
        let height = max(part.height, 1)
        let middle = CGPoint(x: pages.width / 2, y: part.top + height / 2)
        let place = Color.clear
            .frame(width: pages.width, height: height)
            .accessibilityElement()
            .accessibilityLabel(part.label)
            .accessibilityValue(part.value)
        if let key = part.verse {
            place
                .accessibilityAction { onTap(key, middle) }
                .position(middle)
        } else {
            place
                .accessibilityAddTraits(part.isHeading ? .isHeader : [])
                .position(middle)
        }
    }
}

/// Taps and long presses on the page, with where the finger is. A page's drag still turns it: these only see a
/// finger that stays where it is.
private struct WaqarPageTouches: UIViewRepresentable {
    let onTap: (CGPoint) -> Void
    let onLongPress: (CGPoint) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        let coordinator = context.coordinator
        coordinator.parent = self
        view.addGestureRecognizer(UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tapped(_:))))
        view.addGestureRecognizer(UILongPressGestureRecognizer(target: coordinator, action: #selector(Coordinator.pressed(_:))))
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject {
        var parent: WaqarPageTouches?

        @objc func tapped(_ recognizer: UITapGestureRecognizer) {
            guard let view = recognizer.view else { return }
            parent?.onTap(recognizer.location(in: view))
        }

        @objc func pressed(_ recognizer: UILongPressGestureRecognizer) {
            guard recognizer.state == .began, let view = recognizer.view else { return }
            parent?.onLongPress(recognizer.location(in: view))
        }
    }
}
