import SwiftUI

/// One approved photo template (owner, 2026-11-21, D96–D100). Sizes are a share of the card width,
/// as on the review pages (docs/design-proposals/2026-11-20-share-cards/README_AR.md). The text box
/// stays clear of the story bar on top and the reply field at the bottom on Instagram, Snapchat
/// and WhatsApp.
struct WaqarShareTemplate: Identifiable {
    enum Backdrop {
        /// The photo fills the card; `x` is where it sits when cropped sideways (0 left, 1 right).
        case cover(x: CGFloat)
        /// The photo is `height` of the card tall, centred at the top, on a plain colour.
        case top(height: CGFloat, fill: UInt32)
    }

    /// «ثيم وقار» are the owner's drawn designs in the app's colours; «صور عامة» are photos.
    enum Group: String, CaseIterable, Identifiable {
        case waqar, photos
        var id: String { rawValue }
        var title: String { self == .waqar ? "ثيم وقار" : "صور عامة" }
    }

    struct TextBox { let top: CGFloat; let bottom: CGFloat; let start: CGFloat; let end: CGFloat }

    /// A soft light patch behind the text, as a share of the card's width (x, radiusX) and height.
    struct Glow { let x: CGFloat; let y: CGFloat; let radiusX: CGFloat; let radiusY: CGFloat; let rgb: UInt32; let opacity: Double }

    let id: String
    let name: String
    var group: Group = .photos
    var backdrop: Backdrop = .cover(x: 0.5)
    var veil: [Gradient.Stop] = []
    var glow: Glow?
    let box: TextBox
    let base: Double
    let ink: UInt32
    let brandInk: UInt32
    var textShadow = true
    var brandShadow = false
    /// Distance of «وقار» from the bottom, as a share of the card width.
    var brandBottom: CGFloat = 17
    /// The owner owns the rights to every current photo (D118), so this defaults to true. A future
    /// template from an unconfirmed source must set it false: App Store builds hide those, while
    /// Debug and TestFlight builds show them for review.
    var rightsConfirmed = true
    /// D186: a background the owner added on the feedback page; its photo is kept in Caches.
    var remoteFile: URL?

    var imageName: String { "ShareBackground-" + id }

    /// The photo: from the app, or for a D186 background from Caches.
    func photo() -> UIImage? {
        if let remoteFile { return WaqarRemoteBackgrounds.image(at: remoteFile) }
        return UIImage(named: imageName)
    }
}

enum WaqarShareTemplates {
    private static let cream: UInt32 = 0xFFF9EC
    private static let gold: UInt32 = 0xE3C995
    private static let green: UInt32 = 0x25372B
    private static let brown: UInt32 = 0x6B6459

    private static func shade(_ rgb: UInt32, _ opacity: Double, _ location: CGFloat) -> Gradient.Stop {
        Gradient.Stop(color: Color(hex: rgb).opacity(opacity), location: location)
    }

