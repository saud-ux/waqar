import SwiftUI
import UIKit

/// A 9:16 story card: an approved photo template filled with one text (D85–D90). All sizes follow
/// the card width, so the preview, the thumbnails and the shared 1080×1920 image look the same.
struct WaqarShareCard: View {
    let template: WaqarShareTemplate
    let item: WaqarShareItem
    let kind: WaqarShareKind
    let width: CGFloat
    /// The user's choice for duas and adhkar; ayat keep the mushaf font.
    var textFont: WaqarShareFont = .system

    private var height: CGFloat { width * 16 / 9 }

    /// A share of the card width (the review pages' cqw unit).
    private func w(_ percent: CGFloat) -> CGFloat { percent * width / 100 }

    var body: some View {
        ZStack {
            backdrop
            if !template.veil.isEmpty {
                LinearGradient(stops: template.veil, startPoint: .top, endPoint: .bottom)
            }
            if let glow = template.glow {
                glowView(glow)
            }
            textBlock
                .padding(.top, w(template.box.top))
                .padding(.bottom, w(template.box.bottom))
                .padding(.leading, w(template.box.start))
                .padding(.trailing, w(template.box.end))
            brand
        }
        .frame(width: width, height: height)
        .clipped()
        .environment(\.layoutDirection, .rightToLeft)
    }

    // MARK: - Photo

    @ViewBuilder private var backdrop: some View {
        if let photo = UIImage(named: template.imageName), photo.size.width > 0, photo.size.height > 0 {
            switch template.backdrop {
            case .cover(let x):
                let scale = max(width / photo.size.width, height / photo.size.height)
                let size = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
                Image(uiImage: photo)
                    .resizable()
                    .frame(width: size.width, height: size.height)
                    .offset(x: (width - size.width) * (x - 0.5), y: 0)
                    .frame(width: width, height: height)
                    .environment(\.layoutDirection, .leftToRight)
            case .top(let share, let fill):
                let photoHeight = height * share
                let photoWidth = photo.size.width * photoHeight / photo.size.height
                ZStack(alignment: .top) {
                    Color(hex: fill)
                    Image(uiImage: photo)
                        .resizable()
                        .frame(width: photoWidth, height: photoHeight)
                }
                .frame(width: width, height: height)
                .environment(\.layoutDirection, .leftToRight)
            }
        } else {
            Color(hex: 0x1E1B17)
        }
    }

    // MARK: - Text

    private var textSize: CGFloat { CGFloat(WaqarShareContent.textSize(for: item, base: template.base)) * width }

    private var textBlock: some View {
        VStack(spacing: w(3.2)) {
            if let kicker = kind.kicker {
                Text(kicker)
                    .font(.system(size: template.bigKicker ? w(7.4) : w(3.2),
                                  weight: template.bigKicker ? .medium : .semibold))
                    .tracking(template.bigKicker ? 0 : w(0.2))
                    .opacity(template.bigKicker ? 1 : 0.85)
            }
            Text(item.text)
                .font(item.isQuran ? Font.custom(WaqarQuranLibrary.fontName, fixedSize: textSize)
                                   : textFont.font(size: textSize))
                .lineSpacing(textSize * (item.isQuran ? 0.55 : 0.45))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.45)
                .layoutPriority(1)
            if let reference = item.reference {
                Text(reference)
                    .font(.system(size: w(2.8), weight: .medium))
                    .foregroundStyle(Color(hex: template.referenceInk))
                    .opacity(0.8)
            }
            if kind == .friday {
                Text(WaqarShareContent.fridayNote)
                    .font(.system(size: w(2.8), weight: .medium))
                    .opacity(0.85)
                    .padding(.top, w(2))
                    .overlay(alignment: .top) {
                        Rectangle().frame(height: max(w(0.25), 0.5)).opacity(0.85)
                    }
                    .padding(.top, w(1))
            }
        }
        .foregroundStyle(Color(hex: template.ink))
        .shadow(color: .black.opacity(template.textShadow ? 0.55 : 0), radius: w(1.25), x: 0, y: w(0.3))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var brand: some View {
        Text("وقار")
            .font(.system(size: w(3.4), weight: .semibold))
            .foregroundStyle(Color(hex: template.brandInk))
            .opacity(0.85)
            .shadow(color: .black.opacity(template.brandShadow ? 0.5 : 0), radius: w(1), x: 0, y: w(0.3))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, w(template.brandBottom))
    }

    /// An elliptical soft patch, drawn as a stretched radial gradient.
    private func glowView(_ glow: WaqarShareTemplate.Glow) -> some View {
        let radiusX = glow.radiusX * width
        let radiusY = glow.radiusY * height
        let color = Color(hex: glow.rgb)
        return Circle()
            .fill(RadialGradient(colors: [color.opacity(glow.opacity), color.opacity(0)],
                                 center: .center, startRadius: 0, endRadius: radiusX))
            .frame(width: radiusX * 2, height: radiusX * 2)
            .scaleEffect(x: 1, y: radiusY / radiusX)
            .position(x: glow.x * width, y: glow.y * height)
            .frame(width: width, height: height)
            .environment(\.layoutDirection, .leftToRight)
    }
}

extension WaqarShareCard {
    /// The card as a 1080×1920 image for Instagram, the share sheet and Photos.
    @MainActor
    func storyImage() -> UIImage? {
        let renderer = ImageRenderer(content: WaqarShareCard(template: template, item: item, kind: kind, width: 360, textFont: textFont))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }
}
