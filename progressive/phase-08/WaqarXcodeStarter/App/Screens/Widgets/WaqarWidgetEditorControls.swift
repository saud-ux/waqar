import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

// D260: the controls of the approved widget editor (approved-widget-editor SPEC §5, look «k5»): segments with a
// sliding thumb that can also be scrubbed, wide drag bars with an icon and the value inside, colour swatches, the
// content tiles' badge, and the page's colours in light, «فحمي دافئ» and «زيتوني» (olive follows Color(light:dark:)).

enum WaqarWidgetsPalette {
    static let page = Color(light: 0xF5F0E8, dark: 0x121110)
    static let card = Color(light: 0xFFFAF3, dark: 0x1C1A17)
    static let ink = Color(light: 0x25372B, dark: 0xEEE8DF)
    static let muted = Color(light: 0x6B6459, dark: 0xABA294)
    /// The accent: forest by day, gold by night.
    static let forest = Color(light: 0x254D32, dark: 0xD9B56E)
    static let onForest = Color(light: 0xFFFFFF, dark: 0x1A1407)
    static let tabs = Color(light: 0xE9E2D4, dark: 0x2A2620)
    static let segment = Color(light: 0xEFE9DD, dark: 0x2A2620)
    static let slider = Color(light: 0xEAE3D5, dark: 0x2B2722)
    static let undo = Color(light: 0xE6DECF, dark: 0x2B2722)
    static let tile = Color(light: 0xF1ECE2, dark: 0x2A2620)
    static let restore = Color(light: 0xEEF1EC, dark: 0x2A2620)
    static let track = Color(light: 0xE7DFD1, dark: 0x2B2722)
    static let badgeNew = Color(hex: 0xD94B3D)
}

enum WaqarWidgetsHaptics {
    /// A light tick at a slider's default, minimum and maximum, and on a scrubbed segment or a swiped tab.
    static func tick() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
}

/// The reading direction of the words on screen (Arabic: right to left).
private var waqarIsRTL: Bool { LayoutDirection.waqar == .rightToLeft }

// MARK: - Card

/// An editor card (SPEC §5.1): a label with its small note, the control, and an optional note under it.
struct WaqarEditorCard<Content: View>: View {
    var title: String?
    var small: String?
    var note: String?
    var compact = false
    @ViewBuilder var content: () -> Content
    private typealias T = WaqarWidgetsPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let title {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(WaqarBrandFont.numbers(size: 13, relativeTo: .subheadline, weight: .bold,
                                                            fallback: .subheadline.weight(.bold)))
                        .foregroundStyle(T.ink)
                    Spacer(minLength: 6)
                    if let small { Text(small).font(.caption).foregroundStyle(T.muted) }
                }
            }
            content()
            if let note {
                Text(note).font(.footnote).foregroundStyle(T.muted).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, compact ? 8 : 12)
        .padding(.vertical, compact ? 8 : 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(T.card, in: RoundedRectangle(cornerRadius: compact ? 20 : 16, style: .continuous))
    }
}

// MARK: - Segments with a sliding thumb

/// Equal options with a thumb that slides to the chosen one (SPEC §5.2–5.4, §4 for the tabs). A tap chooses; a
/// sideways press-and-slide scrubs, applying each option it passes over, and `onScrubEnd` closes it as one change.
/// The geometry is laid out left to right and mirrored by hand for Arabic, so the finger and the thumb agree.
struct WaqarSlidingSegments<ID: Hashable, Label: View>: View {
    let options: [ID]
    let selection: ID?
    var height: CGFloat = 48
    var radius: CGFloat = 15
    var spacing: CGFloat = 6
    /// The tabs sit on one bar; the other segments are separate tiles.
    var barBackground: Color? = nil
    var tileBackground: Color? = WaqarWidgetsPalette.segment
    var enabled = true
    let identifier: (ID) -> String
    let onSelect: (ID, _ scrubbing: Bool) -> Void
    var onScrubEnd: () -> Void = {}
    @ViewBuilder let label: (ID, _ selected: Bool) -> Label

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrubbing = false
    @GestureState private var touching = false
    /// Fixed once, as a drag starts: up and down is the page's until the finger lifts.
    @State private var sideways: Bool?
    private typealias T = WaqarWidgetsPalette

