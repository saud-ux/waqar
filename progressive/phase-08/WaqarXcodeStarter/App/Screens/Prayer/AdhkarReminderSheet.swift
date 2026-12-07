import SwiftUI
import AudioToolbox
import WaqarPrayerCore

/// D203 (owner, 2026-12-07): the «أذكار الصباح» and «أذكار المساء» settings sheet, design «المسطرة»
/// (prototypes: claude.ai/artifact/WUd2Xkpqkom12Wxf92poRZ and claude.ai/artifact/5fBMhxJfDtMkXdTqQaZpgY).
/// A sky strip from the adhan to sunrise (morning) or to maghrib (evening) with the reminder's place
/// on it; the minutes after the adhan, large; a ruler of prayer beads, one bead a minute and a bigger
/// gold bead every five, with a click and a light haptic for each minute; quick choices; the switch;
/// and «حفظ التذكير». The click is a system sound, so the silent switch mutes it; the haptic stays.
struct AdhkarReminderSheet: View {
    enum Moment {
        case morning, evening

        init?(_ kind: WaqarNoticeKind) {
            switch kind {
            case .morningAdhkar: self = .morning
            case .eveningAdhkar: self = .evening
            default: return nil
            }
        }

        var kind: WaqarNoticeKind { self == .morning ? .morningAdhkar : .eveningAdhkar }
        var title: String { self == .morning ? "أذكار الصباح" : "أذكار المساء" }
        var adhan: String { self == .morning ? "الفجر" : "العصر" }
        var end: String { self == .morning ? "الشروق" : "المغرب" }
        var key: WritableKeyPath<WaqarReminderOptions, Int?> {
            self == .morning ? \.morningAdhkarMinutesAfterFajr : \.eveningAdhkarMinutesAfterAsr
        }
        var id: String { self == .morning ? "morningAdhkar" : "eveningAdhkar" }
    }

    let moment: Moment
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var minutes = 15
    @State private var centered: Int?
    @State private var loaded = false

    /// The planner's default when nothing is chosen (D191).
    private static let fallback = 15
    private static let quick = [0, 10, 15, 20, 30]

