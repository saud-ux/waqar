import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D270 (owner, 2026-12-29: «ابغا اذا كنت حاط على ثيم وقار يدخلني التعديل على ثيم وقار نفسه»): what the person changes of
// WAQAR's own drawing of a widget: its size, face, numbers, plain ground, edge and parts. The widgets' own views stay
// the ones that draw; without a change each of these pieces does nothing at all.

struct WaqarOwnTweak {
    let card: WaqarWidgetCard
    let record: WaqarWidgetStyleRecord

    /// Nil unless `styled` changes WAQAR's own drawing.
    init?(_ styled: (WaqarWidgetCard, WaqarWidgetStyleRecord)?) {
        guard let styled, styled.1.isOwn, let own = styled.0.own else { return nil }
        card = own
        record = styled.1
        if style.font != .plex { WaqarStyledFonts.ensure() }
    }

    var style: WaqarWidgetStyle { record.style }

    /// A part this drawing does not list is always there.
    func on(_ part: String) -> Bool { card.part(part) == nil || record.isOn(part, in: card) }

    /// On a colour of the person's the words are the light or the dark look's, whichever reads.
    var scheme: ColorScheme? {
        switch style.bg {
        case .solid: return WaqarWidgetStyle.luminance(style.solid) > 0.55 ? .light : .dark
        case .sky: return .dark
        case .waqar, .clear, .tint, .glass, .frame: return nil
        }
    }

    /// On a dark colour, what the dark look draws in charcoal is a light veil instead.
    var veiled: Bool { scheme == .dark }

    func font(_ size: CGFloat, _ weight: Font.Weight, mono: Bool) -> Font {
        let heavy = weight == .semibold || weight == .bold || weight == .heavy
        switch style.font {
        case .plex: return mono ? .system(size: size, weight: weight).monospacedDigit() : .system(size: size, weight: weight)
        case .waqar: return .custom(heavy ? WaqarStyledFonts.kufi : WaqarStyledFonts.plex, fixedSize: size * (heavy ? 0.92 : 1))
        case .kufi: return .custom(WaqarStyledFonts.kufi, fixedSize: size * 0.92)
        }
    }
}

private struct WaqarOwnTweakKey: EnvironmentKey {
    static let defaultValue: WaqarOwnTweak? = nil
}

extension EnvironmentValues {
    var waqarOwn: WaqarOwnTweak? {
        get { self[WaqarOwnTweakKey.self] }
        set { self[WaqarOwnTweakKey.self] = newValue }
    }
}

private struct WaqarOwnFont: ViewModifier {
    let size: CGFloat
    let weight: Font.Weight
    let mono: Bool
    @Environment(\.waqarOwn) private var own

    func body(content: Content) -> some View { content.font(font) }

    private var font: Font {
        if let own { return own.font(size, weight, mono: mono) }
        return mono ? .system(size: size, weight: weight).monospacedDigit() : .system(size: size, weight: weight)
    }
}

private struct WaqarOwnPart: ViewModifier {
    let id: String
    @Environment(\.waqarOwn) private var own

    @ViewBuilder func body(content: Content) -> some View {
        if let own, let part = own.card.part(id) {
            if own.on(id) { content.modifier(WaqarStyledPart(id: id, label: part.label, tappable: part.tappable)) }
        } else {
            content
        }
    }
}

/// «حجم النص» of WAQAR's own drawing: the whole of it is laid out on a smaller or a larger sheet and drawn to fit.
private struct WaqarOwnZoom: ViewModifier {
    let k: CGFloat

    @ViewBuilder func body(content: Content) -> some View {
        if k == 1 {
            content
        } else {
            GeometryReader { box in
                content
                    .frame(width: box.size.width / k, height: box.size.height / k)
                    .scaleEffect(k)
                    .position(x: box.size.width / 2, y: box.size.height / 2)
            }
        }
    }
}

extension View {
    /// The system's face, or the one the person chose for this widget.
    func waqarFont(_ size: CGFloat, _ weight: Font.Weight = .regular, mono: Bool = false) -> some View {
        modifier(WaqarOwnFont(size: size, weight: weight, mono: mono))
    }

    /// A part of WAQAR's own drawing that «المحتوى» can take away.
    func waqarPart(_ id: String) -> some View { modifier(WaqarOwnPart(id: id)) }

    /// The widget's own view with what the person changed of it; as it is without a change.
    @ViewBuilder func waqarOwn(_ own: WaqarOwnTweak?) -> some View {
        if let own {
            modifier(WaqarOwnZoom(k: CGFloat(own.style.size) / 100))
                .environment(\.waqarOwn, own)
                .waqarOwnScheme(own.scheme)
                .waqarOwnDigits(own.style.dig)
        } else {
            self
        }
    }

    @ViewBuilder func waqarOwnScheme(_ scheme: ColorScheme?) -> some View {
        if let scheme { environment(\.colorScheme, scheme) } else { self }
    }

    /// The system writes the running times with the locale's digits.
    @ViewBuilder fileprivate func waqarOwnDigits(_ digits: WaqarWidgetStyle.Digits) -> some View {
        if digits == .ar { environment(\.locale, Locale(identifier: WaqarWidgetNumbers.countdownLocaleIdentifier(.ar, appLocale: WaqarArabic.locale.identifier))) } else { self }
    }
}

/// The widget's own ground, or the colour the person chose, with their edge.
struct WaqarOwnGround<Ground: View>: View {
    let own: WaqarOwnTweak?
    /// D287: the day's times, for «سماء الوقت».
    let facts: WaqarWidgetFacts
    @ViewBuilder var ground: Ground
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let own {
            ZStack {
                switch own.style.bg {
                case .solid: waqarStyledHex(own.style.solid)
                // The coming prayer's sky, the same by day and by night.
                case .sky: NextPrayerSkyBackground(facts: facts).environment(\.colorScheme, .light)
                case .waqar, .clear, .tint, .glass, .frame: ground
                }
                if own.style.drawsBorder {
                    ContainerRelativeShape().strokeBorder(edge(own), lineWidth: CGFloat(own.style.bw))
                }
            }
        } else {
            ground
        }
    }

    /// Dark words are on every light ground but the skies.
    private func edge(_ own: WaqarOwnTweak) -> Color {
        let sky = ["next", "ring", "summary", "adhkar"].contains(own.card.id)
        return (sky || (own.scheme ?? scheme) == .dark ? Color.white : styledRGB(0x1E2A25)).opacity(0.7)
    }
}