    var body: some View {
        let shown = waqarIsRTL ? Array(options.reversed()) : options
        GeometryReader { g in
            let inset: CGFloat = barBackground == nil ? 0 : 4
            let n = CGFloat(max(1, shown.count))
            let width = (g.size.width - inset * 2 - spacing * (n - 1)) / n
            let index = selection.flatMap { shown.firstIndex(of: $0) }
            ZStack(alignment: .topLeading) {
                if let barBackground {
                    RoundedRectangle(cornerRadius: radius + 4, style: .continuous).fill(barBackground)
                }
                HStack(spacing: spacing) {
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, _ in
                        (tileBackground ?? .clear)
                            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                            .frame(width: width)
                    }
                }
                .padding(inset)
                if let index {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(T.forest)
                        .shadow(color: Color(red: 20 / 255, green: 40 / 255, blue: 26 / 255).opacity(scrubbing ? 0.38 : 0.28),
                                radius: scrubbing ? 5 : 2, y: scrubbing ? 3 : 1)
                        .frame(width: width, height: g.size.height - inset * 2)
                        .offset(x: inset + CGFloat(index) * (width + spacing), y: inset)
                        .animation(reduceMotion ? nil : .timingCurve(0.32, 0.72, 0, 1, duration: scrubbing ? 0.3 : 0.46), value: index)
                }
                HStack(spacing: spacing) {
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, option in
                        let selected = option == selection
                        Button {
                            onSelect(option, false)
                        } label: {
                            label(option, selected)
                                .environment(\.layoutDirection, .waqar)
                                .frame(width: width, height: g.size.height - inset * 2)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(WaqarPressStyle(scale: 0.94))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier(identifier(option))
                    }
                }
                .padding(inset)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(scrub(width: width, inset: inset, shown: shown))
            .onChange(of: touching) { _, now in if !now { finish() } }
            .onDisappear { finish() }
        }
        .frame(height: height)
        .environment(\.layoutDirection, .leftToRight)
        .disabled(!enabled)
    }

    private func scrub(width: CGFloat, inset: CGFloat, shown: [ID]) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                guard enabled else { return }
                if sideways == nil { sideways = abs(value.translation.width) > abs(value.translation.height) }
                guard sideways == true else { return }
                scrubbing = true
                let raw = Int(((value.location.x - inset) / (width + spacing)).rounded(.down))
                let index = min(shown.count - 1, max(0, raw))
                let option = shown[index]
                if option != selection {
                    WaqarWidgetsHaptics.tick()
                    onSelect(option, true)
                }
            }
            .onEnded { _ in finish() }
    }

    private func finish() {
        sideways = nil
        guard scrubbing else { return }
        scrubbing = false
        onScrubEnd()
    }
}

/// Pressed buttons shrink a little (SPEC §2.4).
struct WaqarPressStyle: ButtonStyle {
    var scale: CGFloat = 0.94
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: configuration.isPressed)
    }
}

/// A text option (SPEC §5.3): the label, an optional small second line, «✓» before the chosen one without it.
struct WaqarTextOption: View {
    let title: String
    var small: String? = nil
    let selected: Bool
    private typealias T = WaqarWidgetsPalette

