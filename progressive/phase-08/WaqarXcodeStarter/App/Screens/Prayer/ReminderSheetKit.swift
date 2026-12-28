import SwiftUI
import AudioToolbox
import WaqarPresentationCore
import WaqarWords

/// D203/D204: the parts the «المسطرة» reminder sheets share: the header, the quick choices, the
/// switch row, the save button, the bead ruler with its click, the words for durations and the
/// pieces of the sky strip.

// MARK: - Colours

/// The prototype's tokens; `Color(light:dark:)` gives «زيتوني» its olive values (D129).
enum AdhkarSheetColors {
    static let accent = Color(light: 0x254D32, dark: 0xD9B56E)
    static let onAccent = Color(light: 0xFFF9EE, dark: 0x1A1407)
    static let chip = Color(light: 0xEFE8DB, dark: 0x24211D)
    static let line = Color(light: 0xE7DFD1, dark: 0x2B2722)
    static let bead = Color(light: 0xD4C9B6, dark: 0x494237)
    static let gold = Color(light: 0xB5873F, dark: 0xD9B56E)
    static let ground = Color(light: 0x1F4A30, dark: 0x1E1B17)
    static let groundDeep = Color(light: 0x183F29, dark: 0x121110)
    static let pin = Color(light: 0xFFF9EC, dark: 0xD9B56E)
    static let onPin = Color(light: 0x183F29, dark: 0x1A1407)
}

// MARK: - Chrome

struct ReminderSheetHeader: View {
    let title: String
    let subtitle: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(spacing: 10) {
            WaqarAppIconImage(size: 40)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.title3.weight(.bold))
                Text(subtitle).font(.footnote).foregroundStyle(WaqarPalette.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: WaqarLook.text(14, .settings), weight: .bold))
                    .frame(width: 36, height: 36)
                    .background(AdhkarSheetColors.chip, in: Circle())
            }
            .buttonStyle(.plain)
            .frame(width: 44, height: 44)
            .accessibilityLabel(tr("إغلاق"))
        }
    }
}

struct ReminderChoice: Hashable {
    let label: String
    let value: Int
}

/// Quick choices as capsules; the chosen one is filled.
struct ReminderQuickChoices: View {
    let options: [ReminderChoice]
    let selected: Int
    let pick: (Int) -> Void

