import SwiftUI
import UIKit

/// What the user adds under the text (owner, 2026-11-26, D120): nothing by default, the Waqar logo,
/// the name «وقار», or both stacked (logo above the name). The text never moves when these change:
/// its box always leaves room for the stack (`minTextBottom`).
struct WaqarShareBrand: Equatable {
    var logo = false
    var name = false

    static let logoKey = "waqar.share.brandLogo"
    static let nameKey = "waqar.share.brandName"

    var isEmpty: Bool { !logo && !name }
}

/// The text size and the Friday line chosen in «الخط والشعار» (owner, 2026-12-20, D224): the same for
/// every card in the app. Texts start 15% larger than before; the line under a Friday text is on.
enum WaqarShareLook {
    static let sizeKey = "waqar.share.textSize"
    static let fridayNoteKey = "waqar.share.fridayNote"
    static let defaultSize: Double = 1.15
    static let sizes: ClosedRange<Double> = 0.8...1.5

    static func size(_ stored: Double) -> CGFloat { CGFloat(min(max(stored, sizes.lowerBound), sizes.upperBound)) }
}

/// A 9:16 story card: an approved photo template filled with one text (D96–D101). All sizes follow
/// the card width, so the preview, the thumbnails and the shared 1080×1920 image look the same.
struct WaqarShareCard: View {
    let template: WaqarShareTemplate
    let item: WaqarShareItem
    let kind: WaqarShareKind
    let width: CGFloat
    /// The user's choice for duas and adhkar; ayat keep the mushaf font.
    var textFont: WaqarShareFont = .system
    /// The logo and/or name under the text (D120); none unless the user adds them.
    var brand = WaqarShareBrand()
    /// How far the user moved the text up (−) or down (+), as a share of the card height
    /// (owner, 2026-11-26, D143). Clamped so the text stays on the card and above the logo/name.
    var textShift: CGFloat = 0
    /// The text's size against the template's own (D224).
    var size: CGFloat = 1
    /// The line «اقرأ سورة الكهف…» under a Friday text (D224); on unless the user takes it off.
    var note = true
    /// The line's colour on «سماء المدينة»: black unless the user picks white (2026-12-26); other templates ignore it.
    var noteInk: WaqarShareNoteInk = .black

    /// The text box always ends at least this far from the bottom (in card-width %), so adding the
    /// logo and the name (17 + 7.5 + 1.2 + about 4.4) never moves or covers the text (D120).
    static let minTextBottom: CGFloat = 31

    private var height: CGFloat { width * 16 / 9 }

    /// Up to a quarter of the card up; down a quarter, or less when the logo/name sit below.
    static func clampedShift(_ shift: CGFloat, brand: WaqarShareBrand) -> CGFloat {
        min(max(shift, -0.25), brand.isEmpty ? 0.25 : 0.12)
    }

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
                .padding(.bottom, w(max(template.box.bottom, Self.minTextBottom)))
                .padding(.leading, w(template.box.start))
                .padding(.trailing, w(template.box.end))
                .offset(y: Self.clampedShift(textShift, brand: brand) * height)
            if !brand.isEmpty { brandMark }
        }
        .frame(width: width, height: height)
        .clipped()
        .environment(\.layoutDirection, .rightToLeft)
    }

    // MARK: - Photo

    @ViewBuilder private var backdrop: some View {
        if let photo = template.photo(), photo.size.width > 0, photo.size.height > 0 {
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

    private var textSize: CGFloat { CGFloat(WaqarShareContent.textSize(for: item, base: template.base)) * width * size }

    private var textBlock: some View {
        VStack(spacing: w(3.2)) {
            Text(item.text)
                .font(item.isQuran ? Font.custom(WaqarQuranLibrary.fontName, fixedSize: textSize)
                                   : textFont.font(size: textSize))
                .lineSpacing(textSize * (item.isQuran ? 0.55 : 0.45))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.45)
                .layoutPriority(1)
            if kind == .friday && note {
                // The note uses the brand colour, not faded ink, so it reads on every template (D116); on
                // «سماء المدينة» the user's black or white, white with a soft dark shadow on the pale sky.
                let noteRGB = WaqarShareNoteInk.rgb(templateID: template.id, own: template.noteInk ?? template.brandInk, choice: noteInk)
                let noteShadow = WaqarShareNoteInk.shadowed(templateID: template.id, choice: noteInk)
                Text(WaqarShareContent.fridayNote)
                    .font(.system(size: w(2.8), weight: .semibold))
                    .foregroundStyle(Color(hex: noteRGB))
                    .padding(.top, w(2))
                    .overlay(alignment: .top) {
                        Rectangle().fill(Color(hex: noteRGB)).frame(height: max(w(0.25), 0.5)).opacity(0.5)
                    }
                    .shadow(color: .black.opacity(noteShadow ? 0.45 : 0), radius: w(0.8), x: 0, y: w(0.3))
                    .padding(.top, w(1))
            }
        }
        .foregroundStyle(Color(hex: template.ink))
        .shadow(color: .black.opacity(template.textShadow ? 0.55 : 0), radius: w(1.25), x: 0, y: w(0.3))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The logo above the name, centred above the template's brand line (D120).
    private var brandMark: some View {
        VStack(spacing: w(1.2)) {
            if brand.logo {
                Image("WaqarAppIconSmall")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: w(7.5), height: w(7.5))
                    .clipShape(RoundedRectangle(cornerRadius: w(1.7), style: .continuous))
                    .shadow(color: .black.opacity(0.3), radius: w(1.2), x: 0, y: w(0.4))
            }
            if brand.name {
                Text("وقار")
                    .font(.system(size: w(3.4), weight: .semibold))
                    .foregroundStyle(Color(hex: template.brandInk))
                    .opacity(0.9)
                    .shadow(color: .black.opacity(template.brandShadow ? 0.5 : 0), radius: w(1), x: 0, y: w(0.3))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, w(template.brandBottom))
        .accessibilityHidden(true)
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
        let renderer = ImageRenderer(content: WaqarShareCard(template: template, item: item, kind: kind, width: 360,
                                                            textFont: textFont, brand: brand, textShift: textShift,
                                                            size: size, note: note, noteInk: noteInk))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }
}