    var body: some View {
        VStack(spacing: 1) {
            HStack(spacing: 5) {
                if selected && small == nil { Text("✓").font(.system(size: WaqarLook.text(12, .widgets), weight: .bold)) }
                Text(title).font(.system(size: WaqarLook.text(13.5, .widgets), weight: selected ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.7)
            }
            if let small { Text(small).font(.system(size: WaqarLook.text(11.5, .widgets))).lineLimit(1).minimumScaleFactor(0.7).opacity(0.85) }
        }
        .foregroundStyle(selected ? T.onForest : T.muted)
        .padding(.horizontal, 4)
    }
}

/// An option with its picture chip above the word (SPEC §5.2).
struct WaqarIconOption<Chip: View>: View {
    let title: String
    let selected: Bool
    @ViewBuilder let chip: () -> Chip
    private typealias T = WaqarWidgetsPalette

    var body: some View {
        VStack(spacing: 6) {
            chip()
                .frame(width: 34, height: 26)
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: WaqarLook.corner(9), style: .continuous).stroke(Color.white.opacity(0.75), lineWidth: 1.5)
                    }
                }
            Text(title).font(.system(size: WaqarLook.text(12.5, .widgets), weight: selected ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .foregroundStyle(selected ? T.onForest : T.forest)
        .padding(.horizontal, 3)
    }
}

// MARK: - Wide drag bar

/// The icon inside a drag bar, following the bar's position `v` (0 … 1, SPEC §5.5).
enum WaqarSliderIcon {
    case radius, opacity, size, borderWidth

    @ViewBuilder func view(_ v: Double) -> some View {
        switch self {
        case .radius:
            RoundedRectangle(cornerRadius: 2 + v * 10, style: .continuous).stroke(lineWidth: 2.5).frame(width: 22, height: 22)
        case .opacity:
            ZStack {
                Circle().stroke(lineWidth: 2.5)
                Circle().padding(4.5).opacity(v)
            }
            .frame(width: 24, height: 24)
        case .size:
            Text("أ").font(WaqarBrandFont.numbers(size: 14 + v * 11, relativeTo: .body, weight: .bold, fallback: .system(size: 14 + v * 11, weight: .bold)))
                .frame(width: 26, height: 26)
        case .borderWidth:
            // «سمك الإطار» (the design's `.ico.bw`): a rounded square whose line grows with the value.
            RoundedRectangle(cornerRadius: WaqarLook.corner(7), style: .continuous).strokeBorder(lineWidth: 1 + v * 5).frame(width: 22, height: 22)
        }
    }
}

/// A wide bar (56 pt) filled from the reading side, with its icon, name and value inside, the knob, a dot at the
/// default while below it, and a reset button while away from it. Drag or tap; it snaps to the default within 5 pt.
struct WaqarEditorSlider: View {
    let title: String
    let icon: WaqarSliderIcon
    let value: Int
    let range: ClosedRange<Int>
    let standard: Int
    let shown: String
    var enabled = true
    let identifier: String
    /// While dragging: every new value, live.
    let onLive: (Int) -> Void
    /// The drag ended: one change.
    let onEnd: () -> Void
    let onReset: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragging = false
    @GestureState private var touching = false
    /// Fixed once, as a drag starts: up and down is the page's until the finger lifts.
    @State private var sideways: Bool?
    private typealias T = WaqarWidgetsPalette

    private func fraction(_ v: Int) -> Double {
        Double(v - range.lowerBound) / Double(max(1, range.upperBound - range.lowerBound))
    }

    var body: some View {
        HStack(spacing: 8) {
            bar
            if value != standard {
                Button(action: onReset) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: WaqarLook.text(17, .widgets), weight: .bold))
                        .foregroundStyle(T.forest)
                        .frame(width: 48, height: 56)
                        .background(T.slider, in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
                }
                .buttonStyle(WaqarPressStyle())
                .accessibilityLabel(tr("أعِد {} إلى الأصل", title))
                .transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        }
        .environment(\.layoutDirection, .waqar)
        .animation(reduceMotion ? nil : .timingCurve(0.32, 0.72, 0, 1, duration: 0.46), value: value != standard)
        .opacity(enabled ? 1 : 0.35)
        .disabled(!enabled)
    }

