import SwiftUI

enum WaqarPalette {
    static let forest = Color(red: 41.0/255.0, green: 73.0/255.0, blue: 54.0/255.0)
    static let forestDeep = Color(red: 35.0/255.0, green: 79.0/255.0, blue: 64.0/255.0)
    static let sage = Color(red: 121.0/255.0, green: 148.0/255.0, blue: 129.0/255.0)
    static let sageSoft = Color(red: 228.0/255.0, green: 237.0/255.0, blue: 229.0/255.0)
    static let ivory = Color(red: 248.0/255.0, green: 246.0/255.0, blue: 239.0/255.0)
    static let cream = Color(red: 255.0/255.0, green: 253.0/255.0, blue: 248.0/255.0)
    static let sand = Color(red: 217.0/255.0, green: 201.0/255.0, blue: 170.0/255.0)
    static let ink = Color(red: 36.0/255.0, green: 63.0/255.0, blue: 49.0/255.0)
    static let muted = Color(red: 113.0/255.0, green: 133.0/255.0, blue: 115.0/255.0)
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
            .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(WaqarPalette.sage.opacity(0.12)))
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
