import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

/// «شاركنا رأيك» in «المزيد» (owner, 2026-11-25, D92): during the beta, people write a suggestion
/// or describe a problem and send it from here, without leaving the app. See `WaqarFeedbackService`
/// for where it goes and exactly what is sent.
///
/// Sending, D227 «الشعار ينرسم» (48-send-all number 7): the send button shrinks into the sand ground
/// line, the line rises, the logo's two arches grow from their feet and meet at the top, then the logo
/// shrinks up into the sign above the thanks and a check draws inside it. If the send fails, the drawing
/// runs back into the button, the text stays and the error line shows. With Reduce Motion the thanks
/// comes at once.
struct WaqarFeedbackCard: View {
    /// The owner's words from the panel, or the app's own.
    var title: String?
    var subtitle: String?
    private enum Phase: Equatable { case editing, sending, sent, failed }

    // D227 timing, in seconds.
    private static let squeeze = 0.38, rise = 0.38, grow = 1.0, hold = 0.26
    private static let drawn = squeeze + rise + grow + hold
    private static let fly = 0.56, tick = 0.46
    private static let ungrow = 0.65, unrise = 0.26, unsqueeze = 0.26
    /// Logo units to points while it is drawn, and as the sign.
    private static let drawScale: CGFloat = 0.2, signScale: CGFloat = 0.112
    private static let space = "more.feedback.area"

    @State private var kind: WaqarFeedbackKind = .suggestion
    @State private var message = ""
    @State private var phase: Phase = .editing
    /// When the logo started drawing, when it started running back (a failed note), and when it
    /// started landing above the thanks. All nil when nothing moves.
    @State private var drawingSince: Date?
    @State private var backSince: Date?
    @State private var landingSince: Date?
    /// The form fades while the button becomes the ground line.
    @State private var formDimmed = false
    @State private var wordsShown = true
    @State private var shakes = 0
    @State private var buttonFrame: CGRect = .zero
    @State private var signFrame: CGRect = .zero
    @State private var formHeight: CGFloat = 0
    /// D183: the notes sent from this phone, for the «ملاحظاتي» row.
    @ObservedObject private var myFeedback = WaqarMyFeedback.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private typealias P = WaqarHorizonPalette

