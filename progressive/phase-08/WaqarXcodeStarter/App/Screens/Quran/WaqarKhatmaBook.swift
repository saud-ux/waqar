import SwiftUI
import WaqarPresentationCore
import WaqarWords

/// «الختمة» as an open mushaf (owner, 2026-12-20, look «ب»): the user ticks the pages they have read, and the leaf turns
/// when both are ticked. Reading and turning pages in the reader never counts one.
struct WaqarKhatmaBook: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The two pages that lie open together start with the odd one, on the right.
    @State private var right = 1
    @State private var didOpen = false
    @State private var isTurning = false
    /// How far the leaf has gone, 0 to 1.
    @State private var turned = 0.0
    private typealias P = WaqarHorizonPalette
    private static let turning = 0.85

    var body: some View {
        VStack(spacing: 0) {
            summary
            VStack(spacing: 0) {
                book.padding(.top, 18)
                HStack(spacing: 12) {
                    ForEach([right, right + 1], id: \.self) { page in tick(page).frame(maxWidth: .infinity) }
                }
                .frame(maxWidth: 338)
                .padding(.top, 24)
                HStack(spacing: 8) {
                    arrow("chevron.right", label: tr("الصفحتان السابقتان"), isEnabled: right > 1) { right = max(1, right - 2) }
                    Text(tr("علّم الصفحة التي قرأتها"))
                        .font(.subheadline)
                        .foregroundStyle(P.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                    arrow("chevron.left", label: tr("الصفحتان التاليتان"), isEnabled: right < 603) { right = min(603, right + 2) }
                }
                .padding(.top, 16)
            }
            // A mushaf opens from the right in every language.
            .environment(\.layoutDirection, .rightToLeft)
        }
        .onAppear {
            guard !didOpen else { return }
            didOpen = true
            let first = (1...604).first { !session.isKhatmaConfirmed(page: $0) } ?? 604
            right = first.isMultiple(of: 2) ? first - 1 : first
        }
    }

    private var summary: some View {
        let done = session.confirmedPages
        let count = WaqarArabic.digits(done)
        var line = AttributedString(done == 604 ? tr("تمت الختمة") : tr("{} من 604 · بقي {}", count, WaqarArabic.pages(604 - done)))
        if done < 604, let range = line.range(of: count) {
            line[range].font = .body.bold()
            line[range].foregroundColor = P.ink
        }
        return Text(line)
            .font(.subheadline)
            .foregroundStyle(done == 604 ? P.ink : P.muted)
            .multilineTextAlignment(.center)
            .accessibilityIdentifier("khatma.summary")
    }

    // MARK: - The book

    private var book: some View {
        // Twice a page, the edges of the other pages and the cover.
        ViewThatFits(in: .horizontal) {
            openBook(width: 162)
            openBook(width: 138)
            openBook(width: 118)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func openBook(width: CGFloat) -> some View {
        let height = WaqarMushafLeaf.height(forWidth: width)
        let read = session.khatmaFraction
        let under = isTurning && right + 3 <= 604 ? right + 3 : right + 1
        return ZStack {
            HStack(spacing: 0) {
                edges(4 + 9 * (1 - read), height: height)
                Spacer(minLength: 0)
                edges(4 + 9 * read, height: height)
            }
            .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(8)))
            HStack(spacing: 0) {
                side(under, width: width, isRight: false).onTapGesture { toggle(right + 1) }
                side(right, width: width, isRight: true).onTapGesture { toggle(right) }
            }
            if isTurning, right + 2 <= 604 {
                WaqarKhatmaTurningLeaf(turned: turned) {
                    side(right + 1, width: width, isRight: false)
                } back: {
                    side(right + 2, width: width, isRight: true)
                }
                .offset(x: -width / 2)
                .allowsHitTesting(false)
            }
        }
        .frame(width: width * 2 + 14, height: height)
        .padding(EdgeInsets(top: 5, leading: 6, bottom: 8, trailing: 6))
        .background(Color(hex: 0x2B5A3C), in: RoundedRectangle(cornerRadius: WaqarLook.corner(13), style: .continuous))
        .shadow(color: P.shadow.opacity(0.24), radius: 14, y: 8)
    }

    private func side(_ page: Int, width: CGFloat, isRight: Bool) -> some View {
        let outer: CGFloat = 7
        return WaqarMushafLeaf(page: page, width: width)
            .overlay(alignment: isRight ? .leading : .trailing) {
                LinearGradient(colors: [Color(hex: 0x5A461E).opacity(0.22), .clear],
                               startPoint: isRight ? .leading : .trailing, endPoint: isRight ? .trailing : .leading)
                    .frame(width: 12)
            }
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: isRight ? 0 : outer, bottomLeadingRadius: isRight ? 0 : outer,
                                              bottomTrailingRadius: isRight ? outer : 0, topTrailingRadius: isRight ? outer : 0))
            .contentShape(Rectangle())
    }

    /// The other pages under the open two: thicker on the side that has more of them.
    private func edges(_ width: Double, height: CGFloat) -> some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xFBF6E9)))
            for x in stride(from: 0, to: size.width, by: 2.4) {
                context.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)), with: .color(Color(hex: 0xDCCDA6)))
            }
        }
        .frame(width: width.rounded(), height: height)
    }

    // MARK: - Ticks

    private func tick(_ page: Int) -> some View {
        let isDone = session.isKhatmaConfirmed(page: page)
        return Button { toggle(page) } label: {
            HStack(spacing: 9) {
                ZStack {
                    if isDone {
                        Circle().fill(Color(hex: 0xB5873F))
                        Image(systemName: "checkmark").font(.system(size: WaqarLook.text(13, .quran), weight: .bold)).foregroundStyle(.white)
                    } else {
                        Circle().strokeBorder(P.muted.opacity(0.45), lineWidth: 2)
                    }
                }
                .frame(width: 26, height: 26)
                Text(WaqarArabic.digits(page))
                    .font(.body.weight(.bold))
                    .foregroundStyle(P.ink)
            }
            .padding(.horizontal, 18)
            .frame(minWidth: 124, minHeight: 48)
            .background(P.card, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("الصفحة {}", WaqarArabic.digits(page)))
        .accessibilityValue(isDone ? tr("مؤكدة") : tr("غير مؤكدة"))
        .accessibilityAddTraits(.isToggle)
        .accessibilityIdentifier("khatma.tick.\(page)")
    }

    private func toggle(_ page: Int) {
        guard !isTurning, page <= 604 else { return }
        let isDone = session.isKhatmaConfirmed(page: page)
        Task { @MainActor in
            if isDone {
                await session.undoKhatma(page: page)
                return
            }
            await session.confirmKhatma(page: page)
            guard !isTurning, page == right || page == right + 1, right < 603,
                  session.isKhatmaConfirmed(page: right), session.isKhatmaConfirmed(page: right + 1) else { return }
            await turnLeaf()
        }
    }

    private func turnLeaf() async {
        if reduceMotion { right += 2; return }
        turned = 0
        isTurning = true
        // The second tick is seen before the leaf lifts.
        try? await Task.sleep(for: .milliseconds(320))
        withAnimation(.timingCurve(0.45, 0.05, 0.3, 1, duration: Self.turning)) { turned = 1 }
        try? await Task.sleep(for: .seconds(Self.turning))
        right += 2
        isTurning = false
    }

    /// Steps once for a tap, and keeps stepping while it is held.
    private func arrow(_ symbol: String, label: String, isEnabled: Bool, step: @escaping () -> Void) -> some View {
        Button { if !isTurning { step() } } label: {
            Image(systemName: symbol)
                .font(.system(size: WaqarLook.text(18, .quran), weight: .semibold))
                .foregroundStyle(isEnabled ? P.accent : P.muted.opacity(0.4))
                .frame(width: 50, height: 50)
                .background(P.card, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }
}

/// The leaf on its way over the spine, at its right edge. Its back is the next right page.
private struct WaqarKhatmaTurningLeaf<Front: View, Back: View>: View, Animatable {
    var turned: Double
    @ViewBuilder let front: Front
    @ViewBuilder let back: Back

    var animatableData: Double {
        get { turned }
        set { turned = newValue }
    }

    var body: some View {
        ZStack {
            // Seen the right way round once the leaf has gone over.
            if turned < 0.5 { front } else { back.scaleEffect(x: -1) }
        }
        .rotation3DEffect(.degrees(180 * turned), axis: (x: 0, y: 1, z: 0), anchor: .trailing, perspective: 0.35)
    }
}
