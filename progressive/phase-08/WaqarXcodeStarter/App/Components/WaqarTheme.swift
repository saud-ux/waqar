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
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) { content }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 28)
            }
            .background(WaqarPalette.ivory.ignoresSafeArea())
        }
    }
}

struct WaqarSectionTitle: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.title3.weight(.bold))
            .foregroundStyle(WaqarPalette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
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
                Text(title).font(.headline).foregroundStyle(WaqarPalette.ink)
                Text(explanation).font(.subheadline).foregroundStyle(WaqarPalette.muted)
            }
        }
    }
}