    private var feedback: WaqarFeedback {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return WaqarFeedback(kind: kind, message: message,
                             appVersion: "\(version) (\(build))",
                             osVersion: UIDevice.current.systemVersion,
                             device: WaqarFeedbackService.deviceModel)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "bubble.left.and.text.bubble.right.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 38, height: 38)
                    .background(LinearGradient(colors: [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title ?? tr("شاركنا رأيك")).font(.body.weight(.semibold))
                    Text(subtitle ?? tr("وقار في نسخته التجريبية، ورأيك يساعدنا على تحسينه"))
                        .font(.caption)
                        .foregroundStyle(P.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ZStack {
                if phase == .sent {
                    sentView
                        .transition(.opacity)
                } else {
                    form
                        .opacity(formDimmed ? 0 : 1)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { formHeight = $0 }
                        .transition(.opacity)
                }
            }
            // The thanks keeps the form's height, so the logo lands where it was drawn.
            .frame(maxWidth: .infinity, minHeight: thanksHeight)
            .coordinateSpace(.named(Self.space))
            .overlay { sendDrawing }

            // D183 (owner, 2026-12-03): once a note is sent, «ملاحظاتي» under the form opens the
            // notes with their status. Outside, only «جديد» when a status changed since the last look.
            if !myFeedback.notes.isEmpty {
                Divider().overlay(P.track)
                NavigationLink { WaqarMyFeedbackView() } label: {
                    HStack(spacing: 8) {
                        Text(tr("ملاحظاتي")).font(.body.weight(.semibold))
                        if myFeedback.hasUpdate {
                            Text(tr("جديد"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 1)
                                .background(Color(light: 0xD94B3D, dark: 0xC9473A), in: Capsule())
                                .accessibilityIdentifier("more.myFeedback.new")
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(P.muted)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(myFeedback.hasUpdate ? tr("ملاحظاتي، فيها جديد") : tr("ملاحظاتي"))
                .accessibilityIdentifier("more.myFeedback")
            }
        }
        .task { await myFeedback.refresh() }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .waqarHorizonCard(radius: 22)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(tr("نوع الملاحظة"), selection: $kind) {
                ForEach(WaqarFeedbackKind.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("more.feedback.kind")

            ZStack(alignment: .topLeading) {
                if message.isEmpty {
                    Text(kind.placeholder)
                        .font(.body)
                        .foregroundStyle(P.muted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                WaqarRTLTextView(text: $message, identifier: "more.feedback.field",
                                 accessibilityLabel: kind.placeholder,
                                 transform: WaqarFeedback.clamp)
            }
            .frame(minHeight: 120, maxHeight: 180)
            .background(P.chip, in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
            .onChange(of: message) { _, _ in
                if phase == .failed { phase = .editing }
            }

            if phase == .failed {
                Label(tr("لم تُرسل، تأكد من الإنترنت وجرّب مرة أخرى"),
                      systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Color(light: 0xB04E2F, dark: 0xF0A07A))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("more.feedback.error")
            }

            Button(action: send) {
                Text(tr("إرسال"))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(P.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(P.accent.opacity(canSend ? 1 : 0.4),
                                in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            // While it is drawn as the ground line, the real button is not there.
            .opacity(drawingSince == nil ? 1 : 0)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { buttonFrame = $0 }
            // A failed note: the button shakes once the drawing is back in it.
            .keyframeAnimator(initialValue: CGFloat(0), trigger: shakes) { content, x in
                content.offset(x: x)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(-7, duration: 0.09)
                    LinearKeyframe(6, duration: 0.09)
                    LinearKeyframe(-4, duration: 0.09)
                    LinearKeyframe(0, duration: 0.09)
                }
            }
            .accessibilityIdentifier("more.feedback.send")
        }
    }

    private var sentView: some View {
        VStack(spacing: 8) {
            // D227: the logo, drawn by `sendDrawing`, lands here as the sign above the thanks.
            Color.clear
                .frame(width: 56, height: 56)
                .padding(.bottom, 4)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { signFrame = $0 }
                .accessibilityHidden(true)
            // D176: the owner's wording. D227: the line «نقرأ كل ملاحظة بأنفسنا» is gone.
            Text(tr("وصلتنا ملاحظتك، جزاك الله خيرًا"))
                .font(.body.weight(.semibold))
                .multilineTextAlignment(.center)
                .opacity(wordsShown ? 1 : 0)
                .accessibilityIdentifier("more.feedback.sent")
            Button(tr("إرسال ملاحظة أخرى")) {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { phase = .editing }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(P.accent)
            .opacity(wordsShown ? 1 : 0)
            .accessibilityIdentifier("more.feedback.another")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var thanksHeight: CGFloat? {
        guard phase == .sent else { return nil }
        return formHeight > 0 ? formHeight : 240
    }

    /// D227 «الشعار ينرسم»: the button, the ground line and the logo, drawn over the form and the thanks.
    private var sendDrawing: some View {
        // Read here, not inside the Canvas, so a change redraws it.
        let scene = SendScene(sent: phase == .sent, drawingSince: drawingSince, backSince: backSince,
                              landingSince: landingSince, button: buttonFrame, sign: signFrame)
        return TimelineView(.animation(paused: scene.drawingSince == nil && scene.landingSince == nil)) { timeline in
            Canvas { context, size in
                drawSend(scene, in: context, size: size, now: timeline.date)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func drawSend(_ s: SendScene, in context: GraphicsContext, size: CGSize, now: Date) {
        typealias M = WaqarSendMark
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        if s.sent, s.drawingSince == nil {
            guard s.sign != .zero else { return }
            let sign = CGPoint(x: s.sign.midX, y: s.sign.midY - 5)
            let since = s.landingSince.map { now.timeIntervalSince($0) } ?? (Self.fly + Self.tick)
            if since < Self.fly {
                let m = M.inOut(CGFloat(max(since, 0) / Self.fly))
                let at = CGPoint(x: center.x + (sign.x - center.x) * m, y: center.y + (sign.y - center.y) * m)
                M.draw(in: context, center: at, scale: Self.drawScale + (Self.signScale - Self.drawScale) * m,
                       outerGrown: 1, innerGrown: 1, check: 0)
            } else {
                let u = M.easeOut(CGFloat(min((since - Self.fly) / Self.tick, 1)))
                M.draw(in: context, center: sign, scale: Self.signScale * (1 + 0.1 * sin(.pi * u)),
                       outerGrown: 1, innerGrown: 1, check: u)
            }
            return
        }
        guard let since = s.drawingSince else { return }
        let t = drawingTime(since: since, back: s.backSince, now: now)
        guard t > 0 else { return }
        let button = s.button
        if t < Self.squeeze {
            let q = M.inOut(CGFloat(t / Self.squeeze))
            let w = button.width + (90 - button.width) * q
            let h = button.height + (4 - button.height) * q
            let rect = CGRect(x: button.midX - w / 2, y: button.midY - h / 2, width: w, height: h)
            let shape = RoundedRectangle(cornerRadius: 14 + (2 - 14) * q, style: .continuous).path(in: rect)
            context.fill(shape, with: .color(mix(P.accent, M.sand, q, in: context.environment)))
            let word = min(max(1 - q * 2.5, 0), 1)
            if word > 0 {
                var c = context
                c.opacity = Double(word)
                c.draw(Text(tr("إرسال")).font(.body.weight(.semibold)).foregroundStyle(P.onAccent),
                       at: CGPoint(x: button.midX, y: button.midY), anchor: .center)
            }
        } else if t < Self.squeeze + Self.rise {
            let q = M.inOut(CGFloat((t - Self.squeeze) / Self.rise))
            let x = button.midX
            let y = button.midY + (center.y + M.groundY * Self.drawScale - button.midY) * q
            var line = Path()
            line.move(to: CGPoint(x: x - 42, y: y))
            line.addQuadCurve(to: CGPoint(x: x + 42, y: y), control: CGPoint(x: x, y: y - 6 * q))
            context.stroke(line, with: .color(M.sand), style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
        } else {
            let p = CGFloat(min((t - Self.squeeze - Self.rise) / Self.grow, 1))
            M.draw(in: context, center: center, scale: Self.drawScale,
                   outerGrown: min(max(p * 1.35, 0), 1), innerGrown: min(max(p * 1.35 - 0.35, 0), 1), check: 0)
        }
    }

    /// Seconds along the drawing (0 to `drawn`); a failed note runs it back, faster.
    private func drawingTime(since: Date, back: Date?, now: Date) -> Double {
        guard let back else { return min(now.timeIntervalSince(since), Self.drawn) }
        let e = now.timeIntervalSince(back)
        let grown = Self.squeeze + Self.rise
        if e < Self.ungrow { return grown + Self.grow * (1 - e / Self.ungrow) }
        if e < Self.ungrow + Self.unrise { return Self.squeeze + Self.rise * (1 - (e - Self.ungrow) / Self.unrise) }
        return max(Self.squeeze * (1 - (e - Self.ungrow - Self.unrise) / Self.unsqueeze), 0)
    }

    /// What the drawing needs, taken when the view updates.
    private struct SendScene {
        var sent: Bool
        var drawingSince, backSince, landingSince: Date?
        var button, sign: CGRect
    }

    private func mix(_ a: Color, _ b: Color, _ t: CGFloat, in environment: EnvironmentValues) -> Color {
        let x = a.resolve(in: environment), y = b.resolve(in: environment)
        let f = Float(t)
        return Color(Color.Resolved(colorSpace: .sRGBLinear, red: x.red + (y.red - x.red) * f, green: x.green + (y.green - x.green) * f,
                                    blue: x.blue + (y.blue - x.blue) * f, opacity: 1))
    }

    private var canSend: Bool { phase != .sending && feedback.canSend }

    private func send() {
        guard canSend else { return }
        let outgoing = feedback
        // Close the keyboard so the result is visible.
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        phase = .sending
        // D227: with Reduce Motion nothing is drawn and the thanks comes at once.
        let animated = !reduceMotion
        let started = Date()
        if animated {
            backSince = nil
            drawingSince = started
            withAnimation(Self.inOutCurve(Self.squeeze)) { formDimmed = true }
        }
        Task { @MainActor in
            do {
                try await WaqarFeedbackService.send(outgoing)
                myFeedback.record(outgoing)
                if animated {
                    // The logo finishes drawing and holds, then lands above the thanks.
                    await Self.sleep(until: started.addingTimeInterval(Self.drawn))
                }
                // Cleared only now, so the form keeps its height under the drawing.
                message = ""
                kind = .suggestion
                if animated {
                    let landing = Date()
                    wordsShown = false
                    landingSince = landing
                    drawingSince = nil
                    phase = .sent
                    formDimmed = false
                    // The words come in a little after the logo leaves.
                    withAnimation(.easeInOut(duration: 0.4).delay(0.42)) { wordsShown = true }
                    await Self.sleep(until: landing.addingTimeInterval(Self.fly + Self.tick))
                    if landingSince == landing { landingSince = nil }
                } else {
                    phase = .sent
                }
            } catch {
                if animated {
                    // As in the design: the logo finishes, then runs back into the button.
                    await Self.sleep(until: started.addingTimeInterval(Self.drawn))
                    let back = Date()
                    backSince = back
                    await Self.sleep(until: back.addingTimeInterval(Self.ungrow + Self.unrise))
                    withAnimation(Self.inOutCurve(Self.unsqueeze)) { formDimmed = false }
                    await Self.sleep(until: back.addingTimeInterval(Self.ungrow + Self.unrise + Self.unsqueeze))
                    drawingSince = nil
                    backSince = nil
                }
                // The text stays, ready to send again; the error line shows.
                phase = .failed
                if animated { shakes += 1 }
            }
        }
    }

    /// The design's cubic in-out.
    private static func inOutCurve(_ duration: Double) -> Animation {
        .timingCurve(0.65, 0, 0.35, 1, duration: duration)
    }

    private static func sleep(until date: Date) async {
        let wait = date.timeIntervalSinceNow
        if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
    }
}
