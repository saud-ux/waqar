import SwiftUI

/// A simple original code-drawn skyline; no unlicensed photograph or copied screenshot is embedded.
struct WaqarSkyline: View {
    var body: some View {
        GeometryReader { geometry in
            let w = geometry.size.width
            let h = geometry.size.height
            ZStack(alignment: .bottom) {
                LinearGradient(colors: [Color(red: 0.16, green: 0.40, blue: 0.49),
                                        Color(red: 0.57, green: 0.74, blue: 0.73),
                                        Color(red: 0.93, green: 0.85, blue: 0.67)],
                               startPoint: .top, endPoint: .bottom)
                Circle().fill(.white.opacity(0.28))
                    .frame(width: h * 0.62, height: h * 0.62)
                    .blur(radius: 16)
                    .position(x: w * 0.20, y: h * 0.76)
                HStack(alignment: .bottom, spacing: w * 0.03) {
                    minaret(height: h * 0.63)
                    minaret(height: h * 0.43)
                    dome(width: w * 0.36, height: h * 0.46)
                    minaret(height: h * 0.69)
                    minaret(height: h * 0.51)
                }
                .foregroundStyle(Color(red: 0.17, green: 0.40, blue: 0.44).opacity(0.76))
                .padding(.horizontal, w * 0.08)
                Rectangle().fill(Color(red: 0.11, green: 0.32, blue: 0.39)).frame(height: h * 0.08)
            }
        }
        .accessibilityHidden(true)
    }

    private func minaret(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            Image(systemName: "moon.fill").font(.system(size: 10))
            Rectangle().frame(width: 3, height: 12)
            RoundedRectangle(cornerRadius: 2).frame(width: 13, height: height - 35)
            Rectangle().frame(width: 22, height: 8)
        }
    }

    private func dome(width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 0) {
            Image(systemName: "moon.fill").font(.system(size: 13))
            UnevenRoundedRectangle(topLeadingRadius: width/2, topTrailingRadius: width/2)
                .frame(width: width, height: height * 0.6)
            Rectangle().frame(width: width * 1.1, height: height * 0.27)
        }
    }
}
