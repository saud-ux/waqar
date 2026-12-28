import SwiftUI
import AudioToolbox
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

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
        var title: String { self == .morning ? tr("أذكار الصباح") : tr("أذكار المساء") }
        var adhan: String { self == .morning ? tr("الفجر") : tr("العصر") }
        var end: String { self == .morning ? tr("الشروق") : tr("المغرب") }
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
                ReminderSheetHeader(title: moment.title, subtitle: tr("تذكير يومي بعد أذان {}", moment.adhan))
                VStack(spacing: 14) {
                    AdhkarSkyStrip(moment: moment, minutes: minutes, window: window, zone: zone)
                    bigNumber
                    BeadRuler(value: $minutes, centered: $centered, maximum: maximum, reduceMotion: reduceMotion)
                        .padding(.horizontal, -18)
                    ReminderQuickChoices(options: Self.quick.map { ReminderChoice(label: $0 == 0 ? tr("مع الأذان") : tr("{} د", $0), value: $0) },
                                         selected: minutes) { value in
                        withAnimation(reduceMotion ? nil : .snappy) { centered = value }
                    }
                }
                .opacity(isOn ? 1 : 0.35)
                .allowsHitTesting(isOn)
                ReminderSwitchRow(title: tr("يصلك التذكير"),
                                  detail: reminder.map {
                                      tr("{} الساعة {}", ReminderWords.day($0, zone: zone), WaqarDates.time($0, timeZone: zone))
                                  },
                                  isOn: isOn) { session.toggleNotice(moment.kind) }
                ReminderSaveButton(isOn: isOn, time: reminder.map { WaqarDates.time($0, timeZone: zone) },
                                   id: "notice.offset." + moment.id, action: save)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(WaqarPalette.cream)
        .foregroundStyle(WaqarPalette.ink)
        .environment(\.layoutDirection, .waqar)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            // D243: the control panel's default where the person never chose.
            minutes = session.reminderOptions.shown[keyPath: moment.key] ?? Self.fallback
            centered = minutes
        }
        .accessibilityIdentifier("notice.adhkarSheet." + moment.id)
    }

    // MARK: Parts

    private var bigNumber: some View {
        ReminderBigFigure(lead: minutes == 0 ? tr("التذكير") : tr("بعد أذان {} بـ", moment.adhan),
                          figure: minutes > 2 ? "\(minutes)" : nil,
                          unit: minutes == 0 ? tr("مع الأذان مباشرة") : ReminderWords.minutesUnit(minutes),
                          value: minutes, reduceMotion: reduceMotion)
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

    private func save() {
        var options = session.reminderOptions
        if options[keyPath: moment.key] != minutes {
            options[keyPath: moment.key] = minutes
            session.setReminderOptions(options)
        }
        dismiss()
    }
}

// MARK: - Sky strip

/// The adhan where reading begins (the right in Arabic), sunrise or maghrib across from it, a dashed line between them on the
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
            let startX = w * ReminderSky.side(0.91), endX = w * ReminderSky.side(0.09)
            let pinX = startX + (endX - startX) * fraction
            let railY = h - 39
            ZStack(alignment: .topLeading) {
                LinearGradient(stops: skyStops, startPoint: .top, endPoint: .bottom)
                if moment == .morning {
                    ReminderSky.stars().opacity(max(0, 1 - light * 1.6))
                } else {
                    ReminderSky.stars().opacity(max(0, (light - 0.55) * 2))
                    birds.offset(x: WaqarWords.isRightToLeft ? w * 0.28 - light * 40 : w * 0.72 - 90 + light * 40, y: 22).opacity(0.35 + light * 0.6)
                }
                ReminderSky.sun(warm: moment == .morning ? (0xFFD696, 0xF2B36E) : (0xFFC478, 0xEC8C50))
                    .position(x: endX, y: h + (moment == .morning ? 58 - light * 26 : 6 + light * 44) - 20)
                ReminderSky.land(w: w, h: h)
                ReminderSky.rail(from: endX, to: startX, litFrom: pinX, litTo: startX, y: railY)
                ReminderSky.ring.position(x: startX, y: railY)
                ReminderSky.ring.position(x: endX, y: railY)
                ReminderSky.endLabel(moment.adhan, clock(window?.start)).position(x: startX + ReminderSky.inward * 14, y: h - 15)
                ReminderSky.endLabel(moment.end, clock(window?.end)).position(x: endX - ReminderSky.inward * 16, y: h - 15)
                ReminderSky.pin(at: pinX, railY: railY, width: w,
                                time: clock(window.map { $0.start.addingTimeInterval(TimeInterval(minutes * 60)) }))
                if let left = leftText {
                    Text(left)
                        .font(.caption)
                        .foregroundStyle(ReminderSky.cream.opacity(0.85))
                        .frame(maxWidth: .infinity, alignment: WaqarWords.isRightToLeft ? .trailing : .leading)
                        .padding(.top, 10).padding(.horizontal, 14)
                }
            }
            .animation(.snappy(duration: 0.2), value: minutes)
        }
        .frame(height: 124)
        .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(24), style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func clock(_ date: Date?) -> String { date.map { WaqarDates.time($0, timeZone: zone) } ?? "—" }

    private var skyStops: [Gradient.Stop] {
        moment == .morning
            ? ReminderSky.stops([0x0F1A38, 0x36396A, 0x9A7896, 0xE6B097], [0x264A78, 0x6080AA, 0xDEA08C, 0xFAD6A8], light)
            : ReminderSky.stops([0x2E608C, 0x7098B2, 0xE2C086, 0xF8DEA4], [0x24264C, 0x764868, 0xD67458, 0xF2B06C], light)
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

    /// «قبل الشروق بساعة و8 دقائق» / «قبل المغرب بـ 49 دقيقة».
    private var leftText: String? {
        guard let window, window.end != nil else { return nil }
        let left = max(0, Int(span.rounded()) - minutes)
        return tr("قبل {} {}", moment.end, ReminderWords.by(left))
    }

    private var accessibilityText: String {
        guard let window else { return tr("اختر مدينتك لتظهر المواقيت") }
        var text = tr("أذان {} {}", moment.adhan, WaqarDates.time(window.start, timeZone: zone))
        if let end = window.end { text += tr("، ") + moment.end + " " + WaqarDates.time(end, timeZone: zone) }
        return text + (leftText.map { tr("، ") + $0 } ?? "")
    }
}
