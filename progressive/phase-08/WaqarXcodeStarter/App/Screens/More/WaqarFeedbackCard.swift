import SwiftUI
import UIKit

/// «شاركنا رأيك» in «المزيد» (owner, 2026-11-25, D92): during the beta, people write a suggestion
/// or describe a problem and send it from here, without leaving the app. See `WaqarFeedbackService`
/// for where it goes and exactly what is sent.
struct WaqarFeedbackCard: View {
    private enum Phase: Equatable { case editing, sending, sent, failed }

    @State private var kind: WaqarFeedbackKind = .suggestion
    @State private var message = ""
    @State private var phase: Phase = .editing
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
                    Text("وقار في نسخته التجريبية، واقتراحك أو ملاحظتك تصلنا مباشرة")
                        .font(.caption)
                        .foregroundStyle(P.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if phase == .sent {
                sentView
            } else {
                form
            }
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .waqarHorizonCard(radius: 22)
        .animation(.easeInOut(duration: 0.2), value: phase)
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
            .onChange(of: message) { _, _ in
                if phase == .failed { phase = .editing }
            }

            Text("تُرسل ملاحظتك مع رقم الإصدار ونوع الجهاز فقط، بدون اسمك أو موقعك.")
                .font(.caption2)
                .foregroundStyle(P.muted)
                .fixedSize(horizontal: false, vertical: true)

            if phase == .failed {
                Label("تعذّر الإرسال. تأكد من اتصالك بالإنترنت ثم حاول مرة أخرى.",
                      systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Color(light: 0xB04E2F, dark: 0xF0A07A))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("more.feedback.error")
            }

            Button(action: send) {
                HStack(spacing: 8) {
                    if phase == .sending {
                        ProgressView().tint(P.onAccent)
                    } else {
                        Image(systemName: "paperplane.fill")
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    Text(phase == .sending ? "جارٍ الإرسال…" : "إرسال")
                        .font(.body.weight(.semibold))
                }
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
            Text("وصلت ملاحظتك، شكرًا لك")
                .font(.body.weight(.semibold))
                .accessibilityIdentifier("more.feedback.sent")
            Button("إرسال ملاحظة أخرى") {
                phase = .editing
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
        Task { @MainActor in
            do {
                try await WaqarFeedbackService.send(outgoing)
                message = ""
                kind = .suggestion
                phase = .sent
            } catch {
                phase = .failed
            }
        }
    }
}
