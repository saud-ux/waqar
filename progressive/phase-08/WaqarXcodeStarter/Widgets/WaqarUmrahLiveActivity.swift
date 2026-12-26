import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D238: the Umrah Live Activity (app-designs/69): «المسار» («38») when the phone counts, «الزر الكبير» («39»)
// in «أعدّ بنفسي», and in the Dynamic Island the short form of «40» only (the step's name and the round).
// Its state comes ready from the app (`WaqarUmrahActivity`).

private enum UmrahLook {
    static let ground = D238Palette.hex(0x121E18)
    static let cream = D238Palette.hex(0xF7F5EC)
    static let soft = D238Palette.hex(0xC9CDBE)
    static let gold = D238Palette.hex(0xD9B56E)
    static let lightGold = D238Palette.hex(0xF3D29A)
    static let track = D238Palette.hex(0x33443A)
    static let onGold = D238Palette.hex(0x1A1407)
    static let hill = D238Palette.hex(0x4C5F52)
}

/// The tawaf seen from above: the Kaaba, the line of the Black Stone and the round walked so far,
/// starting at the Black Stone and going round anticlockwise.
private struct TawafMap: View {
    let walked: Double
    let done: Bool
    let asking: Bool

    var body: some View {
        GeometryReader { g in
            let side = min(g.size.width, g.size.height)
            let s = side / 124
            let r = 51 * s
            let angle = 2 * Double.pi * walked
            ZStack {
                Circle()
                    .stroke(done ? UmrahLook.gold : UmrahLook.track, lineWidth: 9 * s)
                    .frame(width: 2 * r, height: 2 * r)
                if !done && !asking && walked > 0 {
                    // From the bottom, anticlockwise as seen on the screen.
                    Circle()
                        .trim(from: 0, to: walked)
                        .stroke(UmrahLook.gold, style: StrokeStyle(lineWidth: 9 * s, lineCap: .round))
                        .frame(width: 2 * r, height: 2 * r)
                        .rotationEffect(.degrees(90))
                        .scaleEffect(x: -1, y: 1)
                }
                Rectangle()
                    .fill(UmrahLook.cream)
                    .frame(width: 2 * s, height: 31 * s)
                    .offset(y: 40.5 * s)
                RoundedRectangle(cornerRadius: 2 * s)
                    .fill(D238Palette.hex(0x0B0F0D))
                    .overlay(RoundedRectangle(cornerRadius: 2 * s).stroke(D238Palette.hex(0xD6AE5E), lineWidth: 1.5 * s))
                    .frame(width: 30 * s, height: 30 * s)
                    .rotationEffect(.degrees(45))
                Circle()
                    .fill(UmrahLook.lightGold)
                    .frame(width: 7.2 * s, height: 7.2 * s)
                    .offset(y: 20 * s)
                if !done && !asking {
                    ZStack {
                        Circle().fill(Color.white).frame(width: 16 * s, height: 16 * s)
                        Circle().fill(D238Palette.deepForest).frame(width: 8 * s, height: 8 * s)
                    }
                    .offset(x: r * sin(angle), y: r * cos(angle))
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// The sa'i between Safa (right) and Marwa (left), with where the round has come to.
private struct SaiTrack: View {
    let walked: Double
    let toMarwa: Bool
    let done: Bool

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let start = w - 28 * w / 330
            let end = 28 * w / 330
            let x = done ? end : (toMarwa ? start - (start - end) * walked : end + (start - end) * walked)
            // The gold runs from where this round started (Safa on the way to Marwa) to where it has come.
            let from = done || toMarwa ? start : end
            ZStack(alignment: .topLeading) {
                Capsule().fill(UmrahLook.track)
                    .frame(width: start - end, height: 8)
                    .offset(x: end, y: 18)
                Capsule().fill(UmrahLook.gold)
                    .frame(width: max(8, abs(x - from)), height: 8)
                    .offset(x: min(x, from), y: 18)
                Circle().fill(Color.white).frame(width: 18, height: 18).offset(x: x - 9, y: 13)
                Circle().fill(D238Palette.deepForest).frame(width: 9, height: 9).offset(x: x - 4.5, y: 17.5)
                Text(tr("الصفا")).font(.system(size: 13, weight: .bold)).foregroundStyle(UmrahLook.cream)
                    .frame(width: 60).offset(x: start - 30, y: 30)
                Text(tr("المروة")).font(.system(size: 13, weight: .bold)).foregroundStyle(UmrahLook.cream)
                    .frame(width: 60).offset(x: end - 30, y: 30)
            }
            .frame(width: w, height: g.size.height, alignment: .topLeading)
        }
        .frame(height: 50)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

struct WaqarUmrahLockView: View {
    let state: WaqarUmrahActivityAttributes.ContentState

    private var isTawaf: Bool { state.step == WaqarUmrahActivityAttributes.ContentState.tawaf }

    var body: some View {
        Group {
            if state.manual {
                bigButton
            } else if state.asking {
                question
            } else if isTawaf {
                tawaf
            } else {
                sai
            }
        }
        .foregroundStyle(UmrahLook.cream)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .environment(\.layoutDirection, .waqar)
        .environment(\.locale, WaqarArabic.locale)
    }

    private var answers: some View {
        HStack(spacing: 9) {
            Button(intent: WaqarUmrahAnswerIntent(answer: "yes")) {
                Text(tr("نعم، أنهيته"))
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(UmrahLook.onGold)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(UmrahLook.gold, in: Capsule())
            }
            .buttonStyle(.plain)
            .layoutPriority(2)
            Button(intent: WaqarUmrahAnswerIntent(answer: "no")) {
                Text(tr("لا"))
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(UmrahLook.cream)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(UmrahLook.track, in: Capsule())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: 110)
        }
    }

    private var question: some View {
        HStack(spacing: 16) {
            if isTawaf {
                TawafMap(walked: state.walked, done: false, asking: true).frame(width: 96, height: 96)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(state.questionHeader).font(.system(size: 13)).foregroundStyle(UmrahLook.soft)
                Text(state.question).font(.system(size: 20, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                answers.padding(.top, 4)
            }
        }
    }

    private var tawaf: some View {
        HStack(spacing: 16) {
            TawafMap(walked: state.walked, done: state.done, asking: false).frame(width: 110, height: 110)
            VStack(alignment: .leading, spacing: 2) {
                if state.done {
                    Text(state.headline).font(.system(size: 19, weight: .bold))
                    Text(state.line).font(.system(size: 13)).foregroundStyle(UmrahLook.soft).padding(.top, 2)
                } else {
                    Text(tr("الشوط")).font(.system(size: 13)).foregroundStyle(UmrahLook.soft)
                    (Text(WaqarArabic.digits(state.round) + " ").font(.system(size: 42, weight: .bold)).foregroundColor(UmrahLook.gold)
                        + Text(tr("من 7")).font(.system(size: 15)).foregroundColor(UmrahLook.cream))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(state.headline).font(.system(size: 19, weight: .bold))
                    Text(state.line).font(.system(size: 13)).foregroundStyle(UmrahLook.soft).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var sai: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 14) {
                if state.done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(UmrahLook.gold)
                } else {
                    Text(WaqarArabic.digits(state.round))
                        .font(.system(size: 46, weight: .bold))
                        .foregroundStyle(UmrahLook.gold)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.headline).font(.system(size: 20, weight: .bold))
                    Text(state.line).font(.system(size: 13.5)).foregroundStyle(UmrahLook.soft).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            SaiTrack(walked: state.walked, toMarwa: state.toMarwa, done: state.done)
        }
    }

    /// «الزر الكبير»: a large number and a wide button that is not lost in the crowd.
    private var bigButton: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.done ? state.headline : state.title).font(.system(size: 23, weight: .bold))
                    Text(state.done ? state.line : state.left).font(.system(size: 14)).foregroundStyle(UmrahLook.soft)
                }
                Spacer(minLength: 8)
                if !state.done {
                    (Text(WaqarArabic.digits(state.counted) + " ").font(.system(size: 60, weight: .bold)).foregroundColor(UmrahLook.gold)
                        + Text(tr("من 7")).font(.system(size: 15)).foregroundColor(UmrahLook.soft))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            if state.done {
                Text(tr("افتح وقار"))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(UmrahLook.onGold)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(UmrahLook.gold, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                Button(intent: WaqarUmrahAnswerIntent(answer: "plus")) {
                    Text(tr("أنهيت شوطًا"))
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(UmrahLook.onGold)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(UmrahLook.gold, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// «40» in short: the step's name with its mark, and the round.
private struct UmrahIslandTitle: View {
    let state: WaqarUmrahActivityAttributes.ContentState
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: state.step == WaqarUmrahActivityAttributes.ContentState.tawaf ? "cube.fill" : "figure.walk")
                .font(.system(size: 13, weight: .semibold))
            Text(state.title)
                .font(.system(size: 14, weight: .bold))
                .lineLimit(1)
        }
        .foregroundStyle(UmrahLook.lightGold)
    }
}

private struct UmrahIslandRound: View {
    let state: WaqarUmrahActivityAttributes.ContentState
    var body: some View {
        Text(WaqarArabic.digits(state.done ? 7 : state.round) + "/" + WaqarArabic.digits(7))
            .font(.system(size: 14, weight: .bold).monospacedDigit())
            .foregroundStyle(Color.white)
    }
}

struct WaqarUmrahLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WaqarUmrahActivityAttributes.self) { context in
            WaqarUmrahLockView(state: context.state)
                .activityBackgroundTint(UmrahLook.ground.opacity(0.92))
                .activitySystemActionForegroundColor(UmrahLook.cream)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    UmrahIslandTitle(state: context.state)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    UmrahIslandRound(state: context.state)
                }
            } compactLeading: {
                UmrahIslandTitle(state: context.state)
            } compactTrailing: {
                UmrahIslandRound(state: context.state)
            } minimal: {
                Text(WaqarArabic.digits(context.state.done ? 7 : context.state.round))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(UmrahLook.lightGold)
            }
        }
    }
}
