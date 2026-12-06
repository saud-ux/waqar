import PassKit
import SwiftUI

/// D187: «بطاقات المحفظة», the seven adhkar cards with Apple's own «Add to Apple Wallet» button for
/// each, and one for all seven. The passes come from the cards page (WaqarWalletPasses).
struct WaqarWalletCardsScreen: View {
    private typealias P = WaqarHorizonPalette
    @State private var loading: String?
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("أذكار اليوم والليلة على بطاقات في Apple Wallet، تفتحها متى ما احتجتها حتى بدون إنترنت.")
                    .font(.body)
                    .foregroundStyle(P.muted)
                    .fixedSize(horizontal: false, vertical: true)

                addButton(id: "all", cards: WaqarWalletPasses.cards)
                    .frame(height: 50)
                    .accessibilityLabel("أضف البطاقات السبع إلى Apple Wallet")
                    .accessibilityIdentifier("wallet.addAll")

                ForEach(WaqarWalletPasses.cards) { card in
                    cardRow(card)
                }

                Text("البطاقات مجانية، وما تجمع أي بيانات عنك. تحذفها من Wallet متى ما بغيت.")
                    .font(.footnote)
                    .foregroundStyle(P.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle("بطاقات المحفظة")
        .navigationBarTitleDisplayMode(.inline)
        .alert("ما قدرنا نجيب البطاقة", isPresented: $failed) {
            Button("حسنًا", role: .cancel) {}
        } message: {
            Text("تأكد من الإنترنت وحاول مرة ثانية.")
        }
    }

    private func cardRow(_ card: WaqarWalletCard) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            AsyncImage(url: WaqarWalletPasses.previewURL(card)) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    ZStack(alignment: .topTrailing) {
                        Color(hex: card.color)
                        Text(card.name)
                            .font(.headline)
                            .foregroundStyle(Color.white.opacity(0.9))
                            .padding(16)
                    }
                }
            }
            .aspectRatio(720.0 / 452.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityLabel("بطاقة \(card.name)")

            HStack(spacing: 12) {
                Text(card.name)
                    .font(.headline)
                    .foregroundStyle(P.ink)
                Spacer(minLength: 8)
                addButton(id: card.id, cards: [card])
                    .frame(width: 180, height: 42)
                    .accessibilityLabel("أضف \(card.name) إلى Apple Wallet")
            }
        }
        .padding(12)
        .waqarHorizonCard(radius: 22)
        .accessibilityIdentifier("wallet.card.\(card.id)")
    }

    private func addButton(id: String, cards: [WaqarWalletCard]) -> some View {
        AddPassButton { add(id: id, cards: cards) }
            .opacity(loading == id ? 0.4 : 1)
            .overlay { if loading == id { ProgressView() } }
            .disabled(loading != nil)
    }

    private func add(id: String, cards: [WaqarWalletCard]) {
        guard loading == nil else { return }
        loading = id
        Task {
            defer { loading = nil }
            do {
                let passes = try await WaqarWalletPasses.download(cards).map { try PKPass(data: $0) }
                if !Self.present(passes) { failed = true }
            } catch {
                failed = true
            }
        }
    }
}

extension WaqarWalletCardsScreen {
    /// Shows the system sheet with the passes and its «إضافة» button, over whatever is on screen.
    @MainActor static func present(_ passes: [PKPass]) -> Bool {
        guard let controller = PKAddPassesViewController(passes: passes),
              let scene = UIApplication.shared.connectedScenes
                  .compactMap({ $0 as? UIWindowScene })
                  .first(where: { $0.activationState == .foregroundActive }),
              var top = scene.windows.first(where: \.isKeyWindow)?.rootViewController else { return false }
        while let next = top.presentedViewController { top = next }
        top.present(controller, animated: true)
        return true
    }
}

/// Apple's «Add to Apple Wallet» button (its look and wording are Apple's, in the phone's language).
private struct AddPassButton: UIViewRepresentable {
    let action: () -> Void

    func makeUIView(context: Context) -> PKAddPassButton {
        let button = PKAddPassButton(addPassButtonStyle: .black)
        button.addTarget(context.coordinator, action: #selector(Coordinator.tap), for: .touchUpInside)
        return button
    }

    func updateUIView(_ button: PKAddPassButton, context: Context) {
        context.coordinator.action = action
    }

    func makeCoordinator() -> Coordinator { Coordinator(action: action) }

    final class Coordinator: NSObject {
        var action: () -> Void
        init(action: @escaping () -> Void) { self.action = action }
        @objc func tap() { action() }
    }
}
