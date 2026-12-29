import SwiftUI
import WaqarPresentationCore
import WaqarWords

/// A verse's tools in five circles (D282: «التفسير» at the top) that come out from under the finger (owner, 2026-12-19, choice «ز», D214), in place
/// of the green panel (D123). `done` is the tool just used: its circle turns gold and says what happened.
struct WaqarVerseRing: View {
    let finger: CGPoint
    let width: CGFloat
    let height: CGFloat
    let isBookmarked: Bool
    let done: WaqarVerseTool?
    let onTool: (WaqarVerseTool) -> Void

    /// What is read aloud, and the shorter word in the circle.
    struct Look {
        let spoken: String
        let title: String
        let symbol: String
        let identifier: String
    }

    var body: some View {
        let tools = Self.tools
        let places = WaqarVerseRingPlaces.places(finger: finger, width: width, height: height, count: tools.count)
        ZStack(alignment: .topLeading) {
            ForEach(tools.indices, id: \.self) { index in
                WaqarVerseCircle(look: look(tools[index]), isDone: tools[index] == done, index: index,
                                 place: places[index], finger: finger) { onTool(tools[index]) }
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        // Screen points, whatever the language.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reader.verseActions")
    }

    /// D267: the owner can take «استماع» and «نسخ» away; the others close up around the finger.
    @MainActor private static var tools: [WaqarVerseTool] {
        WaqarVerseTool.allCases.filter { tool in
            switch tool {
            case .listen: return WaqarPanel.shared.config.allows(WaqarPanelSwitches.recitations) && WaqarLook.shows(.verseListen)
            case .copy: return WaqarLook.shows(.verseCopy)
            default: return true
            }
        }
    }

    private func look(_ tool: WaqarVerseTool) -> Look {
        let isDone = tool == done
        let bookmark = isBookmarked ? "bookmark.fill" : "bookmark"
        switch tool {
        case .save:
            return isDone ? Look(spoken: tr("حُفظ الموضع"), title: tr("حُفظ"), symbol: "checkmark", identifier: "reader.verse.save")
                : Look(spoken: tr("حفظ الموضع"), title: tr("الموضع"), symbol: "mappin.and.ellipse", identifier: "reader.verse.save")
        case .bookmark:
            if isDone {
                let word = isBookmarked ? tr("حُفظت") : tr("أُزيلت")
                return Look(spoken: tr("{} العلامة", word), title: word, symbol: bookmark, identifier: "reader.verse.bookmark")
            }
            return isBookmarked ? Look(spoken: tr("إزالة العلامة"), title: tr("إزالة"), symbol: bookmark, identifier: "reader.verse.bookmark")
                : Look(spoken: tr("علامة"), title: tr("علامة"), symbol: bookmark, identifier: "reader.verse.bookmark")
        case .tafsir:
            return Look(spoken: tr("التفسير"), title: tr("التفسير"), symbol: "book", identifier: "reader.verse.tafsir")
        case .listen:
            return Look(spoken: tr("استماع"), title: tr("استماع"), symbol: "headphones", identifier: "reader.verse.listen")
        case .copy:
            return isDone ? Look(spoken: tr("نُسخت"), title: tr("نُسخت"), symbol: "checkmark", identifier: "reader.verse.copy")
                : Look(spoken: tr("نسخ"), title: tr("نسخ"), symbol: "doc.on.doc", identifier: "reader.verse.copy")
        }
    }
}

/// One circle: it comes out of the finger, a little after the one before it. Its colours are the reader's for the
/// look (D256).
private struct WaqarVerseCircle: View {
    let look: WaqarVerseRing.Look
    let isDone: Bool
    let index: Int
    let place: CGPoint
    let finger: CGPoint
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.waqarReaderInk) private var ink
    @State private var isOut = false

    private static let shade = Color(hex: 0x3C2A12)

    var body: some View {
        let out: CGFloat = isOut || reduceMotion ? 1 : 0
        let side = WaqarVerseRingPlaces.circle
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: look.symbol)
                    .font(.system(size: 20, weight: .medium))
                    .accessibilityHidden(true)
                Text(look.title)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
            }
            .foregroundStyle(isDone ? ink[\.onGold] : ink[\.accent])
            .padding(.horizontal, 7)
            .frame(width: side, height: side)
            .background(isDone ? ink[\.mark] : ink[\.card], in: Circle())
            .overlay(Circle().strokeBorder(isDone ? ink[\.mark] : ink[\.edge], lineWidth: 1))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .shadow(color: Self.shade.opacity(0.28), radius: 6, y: 3)
        .accessibilityLabel(look.spoken)
        .accessibilityIdentifier(look.identifier)
        .scaleEffect(0.3 + 0.7 * out)
        .opacity(Double(min(max(out, 0), 1)))
        .offset(x: (finger.x - place.x) * (1 - out), y: (finger.y - place.y) * (1 - out))
        .position(place)
        .onAppear {
            guard !isOut, !reduceMotion else { return }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.7).delay(Double(index) * 0.035)) { isOut = true }
        }
    }
}
