import SwiftUI
import WaqarWords

/// «المصدر» at the end of a hadith's or a name's page (D292): closed until it is tapped, then it opens where it stands. The
/// sources' names stay in sight when it is closed: the texts are shown with their source beside them, as their permission says.
struct WaqarSourcesCard: View {
    struct Entry: Hashable {
        /// Seen when the card is closed; nil for a reference that only the open card lists.
        var short: String?
        let text: String
        var link: URL?
    }

    let entries: [Entry]
    @State private var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let cream = Color(hex: 0xFFF9EC)
    private static let soft = Color(hex: 0xDFE0D6)
    private static let gold = Color(hex: 0xEFD9A6)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.32)) { isOpen.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Text(tr("المصدر")).font(.subheadline.weight(.semibold)).fixedSize()
                    Text(verbatim: entries.compactMap(\.short).joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(Self.soft)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Self.gold)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(isOpen ? tr("مفتوح") : tr("مغلق"))
            .accessibilityIdentifier("page.sources")
            if isOpen {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(entries, id: \.self) { entry in
                        Rectangle().fill(Self.cream.opacity(0.12)).frame(height: 1)
                        Group {
                            if let link = entry.link {
                                Link(destination: link) { Text(verbatim: entry.text).underline().frame(minHeight: 28).contentShape(Rectangle()) }
                            } else {
                                Text(verbatim: entry.text)
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(entry.link == nil ? Self.soft : Self.cream)
                        .lineSpacing(4)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 8)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                .transition(.opacity)
            }
        }
        .background(Self.cream.opacity(0.09), in: shape)
        .clipShape(shape)
        .overlay { shape.strokeBorder(Self.cream.opacity(0.16), lineWidth: 1) }
    }
}