    /// In the order the owner approved them; the app shows «ثيم وقار» first.
    static let all: [WaqarShareTemplate] = [
        WaqarShareTemplate(id: "20-wall-shadow", name: "الجدار والظل", group: .waqar,
                           glow: .init(x: 0.47, y: 0.44, radiusX: 0.44, radiusY: 0.2, rgb: 0xFAF0E0, opacity: 0.62),
                           box: .init(top: 50, bottom: 70, start: 18, end: 14), base: 5,
                           ink: green, brandInk: brown, textShadow: false),
        WaqarShareTemplate(id: "21-arch-mosque", name: "القوس والمسجد", group: .waqar,
                           box: .init(top: 56, bottom: 54, start: 14, end: 14), base: 5.2,
                           ink: green, brandInk: brown, textShadow: false, brandBottom: 40),
        WaqarShareTemplate(id: "22-gold-arch", name: "القوس الذهبي", group: .waqar,
                           box: .init(top: 50, bottom: 52, start: 14, end: 14), base: 5.2,
                           ink: green, brandInk: 0x8A6A3C, textShadow: false),
        WaqarShareTemplate(id: "04-palm-wall", name: "الجدار والنخلة", group: .waqar,
                           box: .init(top: 44, bottom: 52, start: 13, end: 13), base: 5.4,
                           ink: green, brandInk: brown, textShadow: false),
        WaqarShareTemplate(id: "01-mosque-interior", name: "المسجد من الداخل",
                           veil: [shade(0x0A1214, 0, 0.5), shade(0x0A1214, 0.5, 0.63), shade(0x0A1214, 0.66, 1)],
                           box: .init(top: 112, bottom: 24, start: 8, end: 8), base: 5,
                           ink: cream, brandInk: gold),
        WaqarShareTemplate(id: "02-clock-tower", name: "برج الساعة",
                           veil: [shade(0x141E2D, 0.35, 0), shade(0x141E2D, 0, 0.45)],
                           box: .init(top: 20, bottom: 104, start: 8, end: 8), base: 5.4,
                           ink: cream, brandInk: cream),
        WaqarShareTemplate(id: "03-moon-sea", name: "القمر والبحر",
                           box: .init(top: 56, bottom: 74, start: 9, end: 9), base: 5.6,
                           ink: 0xEAF0F2, brandInk: 0xA9C2CC, textShadow: false),
        WaqarShareTemplate(id: "05-flowers-moon", name: "الورد والقمر",
                           veil: [shade(0x0A0C10, 0.45, 0), shade(0x0A0C10, 0, 0.4)],
                           box: .init(top: 20, bottom: 110, start: 9, end: 9), base: 5.4,
                           ink: cream, brandInk: cream),
        WaqarShareTemplate(id: "06-prayer-room-window", name: "مصلى ونافذة",
                           veil: [shade(0x140C08, 0, 0.44), shade(0x140C08, 0.8, 0.56), shade(0x140C08, 0.92, 1)],
                           box: .init(top: 112, bottom: 24, start: 8, end: 8), base: 5,
                           ink: cream, brandInk: gold),
        WaqarShareTemplate(id: "07-river-trees", name: "النهر والشجر",
                           veil: [shade(0x080E0A, 0.55, 0), shade(0x080E0A, 0.35, 0.45), shade(0x080E0A, 0, 0.6)],
                           box: .init(top: 20, bottom: 100, start: 9, end: 9), base: 5.2,
                           ink: cream, brandInk: cream),
        WaqarShareTemplate(id: "08-kaaba-arch", name: "الكعبة من القوس",
                           backdrop: .top(height: 0.92, fill: 0x050505),
                           veil: [shade(0x060606, 0, 0.68), shade(0x060606, 0.8, 0.76), shade(0x050505, 1, 0.92)],
                           box: .init(top: 126, bottom: 24, start: 8, end: 8), base: 4.4,
                           ink: cream, brandInk: gold),
        WaqarShareTemplate(id: "09-prophets-mosque-light", name: "الحرم النبوي والضوء",
                           veil: [shade(0x080A0A, 0.86, 0), shade(0x080A0A, 0.72, 0.3), shade(0x080A0A, 0, 0.46)],
                           box: .init(top: 20, bottom: 118, start: 8, end: 8), base: 4.2,
                           ink: cream, brandInk: gold),
        WaqarShareTemplate(id: "10-haram-aerial", name: "الحرم من فوق",
                           veil: [shade(0x0F141C, 0.4, 0), shade(0x0F141C, 0, 0.38)],
                           box: .init(top: 20, bottom: 116, start: 9, end: 9), base: 5.4,
                           ink: cream, brandInk: cream),
        WaqarShareTemplate(id: "11-madinah-sky", name: "سماء المدينة",
                           box: .init(top: 20, bottom: 110, start: 36, end: 6), base: 4.8,
                           ink: 0x1B2A3A, brandInk: cream,
                           textShadow: false, brandShadow: true),
        WaqarShareTemplate(id: "12-prophets-mosque-arcades", name: "أروقة الحرم النبوي",
                           veil: [shade(0x0A0A0A, 0.86, 0), shade(0x0A0A0A, 0.7, 0.3), shade(0x0A0A0A, 0, 0.46)],
                           box: .init(top: 20, bottom: 118, start: 8, end: 8), base: 4.6,
                           ink: cream, brandInk: gold),
        WaqarShareTemplate(id: "14-prophets-mosque-cat", name: "قطة في الحرم النبوي",
                           backdrop: .cover(x: 0.06),
                           veil: [shade(0x0A0A0A, 0.85, 0), shade(0x0A0A0A, 0.7, 0.28), shade(0x0A0A0A, 0, 0.44)],
                           box: .init(top: 20, bottom: 118, start: 8, end: 8), base: 4.6,
                           ink: cream, brandInk: gold),
        WaqarShareTemplate(id: "15-prophets-mosque-plaza", name: "ساحة الحرم النبوي",
                           veil: [shade(0xF8F5EE, 0, 0.62), shade(0xF8F5EE, 0.5, 0.72), shade(0xF8F5EE, 0.62, 1)],
                           box: .init(top: 126, bottom: 24, start: 8, end: 8), base: 4.8,
                           ink: green, brandInk: brown, textShadow: false),
        WaqarShareTemplate(id: "16-clock-tower-night", name: "برج الساعة ليلًا",
                           box: .init(top: 20, bottom: 118, start: 6, end: 36), base: 4.8,
                           ink: cream, brandInk: cream),
        WaqarShareTemplate(id: "17-desert-moon", name: "الصحراء والقمر",
                           veil: [shade(0x080A10, 0, 0.34), shade(0x080A10, 0.45, 0.46), shade(0x080A10, 0.45, 0.56), shade(0x080A10, 0, 0.64)],
                           box: .init(top: 80, bottom: 74, start: 8, end: 8), base: 5,
                           ink: cream, brandInk: gold),
        WaqarShareTemplate(id: "18-dunes-stars", name: "الكثبان تحت النجوم",
                           box: .init(top: 44, bottom: 84, start: 9, end: 9), base: 5.4,
                           ink: cream, brandInk: gold),
        WaqarShareTemplate(id: "19-mountains-stars", name: "الجبال تحت النجوم",
                           box: .init(top: 48, bottom: 66, start: 9, end: 9), base: 5.6,
                           ink: cream, brandInk: gold),
    ]