    private var bar: some View {
        GeometryReader { g in
            let w = g.size.width
            let p = fraction(value)
            let fill = w * p
            let fillAlignment: Alignment = waqarIsRTL ? .trailing : .leading
            ZStack(alignment: fillAlignment) {
                RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous).fill(T.slider)
                RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous).fill(T.forest).frame(width: fill)
                inside.foregroundStyle(T.ink).frame(width: w)
                inside.foregroundStyle(T.onForest).frame(width: w)
                    .mask(alignment: fillAlignment) { Rectangle().frame(width: fill) }
                if value < standard {
                    Circle().fill(T.forest.opacity(0.55)).frame(width: 5, height: 5)
                        .position(x: xPosition(fraction(standard), w), y: 47)
                }
                Capsule().fill(Color.white)
                    .overlay(Capsule().stroke(Color(red: 37 / 255, green: 77 / 255, blue: 50 / 255).opacity(0.25), lineWidth: 1))
                    .frame(width: 4, height: dragging ? 36 : 24)
                    .position(x: xPosition(p, w), y: 28)
            }
            .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
            .overlay {
                if dragging {
                    RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous)
                        .stroke(Color(red: 37 / 255, green: 77 / 255, blue: 50 / 255).opacity(0.22), lineWidth: 3)
                }
            }
            .animation(dragging || reduceMotion ? nil : .easeOut(duration: 0.48), value: value)
            .contentShape(Rectangle())
            .simultaneousGesture(drag(width: w))
            .simultaneousGesture(SpatialTapGesture().onEnded { tap in
                guard enabled, w > 0 else { return }
                move(to: tap.location.x, w)
                onEnd()
            })
            // The page can take the finger over; the change is then kept as if it had been lifted.
            .onChange(of: touching) { _, now in if !now { finish() } }
            .onDisappear { finish() }
        }
        .frame(height: 56)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(shown)
        .accessibilityAdjustableAction { direction in
            let step = range.upperBound - range.lowerBound > 40 ? 5 : 1
            let next = direction == .increment ? min(range.upperBound, value + step) : max(range.lowerBound, value - step)
            guard next != value else { return }
            onLive(next)
            onEnd()
        }
        .accessibilityIdentifier(identifier)
    }

    /// The icon, the name and the value, laid out in the reading direction.
    private var inside: some View {
        HStack(spacing: 10) {
            icon.view(fraction(value))
            Text(title).font(WaqarBrandFont.numbers(size: 14.5, relativeTo: .body, weight: .bold, fallback: .body.weight(.bold)))
                .lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 6)
            Text(shown).font(.system(size: WaqarLook.text(19, .widgets), weight: .bold).monospacedDigit())
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 14)
        .environment(\.layoutDirection, .waqar)
    }

    /// Screen x of position `p` on a bar `w` wide: from the right in Arabic.
    private func xPosition(_ p: Double, _ w: CGFloat) -> CGFloat {
        let x = w * p
        return min(w - 4, max(4, waqarIsRTL ? w - x : x))
    }

    /// Sideways moves the bar; up and down is left to the page (D286).
    private func drag(width w: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { gesture in
                guard enabled, w > 0 else { return }
                if sideways == nil { sideways = abs(gesture.translation.width) > abs(gesture.translation.height) }
                guard sideways == true else { return }
                dragging = true
                move(to: gesture.location.x, w)
            }
            .onEnded { _ in finish() }
    }

    private func move(to place: CGFloat, _ w: CGFloat) {
        let x = min(w, max(0, place))
        let p = waqarIsRTL ? (w - x) / w : x / w
        var next = range.lowerBound + Int((p * Double(range.upperBound - range.lowerBound)).rounded())
        if abs(xPosition(fraction(standard), w) - xPosition(fraction(next), w)) <= 5 { next = standard }
        next = min(range.upperBound, max(range.lowerBound, next))
        guard next != value else { return }
        if next == standard || next == range.lowerBound || next == range.upperBound { WaqarWidgetsHaptics.tick() }
        onLive(next)
    }

    private func finish() {
        sideways = nil
        guard dragging else { return }
        dragging = false
        onEnd()
    }
}

