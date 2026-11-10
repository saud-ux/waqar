import SwiftUI

/// The forest/sage/ivory palette used by settings-style screens. Since 2026-11-10 its light values
/// are the same ivory, cream and forest as `WaqarHorizonPalette` and the approved Home (D42), so a
/// pushed settings screen keeps the page colour of the tab it came from. Its dark values follow
/// «فحمي دافئ» (D31); forest stays a mid green so white labels on it keep their contrast.
enum WaqarPalette {
    static let forest = Color(light: 0x254D32, dark: 0x3F7D64)
    static let forestDeep = Color(light: 0x183F29, dark: 0x2F5E4D)
    static let sage = Color(light: 0x7B8C76, dark: 0x8C8476)
    static let sageSoft = Color(light: 0xE1E5D5, dark: 0x2A2620)
    static let ivory = Color(light: 0xF5F0E8, dark: 0x121110)
    static let cream = Color(light: 0xFFFAF3, dark: 0x1C1A17)
    static let sand = Color(light: 0xD9C9AA, dark: 0x8A7A5E)
    static let ink = Color(light: 0x25372B, dark: 0xEEE8DF)
    /// About 5:1 on `ivory` (the earlier sage-grey was below WCAG AA for small text).
    static let muted = Color(light: 0x6B6459, dark: 0xABA294)
}

struct WaqarSurface<Content: View>: View {
    var padding: CGFloat = 16
    let content: Content
    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            // The same soft warm shadow as the cards of the main tabs, instead of a hairline border.
            .shadow(color: WaqarHorizonPalette.shadow.opacity(0.05), radius: 1, y: 1)
            .shadow(color: WaqarHorizonPalette.shadow.opacity(0.08), radius: 12, y: 6)
    }
}

struct WaqarPage<Content: View>: View {
    /// true when the page is pushed inside another screen's NavigationStack (e.g. the prayer screen
    /// opened from Home, D23): no stack of its own, and the navigation bar stays for the back button.
    var embedded = false
    let content: Content
    init(embedded: Bool = false, @ViewBuilder content: () -> Content) {
        self.embedded = embedded
        self.content = content()
    }
    var body: some View {
        if embedded {
            scroll
        } else {
            NavigationStack {
                scroll.toolbar(.hidden, for: .navigationBar)
            }
        }
    }

    private var scroll: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) { content }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 28)
            }
            .background(WaqarPalette.ivory.ignoresSafeArea())
            // Scrolled content used to show through the status bar (Phase 05 screenshot 06). A
            // zero-height inset whose ShapeStyle background extends into the top safe area covers
            // only the status-bar strip; layout and spacing are unchanged.
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear
                    .frame(height: 0)
                    .background(WaqarPalette.ivory)
                    .accessibilityHidden(true)
            }
    }
}

/// Scenic screen title used by the Quran, Adhkar, Prayer and More tabs (approved reference 03/04).
struct WaqarHeaderBanner: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            WaqarSkyline()
            LinearGradient(colors: [WaqarPalette.forestDeep.opacity(0.55), .clear],
                           startPoint: .top, endPoint: .center)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle).font(.subheadline)
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.3), radius: 4)
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(minHeight: 132)
        .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
    }
}

struct WaqarSectionTitle: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.title3.weight(.bold))
            .foregroundStyle(WaqarPalette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct WaqarEmptyState: View {
    let symbol: String
    let title: String
    let explanation: String
    var body: some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: symbol).font(.title2).foregroundStyle(WaqarPalette.forest)
                    .accessibilityHidden(true)
                Text(title).font(.headline).foregroundStyle(WaqarPalette.ink)
                Text(explanation).font(.subheadline).foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Small text badge for states such as "قريبًا" or "بانتظار الاعتماد" (text, not color alone).
struct WaqarStatusBadge: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(WaqarPalette.forest)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(WaqarPalette.sageSoft, in: Capsule())
    }
}

/// Circular progress for confirmed-only khatma pages (approved Home reference).
struct WaqarProgressRing<Center: View>: View {
    let fraction: Double
    var lineWidth: CGFloat = 7
    @ViewBuilder var center: Center

    var body: some View {
        ZStack {
            Circle().stroke(WaqarPalette.sageSoft, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(WaqarPalette.forest, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            center
        }
        .accessibilityHidden(true)
    }
}
