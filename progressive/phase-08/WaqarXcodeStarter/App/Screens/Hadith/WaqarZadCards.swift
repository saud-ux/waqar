import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

/// «زاد اليوم» on Home (D289): the name, the hadith and the verse of the day, one over the other, each on a photo that follows
/// the app's look. The words are always light, and no word is ever cut.
enum WaqarZad {
    enum Kind: String { case name, hadith, verse }

    enum Look: String {
        case light, dark, olive

        /// The words: white in the light look, whose photos are day ones, ivory in the others.
        var ink: Color { self == .light ? .white : Color(hex: 0xFFF9EC) }
        var source: Color { self == .light ? .white : Color(hex: 0xEFD9A6) }

        /// The veil's colour, and how much of it is at the top and at the foot.
        func veil(_ kind: Kind) -> (color: UInt32, top: Double, foot: Double) {
            switch (self, kind) {
            case (.light, .name): return (0x22384E, 0.15, 0.25)
            case (.light, .hadith): return (0x22384E, 0.12, 0.22)
            case (.light, .verse): return (0x2A3450, 0.04, 0.14)
            case (.dark, .name): return (0x0D1014, 0.40, 0.55)
            case (.dark, _): return (0x0D1014, 0.35, 0.50)
            case (.olive, .name): return (0x18221C, 0.40, 0.60)
            case (.olive, .hadith): return (0x18221C, 0.45, 0.60)
            // The trees are busy, and the verse must be the clearest thing here.
            case (.olive, .verse): return (0x18221C, 0.66, 0.76)
            }
        }
    }

    static let corner: CGFloat = 22

    /// The small photos stay in memory: there are at most three on the page.
    private static let photos = NSCache<NSString, UIImage>()

    static func photo(_ kind: Kind, _ look: Look) -> UIImage? {
        let name = "zad_\(look.rawValue)_\(kind.rawValue)"
        if let known = photos.object(forKey: name as NSString) { return known }
        guard let file = Bundle.main.path(forResource: name, ofType: "webp"), let image = UIImage(contentsOfFile: file) else { return nil }
        photos.setObject(image, forKey: name as NSString)
        return image
    }
}

/// A card's photo under its veil. In the dark look the name has its own photo, which changes with it.
struct WaqarZadGround: View {
    let kind: WaqarZad.Kind
    let look: WaqarZad.Look
    var name: WaqarNamesOfAllah.Name?
    @State private var own: UIImage?

    var body: some View {
        let veil = look.veil(kind)
        Color(hex: veil.color)
            .overlay {
                if let shown = WaqarZad.photo(kind, look) ?? own ?? name.flatMap({ WaqarNames.cachedPhoto($0) }) {
                    Image(uiImage: shown).resizable().scaledToFill()
                }
            }
            .overlay {
                LinearGradient(colors: [Color(hex: veil.color).opacity(veil.top), Color(hex: veil.color).opacity(veil.foot)],
                               startPoint: .top, endPoint: .bottom)
            }
            .clipped()
            .accessibilityHidden(true)
            .task(id: "\(look.rawValue).\(name?.id ?? 0)") {
                own = nil
                if let name, WaqarZad.photo(kind, look) == nil { own = await WaqarNames.photo(name) }
            }
    }
}

extension View {
    /// The card's shape, photo and shadow, its words' shadow, and the quiet way it comes in from the foot of the page.
    func waqarZadCard(_ kind: WaqarZad.Kind, look: WaqarZad.Look, name: WaqarNamesOfAllah.Name? = nil) -> some View {
        modifier(WaqarZadCardFrame(kind: kind, look: look, name: name))
    }

    /// A tap opens the page out of the card itself (iOS 18 and later); before it, the page is pushed as every other.
    @ViewBuilder func waqarZoomSource(_ id: String, in space: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) { matchedTransitionSource(id: id, in: space) } else { self }
    }

    @ViewBuilder func waqarZoomTarget(_ id: String, in space: Namespace.ID, isOn: Bool) -> some View {
        if #available(iOS 18.0, *), isOn { navigationTransition(.zoom(sourceID: id, in: space)) } else { self }
    }
}

