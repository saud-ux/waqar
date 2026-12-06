import PassKit
import SwiftUI
import WaqarPresentationCore

/// D187, design «أ المطوّر» (owner, 2026-12-06): the seven cards stacked as in Wallet, the card for
/// this moment in front under a «الحين» line. Tapping a card opens it at the top, the others fold into
/// a thin pile under it, and its name, when it is said and Apple's «Add to Apple Wallet» button follow.
/// Tapping the card or the pile closes it. Cards already in Wallet carry «في محفظتك».
struct WaqarWalletCardsScreen: View {
    private typealias P = WaqarHorizonPalette
    private static let green = Color(hex: 0x0A5D4D)
    private let suggestion: (card: WaqarWalletCard, line: String)

    @State private var order: [String]
    @State private var open: String?
    @State private var width: CGFloat = 0
    @State private var pictures: [String: UIImage] = [:]
    @State private var inWallet: Set<String> = []
    @State private var loading: String?
    @State private var failed = false

    init() {
        let snapshot = WaqarWidgetStorage.load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
        let suggestion = WaqarWalletPasses.suggestion(for: WaqarLockAdhkar.section(snapshot: snapshot, at: Date()))
        self.suggestion = suggestion
        _order = State(initialValue: WaqarWalletPasses.cards.map(\.id).filter { $0 != suggestion.card.id } + [suggestion.card.id])
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                nowLine
                stack
                if let id = open, let card = WaqarWalletPasses.card(id) {
                    openInfo(card)
                } else {
                    stackInfo
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .animation(.spring(response: 0.45, dampingFraction: 0.86), value: open)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle("بطاقات المحفظة")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            refreshWallet()
            await WaqarWalletPasses.pictures { id, data in
                if let image = UIImage(data: data) { pictures[id] = image }
            }
        }
        .alert("ما قدرنا نجيب البطاقة", isPresented: $failed) {
            Button("حسنًا", role: .cancel) {}
        } message: {
            Text("تأكد من الإنترنت وحاول مرة ثانية.")
        }
    }

    // MARK: - Parts