    private var zone: TimeZone { session.currentTimeZone }
    private var maximum: Int { max(60, ((session.reminderOptions[keyPath: moment.key] ?? 0) + 4) / 5 * 5) }
    private var isOn: Bool { session.enabledNoticeKinds.contains(moment.kind) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                VStack(spacing: 14) {
                    AdhkarSkyStrip(moment: moment, minutes: minutes, window: window, zone: zone)
                    bigNumber
                    BeadRuler(minutes: $minutes, centered: $centered, maximum: maximum, reduceMotion: reduceMotion)
                        .padding(.horizontal, -18)
                    quickChoices
                }
                .opacity(isOn ? 1 : 0.35)
                .allowsHitTesting(isOn)
                switchRow
                saveButton
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(WaqarPalette.cream)
        .foregroundStyle(WaqarPalette.ink)
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            minutes = session.reminderOptions[keyPath: moment.key] ?? Self.fallback
            centered = minutes
        }
        .accessibilityIdentifier("notice.adhkarSheet." + moment.id)
    }

    // MARK: Parts

    private var header: some View {
        HStack(spacing: 10) {
            WaqarAppIconImage(size: 40)
            VStack(alignment: .leading, spacing: 1) {
                Text(moment.title).font(.title3.weight(.bold))
                Text("تذكير يومي بعد أذان " + moment.adhan).font(.footnote).foregroundStyle(WaqarPalette.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .frame(width: 36, height: 36)
                    .background(AdhkarSheetColors.chip, in: Circle())
            }
            .buttonStyle(.plain)
            .frame(width: 44, height: 44)
            .accessibilityLabel("إغلاق")
        }
    }

    private var bigNumber: some View {
        VStack(spacing: 0) {
            Text(minutes == 0 ? "التذكير" : "بعد أذان " + moment.adhan + " بـ")
                .font(.footnote).foregroundStyle(WaqarPalette.muted)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if minutes > 2 {
                    Text(minutes, format: .number)
                        .font(WaqarBrandFont.time(size: 56, relativeTo: .largeTitle, weight: .bold,
                                                  fallback: .system(size: 56, weight: .bold)))
                        .monospacedDigit()
                        .foregroundStyle(AdhkarSheetColors.accent)
                        .contentTransition(reduceMotion ? .identity : .numericText(value: Double(minutes)))
                        .environment(\.locale, Locale(identifier: "en"))
                }
                Text(unit).font(.headline)
            }
            .frame(minHeight: 64)
            .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: minutes)
        }
        .accessibilityHidden(true)
    }

    private var unit: String {
        switch minutes {
        case 0: return "مع الأذان مباشرة"
        case 1: return "دقيقة واحدة"
        case 2: return "دقيقتين"
        case 3...10: return "دقائق"
        default: return "دقيقة"
        }
    }

    private var quickChoices: some View {
        HStack(spacing: 5) {
            ForEach(Self.quick, id: \.self) { value in
                let chosen = value == minutes
                Button {
                    withAnimation(reduceMotion ? nil : .snappy) { centered = value }
                } label: {
                    Group {
                        if value == 0 { Text("مع الأذان") } else { Text("\(value) د") }
                    }
                    .font(.subheadline.weight(chosen ? .semibold : .regular))
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .foregroundStyle(chosen ? AdhkarSheetColors.onAccent : WaqarPalette.ink)
                    .background(chosen ? AdhkarSheetColors.accent : WaqarPalette.cream, in: Capsule())
                    .overlay(Capsule().strokeBorder(chosen ? Color.clear : AdhkarSheetColors.line))
                }
                .buttonStyle(.plain)
                .fixedSize(horizontal: value == 0, vertical: false)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }

    private var switchRow: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("يجيك التذكير").font(.body)
                if let reminder {
                    Text(dayWord(reminder) + " الساعة " + WaqarDates.time(reminder, timeZone: zone))
                        .font(.footnote).foregroundStyle(WaqarPalette.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle("التنبيه", isOn: Binding(get: { isOn }, set: { _ in session.toggleNotice(moment.kind) }))
                .labelsHidden()
                .tint(AdhkarSheetColors.accent)
                .accessibilityIdentifier("notice.sheet.toggle")
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(minHeight: 56)
        .background(WaqarPalette.ivory, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var saveButton: some View {
        Button(action: save) {
            HStack(spacing: 6) {
                Text(isOn ? "حفظ التذكير" : "حفظ").fontWeight(.semibold)
                if isOn, let reminder {
                    Text("· " + WaqarDates.time(reminder, timeZone: zone)).fontWeight(.medium).opacity(0.85)
                }
            }
            .font(.body)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(AdhkarSheetColors.onAccent)
            .background(AdhkarSheetColors.accent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("notice.offset." + moment.id)
    }

    // MARK: Times

    /// The next day whose reminder is still ahead: its adhan and the end of the window (sunrise or
    /// maghrib), from the same computed days the notifications are planned from.
    private var window: (start: Date, end: Date?)? {
        let now = Date()
        for day in session.days {
            guard let start = day.times[moment == .morning ? .fajr : .asr] else { continue }
            if start.addingTimeInterval(TimeInterval(minutes * 60)) > now {
                return (start, moment == .morning ? day.sunrise : day.times[.maghrib])
            }
        }
        return nil
    }

    private var reminder: Date? { window.map { $0.start.addingTimeInterval(TimeInterval(minutes * 60)) } }

    private func dayWord(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        if calendar.isDateInToday(date) { return "اليوم" }
        if calendar.isDateInTomorrow(date) { return "غدًا" }
        return ""
    }

    private func save() {
        var options = session.reminderOptions
        if options[keyPath: moment.key] != minutes {
            options[keyPath: moment.key] = minutes
            session.setReminderOptions(options)
        }
        dismiss()
    }
}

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

// MARK: - Bead ruler

/// One bead a minute on a thread, scrolled under a ring in the middle. Each minute that reaches
/// the ring gives a selection haptic and a bead click; every fifth, a heavier one.
private struct BeadRuler: View {
    @Binding var minutes: Int
    @Binding var centered: Int?
    let maximum: Int
    let reduceMotion: Bool

    private static let spacing: CGFloat = 16

    var body: some View {
        GeometryReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(0...maximum), id: \.self) { value in
                        bead(value)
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
        .onChange(of: centered) { _, value in
            guard let value, value != minutes else { return }
            minutes = value
            BeadClick.play(major: value % 5 == 0)
        }
        .sensoryFeedback(trigger: minutes) { _, value in
            value % 5 == 0 ? .impact(weight: .medium, intensity: 0.8) : .selection
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("الدقائق بعد الأذان")
        .accessibilityValue("\(minutes) دقيقة")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: centered = min(maximum, minutes + 1)
            case .decrement: centered = max(0, minutes - 1)
            @unknown default: break
            }
        }
    }

    private func bead(_ value: Int) -> some View {
        let major = value % 5 == 0
        let on = value == minutes
        return ZStack(alignment: .top) {
            Rectangle().fill(AdhkarSheetColors.line).frame(height: 2).padding(.top, 24)
            Circle()
                .fill(on ? AdhkarSheetColors.accent : (major ? AdhkarSheetColors.gold : AdhkarSheetColors.bead))
                .frame(width: major ? 16 : 10, height: major ? 16 : 10)
                .scaleEffect(on ? (major ? 1.3 : 1.55) : 1)
                .padding(.top, major ? 17 : 20)
                .animation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.6), value: on)
            if major {
                Text("\(value)")
                    .font(WaqarBrandFont.time(size: 12, relativeTo: .caption, weight: on ? .bold : .medium,
                                              fallback: .caption))
                    .foregroundStyle(on ? AdhkarSheetColors.accent : WaqarPalette.muted)
                    .fixedSize()
                    .padding(.top, 44)
            }
        }
        .frame(width: Self.spacing, height: 78)
        .id(value)
    }
}

/// The bead click as a system sound: it follows the silent switch and mixes with other audio.
private enum BeadClick {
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

// MARK: - Sky strip

/// The adhan on the right, sunrise or maghrib on the left, a dashed line between them on the
/// horizon and the reminder's pin on it. The sky follows the reminder's place: the morning's
/// night lightens toward dawn and its stars fade; the evening's afternoon warms toward sunset,
/// the sun sinks and birds fly home.
private struct AdhkarSkyStrip: View {
    let moment: AdhkarReminderSheet.Moment
    let minutes: Int
    let window: (start: Date, end: Date?)?
    let zone: TimeZone

    private var span: Double {
        guard let window, let end = window.end else { return 90 }
        return max(30, end.timeIntervalSince(window.start) / 60)
    }
    /// 0 at the adhan, 1 at the end of the window.
    private var fraction: Double { min(1, Double(minutes) / span) }
    private var light: Double { min(1, (Double(minutes) + (moment == .morning ? 15 : 25)) / span) }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let startX = w * 0.91, endX = w * 0.09
            let pinX = startX + (endX - startX) * fraction
            let railY = h - 39
            ZStack(alignment: .topLeading) {
                LinearGradient(stops: skyStops, startPoint: .top, endPoint: .bottom)
                if moment == .morning {
                    stars.opacity(max(0, 1 - light * 1.6))
                } else {
                    stars.opacity(max(0, (light - 0.55) * 2))
                    birds.offset(x: w * 0.28 - light * 40, y: 22).opacity(0.35 + light * 0.6)
                }
                sun.position(x: endX, y: h + (moment == .morning ? 58 - light * 26 : 6 + light * 44) - 20)
                land(w: w, h: h)
                // The rail: dashed ahead, lit behind the pin.
                Path { p in p.move(to: CGPoint(x: endX, y: railY)); p.addLine(to: CGPoint(x: startX, y: railY)) }
                    .stroke(Color(hex: 0xFFF9EC).opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                Path { p in p.move(to: CGPoint(x: pinX, y: railY)); p.addLine(to: CGPoint(x: startX, y: railY)) }
                    .stroke(Color(hex: 0xFFF1CF), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .shadow(color: Color(hex: 0xFFF1CF).opacity(0.7), radius: 4)
                ring.position(x: startX, y: railY)
                ring.position(x: endX, y: railY)
                endLabel(moment.adhan, window?.start).position(x: startX - 14, y: h - 15)
                endLabel(moment.end, window?.end).position(x: endX + 16, y: h - 15)
                pin(at: pinX, railY: railY, width: w)
                if let left = leftText {
                    Text(left)
                        .font(.caption)
                        .foregroundStyle(Color(hex: 0xFFF9EC).opacity(0.85))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.top, 10).padding(.trailing, 14)
                }
            }
            .animation(.snappy(duration: 0.2), value: minutes)
        }
        .frame(height: 124)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var skyStops: [Gradient.Stop] {
        let from: [UInt32], to: [UInt32]
        if moment == .morning {
            from = [0x0F1A38, 0x36396A, 0x9A7896, 0xE6B097]; to = [0x264A78, 0x6080AA, 0xDEA08C, 0xFAD6A8]
        } else {
            from = [0x2E608C, 0x7098B2, 0xE2C086, 0xF8DEA4]; to = [0x24264C, 0x764868, 0xD67458, 0xF2B06C]
        }
        return zip([0, 0.4, 0.74, 1], zip(from, to)).map { location, pair in
            .init(color: mix(pair.0, pair.1, light), location: location)
        }
    }

    private func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
        func part(_ v: UInt32, _ shift: UInt32) -> Double { Double((v >> shift) & 0xFF) / 255 }
        return Color(red: part(a, 16) + (part(b, 16) - part(a, 16)) * t,
                     green: part(a, 8) + (part(b, 8) - part(a, 8)) * t,
                     blue: part(a, 0) + (part(b, 0) - part(a, 0)) * t)
    }

    private var stars: some View {
        Canvas { context, size in
            for i in 0..<22 {
                let x = Double((i * 37 + 11) % 100) / 100 * size.width
                let y = Double((i * 53 + 7) % 70) / 100 * (size.height - 40)
                let alpha = 0.35 + Double((i * 29) % 60) / 100
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)),
                             with: .color(Color(hex: 0xFFF9EC).opacity(alpha)))
            }
        }
    }

    private var birds: some View {
        Canvas { context, _ in
            for (x, y, s) in [(4.0, 14.0, 5.0), (34.0, 6.0, 4.0), (58.0, 18.0, 3.5)] {
                var p = Path()
                p.move(to: CGPoint(x: x, y: y))
                p.addQuadCurve(to: CGPoint(x: x + s * 2, y: y), control: CGPoint(x: x + s, y: y - s * 1.2))
                p.addQuadCurve(to: CGPoint(x: x + s * 4, y: y), control: CGPoint(x: x + s * 3, y: y - s * 1.2))
                context.stroke(p, with: .color(Color(hex: 0xFFF6E6)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
        }
        .frame(width: 90, height: 30)
    }

    private var sun: some View {
        let warm = moment == .morning ? (0xFFD696, 0xF2B36E) : (0xFFC478, 0xEC8C50)
        return Circle()
            .fill(RadialGradient(stops: [
                .init(color: Color(hex: 0xFFF0C8), location: 0.11),
                .init(color: Color(hex: UInt32(warm.0)).opacity(0.85), location: 0.22),
                .init(color: Color(hex: UInt32(warm.1)).opacity(0.42), location: 0.42),
                .init(color: Color(hex: UInt32(warm.1)).opacity(0), location: 0.68)],
                                 center: .center, startRadius: 0, endRadius: 60))
            .frame(width: 120, height: 120)
    }

    private func land(w: CGFloat, h: CGFloat) -> some View {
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

    private var ring: some View {
        Circle().strokeBorder(Color(hex: 0xFFF9EC), lineWidth: 2).frame(width: 10, height: 10)
    }

    private func endLabel(_ name: String, _ time: Date?) -> some View {
        HStack(spacing: 5) {
            Text(time.map { WaqarDates.time($0, timeZone: zone) } ?? "—").fontWeight(.medium)
                .foregroundStyle(Color(hex: 0xFFF9EC))
            Text(name).foregroundStyle(Color(hex: 0xFFF9EC).opacity(0.85))
        }
        .font(.caption)
        .fixedSize()
    }

    private func pin(at x: CGFloat, railY: CGFloat, width: CGFloat) -> some View {
        let reminder = window.map { $0.start.addingTimeInterval(TimeInterval(minutes * 60)) }
        // Near either end the label leans inward so it stays inside the strip.
        let lean: CGFloat = x > width * 0.8 ? -0.35 : (x < width * 0.2 ? 0.35 : 0)
        return ZStack {
            Rectangle().fill(AdhkarSheetColors.pin).frame(width: 2, height: 22).position(x: x, y: railY - 17)
            Circle().fill(AdhkarSheetColors.pin).frame(width: 12, height: 12)
                .background(Circle().fill(Color(hex: 0xFFF9EC).opacity(0.25)).frame(width: 20, height: 20))
                .position(x: x, y: railY)
            HStack(spacing: 5) {
                Text(reminder.map { WaqarDates.time($0, timeZone: zone) } ?? "—").fontWeight(.bold)
                Image(systemName: "bell").font(.system(size: 10, weight: .semibold))
            }
            .font(.footnote)
            .padding(.horizontal, 10).padding(.vertical, 3)
            .foregroundStyle(AdhkarSheetColors.onPin)
            .background(AdhkarSheetColors.pin, in: Capsule())
            .shadow(color: .black.opacity(0.3), radius: 5, y: 3)
            .fixedSize()
            .position(x: x + lean * 80, y: railY - 42)
        }
    }

    /// «قبل الشروق بساعة و8 دقائق» / «قبل المغرب بـ 49 دقيقة».
    private var leftText: String? {
        guard let window, window.end != nil else { return nil }
        let left = max(0, Int(span.rounded()) - minutes)
        let hours = left / 60, rest = left % 60
        let restText: String = {
            switch rest {
            case 0: return ""
            case 1: return "دقيقة"
            case 2: return "دقيقتين"
            case 3...10: return "\(rest) دقائق"
            default: return "\(rest) دقيقة"
            }
        }()
        let hourText = hours == 1 ? "ساعة" : hours == 2 ? "ساعتين" : "\(hours) ساعات"
        if hours > 0 { return "قبل " + moment.end + " ب" + hourText + (restText.isEmpty ? "" : " و" + restText) }
        return "قبل " + moment.end + " بـ " + restText
    }

    private var accessibilityText: String {
        guard let window else { return "اختر مدينتك عشان تظهر المواقيت" }
        var text = "أذان " + moment.adhan + " " + WaqarDates.time(window.start, timeZone: zone)
        if let end = window.end { text += "، " + moment.end + " " + WaqarDates.time(end, timeZone: zone) }
        return text + (leftText.map { "، " + $0 } ?? "")
    }
}