    var body: some View {
        HStack(spacing: 5) {
            ForEach(options, id: \.value) { option in
                let chosen = option.value == selected
                Button { pick(option.value) } label: {
                    Text(option.label)
                        .font(.subheadline.weight(chosen ? .semibold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .foregroundStyle(chosen ? AdhkarSheetColors.onAccent : WaqarPalette.ink)
                        .background(chosen ? AdhkarSheetColors.accent : WaqarPalette.cream, in: Capsule())
                        .overlay(Capsule().strokeBorder(chosen ? Color.clear : AdhkarSheetColors.line))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }
}

/// «يصلك التذكير» with when it comes, and the notice's switch (applied at once).
struct ReminderSwitchRow: View {
    let title: String
    let detail: String?
    let isOn: Bool
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body)
                if let detail {
                    Text(detail).font(.footnote).foregroundStyle(WaqarPalette.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle(tr("التنبيه"), isOn: Binding(get: { isOn }, set: { _ in toggle() }))
                .labelsHidden()
                .tint(AdhkarSheetColors.accent)
                .accessibilityIdentifier("notice.sheet.toggle")
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(minHeight: 56)
        .background(WaqarPalette.ivory, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
    }
}

struct ReminderSaveButton: View {
    let isOn: Bool
    let time: String?
    let id: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(isOn ? tr("حفظ التذكير") : tr("حفظ")).fontWeight(.semibold)
                if isOn, let time {
                    Text("· " + time).fontWeight(.medium).opacity(0.85)
                }
            }
            .font(.body)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(AdhkarSheetColors.onAccent)
            .background(AdhkarSheetColors.accent, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// The large figure under the strip, with a small line above it and its unit beside it.
struct ReminderBigFigure: View {
    let lead: String
    let figure: String?
    let unit: String
    let value: Int
    let reduceMotion: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text(lead).font(.footnote).foregroundStyle(WaqarPalette.muted)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let figure {
                    Text(figure)
                        .font(WaqarBrandFont.time(size: 56, relativeTo: .largeTitle, weight: .bold,
                                                  fallback: .system(size: WaqarLook.text(56, .settings), weight: .bold)))
                        .monospacedDigit()
                        .foregroundStyle(AdhkarSheetColors.accent)
                        .contentTransition(reduceMotion ? .identity : .numericText(value: Double(value)))
                        .environment(\.locale, Locale(identifier: "en"))
                }
                Text(unit).font(.headline)
            }
            .frame(minHeight: 64)
            .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: value)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Words

enum ReminderWords {
    /// «دقيقة واحدة»، «دقيقتين»، «5 دقائق»، «15 دقيقة».
    static func minutesUnit(_ value: Int) -> String {
        guard WaqarWords.isArabic else { return value == 0 ? "" : WaqarArabic.unit(value, singular: "دقيقة", plural: "دقائق") }
        switch value {
        case 0: return ""
        case 1: return "دقيقة واحدة"
        case 2: return "دقيقتين"
        case 3...10: return "دقائق"
        default: return "دقيقة"
        }
    }

    /// A span after «قبل … / بعد …»: «بساعة و8 دقائق»، «بساعتين»، «بـ 3 ساعات و58 دقيقة»، «بـ 49 دقيقة».
    static func by(_ minutes: Int) -> String {
        let hours = minutes / 60, rest = minutes % 60
        let restText = WaqarArabic.count(rest, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق", one: "دقيقة")
        guard WaqarWords.isArabic else {
            guard hours > 0 else { return restText }
            let hourText = WaqarArabic.count(hours, singular: "ساعة", dual: "ساعتين", plural: "ساعات")
            return rest == 0 ? hourText : hourText + tr(" و") + restText
        }
        guard hours > 0 else { return rest == 0 ? "بـ " : "بـ " + restText }
        let hourText: String
        switch hours {
        case 1: hourText = "بساعة"
        case 2: hourText = "بساعتين"
        case 3...10: hourText = "بـ \(hours) ساعات"
        default: hourText = "بـ \(hours) ساعة"
        }
        return rest == 0 ? hourText : hourText + " و" + restText
    }

    /// «اليوم» / «غدًا»; `tonight` says «الليلة» for a time after midnight that belongs to this night.
    static func day(_ date: Date, zone: TimeZone, tonight: Bool = false) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        if tonight, date.timeIntervalSinceNow < 18 * 3600 { return tr("الليلة") }
        if calendar.isDateInToday(date) { return tr("اليوم") }
        if calendar.isDateInTomorrow(date) { return tr("غدًا") }
        return ""
    }
}

// MARK: - Bead ruler

/// One bead a step on a thread, scrolled under a ring in the middle. Each bead that reaches the
/// ring gives a selection haptic and a bead click; a major bead (gold), a heavier one.
struct BeadRuler: View {
    @Binding var value: Int
    @Binding var centered: Int?
    let maximum: Int
    var step: Int = 1
    var majorEvery: Int = 5
    /// The text under a bead, if any; by default each major bead shows its value.
    var label: ((Int) -> String?)? = nil
    var accessibilityName: String = tr("الدقائق بعد الأذان")
    var accessibilityText: ((Int) -> String)? = nil
    let reduceMotion: Bool

    private static let spacing: CGFloat = 16

    private func isMajor(_ v: Int) -> Bool { v % majorEvery == 0 }

    var body: some View {
        GeometryReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(stride(from: 0, through: maximum, by: step)), id: \.self) { v in
                        bead(v)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, (proxy.size.width - Self.spacing) / 2, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $centered, anchor: .center)
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2),
                                         .init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                 startPoint: .leading, endPoint: .trailing))
            .overlay(alignment: .top) {
                Circle()
                    .strokeBorder(AdhkarSheetColors.accent.opacity(0.4), lineWidth: 2)
                    .frame(width: 38, height: 38)
                    .padding(.top, 6)
                    .allowsHitTesting(false)
            }
        }
        .frame(height: 78)
        .onChange(of: centered) { _, new in
            guard let new, new != value else { return }
            value = new
            BeadClick.play(major: isMajor(new))
        }
        .sensoryFeedback(trigger: value) { _, new in
            new % majorEvery == 0 ? .impact(weight: .medium, intensity: 0.8) : .selection
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(accessibilityText?(value) ?? WaqarArabic.count(value, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: centered = min(maximum, value + step)
            case .decrement: centered = max(0, value - step)
            @unknown default: break
            }
        }
    }

    private func bead(_ v: Int) -> some View {
        let major = isMajor(v)
        let on = v == value
        let text = label.map { $0(v) } ?? (major ? "\(v)" : nil)
        return ZStack(alignment: .top) {
            Rectangle().fill(AdhkarSheetColors.line).frame(height: 2).padding(.top, 24)
            Circle()
                .fill(on ? AdhkarSheetColors.accent : (major ? AdhkarSheetColors.gold : AdhkarSheetColors.bead))
                .frame(width: major ? 16 : 10, height: major ? 16 : 10)
                .scaleEffect(on ? (major ? 1.3 : 1.55) : 1)
                .padding(.top, major ? 17 : 20)
                .animation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.6), value: on)
            if let text {
                Text(text)
                    .font(WaqarBrandFont.time(size: major ? 12 : 11, relativeTo: .caption,
                                              weight: on || major ? .bold : .medium, fallback: .caption))
                    .foregroundStyle(on ? AdhkarSheetColors.accent : WaqarPalette.muted.opacity(major ? 1 : 0.75))
                    .environment(\.layoutDirection, .waqar)
                    .fixedSize()
                    .padding(.top, 44)
            }
        }
        .frame(width: Self.spacing, height: 78)
        .id(v)
    }
}

