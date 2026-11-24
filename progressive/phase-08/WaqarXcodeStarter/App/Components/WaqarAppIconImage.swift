import SwiftUI

/// The real app icon (C Light) at a small size, for in-app previews of notifications, which arrive
/// with this icon (owner, 2026-11-24, D86). The asset is a 180px copy of the 1024px AppIcon,
/// because the AppIcon set itself cannot be loaded as an image.
struct WaqarAppIconImage: View {
    let size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous)
        Image("WaqarAppIconSmall")
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .clipShape(shape)
            // The icon is ivory; a hairline keeps its edge on the white notification cards.
            .overlay(shape.strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5))
            .accessibilityHidden(true)
    }
}
