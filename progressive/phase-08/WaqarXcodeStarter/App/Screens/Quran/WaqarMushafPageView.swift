import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// One screenful of a page as in a mushaf in the hand: all of it on the paper, without scrolling (owner, 2026-12-19,
/// look «أ», D212), in the colours of the app's look (D256). `onTap` gets nil beside the verses; both tell where the
/// finger is, in points from the top left. With `print` (D261) the page is the 1421 print once its font is here.
struct WaqarMushafPageView: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @Environment(\.displayScale) private var displayScale
    @Environment(\.waqarReaderInk) private var ink
    /// A font that arrives draws its page again. Not private, which would make the memberwise init private.
    @ObservedObject var fonts = WaqarPageFonts.shared
    let pages: WaqarMushafPages
    /// D261: «مصحف المدينة»'s 1421 print; nil in «مصحف بخط متغيّر».
    var print: WaqarMadinahPrint? = nil
    let leaf: WaqarLeaf
    let focus: WaqarVerseKey?
    /// D273: the letters in their tajweed colours.
    var tajweed = false
    /// Only the open page has something to say to a screen reader; the ones beside it are just drawn.
    var isSpoken = true
    let onTap: (WaqarVerseKey?, CGPoint) -> Void
    let onLongPress: (WaqarVerseKey, CGPoint) -> Void

    var body: some View {
        // The print once the page's font is on the phone; until then the page as before (D253), never a blank one.
        let printed = print?.page(leaf.page)
        let screen = printed == nil ? pages.screen(leaf) : nil
        let drawn: UIImage? = printed == nil ? nil
            : print?.image(leaf.page, focus: focus, displayScale: displayScale, colours: ink, library: library)
        ZStack(alignment: .topLeading) {
            Image(uiImage: drawn ?? pages.image(leaf, focus: focus, displayScale: displayScale, colours: ink, tajweed: tajweed))
                .resizable()
                .frame(width: pages.width, height: pages.height)
                .accessibilityHidden(true)
            WaqarPageTouches(
                onTap: { point in onTap(verse(at: point, on: screen, printed: printed), point) },
                onLongPress: { point in
                    if let key = verse(at: point, on: screen, printed: printed) { onLongPress(key, point) }
                })
                .frame(width: pages.width, height: pages.height)
                .accessibilityHidden(true)
            if !isSpoken {
                EmptyView()
            } else if let printed {
                ForEach(spoken(printed)) { part in
                    spokenView(part)
                }
            } else if let screen {
                ForEach(spoken(screen)) { part in
                    spokenView(part)
                }
            }
        }
        .frame(width: pages.width, height: pages.height, alignment: .topLeading)
        .overlay(alignment: .bottom) {
            // Quiet, and only while the font is on its way; a failure says nothing.
            if print != nil, printed == nil, fonts.isFetching(leaf.page) {
                Text(tr("يُنزّل خط الصفحة…"))
                    .font(.caption2)
                    .foregroundStyle(ink[\.muted])
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(ink[\.card].opacity(0.9), in: Capsule())
                    .padding(.bottom, WaqarMushafPages.band + 4)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .task(id: print == nil ? -leaf.page : leaf.page) {
            if print != nil || pages.book != nil { fonts.want(leaf.page) }
        }
    }

    private func verse(at point: CGPoint, on screen: WaqarMushaf.Screen?, printed: WaqarMadinahLayout.Page?) -> WaqarVerseKey? {
        let x = Double(point.x - WaqarMushafPages.margin), y = Double(point.y - WaqarMushafPages.band)
        if let printed { return printed.verse(atX: x, y: y, reach: 10) }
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
        var surahs: [Int] = []
        for piece in screen.pieces where !surahs.contains(piece.key.surah) { surahs.append(piece.key.surah) }
        for surah in surahs {
            let run = screen.pieces.filter { $0.key.surah == surah }
            var keys: [WaqarVerseKey] = []
            for piece in run {
                let key = WaqarVerseKey(surah: piece.key.surah, ayah: piece.key.ayah)
                if !keys.contains(key) { keys.append(key) }
            }
            guard let first = run.first, let last = run.last else { continue }
            if let part = verses(surah, keys, from: band + CGFloat(first.middle) - half, to: band + CGFloat(last.middle) + half) {
                parts.append(part)
            }
        }
        return parts.sorted { $0.top < $1.top }
    }

    /// The same for the 1421 print (D261): each of its lines is a slot high.
    private func spoken(_ printed: WaqarMadinahLayout.Page) -> [Spoken] {
        let half = CGFloat(printed.slot / 2)
        let band = WaqarMushafPages.band
        var parts: [Spoken] = []
        for (index, row) in printed.rows.enumerated() {
            let top = band + CGFloat(row.middle) - half
            switch row.kind {
            case .surahName(let surah):
                parts.append(Spoken(id: "heading-\(surah)", top: top, height: 2 * half, label: library.surahTitle(surah), isHeading: true))
            case .basmala:
                parts.append(Spoken(id: "basmala-\(index)", top: top, height: 2 * half, label: "بسم الله الرحمن الرحيم"))
            case .ayah:
                break
            }
        }
        let keys = printed.keys
        var surahs: [Int] = []
        for key in keys where !surahs.contains(key.surah) { surahs.append(key.surah) }
        for surah in surahs {
            let rows = printed.rows.filter { row in row.words.contains { $0.key.surah == surah } }
            guard let first = rows.first, let last = rows.last else { continue }
            if let part = verses(surah, keys.filter { $0.surah == surah },
                                 from: band + CGFloat(first.middle) - half, to: band + CGFloat(last.middle) + half) {
                parts.append(part)
            }
        }
        return parts.sorted { $0.top < $1.top }
    }

    /// A surah's verses on the screen from `from` to `to`, read in everyday spelling.
    private func verses(_ surah: Int, _ keys: [WaqarVerseKey], from: CGFloat, to: CGFloat) -> Spoken? {
        guard let firstKey = keys.first, let lastKey = keys.last else { return nil }
        let verses = Dictionary(library.page(leaf.page).map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        return Spoken(
            id: "verses-\(surah)", top: from, height: to - from,
            label: keys.compactMap { verses[$0]?.imlaeiText }.joined(separator: tr("، ")),
            value: tr("{}، الآيات {} إلى {}", library.surahTitle(surah), WaqarArabic.digits(firstKey.ayah), WaqarArabic.digits(lastKey.ayah)),
            verse: firstKey)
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
