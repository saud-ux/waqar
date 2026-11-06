import SwiftUI
import AppIntents
import WidgetKit
import WaqarPresentationCore

/// New, SEPARATE 17th widget. Does not alter the owner's sixteen existing widget designs.
/// The light / dark architecture, headings, sage confirmation pill and check/cross state
/// follow docs/design-proposals/2026-11-06-approved-prayer-widget/references/.
struct WaqarApprovedPrayerWidgetView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    private var dark: Bool { scheme == .dark }
    private var ink: Color { dark ? Color(red: 0.97, green: 0.965, blue: 0.937) :
                                   Color(red: 0.16, green: 0.286, blue: 0.212) }
    private var muted: Color { dark ? Color(red: 0.83, green: 0.89, blue: 0.82) :
                                     Color(red: 0.36, green: 0.46, blue: 0.37) }
    private var pill: Color { dark ? Color(red: 0.27, green: 0.42, blue: 0.31) :
                                    Color(red: 0.90, green: 0.92, blue: 0.87) }
    private var compact: Bool { family == .systemSmall }

    private var state: WaqarApprovedPrayerState {
        WaqarApprovedPrayerPolicy.state(in: facts.snapshot, at: facts.entry.date)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            switch state {
            case .unavailable:
                VStack(alignment: .leading, spacing: 10) {
                    Label("الصلاة القادمة", systemImage: "bell")
                        .font(.caption.weight(.bold))
                    Text("افتح وقار لتحديث المواقيت")
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            case .upcoming(let next):
                upcoming(next)
            case .entered(let current, let next):
                entered(current, next: next)
            case .confirmed(let current, let next):
                confirmed(current, next: next)
            }
        }
        .foregroundStyle(ink)
        .padding(compact ? 11 : 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityIdentifier("widget.approvedPrayer")
    }

    private func upcoming(_ next: WaqarPrayerWidgetTime) -> some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 10) {
            title("الصلاة القادمة")
            HStack(spacing: 10) {
                if !compact {
                    ornament
                        .frame(width: 62, height: 62)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(next.name)
                        .font(.system(size: compact ? 24 : 30, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let time = facts.clock(next.time) {
                        Text(time)
                            .font(.system(size: compact ? 12 : 17, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                Spacer(minLength: 0)
            }
            Text("متبقي على الأذان")
                .font(.system(size: compact ? 10 : 12))
                .foregroundStyle(muted)
            Countdown(to: next.time, font: .system(size: compact ? 15 : 21, weight: .bold))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, compact ? 5 : 7)
                .background(pill, in: Capsule())
                .accessibilityIdentifier("widget.approvedPrayer.countdown")
            if let city = facts.city, !compact {
                Text(city).font(.caption2).foregroundStyle(muted).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private func entered(_ prayer: WaqarPrayerWidgetTime,
                         next: WaqarPrayerWidgetTime?) -> some View {
        VStack(alignment: .leading, spacing: compact ? 7 : 12) {
            title("دخل وقت الصلاة")
            Text(prayer.name)
                .font(.system(size: compact ? 26 : 31, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            // System-relative dates update while the widget is onscreen, without
            // exhausting WidgetKit's refresh budget every minute.
            HStack(spacing: 4) {
                Text("منذ الأذان")
                Text(prayer.time, style: .relative)
            }
            .font(.system(size: compact ? 11 : 13))
            .foregroundStyle(muted)

            if let day = facts.today?.localDay {
                if facts.entry.isSample {
                    confirmationLabel
                } else {
                    Button(intent: WaqarConfirmPrayerIntent(prayerName: prayer.name, localDay: day)) {
                        confirmationLabel
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("widget.approvedPrayer.confirm")
                    .accessibilityHint("يسجل أنك أديت الصلاة، دون فتح التطبيق")
                }
            }
            if let next {
                Text("التالية: \(next.name) \(facts.clock(next.time) ?? "")")
                    .font(.system(size: compact ? 10 : 12))
                    .foregroundStyle(muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
    }

    private var confirmationLabel: some View {
        HStack(spacing: 7) {
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(Color(red: 0.72, green: 0.42, blue: 0.39))
            Text("صليتها؟").font(.system(size: 15, weight: .bold))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, compact ? 10 : 16)
        .frame(maxWidth: .infinity, minHeight: 43)
        .background(pill, in: Capsule())
        .contentShape(Capsule())
    }

    private func confirmed(_ current: WaqarPrayerWidgetTime,
                           next: WaqarPrayerWidgetTime?) -> some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            title("الصلاة القادمة")
            Label("تم تأكيد \(current.name)", systemImage: "checkmark.circle.fill")
                .font(.system(size: compact ? 11 : 13, weight: .semibold))
                .foregroundStyle(dark ? Color(red: 0.75, green: 0.9, blue: 0.74) :
                                         Color(red: 0.15, green: 0.45, blue: 0.27))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let next {
                Text(next.name)
                    .font(.system(size: compact ? 25 : 30, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let clock = facts.clock(next.time) {
                    Text(clock).font(.system(size: compact ? 11 : 14)).foregroundStyle(muted)
                }
                Countdown(to: next.time, font: .system(size: compact ? 14 : 20, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, compact ? 5 : 7)
                    .background(pill, in: Capsule())
            } else {
                Text("افتح وقار لتحديث المواقيت").font(.caption)
            }
            Spacer(minLength: 0)
        }
    }

    private func title(_ label: String) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: compact ? 11 : 14, weight: .semibold))
                .foregroundStyle(muted)
            Spacer(minLength: 0)
            Image(systemName: "bell")
                .font(.system(size: compact ? 10 : 13, weight: .medium))
                .foregroundStyle(muted)
                .accessibilityHidden(true)
        }
    }

    /// Any progress shown in the approved ring is computed from REAL stored times; the
    /// system moves the circular timer without the app running. No hardcoded 46% or sample.
    private var ornament: some View {
        ZStack {
            if let next = facts.next, let previous = facts.previous,
               previous.time < next.time {
                ProgressView(timerInterval: previous.time...next.time, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.circular)
                .tint(ink)
            } else {
                Circle().stroke(pill, lineWidth: 6)
            }
            Image(systemName: "moon.stars")
                .font(.title2)
                .foregroundStyle(muted)
        }
        .accessibilityHidden(true)
    }

}

/// Only for this NEW home-screen widget. Existing Lock Screen circular widgets remain
/// always transparent, as separately approved in PR #36.
struct WaqarApprovedPrayerBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            (scheme == .dark
                ? Color(red: 0.16, green: 0.286, blue: 0.212)
                : Color(red: 0.984, green: 0.98, blue: 0.961))
            ArchShape(topInset: 28, sideInset: 19)
                .stroke(scheme == .dark ? Color.white.opacity(0.08) :
                            Color(red: 0.36, green: 0.46, blue: 0.37).opacity(0.10),
                        lineWidth: 1)
                .frame(width: 84, height: 105)
                .padding(.leading, 2)
                .padding(.bottom, -32)
        }
    }
}
