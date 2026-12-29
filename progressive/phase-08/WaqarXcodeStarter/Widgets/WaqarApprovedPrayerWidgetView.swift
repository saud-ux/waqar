import SwiftUI
import AppIntents
import WidgetKit
import WaqarPresentationCore
import WaqarWords

/// New, SEPARATE 17th widget. Does not alter the owner's sixteen existing widget designs.
/// The light / dark architecture, headings, sage confirmation pill and check/cross state
/// follow docs/design-proposals/2026-11-06-approved-prayer-widget/references/.
struct WaqarApprovedPrayerWidgetView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.widgetFamily) private var widgetFamily
    /// The app's previews set the size; a real widget has none and keeps WidgetKit's.
    @Environment(\.waqarShownFamily) private var shownFamily
    private var family: WidgetFamily { shownFamily ?? widgetFamily }
    @Environment(\.colorScheme) private var scheme

    private var dark: Bool { scheme == .dark }
    private var ink: Color { dark ? Color(red: 0.97, green: 0.965, blue: 0.937) :
                                   Color(red: 0.16, green: 0.286, blue: 0.212) }
    private var muted: Color { dark ? Color(red: 0.83, green: 0.89, blue: 0.82) :
                                     Color(red: 0.36, green: 0.46, blue: 0.37) }
    private var pill: Color { facts.own?.veiled == true ? Color.white.opacity(0.16) : dark ? Color(red: 0.27, green: 0.42, blue: 0.31) :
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
                    Label(tr("الصلاة القادمة"), systemImage: "bell")
                        .font(.caption.weight(.bold))
                    Text(tr("افتح وقار لتحديث المواقيت"))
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

    @ViewBuilder private func upcoming(_ next: WaqarPrayerWidgetTime) -> some View {
        if compact {
            VStack(alignment: .leading, spacing: 5) {
                title(tr("الصلاة القادمة"))
                VStack(alignment: .leading, spacing: 2) {
                    Text(next.title)
                        .waqarFont(24, .bold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let time = facts.clock(next.time) {
                        Text(time)
                            .waqarFont(12, .semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .waqarPart("time")
                    }
                }
                Text(tr("متبقٍّ على الأذان"))
                    .waqarFont(10)
                    .foregroundStyle(muted)
                    .waqarPart("left")
                countdownPill(next, size: 15)
                Spacer(minLength: 0)
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                title(tr("الصلاة القادمة"))
                nextRow(next)
                Spacer(minLength: 0)
            }
        }
    }

    /// Medium (owner, 2026-11-28, D157): the ring, the prayer and its time on one side, and the
    /// time left with the city on the other, so everything fits the widget's height (the stacked
    /// layout ran past the top and bottom edges and cut off the title and the city).
    private func nextRow(_ next: WaqarPrayerWidgetTime) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ornament
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 1) {
                Text(next.title)
                    .waqarFont(28, .bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let time = facts.clock(next.time) {
                    Text(time)
                        .waqarFont(15, .semibold)
                        .foregroundStyle(muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .waqarPart("time")
                }
            }
            .layoutPriority(1)
            Spacer(minLength: 6)
            VStack(spacing: 4) {
                Text(tr("متبقٍّ على الأذان"))
                    .waqarFont(11)
                    .foregroundStyle(muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .waqarPart("left")
                countdownPill(next, size: 23)
                if let city = facts.city {
                    Label(city, systemImage: "location.fill")
                        .font(.caption2)
                        .foregroundStyle(muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(width: 128)
        }
    }

    /// The time left, centred in its capsule (a timer text reserves its widest value's width).
    private func countdownPill(_ next: WaqarPrayerWidgetTime, size: CGFloat) -> some View {
        Countdown(to: next.time, font: .system(size: size, weight: .bold), alignment: .center)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, compact ? 5 : 7)
            .background(pill, in: Capsule())
            .waqarPart("cd")
            .accessibilityIdentifier("widget.approvedPrayer.countdown")
    }

    private func entered(_ prayer: WaqarPrayerWidgetTime,
                         next: WaqarPrayerWidgetTime?) -> some View {
        VStack(alignment: .leading, spacing: compact ? 7 : 12) {
            title(tr("دخل وقت الصلاة"))
            Text(prayer.title)
                .waqarFont(compact ? 26 : 31, .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            // System-relative dates update while the widget is onscreen, without
            // exhausting WidgetKit's refresh budget every minute.
            HStack(spacing: 4) {
                Text(tr("منذ الأذان"))
                Text(prayer.time, style: .relative)
            }
            .waqarFont(compact ? 11 : 13)
            .foregroundStyle(muted)

            if let next {
                Text(tr("التالية: {} {}", next.title, facts.clock(next.time) ?? ""))
                    .waqarFont(compact ? 10 : 12)
                    .foregroundStyle(muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
    }

    private func confirmed(_ current: WaqarPrayerWidgetTime,
                           next: WaqarPrayerWidgetTime?) -> some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 8) {
            title(tr("الصلاة القادمة"))
            Label(tr("تم تأكيد {}", current.title), systemImage: "checkmark.circle.fill")
                .waqarFont(compact ? 11 : 13, .semibold)
                .foregroundStyle(dark ? Color(red: 0.75, green: 0.9, blue: 0.74) :
                                         Color(red: 0.15, green: 0.45, blue: 0.27))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let next, !compact {
                nextRow(next)
            } else if let next {
                Text(next.title)
                    .waqarFont(25, .bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let clock = facts.clock(next.time) {
                    Text(clock).waqarFont(11).foregroundStyle(muted)
                }
                countdownPill(next, size: 14)
            } else {
                Text(tr("افتح وقار لتحديث المواقيت")).font(.caption)
            }
            Spacer(minLength: 0)
        }
    }

    private func title(_ label: String) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .waqarFont(compact ? 11 : 14, .semibold)
                .foregroundStyle(muted)
                .waqarPart("title")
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
