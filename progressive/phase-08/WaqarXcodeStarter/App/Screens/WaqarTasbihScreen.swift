import SwiftUI
import WaqarAdhkarCore
import WaqarPresentationCore
import WaqarWords

/// «التسبيح» (D272), the same page as Android's (D235): the title, the words, the counting circle and «رجوع». Opened from the
/// adhkar page and from its control. The words are the approved «سبحان الله وبحمده» of the morning adhkar (H91), or the
/// panel's choice, a hundred times; the counter starts at zero each time.
struct WaqarTasbihScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var count = 0
    @State private var celebration = 0

    private typealias P = WaqarHorizonPalette
    private static let ring: CGFloat = 170

    /// The words and their count, or nil when the entry is not released.
    static var words: (text: String, target: Int)? {
        guard let catalog = WaqarContentCatalogs.sharedAdhkar else { return nil }
        for id in WaqarLook.ids(.tasbih, own: ["MORNING_H91"]) {
            for section in WaqarAdhkarSection.allCases {
                guard let item = catalog.releasedItems(in: section, verifiedQuranCorpus: false).first(where: { $0.id == id }) else { continue }
                let raw = item.segments?.compactMap(\.text).joined(separator: " ") ?? item.bodyAr ?? ""
                let text = WaqarDhikrPresentation.recitation(from: raw, itemID: item.id, section: section)
                return text.isEmpty ? nil : (text, item.repeatCount)
            }
        }
        return nil
    }

    var body: some View {
        let words = Self.words
        let target = words?.target ?? 100
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                HStack(spacing: 9) {
                    Image("WaqarAppIconSmall")
                        .resizable()
                        .frame(width: 30, height: 30)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .accessibilityHidden(true)
                    Text(tr("التسبيح")).font(.headline.weight(.bold)).foregroundStyle(P.ink)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Text(tr("اضغط وعدّ")).font(.footnote.weight(.semibold)).foregroundStyle(P.muted)
            }
            Spacer(minLength: 16)
            if let words {
                Text(words.text)
                    .font(.system(size: 27))
                    .lineSpacing(16)
                    .minimumScaleFactor(0.5)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(P.ink)
                    .environment(\.layoutDirection, .rightToLeft)
                    .accessibilityIdentifier("tasbih.words")
            }
            Spacer(minLength: 16)
            Button { tap(target) } label: {
                WaqarCounterFace(count: count, target: target, done: count >= target, ring: Self.ring, celebration: celebration)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(weight: .light), trigger: count)
            .sensoryFeedback(.success, trigger: celebration)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(tr("عدّاد {}", tr("التسبيح")))
            .accessibilityValue(tr("{} من {}", WaqarArabic.digits(count), WaqarArabic.digits(target)))
            .accessibilityIdentifier("tasbih.counter")
            Button { dismiss() } label: {
                Text(tr("رجوع"))
                    .font(.callout.weight(.bold))
                    .foregroundStyle(P.ink)
                    .padding(.horizontal, 24)
                    .frame(minHeight: 46)
                    .background(P.track, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 26)
            .accessibilityIdentifier("tasbih.back")
        }
        .padding(.horizontal, 24)
        .padding(.top, 32)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(P.page.ignoresSafeArea())
    }

    /// Once complete, the next tap starts a new hundred.
    private func tap(_ target: Int) {
        count = count >= target ? 0 : count + 1
        if count == target { celebration += 1 }
    }
}

/// A string of beads with its tail, in a 24-point box.
struct WaqarBeadsMark: View {
    var body: some View {
        Canvas { context, size in
            let u = size.width / 24
            func bead(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
                context.fill(Path(ellipseIn: CGRect(x: (x - r) * u, y: (y - r) * u, width: 2 * r * u, height: 2 * r * u)), with: .foreground)
            }
            for index in 0..<10 {
                let angle = Double.pi / 2 + (Double(index) + 0.5) * 2 * Double.pi / 10
                bead(12 + 8 * CGFloat(cos(angle)), 9.6 + 8 * CGFloat(sin(angle)), 1.9)
            }
            bead(12, 19.6, 1.5)
            var tail = Path()
            tail.move(to: CGPoint(x: 12 * u, y: 20 * u))
            tail.addLine(to: CGPoint(x: 12 * u, y: 23.6 * u))
            context.stroke(tail, with: .foreground, style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}
