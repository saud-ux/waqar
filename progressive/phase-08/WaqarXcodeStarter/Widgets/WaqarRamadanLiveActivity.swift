import ActivityKit
import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// Design 107 ٣ «الرقم الكبير» (app-designs/107-ramadan-lock-screen.html, owner 2026-12-23): the Ramadan countdown
// on the Lock Screen and in the Dynamic Island. A big centred count, a thin line under it (gold from Fajr to
// Maghrib, blue from Maghrib to Fajr) and the time with the Ramadan day; at Maghrib «حان وقت الإفطار» with the
// iftar supplication in full. Its state comes ready from the app (`WaqarRamadanActivity`); the count and the
// line are the system's own timers, so they move with no update.

private enum RamadanLook {
    static let navy = D238Palette.hex(0x0B1129)
    static let gold = D238Palette.hex(0xE9C97E)
    static let cream = D238Palette.hex(0xFFF6E2)
    static let soft = D238Palette.hex(0xC9C3B4)
    static let night = D238Palette.hex(0xA9BCF0)
    static let moon = D238Palette.hex(0xFFF0C6)

    static func tint(_ segment: WaqarRamadanActivityAttributes.Segment) -> Color { segment.isNight ? night : gold }
}

/// The count, h:mm:ss (m:ss in the last hour), counted by the system.
private struct RamadanCount: View {
    let segment: WaqarRamadanActivityAttributes.Segment
    let size: CGFloat
    var color: Color = RamadanLook.cream

    var body: some View {
        Text(timerInterval: segment.range, countsDown: true)
            .font(.system(size: size, weight: .bold).monospacedDigit())
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// The thin line under the count, filled as the stretch passes.
private struct RamadanLine: View {
    let segment: WaqarRamadanActivityAttributes.Segment

    var body: some View {
        ProgressView(timerInterval: segment.range, countsDown: false) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .progressViewStyle(.linear)
        .tint(RamadanLook.tint(segment))
        .accessibilityHidden(true)
    }
}

/// The small ring of the Dynamic Island, filled as the stretch passes; the crescent at iftar.
private struct RamadanRing: View {
    let segment: WaqarRamadanActivityAttributes.Segment

    var body: some View {
        if segment.isIftar {
            Image(systemName: "moon.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(RamadanLook.moon)
        } else {
            ProgressView(timerInterval: segment.range, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.circular)
            .tint(RamadanLook.tint(segment))
            .frame(width: 22, height: 22)
            .accessibilityHidden(true)
        }
    }
}

/// «٣ الرقم الكبير»: the label, the big count, the thin line and the line under it; or the iftar moment.
struct WaqarRamadanCard: View {
    let state: WaqarRamadanActivityAttributes.ContentState
    let segment: WaqarRamadanActivityAttributes.Segment
    var countSize: CGFloat = 62

    var body: some View {
        Group {
            if segment.isIftar {
                iftar
            } else {
                VStack(spacing: 2) {
                    Text(state.label(segment))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(RamadanLook.gold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    RamadanCount(segment: segment, size: countSize)
                        .frame(maxWidth: .infinity)
                    RamadanLine(segment: segment)
                        .padding(.vertical, 6)
                    Text(segment.line)
                        .font(.system(size: 12.5))
                        .foregroundStyle(RamadanLook.soft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
        }
        .environment(\.layoutDirection, .waqar)
        .environment(\.locale, WaqarArabic.locale)
    }

    /// «حان وقت الإفطار» with the crescent, and the supplication in full (never cut: it shrinks a little if it must).
    private var iftar: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "moon.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(RamadanLook.moon)
                    .accessibilityHidden(true)
                Text(state.iftarTitle)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(RamadanLook.gold)
            }
            if !state.dua.isEmpty {
                Text(state.dua)
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(RamadanLook.cream)
                    .lineSpacing(4)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

struct WaqarRamadanLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WaqarRamadanActivityAttributes.self) { context in
            WaqarRamadanCard(state: context.state, segment: context.state.shown(stale: context.isStale))
                .foregroundStyle(RamadanLook.cream)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .activityBackgroundTint(RamadanLook.navy.opacity(0.9))
                .activitySystemActionForegroundColor(RamadanLook.cream)
        } dynamicIsland: { context in
            let segment = context.state.shown(stale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    WaqarRamadanCard(state: context.state, segment: segment, countSize: 48)
                        .foregroundStyle(RamadanLook.cream)
                }
            } compactLeading: {
                RamadanRing(segment: segment)
            } compactTrailing: {
                if segment.isIftar {
                    Text(context.state.iftarShort)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(RamadanLook.gold)
                        .lineLimit(1)
                } else {
                    RamadanCount(segment: segment, size: 15, color: RamadanLook.tint(segment))
                        .frame(maxWidth: 66)
                        .environment(\.locale, WaqarArabic.locale)
                }
            } minimal: {
                RamadanRing(segment: segment)
            }
            .keylineTint(RamadanLook.gold)
        }
    }
}
