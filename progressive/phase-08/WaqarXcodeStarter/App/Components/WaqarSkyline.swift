import SwiftUI

/// A simple original code-drawn skyline; no unlicensed photograph or copied screenshot is embedded.
/// Colors follow the approved forest/sage/sand palette (references/01_COLOR_REFERENCE).
struct WaqarSkyline: View {
    var body: some View {
        GeometryReader { geometry in
            let w = geometry.size.width
            let h = geometry.size.height
            ZStack(alignment: .bottom) {
                LinearGradient(colors: [WaqarPalette.forestDeep,
                                        WaqarPalette.sage,
                                        WaqarPalette.sand],
                               startPoint: .top, endPoint: .bottom)
                Circle().fill(.white.opacity(0.28))
                    .frame(width: h * 0.62, height: h * 0.62)
                    .blur(radius: 16)
                    .position(x: w * 0.20, y: h * 0.76)
                WaqarMosqueSilhouette(minaretHeights: [h * 0.63, h * 0.43], trailingMinaretHeights: [h * 0.69, h * 0.51],
                                      domeWidth: w * 0.36, domeHeight: h * 0.46, spacing: w * 0.03)
                    .foregroundStyle(WaqarPalette.forest.opacity(0.78))
                    .padding(.horizontal, w * 0.08)
                Rectangle().fill(WaqarPalette.forestDeep).frame(height: h * 0.08)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Minarets around a central dome — the approved mosque motif, drawn in code.
struct WaqarMosqueSilhouette: View {
    var minaretHeights: [CGFloat]
    var trailingMinaretHeights: [CGFloat]
    var domeWidth: CGFloat
    var domeHeight: CGFloat
    var spacing: CGFloat

    var body: some View {
        HStack(alignment: .bottom, spacing: spacing) {
            ForEach(minaretHeights.indices, id: \.self) { minaret(height: minaretHeights[$0]) }
            dome
            ForEach(trailingMinaretHeights.indices, id: \.self) { minaret(height: trailingMinaretHeights[$0]) }
        }
        .accessibilityHidden(true)
    }

    private func minaret(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            Image(systemName: "moon.fill").font(.system(size: 10))
            Rectangle().frame(width: 3, height: 12)
            RoundedRectangle(cornerRadius: 2).frame(width: 13, height: max(height - 35, 8))
            Rectangle().frame(width: 22, height: 8)
        }
    }

    private var dome: some View {
        VStack(spacing: 0) {
            Image(systemName: "moon.fill").font(.system(size: 13))
            UnevenRoundedRectangle(topLeadingRadius: domeWidth / 2, topTrailingRadius: domeWidth / 2)
                .frame(width: domeWidth, height: domeHeight * 0.6)
            Rectangle().frame(width: domeWidth * 1.1, height: domeHeight * 0.27)
        }
    }
}
