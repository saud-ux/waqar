import SwiftUI
import UIKit
import CoreImage
import WaqarWords

/// D172 (owner, 2026-11-30, «د٢» in the colour of the card): once the card has scrolled out of
/// sight, the share buttons fold into one «مشاركة» button. On iOS 26.1 and later it is the system
/// tab bar accessory, beside the shrunk tab bar (or above the full one); earlier, or while a
/// recitation holds that slot, it floats at the bottom of the page.
struct WaqarShareCardAccessory: Equatable {
    /// Changes when the template or the text changes, so the accessory redraws.
    let id: String
    /// «آية الكرسي»-style label beside «مشاركة»: the ayah reference, or the kind of text.
    let title: String
    /// The chosen photo, shown small inside the button.
    let photo: UIImage?
    /// The photo's own colour, darkened so white text reads on it.
    let tint: Color

    static func == (a: Self, b: Self) -> Bool { a.id == b.id }

    @MainActor
    init(template: WaqarShareTemplate, item: WaqarShareItem, kind: WaqarShareKind) {
        id = template.id + "|" + item.id
        title = item.reference ?? kind.title
        photo = template.photo()
        tint = WaqarShareTint.color(for: template)
    }
}

/// The darkened average colour of each template photo, worked out once per photo, off the main
/// thread (`prepare`), so folding the buttons never waits on reading a photo.
@MainActor
enum WaqarShareTint {
    private static var cache: [String: Color] = [:]
    /// Waqar green while a photo's colour is still being worked out, or when it cannot be read.
    static let fallback = Color(hex: 0x254D32)

    static func color(for template: WaqarShareTemplate) -> Color { cache[template.id] ?? fallback }

    /// Works the colour out in the background when the template is chosen.
    static func prepare(_ template: WaqarShareTemplate) async {
        guard cache[template.id] == nil else { return }
        let name = template.imageName, file = template.remoteFile
        let rgb = await Task.detached(priority: .utility) {
            average(file.flatMap { UIImage(contentsOfFile: $0.path) } ?? UIImage(named: name))
        }.value
        cache[template.id] = rgb.map(darkened) ?? fallback
    }

    nonisolated private static func average(_ image: UIImage?) -> (r: Double, g: Double, b: Double)? {
        guard let cg = image?.cgImage else { return nil }
        let input = CIImage(cgImage: cg)
        guard let filter = CIFilter(name: "CIAreaAverage",
                                    parameters: [kCIInputImageKey: input, kCIInputExtentKey: CIVector(cgRect: input.extent)]),
              let output = filter.outputImage else { return nil }
        // A context of its own: this runs once per photo, away from the main thread.
        let context = CIContext(options: [.workingColorSpace: NSNull()])
        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(output, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                       format: .RGBA8, colorSpace: nil)
        return (Double(pixel[0]) / 255, Double(pixel[1]) / 255, Double(pixel[2]) / 255)
    }

    /// Brings the colour down to a luminance of at most 0.22 so white text has strong contrast,
    /// and keeps a little of its saturation so each photo still gives its own colour.
    nonisolated private static func darkened(_ c: (r: Double, g: Double, b: Double)) -> Color {
        let luminance = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        let scale = luminance > 0.22 ? 0.22 / luminance : 1
        return Color(red: c.r * scale, green: c.g * scale, blue: c.b * scale)
    }
}

/// The folded button's face: the small photo, the share symbol, «مشاركة» and the text's name,
/// in white on the card's colour.
struct WaqarShareFoldedLabel: View {
    let card: WaqarShareCardAccessory
    var compact = false

    var body: some View {
        HStack(spacing: 7) {
            if let photo = card.photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: compact ? 16 : 18, height: compact ? 27 : 30)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(.white.opacity(0.6), lineWidth: 1))
                    .accessibilityHidden(true)
            }
            Image(systemName: "square.and.arrow.up")
                .font(.footnote.weight(.semibold))
                .accessibilityHidden(true)
            Text(tr("مشاركة"))
                .font(.subheadline.weight(.bold))
            Text(card.title)
                .font(.caption)
                .opacity(0.72)
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
    }
}

/// Below iOS 26.1, or while the recitation player holds the accessory slot: the same button
/// floating at the bottom leading corner of the page.
struct WaqarShareFloatingButton: View {
    let card: WaqarShareCardAccessory
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            WaqarShareFoldedLabel(card: card, compact: true)
                .frame(height: 46)
                .background(card.tint, in: Capsule())
                .shadow(color: .black.opacity(0.28), radius: 10, y: 5)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("مشاركة البطاقة"))
        .accessibilityHint(tr("يفتح أزرار المشاركة"))
        .accessibilityIdentifier("share.folded")
    }
}
