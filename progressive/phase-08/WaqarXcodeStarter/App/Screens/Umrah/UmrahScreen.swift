import SwiftUI
import UIKit
import WaqarPresentationCore

/// «عمرتي» (D61, owner 2026-11-16): the five steps of the Umrah as a strip, and under it one large
/// button that counts the rounds of the tawaf and the sa'i. It merges the owner's two choices: the
/// step path («ب») and the crowd mode («ج»). The screen is dark in both appearances, keeps the
/// display awake while it is open and saves every tap, so a call or a closed app loses nothing.
/// Counting is by the user's tap only; the app never reads location or motion here.
struct UmrahScreen: View {
    @AppStorage(WaqarUmrahProgress.storageKey) private var progress = WaqarUmrahProgress()
    @State private var confirmReset = false
    @State private var taps = 0
    @State private var completions = 0
    @State private var didApplyTestReset = false

    /// The approved night palette of this screen (fixed; it does not follow the appearance).
    private enum Night {
        static let page = Color(hex: 0x14201A)
        static let surface = Color(hex: 0x1E2E25)
        static let line = Color(hex: 0x2F4337)
        static let text = Color(hex: 0xF7F5EC)
        static let sub = Color(hex: 0xC9D6CB)
        static let gold = Color(hex: 0xD9B56E)
        static let onGold = Color(hex: 0x1A1407)
    }

    var body: some View {
        VStack(spacing: 16) {
            Text(stepLine)
                .font(.subheadline)
                .foregroundStyle(Night.sub)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("umrah.stepLine")
            stepStrip
            if progress.step.isCounted, !progress.finished {
                roundBar
            }
            bigButton
            footer
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .background(Night.page.ignoresSafeArea())
        .navigationTitle("عمرتي")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(Night.page, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    confirmReset = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .accessibilityLabel("بدء من جديد")
                .accessibilityIdentifier("umrah.reset")
            }
        }
        .tint(Night.gold)
        .confirmationDialog("بدء عمرة جديدة؟", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("ابدأ من جديد", role: .destructive) { progress = WaqarUmrahProgress() }
            Button("إلغاء", role: .cancel) {}
        } message: {
            Text("يُمسح عدّ الأشواط والخطوات الحالية.")
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: taps)
        .sensoryFeedback(.success, trigger: completions)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            // UI tests start from a clean Umrah (launch argument, like the prayer-settings reset).
            if !didApplyTestReset, UserDefaults.standard.bool(forKey: "waqar.uitest.resetUmrah") {
                progress = WaqarUmrahProgress()
            }
            didApplyTestReset = true
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    // MARK: - Steps

    private var stepStrip: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(WaqarUmrahProgress.Step.allCases) { step in
                let done = progress.isDone(step)
                let current = !progress.finished && step == progress.step
                Button {
                    progress.jump(to: step)
                } label: {
                    VStack(spacing: 6) {
                        ZStack {
                            Circle().fill(done ? Night.gold : (current ? Night.text : Night.surface))
                            if done {
                                Image(systemName: "checkmark")
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(Night.onGold)
                            } else {
                                Text(WaqarArabic.digits(step.rawValue + 1))
                                    .font(.callout.weight(.semibold))
                                    .foregroundStyle(current ? Night.page : Night.sub)
                            }
                        }
                        .frame(width: 36, height: 36)
                        .overlay(Circle().stroke(Night.page, lineWidth: 4).padding(-2))
                        Text(step.shortName)
                            .font(.caption.weight(current ? .bold : .medium))
                            .foregroundStyle(done || current ? Night.text : Night.sub)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, minHeight: 64, alignment: .top)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(stepLabel(step, done: done, current: current))
                .accessibilityIdentifier("umrah.step.\(step.rawValue + 1)")
            }
        }
        .background(alignment: .top) {
            Rectangle()
                .fill(Night.line)
                .frame(height: 2)
                .padding(.horizontal, 36)
                .padding(.top, 17)
                .accessibilityHidden(true)
        }
    }

    private func stepLabel(_ step: WaqarUmrahProgress.Step, done: Bool, current: Bool) -> String {
        let state = done ? "تمّت" : (current ? "الخطوة الحالية" : "لم تبدأ")
        return "\(step.fullName)، \(state)"
    }

