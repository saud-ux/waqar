import PassKit
import SwiftUI
import WaqarPresentationCore
import WaqarWords

/// D225, design «و · بطاقة كبيرة والباقي تحتها» (owner, 2026-12-21); D187 otherwise unchanged. The
/// card for this moment is large at the top (the same windows as D185), with «أضف هذي» under it, or
/// «في محفظتك» once Wallet holds it. The six others are coloured squares two by two under it, each
/// with its symbol, a «+» (a tick once it is in Wallet), its name and when it is said. A tap on a
/// square makes it the large card, and the large one takes the square's place. At the foot, how many
/// are left and Apple's «Add to Apple Wallet» button for them, or «افتح المحفظة» once all seven are in.
struct WaqarWalletCardsScreen: View {
    private typealias P = WaqarHorizonPalette
    private static let ok = Color(light: 0x0A5D4D, dark: 0x8FD0AE)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var big: String
    @State private var squares: [String]
    /// The large card that has just stepped down: it passes over the other squares on its way.
    @State private var leaving: String?
    @State private var width: CGFloat = 0
    @State private var pictures: [String: UIImage] = [:]
    @State private var inWallet: Set<String> = []
    @State private var loading: String?
    @State private var failed = false
    /// D243: the panel's list (names, «متى», colours, order, hiding), followed while the page is open.
    @ObservedObject private var panel = WaqarPanel.shared

    init() {
        let snapshot = WaqarWidgetStorage.load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
        let suggestion = WaqarWalletPasses.suggestion(for: WaqarLockAdhkar.section(snapshot: snapshot, at: Date()))
        let ids = WaqarPanel.shared.config.walletCards.map(\.id)
        let first = ids.contains(suggestion.card.id) ? suggestion.card.id : ids.first ?? suggestion.card.id
        _big = State(initialValue: first)
        _squares = State(initialValue: ids.filter { $0 != first })
    }

    private var list: [WaqarWalletCard] { panel.config.walletCards }
    private func listed(_ id: String) -> WaqarWalletCard? { list.first { $0.id == id } }