    /// What this build may show (D96): the app's own, then the owner's D186 backgrounds.
    static var available: [WaqarShareTemplate] {
        let list = all + remote
        return isAppStoreBuild ? list.filter(\.rightsConfirmed) : list
    }

    /// D186: the backgrounds on the phone, read once and again after each refresh.
    private static var remoteCache: [WaqarShareTemplate]?
    static var remote: [WaqarShareTemplate] {
        if let remoteCache { return remoteCache }
        let list = WaqarRemoteBackgrounds.cached().map(template(for:))
        remoteCache = list
        return list
    }
    static func reloadRemote() { remoteCache = nil }

    /// The owner picks where the text sits (top, middle, bottom) and light or dark writing; the veil
    /// keeps the text readable on any photo.
    static func template(for background: WaqarRemoteBackground) -> WaqarShareTemplate {
        let light = background.ink != "dark"
        let veilColour: UInt32 = light ? 0x0A0C10 : 0xF8F5EE
        let veil: [Gradient.Stop]
        let box: WaqarShareTemplate.TextBox
        let base: Double
        switch background.layout {
        case "top":
            veil = [shade(veilColour, 0.55, 0), shade(veilColour, 0.3, 0.32), shade(veilColour, 0, 0.5)]
            box = .init(top: 20, bottom: 110, start: 9, end: 9); base = 5.2
        case "bottom":
            veil = [shade(veilColour, 0, 0.5), shade(veilColour, 0.55, 0.64), shade(veilColour, 0.7, 1)]
            box = .init(top: 112, bottom: 24, start: 8, end: 8); base = 5
        default:
            veil = [shade(veilColour, 0.1, 0), shade(veilColour, 0.5, 0.3), shade(veilColour, 0.5, 0.7), shade(veilColour, 0.1, 1)]
            box = .init(top: 56, bottom: 74, start: 9, end: 9); base = 5.4
        }
        return WaqarShareTemplate(id: "remote-" + background.id, name: background.name, veil: veil, box: box, base: base,
                                  ink: light ? cream : green, brandInk: light ? cream : brown,
                                  textShadow: light, brandShadow: light,
                                  rightsConfirmed: background.rightsConfirmed,
                                  remoteFile: WaqarRemoteBackgrounds.file(for: background))
    }

    /// True only for a build installed from the App Store, never for Debug or TestFlight.
    static var isAppStoreBuild: Bool {
        #if DEBUG
        return false
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "receipt"
        #endif
    }
}
