import SwiftUI
import UIKit

/// «شاركنا رأيك» in «المزيد» (owner, 2026-11-25, D92): during the beta, people write a suggestion
/// or describe a problem and send it from here, without leaving the app. See `WaqarFeedbackService`
/// for where it goes and exactly what is sent.
///
/// Sending, option «د» (owner, 2026-11-25): there is no «جارٍ الإرسال» state on the button; the note
/// itself rises and fades as it is sent, then the thanks slides up in its place. If the send fails,
/// the note comes back down with the text kept. With Reduce Motion the change is immediate.
struct WaqarFeedbackCard: View {
    private enum Phase: Equatable { case editing, sending, sent, failed }

    @State private var kind: WaqarFeedbackKind = .suggestion
    @State private var message = ""
    @State private var phase: Phase = .editing
    /// The note box is on its way up (option «د»).
    @State private var noteLifted = false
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
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("شاركنا رأيك").font(.body.weight(.semibold))
                    Text("وقار في نسخته التجريبية، ورأيك يساعدنا نحسّنه")
                        .font(.caption)
                        .foregroundStyle(P.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if phase == .sent {
                sentView
                    .transition(.offset(y: 24).combined(with: .opacity))
            } else {
                form
                    .transition(.opacity)
            }

            // D183 (owner, 2026-12-03): once a note is sent, «ملاحظاتي» under the form opens the
            // notes with their status. Outside, only «جديد» when a status changed since the last look.
            if !myFeedback.notes.isEmpty {
                Divider().overlay(P.track)
                NavigationLink { WaqarMyFeedbackView() } label: {
                    HStack(spacing: 8) {
                        Text("ملاحظاتي").font(.body.weight(.semibold))
                        if myFeedback.hasUpdate {
                            Text("جديد")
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
                .accessibilityLabel(myFeedback.hasUpdate ? "ملاحظاتي، فيها جديد" : "ملاحظاتي")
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
            Picker("نوع الملاحظة", selection: $kind) {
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
            .background(P.chip, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            // Option «د»: the note rises and fades as it is sent.
            .scaleEffect(noteLifted ? 0.85 : 1)
            .offset(y: noteLifted ? -90 : 0)
            .opacity(noteLifted ? 0 : 1)
            .zIndex(1)
            .onChange(of: message) { _, _ in
                if phase == .failed { phase = .editing }
            }

            if phase == .failed {
                Label("لم تُرسل، تأكد من الإنترنت وجرّب مرة أخرى",
                      systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Color(light: 0xB04E2F, dark: 0xF0A07A))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("more.feedback.error")
            }

            Button(action: send) {
                Text("إرسال")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(P.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(P.accent.opacity(canSend ? 1 : 0.4),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityIdentifier("more.feedback.send")
        }
    }

    private var sentView: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 36))
                .foregroundStyle(P.accent)
                .accessibilityHidden(true)
            // D176: the owner's wording, a thank-you and a line saying every note is read.
            Text("وصلتنا ملاحظتك، جزاك الله خيرًا")
                .font(.body.weight(.semibold))
                .accessibilityIdentifier("more.feedback.sent")
            Text("نقرأ كل ملاحظة بأنفسنا")
                .font(.footnote)
                .foregroundStyle(P.muted)
            Button("إرسال ملاحظة أخرى") {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { phase = .editing }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(P.accent)
            .accessibilityIdentifier("more.feedback.another")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var canSend: Bool { phase != .sending && feedback.canSend }

    private func send() {
        guard canSend else { return }
        let outgoing = feedback
        // Close the keyboard so the result is visible.
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        phase = .sending
        let flight = 0.6
        withAnimation(reduceMotion ? nil : .timingCurve(0.5, 0, 0.75, 0, duration: flight)) { noteLifted = true }
        let started = Date()
        Task { @MainActor in
            do {
                try await WaqarFeedbackService.send(outgoing)
                myFeedback.record(outgoing)
                // Let the note finish leaving before the thanks comes in.
                let remaining = flight - Date().timeIntervalSince(started)
                if !reduceMotion, remaining > 0 {
                    try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
                }
                message = ""
                kind = .suggestion
                withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.72)) { phase = .sent }
                noteLifted = false
            } catch {
                // The note comes back with its text, ready to send again.
                withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.7)) {
                    noteLifted = false
                    phase = .failed
                }
            }
        }
    }
}