    var body: some View {
        ScrollView {
            cards
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 14)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { foot }
        .background(P.page.ignoresSafeArea())
        .navigationTitle(tr("بطاقات المحفظة"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            refreshWallet()
            await WaqarWalletPasses.pictures { id, data in
                if let image = UIImage(data: data) { pictures[id] = image }
            }
        }
        .onChange(of: list.map(\.id)) { _, ids in arrange(ids) }
        .alert(tr("ما قدرنا نجيب البطاقة"), isPresented: $failed) {
            Button(tr("حسنًا"), role: .cancel) {}
        } message: {
            Text(tr("تأكد من الإنترنت وحاول مرة ثانية."))
        }
    }

    // MARK: - Parts

    /// Laid out left to right, as in the design, so the offsets mean the same in every language; the
    /// first square is on the reading side, and every card's own content follows the app's direction.
    private var cards: some View {
        let w = max(width, 1), bigHeight = w * 452 / 720, squareWidth = (w - 10) / 2, top = bigHeight + 32
        let rightToLeft = LayoutDirection.waqar == .rightToLeft
        let rows = (squares.count + 1) / 2
        return ZStack(alignment: .topLeading) {
            ForEach(list) { card in
                let slot = squares.firstIndex(of: card.id)
                let isBig = card.id == big
                let firstColumn = (slot ?? 0) % 2 == 0
                let x: CGFloat = isBig || firstColumn != rightToLeft ? 0 : squareWidth + 10
                let y: CGFloat = isBig ? 0 : top + CGFloat((slot ?? 0) / 2) * 98
                let size: CGSize = isBig ? CGSize(width: w, height: bigHeight) : CGSize(width: squareWidth, height: 88)
                let label: String = card.shownName + (inWallet.contains(card.id) ? tr("، في محفظتك") : "")
                face(card, isBig: isBig, size: size)
                    .environment(\.layoutDirection, .waqar)
                    .offset(x: x, y: y)
                    .zIndex(isBig ? 5 : card.id == leaving ? 4 : 1)
                    .onTapGesture { swap(card.id) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
                    .accessibilityAddTraits(isBig ? [] : .isButton)
                    .accessibilityHint(isBig ? "" : tr("تكبر البطاقة"))
                    .accessibilityActions {
                        if !isBig && !inWallet.contains(card.id) {
                            Button(tr("أضف {} إلى Apple Wallet", card.shownName)) { add(id: card.id, cards: [card]) }
                        }
                    }
                    .accessibilityIdentifier("wallet.card.\(card.id)")
            }
            if let card = listed(big) {
                pill(card)
                    .environment(\.layoutDirection, .waqar)
                    .frame(width: w)
                    .offset(y: bigHeight - 11)
                    .zIndex(6)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(maxWidth: .infinity, minHeight: top + CGFloat(max(rows - 1, 0)) * 98 + (rows > 0 ? 88 : 0), alignment: .top)
        .background(GeometryReader { geometry in
            Color.clear
                .onAppear { width = geometry.size.width }
                .onChange(of: geometry.size.width) { _, new in width = new }
        })
    }

    /// The large card shows its picture; a square shows its own small face over it, and the two
    /// cross-fade while the card grows or shrinks.
    private func face(_ card: WaqarWalletCard, isBig: Bool, size: CGSize) -> some View {
        let shape = RoundedRectangle(cornerRadius: isBig ? size.width * 0.07 : 18, style: .continuous)
        return ZStack(alignment: .topLeading) {
            Color(hex: card.color)
            if let picture = pictures[card.id] {
                Image(uiImage: picture)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height, alignment: .top)
                    // Some pictures have a few pixels left ivory at an edge; a small zoom hides them.
                    .scaleEffect(1.02, anchor: .top)
                    .opacity(isBig ? 1 : 0)
            } else {
                Text(card.shownName)
                    .font(.headline)
                    .foregroundStyle(Color.white.opacity(0.85))
                    .padding(18)
                    .opacity(isBig ? 1 : 0)
            }
            square(card)
                .opacity(isBig ? 0 : 1)
                .allowsHitTesting(!isBig)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.white.opacity(isBig ? 0 : 0.1), lineWidth: 1))
        .shadow(color: Color(hex: 0x32230F).opacity(isBig ? 0.26 : 0.2), radius: isBig ? 15 : 8, y: isBig ? 14 : 5)
        .contentShape(shape)
    }

    private func square(_ card: WaqarWalletCard) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                WaqarWalletSymbol(id: card.id)
                    .frame(width: 23, height: 23)
                Spacer(minLength: 0)
                mark(card)
            }
            Spacer(minLength: 0)
            Text(card.shownName)
                .font(.callout.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(card.shownWhen)
                .font(.footnote)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(.white)
        .padding(.leading, 13)
        .padding(.trailing, 11)
        .padding(.top, 11)
        .padding(.bottom, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(hex: card.color))
    }

    /// «+» adds the card to Wallet; once it is there, a white tick, and a tap on it makes the card
    /// large like a tap anywhere else on the square.
    @ViewBuilder
    private func mark(_ card: WaqarWalletCard) -> some View {
        if inWallet.contains(card.id) {
            Image(systemName: "checkmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color(hex: card.color))
                .frame(width: 27, height: 27)
                .background(Circle().fill(Color.white))
        } else {
            Button { add(id: card.id, cards: [card]) } label: {
                ZStack {
                    if loading == card.id {
                        ProgressView().tint(.white).controlSize(.small)
                    } else {
                        Circle().strokeBorder(Color.white.opacity(0.75), lineWidth: 1.8)
                        Image(systemName: "plus").font(.system(size: 13, weight: .bold))
                    }
                }
                .frame(width: 27, height: 27)
                // A 43-point target that takes only the circle's room.
                .padding(8)
                .contentShape(Rectangle())
                .padding(-8)
            }
            .buttonStyle(.plain)
            .disabled(loading != nil)
        }
    }

    /// Under the large card: «أضف هذي», or «في محفظتك», which opens the card in Wallet.
    private func pill(_ card: WaqarWalletCard) -> some View {
        let has = inWallet.contains(card.id)
        return Button {
            if has { openInWallet(card) } else { add(id: card.id, cards: [card]) }
        } label: {
            HStack(spacing: 6) {
                if loading == card.id {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: has ? "checkmark" : "plus").font(.system(size: 13, weight: .bold))
                }
                Text(has ? tr("في محفظتك") : tr("أضف هذي"))
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(has ? Self.ok : P.ink)
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(Capsule().fill(P.card))
            .shadow(color: Color(hex: 0x281E0A).opacity(0.25), radius: 6, y: 3)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(loading != nil)
        .accessibilityLabel(has ? card.shownName + tr("، في محفظتك") : tr("أضف {} إلى Apple Wallet", card.shownName))
        .accessibilityHint(has ? tr("تفتح البطاقة في المحفظة") : "")
        .accessibilityIdentifier("wallet.pill")
    }

    private var foot: some View {
        let missing = list.filter { !inWallet.contains($0.id) }
        return VStack(spacing: 0) {
            if missing.isEmpty {
                Label(list.count == 7 ? tr("البطاقات السبع في محفظتك") : tr("البطاقات كلها في محفظتك"), systemImage: "checkmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Self.ok)
                    .frame(maxWidth: .infinity, minHeight: 30)
                Button {
                    if let card = listed(big) { openInWallet(card) }
                } label: {
                    Text(tr("افتح المحفظة"))
                        .font(.callout.weight(.bold))
                        .foregroundStyle(P.ink)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(P.card))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(P.ink.opacity(0.12), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("wallet.openWallet")
            } else {
                Text(Self.missingLine(missing.count))
                    .font(.subheadline)
                    .foregroundStyle(P.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 30)
                addButton(id: "all", cards: missing)
                    .frame(height: 50)
                    .accessibilityLabel(missing.count == 7 ? tr("أضف البطاقات السبع إلى Apple Wallet") : tr("أضف البطاقات الباقية إلى Apple Wallet"))
                    .accessibilityIdentifier("wallet.addAll")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(P.page)
    }

    /// The line above the button: how many cards are not in Wallet yet.
    static func missingLine(_ count: Int) -> String {
        switch count {
        case 7: return tr("السبع تنضاف مرة وحدة")
        case 1: return tr("باقي بطاقة وحدة")
        case 2: return tr("باقي بطاقتين، تنضاف مرة وحدة")
        default: return tr("باقي {} بطاقات، تنضاف مرة وحدة", count)
        }
    }

    private func addButton(id: String, cards: [WaqarWalletCard]) -> some View {
        AddPassButton { add(id: id, cards: cards) }
            .opacity(loading == id ? 0.4 : 1)
            .overlay { if loading == id { ProgressView() } }
            .disabled(loading != nil)
    }

    // MARK: - Actions

    /// D243: the panel's list changed while the page is open: the large card stays if it is still listed.
    private func arrange(_ ids: [String]) {
        if !ids.contains(big), let first = ids.first { big = first }
        squares = ids.filter { $0 != big }
    }

    /// A square changes places with the large card; the large card itself does nothing.
    private func swap(_ id: String) {
        guard let slot = squares.firstIndex(of: id) else { return }
        withAnimation(reduceMotion ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.45)) {
            leaving = big
            squares[slot] = big
            big = id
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

    /// Opens the card in Wallet, from the pass downloaded before. If Wallet does not hand it over,
    /// nothing happens.
    private func openInWallet(_ card: WaqarWalletCard) {
        guard let entry = WaqarWalletPasses.cachedPasses().first(where: { $0.card.id == card.id }),
              let pass = try? PKPass(data: entry.data),
              let held = PKPassLibrary().pass(withPassTypeIdentifier: pass.passTypeIdentifier, serialNumber: pass.serialNumber),
              let url = held.passURL else { return }
        UIApplication.shared.open(url)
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

/// A card's line symbol in white, exactly as the design draws it (page 46 «و», same paths as Android).
private struct WaqarWalletSymbol: View {
    let id: String

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width, geo.size.height) / 24
            WaqarWalletSymbol.path(id)
                .applying(CGAffineTransform(scaleX: scale, y: scale))
                .stroke(Color.white, style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }

    /// The seven symbols drawn from the design's own 24×24 paths (page 46 «و»), like Android's WalletCards.kt.
    static func path(_ id: String) -> Path {
        var p = Path()
        switch id {
        case "kursi":
            p.move(to: CGPoint(x: 12, y: 6.5))
            p.addCurve(to: CGPoint(x: 3.5, y: 5), control1: CGPoint(x: 9.5, y: 4.8), control2: CGPoint(x: 6.5, y: 4.5))
            p.addLine(to: CGPoint(x: 3.5, y: 18))
            p.addCurve(to: CGPoint(x: 12, y: 19.5), control1: CGPoint(x: 6.5, y: 17.5), control2: CGPoint(x: 9.5, y: 17.8))
            p.addCurve(to: CGPoint(x: 20.5, y: 18), control1: CGPoint(x: 14.5, y: 17.8), control2: CGPoint(x: 17.5, y: 17.5))
            p.addLine(to: CGPoint(x: 20.5, y: 5))
            p.addCurve(to: CGPoint(x: 12, y: 6.5), control1: CGPoint(x: 17.5, y: 4.5), control2: CGPoint(x: 14.5, y: 4.8))
            p.closeSubpath()
            p.move(to: CGPoint(x: 12, y: 6.5))
            p.addLine(to: CGPoint(x: 12, y: 19.5))
        case "morning":
            p.move(to: CGPoint(x: 8, y: 12))
            p.addCurve(to: CGPoint(x: 12, y: 16), control1: CGPoint(x: 8, y: 14.209), control2: CGPoint(x: 9.791, y: 16))
            p.addCurve(to: CGPoint(x: 16, y: 12), control1: CGPoint(x: 14.209, y: 16), control2: CGPoint(x: 16, y: 14.209))
            p.addCurve(to: CGPoint(x: 12, y: 8), control1: CGPoint(x: 16, y: 9.791), control2: CGPoint(x: 14.209, y: 8))
            p.addCurve(to: CGPoint(x: 8, y: 12), control1: CGPoint(x: 9.791, y: 8), control2: CGPoint(x: 8, y: 9.791))
            p.move(to: CGPoint(x: 12, y: 3))
            p.addLine(to: CGPoint(x: 12, y: 5))
            p.move(to: CGPoint(x: 12, y: 19))
            p.addLine(to: CGPoint(x: 12, y: 21))
            p.move(to: CGPoint(x: 3, y: 12))
            p.addLine(to: CGPoint(x: 5, y: 12))
            p.move(to: CGPoint(x: 19, y: 12))
            p.addLine(to: CGPoint(x: 21, y: 12))
            p.move(to: CGPoint(x: 5.6, y: 5.6))
            p.addLine(to: CGPoint(x: 7, y: 7))
            p.move(to: CGPoint(x: 17, y: 17))
            p.addLine(to: CGPoint(x: 18.4, y: 18.4))
            p.move(to: CGPoint(x: 18.4, y: 5.6))
            p.addLine(to: CGPoint(x: 17, y: 7))
            p.move(to: CGPoint(x: 7, y: 17))
            p.addLine(to: CGPoint(x: 5.6, y: 18.4))
        case "evening":
            p.move(to: CGPoint(x: 3, y: 18))
            p.addLine(to: CGPoint(x: 21, y: 18))
            p.move(to: CGPoint(x: 6.5, y: 18))
            p.addCurve(to: CGPoint(x: 12, y: 12.5), control1: CGPoint(x: 6.5, y: 14.962), control2: CGPoint(x: 8.962, y: 12.5))
            p.addCurve(to: CGPoint(x: 17.5, y: 18), control1: CGPoint(x: 15.038, y: 12.5), control2: CGPoint(x: 17.5, y: 14.962))
            p.move(to: CGPoint(x: 12, y: 5))
            p.addLine(to: CGPoint(x: 12, y: 9))
            p.move(to: CGPoint(x: 9.5, y: 6.8))
            p.addLine(to: CGPoint(x: 12, y: 9.3))
            p.addLine(to: CGPoint(x: 14.5, y: 6.8))
            p.move(to: CGPoint(x: 4.5, y: 11.5))
            p.addLine(to: CGPoint(x: 5.8, y: 12.7))
            p.move(to: CGPoint(x: 19.5, y: 11.5))
            p.addLine(to: CGPoint(x: 18.2, y: 12.7))
            p.move(to: CGPoint(x: 8, y: 21.5))
            p.addLine(to: CGPoint(x: 16, y: 21.5))
        case "travel":
            p.move(to: CGPoint(x: 10.5, y: 13.5))
            p.addLine(to: CGPoint(x: 3.5, y: 11))
            p.addLine(to: CGPoint(x: 5.2, y: 9.5))
            p.addLine(to: CGPoint(x: 12.2, y: 10.1))
            p.addLine(to: CGPoint(x: 17, y: 5.3))
            p.addCurve(to: CGPoint(x: 20.2, y: 4.5), control1: CGPoint(x: 18, y: 4.3), control2: CGPoint(x: 19.6, y: 4))
            p.addCurve(to: CGPoint(x: 19.4, y: 7.7), control1: CGPoint(x: 20.7, y: 5.1), control2: CGPoint(x: 20.4, y: 6.7))
            p.addLine(to: CGPoint(x: 14.6, y: 12.5))
            p.addLine(to: CGPoint(x: 15.2, y: 19.5))
            p.addLine(to: CGPoint(x: 13.7, y: 21.2))
            p.addLine(to: CGPoint(x: 11.2, y: 14.2))
            p.addLine(to: CGPoint(x: 8, y: 17.4))
            p.addLine(to: CGPoint(x: 8.2, y: 19.5))
            p.addLine(to: CGPoint(x: 7, y: 20.5))
            p.addLine(to: CGPoint(x: 5.8, y: 17.5))
            p.addLine(to: CGPoint(x: 2.8, y: 16.3))
            p.addLine(to: CGPoint(x: 3.8, y: 15.1))
            p.addLine(to: CGPoint(x: 5.9, y: 15.3))
            p.closeSubpath()
        case "sleep":
            p.move(to: CGPoint(x: 14.5, y: 3.5))
            p.addCurve(to: CGPoint(x: 4.453, y: 9.467), control1: CGPoint(x: 10.098, y: 2.507), control2: CGPoint(x: 5.687, y: 5.126))
            p.addCurve(to: CGPoint(x: 9.858, y: 19.827), control1: CGPoint(x: 3.219, y: 13.808), control2: CGPoint(x: 5.592, y: 18.356))
            p.addCurve(to: CGPoint(x: 20.5, y: 15), control1: CGPoint(x: 14.124, y: 21.298), control2: CGPoint(x: 18.797, y: 19.179))
            p.addCurve(to: CGPoint(x: 13.629, y: 11.27), control1: CGPoint(x: 17.664, y: 15.271), control2: CGPoint(x: 14.947, y: 13.795))
            p.addCurve(to: CGPoint(x: 14.5, y: 3.5), control1: CGPoint(x: 12.311, y: 8.744), control2: CGPoint(x: 12.656, y: 5.671))
            p.closeSubpath()
        case "home":
            p.move(to: CGPoint(x: 13, y: 4))
            p.addLine(to: CGPoint(x: 6, y: 4))
            p.addLine(to: CGPoint(x: 6, y: 20))
            p.addLine(to: CGPoint(x: 13, y: 20))
            p.move(to: CGPoint(x: 10, y: 12))
            p.addLine(to: CGPoint(x: 20, y: 12))
            p.move(to: CGPoint(x: 16.5, y: 8.5))
            p.addLine(to: CGPoint(x: 20, y: 12))
            p.addLine(to: CGPoint(x: 16.5, y: 15.5))
        case "qadr":
            p.move(to: CGPoint(x: 11, y: 5.5))
            p.addCurve(to: CGPoint(x: 3.632, y: 10.895), control1: CGPoint(x: 7.547, y: 5.228), control2: CGPoint(x: 4.415, y: 7.522))
            p.addCurve(to: CGPoint(x: 7.869, y: 18.985), control1: CGPoint(x: 2.848, y: 14.269), control2: CGPoint(x: 4.65, y: 17.708))
            p.addCurve(to: CGPoint(x: 16.5, y: 16), control1: CGPoint(x: 11.088, y: 20.262), control2: CGPoint(x: 14.758, y: 18.993))
            p.addCurve(to: CGPoint(x: 9.264, y: 13.1), control1: CGPoint(x: 13.703, y: 16.946), control2: CGPoint(x: 10.634, y: 15.715))
            p.addCurve(to: CGPoint(x: 11, y: 5.5), control1: CGPoint(x: 7.894, y: 10.485), control2: CGPoint(x: 8.63, y: 7.261))
            p.closeSubpath()
            p.move(to: CGPoint(x: 17.5, y: 4))
            p.addLine(to: CGPoint(x: 17.5, y: 8))
            p.move(to: CGPoint(x: 15.5, y: 6))
            p.addLine(to: CGPoint(x: 19.5, y: 6))
            p.move(to: CGPoint(x: 19.5, y: 11))
            p.addLine(to: CGPoint(x: 19.5, y: 13.5))
            p.move(to: CGPoint(x: 18.2, y: 12.3))
            p.addLine(to: CGPoint(x: 20.8, y: 12.3))
        default: break
        }
        return p
    }
}