/// The bead click as a system sound: it follows the silent switch and mixes with other audio.
enum BeadClick {
    private static let minor = load("waqar_bead_tick")
    private static let major = load("waqar_bead_tick_major")

    static func play(major isMajor: Bool) {
        guard let id = isMajor ? major : minor else { return }
        AudioServicesPlaySystemSound(id)
    }

    private static func load(_ name: String) -> SystemSoundID? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { return nil }
        var id: SystemSoundID = 0
        return AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError ? id : nil
    }
}

// MARK: - Sky pieces

/// Pieces every sky strip draws the same way. The strips lay out left to right.
enum ReminderSky {
    static let cream = Color(hex: 0xFFF9EC)

    /// A place along a strip, as a part of its width from the left, written for Arabic where time runs
    /// from the right.
    static func side(_ arabic: Double) -> CGFloat { CGFloat(WaqarWords.isRightToLeft ? arabic : 1 - arabic) }
    /// Towards the middle from the side where time begins.
    static var inward: CGFloat { WaqarWords.isRightToLeft ? -1 : 1 }

    static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
        func part(_ v: UInt32, _ shift: UInt32) -> Double { Double((v >> shift) & 0xFF) / 255 }
        let t = min(1, max(0, t))
        return Color(red: part(a, 16) + (part(b, 16) - part(a, 16)) * t,
                     green: part(a, 8) + (part(b, 8) - part(a, 8)) * t,
                     blue: part(a, 0) + (part(b, 0) - part(a, 0)) * t)
    }

    /// A four-stop sky between two palettes (top to horizon).
    static func stops(_ from: [UInt32], _ to: [UInt32], _ t: Double) -> [Gradient.Stop] {
        zip([0, 0.4, 0.74, 1], zip(from, to)).map { location, pair in
            .init(color: mix(pair.0, pair.1, t), location: location)
        }
    }

    static func stars(count: Int = 22) -> some View {
        Canvas { context, size in
            for i in 0..<count {
                let x = Double((i * 37 + 11) % 100) / 100 * size.width
                let y = Double((i * 53 + 7) % 70) / 100 * (size.height - 40)
                let alpha = 0.35 + Double((i * 29) % 60) / 100
                let side: Double = i % 7 == 0 ? 3 : 2
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: side, height: side)),
                             with: .color(cream.opacity(alpha)))
            }
        }
    }

    static func sun(warm: (UInt32, UInt32) = (0xFFD696, 0xF2B36E)) -> some View {
        Circle()
            .fill(RadialGradient(stops: [
                .init(color: Color(hex: 0xFFF0C8), location: 0.11),
                .init(color: Color(hex: warm.0).opacity(0.85), location: 0.22),
                .init(color: Color(hex: warm.1).opacity(0.42), location: 0.42),
                .init(color: Color(hex: warm.1).opacity(0), location: 0.68)],
                                 center: .center, startRadius: 0, endRadius: 60))
            .frame(width: 120, height: 120)
    }

    /// A crescent: a lit disc with a sky-coloured bite.
    static func moon(size: CGFloat = 22) -> some View {
        Circle()
            .fill(Color(hex: 0xF3EAD6))
            .overlay(Circle().fill(.black).offset(x: -size * 0.32, y: -size * 0.14).blendMode(.destinationOut))
            .compositingGroup()
            .frame(width: size, height: size)
            .shadow(color: Color(hex: 0xF3EAD6).opacity(0.5), radius: 8)
    }

    static func land(w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            Path { p in
                let top = h - 46
                p.move(to: CGPoint(x: 0, y: top + 14))
                p.addCurve(to: CGPoint(x: w * 0.31, y: top + 13), control1: CGPoint(x: w * 0.11, y: top + 8),
                           control2: CGPoint(x: w * 0.2, y: top + 18))
                p.addCurve(to: CGPoint(x: w * 0.65, y: top + 12), control1: CGPoint(x: w * 0.42, y: top + 8),
                           control2: CGPoint(x: w * 0.54, y: top + 6))
                p.addCurve(to: CGPoint(x: w, y: top + 10), control1: CGPoint(x: w * 0.76, y: top + 18),
                           control2: CGPoint(x: w * 0.88, y: top + 16))
                p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.closeSubpath()
            }
            .fill(AdhkarSheetColors.ground.opacity(0.92))
            Path { p in
                let top = h - 46
                p.move(to: CGPoint(x: 0, y: top + 26))
                p.addCurve(to: CGPoint(x: w * 0.51, y: top + 24), control1: CGPoint(x: w * 0.17, y: top + 20),
                           control2: CGPoint(x: w * 0.34, y: top + 30))
                p.addCurve(to: CGPoint(x: w, y: top + 26), control1: CGPoint(x: w * 0.68, y: top + 18),
                           control2: CGPoint(x: w * 0.82, y: top + 20))
                p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.closeSubpath()
            }
            .fill(AdhkarSheetColors.groundDeep)
        }
    }

    /// The rail: dashed from `from` to `to`, lit from `litFrom` to `litTo`.
    static func rail(from: CGFloat, to: CGFloat, litFrom: CGFloat, litTo: CGFloat, y: CGFloat) -> some View {
        ZStack {
            Path { p in p.move(to: CGPoint(x: from, y: y)); p.addLine(to: CGPoint(x: to, y: y)) }
                .stroke(cream.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
            Path { p in p.move(to: CGPoint(x: litFrom, y: y)); p.addLine(to: CGPoint(x: litTo, y: y)) }
                .stroke(Color(hex: 0xFFF1CF), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .shadow(color: Color(hex: 0xFFF1CF).opacity(0.7), radius: 4)
        }
    }

    static var ring: some View {
        Circle().strokeBorder(cream, lineWidth: 2).frame(width: 10, height: 10)
    }

    static func endLabel(_ name: String, _ time: String) -> some View {
        HStack(spacing: 5) {
            Text(time).fontWeight(.medium).foregroundStyle(cream)
            Text(name).foregroundStyle(cream.opacity(0.85))
        }
        // The name is read first: on the right of its time in Arabic, on the left in English.
        .environment(\.layoutDirection, WaqarWords.isRightToLeft ? .leftToRight : .rightToLeft)
        .font(.caption)
        .fixedSize()
    }

    /// The reminder's chip with its bell.
    static func chip(_ time: String) -> some View {
        HStack(spacing: 5) {
            Text(time).fontWeight(.bold)
            Image(systemName: "bell").font(.system(size: WaqarLook.text(10, .settings), weight: .semibold))
        }
        .font(.footnote)
        .padding(.horizontal, 10).padding(.vertical, 3)
        .foregroundStyle(AdhkarSheetColors.onPin)
        .background(AdhkarSheetColors.pin, in: Capsule())
        .shadow(color: .black.opacity(0.3), radius: 5, y: 3)
        .fixedSize()
    }

    /// The pin on the rail: a stem, a dot and the chip above.
    static func pin(at x: CGFloat, railY: CGFloat, width: CGFloat, time: String) -> some View {
        // Near either end the chip leans inward so it stays inside the strip.
        let lean: CGFloat = x > width * 0.8 ? -0.35 : (x < width * 0.2 ? 0.35 : 0)
        return ZStack {
            Rectangle().fill(AdhkarSheetColors.pin).frame(width: 2, height: 22).position(x: x, y: railY - 17)
            Circle().fill(AdhkarSheetColors.pin).frame(width: 12, height: 12)
                .background(Circle().fill(cream.opacity(0.25)).frame(width: 20, height: 20))
                .position(x: x, y: railY)
            chip(time).position(x: x + lean * 80, y: railY - 42)
        }
    }
}