    /// One segment per round: gold when confirmed, light for the round being walked.
    private var roundBar: some View {
        let done = progress.completedRounds ?? 0
        return HStack(spacing: 6) {
            ForEach(0..<WaqarUmrahProgress.rounds, id: \.self) { index in
                Capsule()
                    .fill(index < done ? Night.gold : (index == done ? Night.text : Night.line))
                    .frame(height: 8)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - The large button

    private var bigButton: some View {
        Button {
            let wasComplete = progress.roundsComplete || progress.finished
            progress.advance()
            taps += 1
            if !wasComplete, progress.roundsComplete || progress.finished { completions += 1 }
        } label: {
            VStack(spacing: 6) {
                if let round = progress.currentRound {
                    Text("أنت في الشوط")
                        .font(.title3)
                        .foregroundStyle(Night.sub)
                    Text(WaqarArabic.digits(round))
                        .font(WaqarBrandFont.time(size: 200, relativeTo: .largeTitle, weight: .medium,
                                                  fallback: .system(size: 200, weight: .medium, design: .rounded)))
                        .foregroundStyle(Night.gold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.3)
                    Text("من \(WaqarArabic.digits(WaqarUmrahProgress.rounds))")
                        .font(.title3)
                        .foregroundStyle(Night.sub)
                    Text(headline)
                        .font(.title2.weight(.bold))
                        .padding(.top, 6)
                } else {
                    if showsMaqamPhoto {
                        maqamPhoto
                    }
                    if progress.finished || progress.roundsComplete {
                        Image(systemName: "checkmark")
                            .font(.system(size: 84, weight: .semibold))
                            .foregroundStyle(Night.gold)
                            .accessibilityHidden(true)
                    } else {
                        Text("الخطوة \(WaqarArabic.digits(progress.step.rawValue + 1))")
                            .font(.title3)
                            .foregroundStyle(Night.sub)
                    }
                    Text(headline)
                        .font(.largeTitle.weight(.bold))
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.6)
                    Text(detail)
                        .font(.body)
                        .foregroundStyle(Night.sub)
                        .multilineTextAlignment(.center)
                }
                Text(hint)
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(Night.line, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.top, 14)
            }
            .foregroundStyle(Night.text)
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Night.surface, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 36, style: .continuous).stroke(Night.line, lineWidth: 2))
            .contentShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(buttonLabel)
        .accessibilityHint(hint)
        .accessibilityIdentifier("umrah.tap")
    }

    /// D152 (owner, 2026-11-27, option «أ»): the owner's picture of the Kaaba and Maqam Ibrahim fills
    /// the top of the big button on the two-rak'ah step only. It is decoration; the button's label
    /// already says the step.
    private var showsMaqamPhoto: Bool { progress.step == .prayer && !progress.finished }

    private var maqamPhoto: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                Image("UmrahMaqamIbrahim")
                    .resizable()
                    .scaledToFill()
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.bottom, 8)
            .accessibilityHidden(true)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button {
                progress.undo()
            } label: {
                Label("تراجع", systemImage: "arrow.uturn.backward")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Night.text)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 52)
                    .background(Night.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!progress.canUndo)
            .opacity(progress.canUndo ? 1 : 0.5)
            .accessibilityIdentifier("umrah.undo")
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text("الشاشة تبقى مضاءة")
                Text("العدّ محفوظ على جهازك")
            }
            .font(.footnote)
            .foregroundStyle(Night.sub)
        }
    }

    // MARK: - Words

    private var stepLine: String {
        if progress.finished { return "اكتملت الخطوات الخمس" }
        return "الخطوة \(WaqarArabic.digits(progress.step.rawValue + 1)) من 5 · \(progress.step.fullName)"
    }

    private var headline: String {
        if progress.finished { return "تمّت العمرة" }
        switch progress.step {
        case .tawaf: return progress.roundsComplete ? "اكتمل الطواف" : "حول الكعبة"
        case .sai:
            if progress.roundsComplete { return "اكتمل السعي" }
            return progress.saiHeadsToMarwa ? "إلى المروة" : "إلى الصفا"
        default: return progress.step.fullName
        }
    }

    private var detail: String {
        if progress.finished { return "تقبّل الله منك" }
        switch progress.step {
        case .ihram: return "من الميقات"
        case .tawaf: return "7 أشواط"
        case .prayer: return "أو في أي مكان من المسجد"
        case .sai: return "انتهيت عند المروة"
        case .trim: return "وبه تتم العمرة"
        }
    }

    private var hint: String {
        if progress.finished { return "عمرة جديدة" }
        if progress.roundsComplete { return "اضغط للخطوة التالية" }
        switch progress.step {
        case .tawaf: return "اضغط عند إتمام الشوط"
        case .sai: return progress.saiHeadsToMarwa ? "اضغط عند وصول المروة" : "اضغط عند وصول الصفا"
        default: return "اضغط عند الإتمام"
        }
    }

    private var buttonLabel: String {
        if let round = progress.currentRound {
            return "\(progress.step.fullName)، الشوط \(WaqarArabic.digits(round)) من 7، \(headline)"
        }
        return "\(headline)، \(detail)"
    }
}
