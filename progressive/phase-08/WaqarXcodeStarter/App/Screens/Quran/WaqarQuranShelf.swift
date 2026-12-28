import SwiftUI
import WaqarPresentationCore

/// «الرف» (owner, 2026-12-20): what is in the middle stands forward; its neighbours wait at its sides.
struct WaqarShelf<ID: Hashable, Item: View>: View {
    let ids: [ID]
    /// The one in the middle.
    @Binding var middle: ID?
    @ViewBuilder let item: (ID) -> Item

    /// The space one page or one reciter takes, and the shelf's height: the same on both sides of the tab, so nothing
    /// moves when the side changes.
    private let step: CGFloat = 230
    private let height: CGFloat = 343

    var body: some View {
        GeometryReader { space in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(ids, id: \.self) { id in
                        item(id)
                            .frame(width: step, height: height, alignment: .top)
                            .visualEffect { [step, center = space.size.width / 2] content, proxy in
                                let away = min(1, abs(proxy.frame(in: .named("shelf")).midX - center) / step)
                                return content.scaleEffect(1 - 0.16 * away).opacity(1 - 0.35 * away)
                            }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, max(0, (space.size.width - step) / 2), for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $middle)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .coordinateSpace(.named("shelf"))
        }
        .frame(height: height)
    }
}

/// Where the shelf stands: one dot for each, up to the eleven that fit.
struct WaqarShelfDots: View {
    let count: Int
    let at: Int
    private static let most = 11

    var body: some View {
        let first = min(max(at - Self.most / 2, 0), max(count - Self.most, 0))
        HStack(spacing: 6) {
            ForEach(first..<min(count, first + Self.most), id: \.self) { index in
                Circle()
                    .fill(index == at ? WaqarHorizonPalette.gold : WaqarHorizonPalette.muted.opacity(0.3))
                    .frame(width: 7, height: 7)
                    .scaleEffect(index == at ? 1.35 : 1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .accessibilityHidden(true)
    }
}

/// The name under the shelf and one line about it.
struct WaqarShelfCaption: View {
    let title: String
    let detail: String
    let identifier: String

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(WaqarHorizonPalette.ink)
                .lineLimit(2)
            Text(detail)
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(WaqarHorizonPalette.muted)
                .accessibilityIdentifier(identifier)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
    }
}

/// The page's one main button.
struct WaqarShelfButton: View {
    let title: String
    var symbol: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(title)
            }
            .font(.body.weight(.bold))
            .foregroundStyle(WaqarHorizonPalette.onAccent)
            .padding(.horizontal, 30)
            .frame(minWidth: 150, minHeight: 52)
            .background(WaqarHorizonPalette.accent, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
    }
}

/// One of the round buttons at the foot of the page.
struct WaqarShelfTool: View {
    let title: String
    let symbol: String
    let identifier: String
    var badge = 0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: WaqarLook.text(21, .quran), weight: .medium))
                    .foregroundStyle(WaqarHorizonPalette.accent)
                    .frame(width: 56, height: 56)
                    .background(WaqarHorizonPalette.card, in: Circle())
                    .shadow(color: WaqarHorizonPalette.shadow.opacity(0.14), radius: 7, y: 4)
                    .overlay(alignment: .topTrailing) {
                        if badge > 0 {
                            Text(WaqarArabic.digits(badge))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .frame(minWidth: 22, minHeight: 22)
                                .background(Color(hex: 0x8A6224), in: Capsule())
                                .padding(.trailing, -5)
                                .padding(.top, -4)
                        }
                    }
                    .accessibilityHidden(true)
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(WaqarHorizonPalette.ink)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(badge > 0 ? WaqarArabic.digits(badge) : "")
        .accessibilityIdentifier(identifier)
    }
}
