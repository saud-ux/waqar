import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

/// «عمرتي» (D61, D228): the five steps as a strip and one large card. «ابدأ العمرة» starts the tawaf;
/// the phone then counts each round by itself when it is certain and asks «خلصت الشوط؟» when it is
/// not (owner-approved mockup app-designs/3-umrah-auto.html, option «أ — سبع خانات»). The seven boxes
/// show the counted rounds, the asked ones and the round being walked. «أعدّ بنفسي» keeps D61's
/// counting by tap. The screen is dark in both appearances, keeps the display awake while it is open,
/// and saves every change; with the phone locked `WaqarUmrahLive` keeps counting.
struct UmrahScreen: View {
    @ObservedObject private var live = WaqarUmrahLive.shared
    @State private var confirmReset = false
    @State private var sheet = false
    @State private var startMode: WaqarCountMode = .auto
    @State private var safaLater = false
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

    private var run: WaqarUmrahRun { live.run }
    private var progress: WaqarUmrahProgress { live.run.progress }

    var body: some View {
        let _ = live.version // every change draws again
        VStack(spacing: 12) {
            Text(stepLine)
                .font(.subheadline)
                .foregroundStyle(Night.sub)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("umrah.stepLine")
            stepStrip
            if progress.isCounting, !sheet { sevenBoxes }
            card
            if progress.isCounting, !sheet { footer }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 14)
        .background(Night.page.ignoresSafeArea())
        .navigationTitle(tr("عمرتي"))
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
                .accessibilityLabel(tr("بدء من جديد"))
                .accessibilityIdentifier("umrah.reset")
            }
        }
        .tint(Night.gold)
        .confirmationDialog(tr("بدء عمرة جديدة؟"), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(tr("ابدأ من جديد"), role: .destructive) { live.act { $0.newUmrah() } }
            Button(tr("إلغاء"), role: .cancel) {}
        } message: {
            Text(tr("يُمسح عدّ الأشواط والخطوات الحالية."))
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            // UI tests start from a clean Umrah (launch argument, like the prayer-settings reset).
            if !didApplyTestReset, UserDefaults.standard.bool(forKey: "waqar.uitest.resetUmrah") {
                UserDefaults.standard.set(WaqarUmrahProgress().rawValue, forKey: WaqarUmrahProgress.storageKey)
            }
            didApplyTestReset = true
            live.reloadIfChanged()
            startMode = progress.mode
            // A run saved before the app was closed carries on reading the phone.
            live.follow()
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
                    live.act { $0.jump(to: step) }
                } label: {
                    VStack(spacing: 4) {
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
                    .frame(maxWidth: .infinity, minHeight: 58, alignment: .top)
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
        let state = done ? tr("تمّت") : (current ? tr("الخطوة الحالية") : tr("لم تبدأ"))
        return tr("{}، {}", step.fullName, state)
    }

    /// Option «أ», the seven boxes: gold for a counted round, a gold ring for one waiting for its answer,
    /// and the round being walked filling up from the leading side as the phone sees it go.
    private var sevenBoxes: some View {
        let done = run.counter?.count ?? (progress.completedRounds ?? 0)
        let pending = run.counter?.pending ?? 0
        let part = run.automatic ? (run.counter?.progress ?? 0) : 0
        return HStack(spacing: 6) {
            ForEach(0..<WaqarUmrahProgress.rounds, id: \.self) { index in
                if index < done {
                    Capsule().fill(Night.gold)
                } else if index < done + pending {
                    Capsule().fill(Night.line).overlay(Capsule().strokeBorder(Night.gold, lineWidth: 2))
                } else if index == done, done < WaqarUmrahProgress.rounds {
                    Capsule().fill(Night.line).overlay(alignment: .leading) {
                        GeometryReader { box in
                            Capsule().fill(Night.text).frame(width: box.size.width * min(max(part, 0.04), 1))
                        }
                    }
                    .clipShape(Capsule())
                } else {
                    Capsule().fill(Night.line)
                }
            }
        }
        .frame(height: 8)
        .accessibilityElement()
        .accessibilityLabel(tr("{} من 7", WaqarArabic.digits(done)))
        .accessibilityIdentifier("umrah.boxes")
    }

    // MARK: - The large card

    @ViewBuilder private var card: some View {
        if sheet {
            bigCard {
                Text(tr("طريقة العدّ")).font(.title2.weight(.bold)).padding(.bottom, 12)
                modes(progress.mode) { mode in live.act { $0.choose(mode) } }
                goButton(tr("تم"), id: "umrah.modes.done") { sheet = false }
            }
        } else if progress.step == .ihram, !progress.finished {
            bigCard {
                modes(startMode) { startMode = $0 }
                goButton(tr("ابدأ العمرة"), id: "umrah.start") { live.start(startMode) }
                Text(tr("اضغطه قبل أن تصل إلى الحجر الأسود"))
                    .font(.subheadline)
                    .foregroundStyle(Night.sub)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
            }
        } else if progress.finished {
            tapCard(label: tr("تمّت العمرة، عمرة جديدة")) { live.act { $0.newUmrah() } } content: {
                check
                Text(tr("تمّت العمرة")).font(.title.weight(.bold))
                pill(tr("عمرة جديدة"))
            }
        } else if progress.isCounting {
            countCard
        } else if progress.step == .prayer, progress.toSafa {
            bigCard {
                Text(tr("الخطوة {}", WaqarArabic.digits(4))).font(.title3).foregroundStyle(Night.sub)
                Text(tr("وصلت الصفا؟")).font(.title.weight(.bold))
                Text(safaLater ? tr("تمام، نسألك لاحقًا") : tr("نبدأ عدّ السعي")).font(.title3).foregroundStyle(Night.sub)
                answers(yes: tr("نعم، ابدأ"), onYes: { safaLater = false; live.act { $0.startSai() } }, onNo: { safaLater = true })
            }
        } else if progress.step == .prayer {
            bigCard {
                maqamPhoto
                Text(tr("الخطوة {}", WaqarArabic.digits(3))).font(.title3).foregroundStyle(Night.sub)
                Text(tr("ركعتان خلف المقام")).font(.title.weight(.bold)).multilineTextAlignment(.center).minimumScaleFactor(0.6)
                Text(tr("أو في أي مكان من المسجد")).font(.title3).foregroundStyle(Night.sub).multilineTextAlignment(.center)
                pill(tr("إذا وصلت الصفا نسألك ونكمل"))
                goButton(tr("امشِ إلى الصفا"), id: "umrah.toSafa") { live.act { $0.walkToSafa() } }
                    .padding(.top, 16)
            }
        } else {
            tapCard(label: tr("الحلق أو التقصير، وبه تتم العمرة")) { live.act { $0.trim() } } content: {
                Text(tr("الخطوة {}", WaqarArabic.digits(5))).font(.title3).foregroundStyle(Night.sub)
                Text(tr("الحلق أو التقصير")).font(.title.weight(.bold)).multilineTextAlignment(.center)
                Text(tr("وبه تتم العمرة")).font(.title3).foregroundStyle(Night.sub)
                pill(tr("اضغط عند الإتمام"))
            }
        }
    }

    @ViewBuilder private var countCard: some View {
        if WaqarUmrahWords.isDone(run) {
            bigCard {
                check
                Text(WaqarUmrahWords.doneText(run)).font(.title.weight(.bold))
                Text(tr("7 أشواط")).font(.title3).foregroundStyle(Night.sub)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(tr("{}، 7 أشواط", WaqarUmrahWords.doneText(run)))
        } else if run.asking {
            bigCard(gold: true) {
                Text(WaqarUmrahWords.questionHeader(run)).font(.title3).foregroundStyle(Night.sub)
                Text(WaqarUmrahWords.question(run))
                    .font(.system(size: WaqarLook.text(33, .umrah), weight: .bold))
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 8)
                    .accessibilityIdentifier("umrah.question")
                Text(WaqarUmrahWords.questionDetail(run)).font(.title3).foregroundStyle(Night.sub).multilineTextAlignment(.center)
                answers(yes: tr("نعم، أنهيته"), onYes: { live.act { $0.yes() } }, onNo: { live.act { $0.no() } })
            }
        } else if run.lateStart {
            bigCard(gold: true) {
                Text(tr("الشوط {} من 7", WaqarArabic.digits(run.round))).font(.title3).foregroundStyle(Night.sub)
                Text(WaqarUmrahWords.lateTitle).font(.title.weight(.bold)).multilineTextAlignment(.center).padding(.vertical, 8)
                Text(WaqarUmrahWords.lateDetail).font(.title3).foregroundStyle(Night.sub).multilineTextAlignment(.center)
                goButton(tr("تمام"), id: "umrah.late.ok") { live.act { $0.dismissLate() } }
                    .padding(.top, 18)
            }
        } else if run.automatic {
            bigCard { roundWords(manual: false) }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(roundLabel)
                .accessibilityIdentifier("umrah.round")
        } else {
            tapCard(label: roundLabel) { live.act { $0.plus() } } content: { roundWords(manual: true) }
        }
    }

    @ViewBuilder private func roundWords(manual: Bool) -> some View {
        Text(tr("أنت في الشوط")).font(.title3).foregroundStyle(Night.sub)
        Text(WaqarArabic.digits(run.round))
            .font(WaqarBrandFont.time(size: 148, relativeTo: .largeTitle, weight: .bold,
                                      fallback: .system(size: WaqarLook.text(148, .umrah), weight: .bold, design: .rounded)))
            .foregroundStyle(Night.gold)
            .lineLimit(1)
            .minimumScaleFactor(0.3)
        Text(tr("من {}", WaqarArabic.digits(WaqarUmrahProgress.rounds))).font(.title3).foregroundStyle(Night.sub)
        Text(WaqarUmrahWords.headline(run)).font(.title2.weight(.bold)).padding(.top, 2)
        pill(WaqarUmrahWords.pill(run, signal: live.signal), dot: !manual, pulse: run.counter?.checking == true)
    }

    private var roundLabel: String {
        tr("{}، الشوط {} من 7، {}", progress.step.fullName, WaqarArabic.digits(run.round), WaqarUmrahWords.headline(run))
    }

    private var check: some View {
        Image(systemName: "checkmark")
            .font(.system(size: WaqarLook.text(84, .umrah), weight: .semibold))
            .foregroundStyle(Night.gold)
            .accessibilityHidden(true)
    }

    private func bigCard<Content: View>(gold: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 4, content: content)
            .foregroundStyle(Night.text)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Night.surface, in: RoundedRectangle(cornerRadius: WaqarLook.corner(36), style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(36), style: .continuous).stroke(gold ? Night.gold : Night.line, lineWidth: 2))
    }

    private func tapCard<Content: View>(label: String, action: @escaping () -> Void, @ViewBuilder content: () -> Content) -> some View {
        Button(action: action) {
            bigCard(content: content)
                .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(36), style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier("umrah.tap")
    }

    private func pill(_ text: String, dot: Bool = false, pulse: Bool = false) -> some View {
        HStack(spacing: 8) {
            if dot {
                Circle().fill(Night.gold).frame(width: 8, height: 8)
                    .phaseAnimator(pulse ? [1.0, 0.2] : [1.0]) { view, fade in view.opacity(fade) } animation: { _ in .easeInOut(duration: 1) }
                    .accessibilityHidden(true)
            }
            Text(text).font(.subheadline.weight(.bold)).multilineTextAlignment(.center)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(minHeight: 42)
        .background(Night.line, in: RoundedRectangle(cornerRadius: WaqarLook.corner(15), style: .continuous))
        .padding(.top, 10)
    }

    private func goButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: WaqarLook.text(21, .umrah), weight: .bold))
                .foregroundStyle(Night.onGold)
                .frame(maxWidth: .infinity, minHeight: 66)
                .background(Night.gold, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func answers(yes: String, onYes: @escaping () -> Void, onNo: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Button(action: onYes) {
                Text(yes).font(.system(size: WaqarLook.text(19, .umrah), weight: .bold)).foregroundStyle(Night.onGold).lineLimit(1).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .background(Night.gold, in: RoundedRectangle(cornerRadius: WaqarLook.corner(19), style: .continuous))
            }
            .buttonStyle(.plain)
            .layoutPriority(1.5)
            .accessibilityIdentifier("umrah.yes")
            Button(action: onNo) {
                Text(tr("لا")).font(.system(size: WaqarLook.text(19, .umrah), weight: .bold)).foregroundStyle(Night.text)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .background(Night.line, in: RoundedRectangle(cornerRadius: WaqarLook.corner(19), style: .continuous))
            }
            .buttonStyle(.plain)
            .frame(maxWidth: 120)
            .accessibilityIdentifier("umrah.no")
        }
        .padding(.top, 16)
    }

    /// «طريقة العدّ»: the three ways, as radio rows.
    private func modes(_ selected: WaqarCountMode, pick: @escaping (WaqarCountMode) -> Void) -> some View {
        VStack(spacing: 8) {
            ForEach(WaqarCountMode.allCases) { mode in
                let on = mode == selected
                Button { pick(mode) } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .strokeBorder(on ? Night.gold : Night.sub, lineWidth: on ? 7 : 2)
                            .frame(width: 22, height: 22)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(WaqarUmrahWords.modeTitle(mode)).font(.system(size: WaqarLook.text(15.5, .umrah), weight: .bold)).foregroundStyle(Night.text)
                            Text(WaqarUmrahWords.modeDetail(mode)).font(.footnote).foregroundStyle(Night.sub)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .frame(minHeight: 58)
                    .background(Night.page, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous).stroke(on ? Night.gold : .clear, lineWidth: 2))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected] : [])
                .accessibilityIdentifier("umrah.mode.\(mode.rawValue)")
            }
        }
        .padding(.bottom, 12)
    }

    /// D152 (owner, 2026-11-27, option «أ»): the owner's picture of the Kaaba and Maqam Ibrahim fills
    /// the top of the big card on the two-rak'ah step only. It is decoration.
    private var maqamPhoto: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                if WaqarLook.shows(.umrahPhoto) {
                    Image("UmrahMaqamIbrahim")
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(24), style: .continuous))
            .padding(.bottom, 8)
            .accessibilityHidden(true)
    }

    private var footer: some View {
        let c = run.counter
        let canUndo = (c?.count ?? 0) > 0 || (c?.pending ?? 0) > 0 || progress.roundsComplete
        let canPlus = c.map { !$0.done } ?? false
        return HStack(spacing: 10) {
            footButton(enabled: canUndo, id: "umrah.undo", action: { live.act { $0.undo() } }) {
                Label(tr("تراجع"), systemImage: "arrow.uturn.backward").font(.callout.weight(.bold))
            }
            footButton(enabled: canPlus, id: "umrah.plus", action: { live.act { $0.plus() } }) {
                Text(verbatim: "+1").font(.system(size: WaqarLook.text(20, .umrah), weight: .bold)).environment(\.layoutDirection, .leftToRight)
            }
            .accessibilityLabel(tr("زد شوطًا"))
            footButton(enabled: true, id: "umrah.modes", action: { sheet = true }) {
                Text(tr("طريقة العدّ")).font(.subheadline.weight(.bold)).foregroundStyle(Night.sub).lineLimit(1).minimumScaleFactor(0.7)
            }
            .layoutPriority(1)
        }
    }

    private func footButton<Content: View>(enabled: Bool, id: String, action: @escaping () -> Void, @ViewBuilder label: () -> Content) -> some View {
        Button(action: action) {
            label()
                .foregroundStyle(Night.text)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Night.surface, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
        .accessibilityIdentifier(id)
    }

    // MARK: - Words

    private var stepLine: String {
        if progress.finished { return tr("اكتملت الخطوات الخمس") }
        return tr("الخطوة {} من 5 · {}", WaqarArabic.digits(progress.step.rawValue + 1), progress.step.fullName)
    }
}
