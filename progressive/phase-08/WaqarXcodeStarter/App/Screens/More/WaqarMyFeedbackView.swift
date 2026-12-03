import SwiftUI

/// «ملاحظاتي» (owner, 2026-12-03, D183): the notes sent from this phone, newest first, each with
/// where it is: «وصلت ← قيد المعالجة ← تمت», or «اطّلعنا عليها» for a note the owner set aside.
/// A note whose status changed since the last visit is outlined once; opening the page marks it seen.
struct WaqarMyFeedbackView: View {
    @ObservedObject private var store = WaqarMyFeedback.shared
    /// The notes that were new when the page opened, outlined for this visit only.
    @State private var highlighted: Set<UUID> = []
    private typealias P = WaqarHorizonPalette

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                if store.notes.isEmpty {
                    Text("لم ترسل ملاحظات بعد.")
                        .font(.body)
                        .foregroundStyle(P.muted)
                        .padding(.top, 40)
                } else {
                    ForEach(store.notes) { note in
                        card(note)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle("ملاحظاتي")
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
        .refreshable { await store.refresh(force: true) }
        .task {
            highlighted = Set(store.notes.filter(\.hasUpdate).map(\.reference))
            await store.refresh(force: true)
            highlighted.formUnion(store.notes.filter(\.hasUpdate).map(\.reference))
            store.markSeen()
        }
        .accessibilityIdentifier("more.myFeedback.page")
    }

    private func card(_ note: WaqarSentFeedback) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(note.kind == WaqarFeedbackKind.problem.rawValue ? Color(light: 0xC4574A, dark: 0xF0A07A) : P.gold)
                        .frame(width: 8, height: 8)
                    Text(note.kindTitle).font(.subheadline.weight(.bold))
                }
                Spacer(minLength: 8)
                Text(note.sentAt, format: .dateTime.day().month(.abbreviated).hour().minute())
                    .font(.caption)
                    .foregroundStyle(P.muted)
            }
            Text(note.message)
                .font(.body)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let step = note.status.step {
                progress(step)
            } else {
                Text("اطّلعنا عليها، شكرًا لك.")
                    .font(.footnote)
                    .foregroundStyle(P.muted)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(P.chip, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .foregroundStyle(P.ink)
        .padding(16)
        .waqarHorizonCard(radius: 22)
        .overlay {
            if highlighted.contains(note.reference) {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color(light: 0xD94B3D, dark: 0xF07A6E).opacity(0.45), lineWidth: 2)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue("الحالة: \(note.status.title)")
        .accessibilityIdentifier("more.myFeedback.note")
    }

    /// «وصلت ← قيد المعالجة ← تمت», filled up to the note's step; green once done.
    private func progress(_ step: Int) -> some View {
        let tint = step == 2 ? Color(light: 0x2C6B45, dark: 0x84CFA0) : P.accent
        return HStack(spacing: 6) {
            ForEach(Array(WaqarFeedbackStatus.steps.enumerated()), id: \.offset) { index, title in
                if index > 0 {
                    Capsule()
                        .fill(index <= step ? tint : P.track)
                        .frame(height: 3)
                        .frame(maxWidth: .infinity)
                }
                HStack(spacing: 5) {
                    Circle()
                        .fill(index <= step ? tint : P.card)
                        .overlay(Circle().stroke(index <= step ? tint : P.track, lineWidth: 2))
                        .frame(width: 12, height: 12)
                    Text(title)
                        .font(.caption.weight(index <= step ? .semibold : .regular))
                        .foregroundStyle(index <= step ? P.ink : P.muted)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
        .accessibilityHidden(true)
    }
}