private struct WaqarZadCardFrame: ViewModifier {
    let kind: WaqarZad.Kind
    let look: WaqarZad.Look
    let name: WaqarNamesOfAllah.Name?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(WaqarZad.corner), style: .continuous)
        let still = reduceMotion
        content
            .foregroundStyle(look.ink)
            .shadow(color: Color(hex: 0x0B1C2E).opacity(look == .light ? 0.75 : 0.6), radius: look == .light ? 1.5 : 3, y: 1)
            .shadow(color: Color(hex: 0x0B1C2E).opacity(look == .light ? 0.5 : 0), radius: 7)
            .background { WaqarZadGround(kind: kind, look: look, name: name) }
            .clipShape(shape)
            .contentShape(shape)
            .shadow(color: WaqarApprovedHomeColors.shadow.opacity(0.12), radius: 9, y: 5)
            .scrollTransition(.animated(.easeOut(duration: 0.35)), axis: .vertical) { view, phase in
                view.opacity(!still && phase == .bottomTrailing ? 0.25 : 1)
            }
    }
}

/// The card gives a little under the finger, with a light tap from the phone.
struct WaqarZadPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
            .animation(.easeOut(duration: 0.18), value: configuration.isPressed)
            .sensoryFeedback(trigger: configuration.isPressed) { _, pressed in pressed ? .impact(weight: .light, intensity: 0.6) : nil }
    }
}

/// «مشاركة» and «اقرأ …» at the foot of a card.
struct WaqarZadPill: View {
    let title: String
    let symbol: String

    var body: some View {
        // One line at its full width: a long place beside it wraps instead.
        Label(title, systemImage: symbol)
            .font(.system(size: WaqarLook.text(11, .home), weight: .semibold))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 12)
            .frame(minHeight: 34)
            .background(Color(hex: 0x16324A).opacity(0.35), in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.5)))
            .contentShape(Capsule())
    }
}

struct WaqarZadNameCard: View {
    let name: WaqarNamesOfAllah.Name
    let look: WaqarZad.Look
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            ZStack {
                Text(name.name)
                    .font(WaqarNameFace.current.font(size: 56 * WaqarNames.shared.panel.nameSize))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 17)
                    .padding(.top, 14)
                Text(tr("اسم اليوم"))
                    .font(.system(size: WaqarLook.text(12, .home), weight: .semibold))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.horizontal, 17)
                    .padding(.vertical, 14)
            }
            .frame(maxWidth: .infinity, minHeight: 126)
            .waqarZadCard(.name, look: look, name: name)
        }
        .buttonStyle(WaqarZadPress())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.name")
    }
}

struct WaqarZadHadithCard: View {
    let hadith: WaqarDailyHadith.Hadith
    let look: WaqarZad.Look
    /// Nil when the panel took sharing away.
    let share: (() -> Void)?
    let open: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(tr("حديث اليوم"))
                        .font(.system(size: WaqarLook.text(12, .home), weight: .semibold))
                    words
                        .frame(maxWidth: .infinity, minHeight: 74)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.hadith")
            .accessibilityHint(tr("يفتح شرح الحديث وفوائده"))
            if typeSize.isAccessibilitySize {
                source
                pills
            } else {
                HStack(spacing: 8) {
                    source
                    Spacer(minLength: 4)
                    pills
                }
            }
        }
        .padding(17)
        .frame(maxWidth: .infinity, minHeight: 172, alignment: .leading)
        .waqarZadCard(.hadith, look: look)
    }

    @ViewBuilder private var words: some View {
        if hadith.fitsCard {
            Text(verbatim: hadith.quote)
                .font(WaqarHadithFace.font(hadith.cardSize, relativeTo: .title3))
                .lineSpacing(7)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .arabicContent()
        } else {
            Text(tr("حديث طويل، اضغط لقراءته كاملًا مع شرحه"))
                .font(.system(size: WaqarLook.text(16, .home), weight: .semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var source: some View {
        Text(verbatim: hadith.attribution)
            .font(.system(size: WaqarLook.text(11, .home), weight: .semibold))
            .foregroundStyle(look.source)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var pills: some View {
        if let share {
            Button(action: share) { WaqarZadPill(title: tr("مشاركة"), symbol: "square.and.arrow.up") }
                .buttonStyle(WaqarZadPress())
                .accessibilityIdentifier("home.hadith.share")
        }
        Button(action: open) { WaqarZadPill(title: tr("اقرأ الشرح"), symbol: "text.alignright") }
            .buttonStyle(WaqarZadPress())
            .accessibilityIdentifier("home.hadith.read")
    }
}

/// Amiri, the hadiths' face, so that a hadith is never taken for the Quran.
enum WaqarHadithFace {
    static func font(_ size: Double, relativeTo style: Font.TextStyle) -> Font {
        // The first call registers the file; then the scaled font has it.
        _ = WaqarShareFont.amiri.font(size: size)
        return .custom("Amiri-Regular", size: size, relativeTo: style)
    }
}