// MARK: - Colours

/// Colour circles (SPEC §5.6), the «مثل التمييز» pill before them when given, and the last circle for a colour of
/// one's own (the system colour picker).
struct WaqarEditorSwatches: View {
    let colours: [String]
    /// The chosen "#RRGGBB" ("" = the pill).
    let selected: String
    var pill: String? = nil
    var enabled = true
    let identifier: String
    let onPick: (String) -> Void
    private typealias T = WaqarWidgetsPalette

    private var isCustom: Bool { !selected.isEmpty && !colours.contains(selected) }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let pill {
                Button { onPick("") } label: {
                    Text(pill).font(.system(size: WaqarLook.text(12.5, .widgets), weight: .semibold)).foregroundStyle(selected.isEmpty ? T.onForest : T.ink)
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 11)
                        .frame(height: 34)
                        .background(selected.isEmpty ? T.forest : T.track, in: Capsule())
                }
                .buttonStyle(WaqarPressStyle(scale: 0.9))
                .accessibilityAddTraits(selected.isEmpty ? .isSelected : [])
                .accessibilityIdentifier(identifier + ".same")
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 34, maximum: 34), spacing: 7)], alignment: .leading, spacing: 9) {
                ForEach(colours, id: \.self) { colour in
                    Button { onPick(colour) } label: { circle(waqarStyledHex(colour), selected: colour == selected) }
                        .buttonStyle(WaqarPressStyle(scale: 0.9))
                        .accessibilityLabel(colour)
                        .accessibilityAddTraits(colour == selected ? .isSelected : [])
                }
                custom
            }
            .padding(4)
        }
        .opacity(enabled ? 1 : 0.4)
        .disabled(!enabled)
    }

    private func circle(_ colour: Color, selected: Bool) -> some View {
        Circle().fill(colour)
            .overlay(Circle().strokeBorder(Color.black.opacity(0.12), lineWidth: 1))
            .frame(width: 34, height: 34)
            .overlay { if selected { Circle().stroke(Color.white, lineWidth: 2).padding(-2) } }
            .overlay { if selected { Circle().stroke(T.forest, lineWidth: 2).padding(-4) } }
    }

    private var custom: some View {
        let colour = Binding<Color>(get: { waqarStyledHex(isCustom ? selected : "#7FB8F0") },
                                    set: { if let hex = Self.hex($0) { onPick(hex) } })
        return ZStack {
            if isCustom {
                circle(waqarStyledHex(selected), selected: true)
            } else {
                Circle()
                    .fill(AngularGradient(colors: [Color(hex: 0xF25C5C), Color(hex: 0xF5C451), Color(hex: 0x8FD3A8),
                                                   Color(hex: 0x7FB8F0), Color(hex: 0xB9A4F0), Color(hex: 0xF25C5C)], center: .center))
                    .frame(width: 34, height: 34)
            }
            Text(isCustom ? "✎" : "+").font(.system(size: WaqarLook.text(15, .widgets), weight: .bold)).foregroundStyle(.white).allowsHitTesting(false)
            // The system picker, invisible over the circle so a tap opens it.
            ColorPicker(tr("لون من اختيارك"), selection: colour, supportsOpacity: false)
                .labelsHidden()
                .scaleEffect(1.4)
                .opacity(0.02)
        }
        .frame(width: 34, height: 34)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tr("لون من اختيارك"))
        .accessibilityAddTraits(isCustom ? .isSelected : [])
        .accessibilityIdentifier(identifier + ".custom")
    }

    static func hex(_ colour: Color) -> String? {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(colour).getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        func byte(_ v: CGFloat) -> Int { Int((min(1, max(0, v)) * 255).rounded()) }
        return String(format: "#%02lX%02lX%02lX", byte(r), byte(g), byte(b))
    }
}