    private var nowLine: some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                Circle().fill(Self.green).frame(width: 7, height: 7)
                Text("الحين").font(.footnote.weight(.semibold))
            }
            .foregroundStyle(Self.green)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color(hex: 0xE2EDE8)))
            Text(suggestion.line)
                .font(.subheadline)
                .foregroundStyle(P.muted)
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 12)
        .accessibilityElement(children: .combine)
    }

    private var stack: some View {
        let w = max(width, 1), cardHeight = w * 452 / 720, peek = w * 0.124, slice = w * 0.024
        let rest = order.filter { $0 != open }
        let height = open == nil ? 6 * peek + cardHeight : cardHeight + 16 + 5 * slice + w * 0.07
        return ZStack(alignment: .top) {
            ForEach(Array(order.enumerated()), id: \.element) { index, id in
                if let card = WaqarWalletPasses.card(id) {
                    let y: CGFloat = open == nil ? CGFloat(index) * peek
                        : id == open ? 0 : cardHeight + 16 + CGFloat(rest.firstIndex(of: id) ?? 0) * slice
                    cardFace(card, width: w, height: cardHeight, isFront: open == nil ? index == order.count - 1 : id == open)
                        .scaleEffect(open != nil && id != open ? 0.94 : 1, anchor: .top)
                        .offset(y: y)
                        .zIndex(id == open ? 20 : Double(index))
                        .onTapGesture { tap(id) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(card.name + (inWallet.contains(id) ? "، في محفظتك" : ""))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint(open == nil ? "تفتح البطاقة" : "ترجع للبطاقات السبع")
                        .accessibilityHidden(open != nil && id != open)
                        .accessibilityIdentifier("wallet.card.\(id)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .frame(height: height, alignment: .top)
        // The pile under an opened card is a thin edge of each card: clip the stack's bottom so the
        // last card does not spill over the name and the button. Room is left for the shadows.
        .mask(Rectangle().padding(.horizontal, -30).padding(.top, -40).padding(.bottom, open == nil ? -40 : 0))
        .background(GeometryReader { geometry in
            Color.clear
                .onAppear { width = geometry.size.width }
                .onChange(of: geometry.size.width) { _, new in width = new }
        })
        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: order)
    }

    private func cardFace(_ card: WaqarWalletCard, width: CGFloat, height: CGFloat, isFront: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: width * 0.046, style: .continuous)
        return ZStack(alignment: .top) {
            if let picture = pictures[card.id] {
                Image(uiImage: picture).resizable().scaledToFill()
            } else {
                ZStack(alignment: .topLeading) {
                    Color(hex: card.color)
                    Text(card.name)
                        .font(.headline)
                        .foregroundStyle(Color.white.opacity(0.85))
                        .padding(width * 0.05)
                }
            }
            if isFront && inWallet.contains(card.id) {
                Label("في محفظتك", systemImage: "checkmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Self.green)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.white.opacity(0.94)))
                    .padding(.top, width * 0.026)
            }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .shadow(color: Color(hex: 0x3C2814).opacity(isFront ? 0.24 : 0.16), radius: isFront ? 15 : 8, y: isFront ? 14 : -6)
        .contentShape(shape)
    }

    private var stackInfo: some View {
        VStack(spacing: 12) {
            Text(countLine)
                .font(.subheadline)
                .foregroundStyle(P.muted)
                .padding(.top, 10)
            addButton(id: "all", cards: WaqarWalletPasses.cards)
                .frame(height: 50)
                .accessibilityLabel("أضف البطاقات السبع إلى Apple Wallet")
                .accessibilityIdentifier("wallet.addAll")
            Text("الزر يضيف السبع مرة وحدة. أو اضغط أي بطاقة تفتحها.")
                .font(.footnote)
                .foregroundStyle(P.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .transition(.opacity)
    }

    private func openInfo(_ card: WaqarWalletCard) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(card.name)
                .font(.title2.weight(.bold))
                .foregroundStyle(P.ink)
                .padding(.top, 14)
                .padding(.horizontal, 4)
            Label(card.when, systemImage: "clock")
                .font(.subheadline)
                .foregroundStyle(P.muted)
                .padding(.horizontal, 4)
                .padding(.top, 2)
                .padding(.bottom, 14)
            addButton(id: card.id, cards: [card])
                .frame(height: 50)
                .accessibilityLabel("أضف \(card.name) إلى Apple Wallet")
            if inWallet.contains(card.id) {
                Label("موجودة في محفظتك", systemImage: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Self.green)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
            Button("رجوع للبطاقات السبع") { open = nil }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Self.green)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.top, 6)
                .accessibilityIdentifier("wallet.back")
        }
        .transition(.opacity)
    }

    private var countLine: String {
        switch inWallet.count {
        case 0: return "7 بطاقات من أذكار اليوم والليلة"
        case 7: return "البطاقات السبع كلها في محفظتك"
        case let n: return "\(n) من 7 في محفظتك"
        }
    }

    private func addButton(id: String, cards: [WaqarWalletCard]) -> some View {
        AddPassButton { add(id: id, cards: cards) }
            .opacity(loading == id ? 0.4 : 1)
            .overlay { if loading == id { ProgressView() } }
            .disabled(loading != nil)
    }

    // MARK: - Actions

    private func tap(_ id: String) {
        if open == nil {
            order = order.filter { $0 != id } + [id]
            open = id
        } else {
            open = nil
        }
    }

    private func add(id: String, cards: [WaqarWalletCard]) {
        guard loading == nil else { return }
        loading = id
        Task {
            defer { loading = nil }
            do {
                let passes = try await WaqarWalletPasses.download(cards).map { try PKPass(data: $0) }
                if !WaqarAddPasses.present(passes, onFinish: refreshWallet) { failed = true }
            } catch {
                failed = true
            }
        }
    }

    /// Which cards Wallet holds, from the passes downloaded before. Wallet answers only for passes it
    /// lets this app see; when it does not, no card is marked and nothing else changes.
    private func refreshWallet() {
        let library = PKPassLibrary()
        inWallet = Set(WaqarWalletPasses.cachedPasses().compactMap { entry in
            guard let pass = try? PKPass(data: entry.data), library.containsPass(pass) else { return nil }
            return entry.card.id
        })
    }
}

/// Shows the system sheet with the passes and its «إضافة» button over whatever is on screen, and
/// calls back when it closes.
@MainActor
private final class WaqarAddPasses: NSObject, PKAddPassesViewControllerDelegate {
    private static var current: WaqarAddPasses?
    private let onFinish: () -> Void

    private init(onFinish: @escaping () -> Void) { self.onFinish = onFinish }

    static func present(_ passes: [PKPass], onFinish: @escaping () -> Void) -> Bool {
        guard let controller = PKAddPassesViewController(passes: passes),
              let scene = UIApplication.shared.connectedScenes
                  .compactMap({ $0 as? UIWindowScene })
                  .first(where: { $0.activationState == .foregroundActive }),
              var top = scene.windows.first(where: \.isKeyWindow)?.rootViewController else { return false }
        while let next = top.presentedViewController { top = next }
        let delegate = WaqarAddPasses(onFinish: onFinish)
        controller.delegate = delegate
        current = delegate
        top.present(controller, animated: true)
        return true
    }

    nonisolated func addPassesViewControllerDidFinish(_ controller: PKAddPassesViewController) {
        Task { @MainActor in
            controller.dismiss(animated: true) {
                WaqarAddPasses.current?.onFinish()
                WaqarAddPasses.current = nil
            }
        }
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
