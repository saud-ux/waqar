import PassKit
import SwiftUI
import WaqarPresentationCore
import WaqarWords

/// Design ب٢ «الرزمة المحسّنة» (file 100, owner, 2026-12-23), in the place of D225 «و»; D187 otherwise
/// unchanged. At the top, a chip with how many cards Wallet holds. The other cards are a tight pile of
/// strips, each with its symbol, its name, when it is said, and a tick once Wallet holds it or a «+» that
/// adds it at once. Under the pile, in the same stack, the open card is whole: its picture, when it is said,
/// and Apple's «Add to Apple Wallet» button, or «في محفظتك» once Wallet holds it. The first open card is the
/// one for this moment (the same windows as D185). A tap on a strip lifts it a little, moves it down and
/// opens it, while the open card joins the pile; the page scrolls to it, and its picture shows once it has
/// landed. Under the stack, «اعرضها كلها» lays them all out whole and «رصّها» stacks them again; then the
/// ones Wallet does not hold yet, added at once.
struct WaqarWalletCardsScreen: View {
    private typealias P = WaqarHorizonPalette
    private static let ok = Color(light: 0x0A5D4D, dark: 0x8FD0AE)
    private static let chipFill = Color(light: 0xE6EFE8, dark: 0x1D2C25)
    /// A strip's height in the pile, and how far each one sits under the one before it.
    private static let peek: CGFloat = 66
    private static let step: CGFloat = 54
    /// Under the open card's picture: when it is said, and its button.
    private static let footHeight: CGFloat = 100
    /// Between the cards when they are all laid out.
    private static let gap: CGFloat = 14
    private static let topID = "wallet.top"
    private static let openID = "wallet.openMark"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var open: String
    /// «اعرضها كلها»: every card whole, one under the other.
    @State private var spread = false
    /// The strip just tapped: a little larger for a moment before it moves.
    @State private var lifting: String?
    /// The card on its way down: its picture shows once it has landed.
    @State private var arriving: String?
    /// Counts the taps, so a late step of an earlier tap does nothing.
    @State private var taps = 0
    @State private var scrollRequest = 0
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
        _open = State(initialValue: ids.contains(suggestion.card.id) ? suggestion.card.id : ids.first ?? suggestion.card.id)
    }

    private var list: [WaqarWalletCard] { panel.config.walletCards }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    chip
                        .id(Self.topID)
                        .padding(.bottom, 12)
                    stack
                    spreadButton
                        .padding(.top, 16)
                    rest
                        .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .onChange(of: scrollRequest) { _, _ in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.5)) {
                    proxy.scrollTo(openMark > 0 ? Self.openID : Self.topID, anchor: .top)
                }
            }
        }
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
        .alert(tr("لم نتمكن من جلب البطاقة"), isPresented: $failed) {
            Button(tr("حسنًا"), role: .cancel) {}
        } message: {
            Text(tr("تأكد من الإنترنت وحاول مرة أخرى."))
        }
    }

    // MARK: - Parts

    /// «N من 7 في محفظتك».
    private var chip: some View {
        let held = list.filter { inWallet.contains($0.id) }.count
        return HStack(spacing: 6) {
            Circle().fill(Self.ok).frame(width: 7, height: 7)
            Text(list.count == 7 ? tr("{} من 7 في محفظتك", held) : tr("{} من {} في محفظتك", held, list.count))
        }
        .font(.footnote.weight(.bold))
        .foregroundStyle(Self.ok)
        .padding(.horizontal, 12)
        .frame(minHeight: 30)
        .background(Capsule().fill(Self.chipFill))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wallet.count")
    }

    private struct Place {
        let y: CGFloat
        let height: CGFloat
        let whole: Bool
        let z: Double
    }

    /// The pile in the panel's order, then the open card under it; or all of them whole when spread.
    private func places(full: CGFloat) -> [String: Place] {
        let order = list.filter { $0.id != open } + list.filter { $0.id == open }
        var out: [String: Place] = [:]
        var y: CGFloat = 0
        for (index, card) in order.enumerated() {
            let isOpen = card.id == open
            let whole = spread || isOpen
            out[card.id] = Place(y: y, height: whole ? full : Self.peek, whole: whole, z: isOpen ? 20 : Double(index))
            y += spread ? full + Self.gap : isOpen ? full : Self.step
        }
        return out
    }

    /// Where the page scrolls to after a tap: a little of the pile above the open card.
    private var openMark: CGFloat { CGFloat(max(list.count - 1, 0)) * Self.step - 150 }

    private var stack: some View {
        let w = max(width, 1), pictureHeight = w * 452 / 720
        let placed = places(full: pictureHeight + Self.footHeight)
        let total = placed.values.map { $0.y + $0.height }.max() ?? 0
        return ZStack(alignment: .top) {
            VStack(spacing: 0) {
                Color.clear.frame(height: max(openMark, 0))
                Color.clear.frame(height: 1).id(Self.openID)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            ForEach(list) { card in
                if let place = placed[card.id] {
                    stackCard(card, place: place, width: w, pictureHeight: pictureHeight)
                        .offset(y: place.y)
                        .zIndex(place.z)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: total, maxHeight: total, alignment: .top)
        .background(GeometryReader { geometry in
            Color.clear
                .onAppear { width = geometry.size.width }
                .onChange(of: geometry.size.width) { _, new in width = new }
        })
    }

    /// One card: its strip or picture on top, and under it when it is said and its button, which show only
    /// when the card is whole. A soft shine on it, and a shadow over the strip above it.
    private func stackCard(_ card: WaqarWalletCard, place: Place, width: CGFloat, pictureHeight: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: width * 0.07, style: .continuous)
        let isFront = card.id == open && !spread
        let showBody = place.whole && arriving != card.id
        let has = inWallet.contains(card.id)
        return VStack(spacing: 0) {
            face(card, whole: place.whole, showBody: showBody, width: width, height: pictureHeight)
                // In the pile only the strip's own room answers a tap and VoiceOver.
                .frame(width: width, height: place.whole ? pictureHeight : Self.peek, alignment: .top)
                .clipped()
                .contentShape(Rectangle())
                .onTapGesture { pick(card.id) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(card.shownName + (has ? tr("، في محفظتك") : ""))
                .accessibilityAddTraits(isFront ? [] : .isButton)
                .accessibilityHint(isFront ? "" : tr("تفتح البطاقة"))
                .accessibilityActions {
                    if !place.whole && !has {
                        Button(tr("أضف {} إلى Apple Wallet", card.shownName)) { add(id: card.id, cards: [card]) }
                    }
                }
                .accessibilityIdentifier("wallet.card.\(card.id)")
            foot(card)
                .frame(width: width, height: Self.footHeight, alignment: .top)
                .opacity(showBody ? 1 : 0)
                .allowsHitTesting(place.whole)
                .accessibilityHidden(!place.whole)
        }
        .frame(width: width, height: place.height, alignment: .top)
        .background(LinearGradient(
            stops: [.init(color: Color.white.opacity(0.17), location: 0), .init(color: Color.white.opacity(0), location: 0.38)],
            startPoint: .top, endPoint: .bottom))
        .background(Color(hex: card.color))
        .clipShape(shape)
        .background {
            ZStack {
                // Over the strip above it, so the pile reads as stacked.
                shape.fill(Color(hex: card.color))
                    .shadow(color: Color.black.opacity(place.whole && !isFront ? 0 : 0.3), radius: 8, y: -4)
                shape.fill(Color(hex: card.color))
                    .shadow(color: Color(hex: 0x32230F).opacity(isFront ? 0.32 : place.whole ? 0.26 : 0.22),
                            radius: isFront ? 18 : place.whole ? 15 : 9, y: isFront ? 14 : place.whole ? 12 : 6)
            }
        }
        .scaleEffect(lifting == card.id ? 1.025 : 1)
    }

    /// The strip; once the card is whole, its picture over it (the strip stays when there is no picture).
    private func face(_ card: WaqarWalletCard, whole: Bool, showBody: Bool, width: CGFloat, height: CGFloat) -> some View {
        let picture = pictures[card.id]
        return ZStack(alignment: .top) {
            strip(card, mark: !whole)
                .opacity(picture != nil && showBody ? 0 : 1)
            if let picture {
                Image(uiImage: picture)
                    .resizable()
                    .scaledToFill()
                    .frame(width: width, height: height, alignment: .top)
                    // Some pictures have a few pixels left ivory at an edge; a small zoom hides them.
                    .scaleEffect(1.02, anchor: .top)
                    .opacity(showBody ? 1 : 0)
            }
        }
    }

    private func strip(_ card: WaqarWalletCard, mark showMark: Bool) -> some View {
        HStack(spacing: 9) {
            WaqarWalletSymbol(id: card.id)
                .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(card.shownName)
                    .font(.callout.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(card.shownWhen)
                    .font(.caption)
                    .opacity(0.78)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            mark(card)
                .opacity(showMark ? 1 : 0)
                .allowsHitTesting(showMark)
        }
        .foregroundStyle(.white)
        .padding(.leading, 18)
        .padding(.trailing, 14)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    /// «+» adds the card to Wallet at once; once it is there, a white tick, and a tap on it opens the card
    /// like a tap anywhere else on the strip.
    @ViewBuilder
    private func mark(_ card: WaqarWalletCard) -> some View {
        if inWallet.contains(card.id) {
            Image(systemName: "checkmark")
                .font(.system(size: WaqarLook.text(14, .more), weight: .bold))
                .foregroundStyle(Color(hex: 0x0A5D4D))
                .frame(width: 32, height: 32)
                .background(Circle().fill(Color.white))
        } else {
            Button { add(id: card.id, cards: [card]) } label: {
                ZStack {
                    if loading == card.id {
                        ProgressView().tint(.white).controlSize(.small)
                    } else {
                        Circle().strokeBorder(Color.white.opacity(0.7), lineWidth: 1.6)
                        Image(systemName: "plus").font(.system(size: WaqarLook.text(14, .more), weight: .bold))
                    }
                }
                .frame(width: 32, height: 32)
                // A 46-point target that takes only the circle's room.
                .padding(7)
                .contentShape(Rectangle())
                .padding(-7)
            }
            .buttonStyle(.plain)
            .disabled(loading != nil)
        }
    }

    /// Under the open card's picture: when it is said, and Apple's button, or «في محفظتك», which opens the
    /// card in Wallet.
    private func foot(_ card: WaqarWalletCard) -> some View {
        VStack(spacing: 12) {
            Text(card.shownWhen)
                .font(.footnote)
                .foregroundStyle(Color.white.opacity(0.78))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
            action(card)
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private func action(_ card: WaqarWalletCard) -> some View {
        if inWallet.contains(card.id) {
            Button { openInWallet(card) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark").font(.system(size: WaqarLook.text(14, .more), weight: .bold))
                    Text(tr("في محفظتك"))
                }
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Self.ok)
                .padding(.horizontal, 20)
                .frame(height: 46)
                .background(Capsule().fill(P.card))
                .shadow(color: Color(hex: 0x281E0A).opacity(0.2), radius: 6, y: 3)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(card.shownName + tr("، في محفظتك"))
            .accessibilityHint(tr("تفتح البطاقة في المحفظة"))
            .accessibilityIdentifier("wallet.pill")
        } else {
            addButton(id: card.id, cards: [card])
                .frame(maxWidth: 280)
                .frame(height: 48)
                .padding(.horizontal, 18)
                .accessibilityLabel(tr("أضف {} إلى Apple Wallet", card.shownName))
                .accessibilityIdentifier("wallet.add")
        }
    }

    /// «اعرضها كلها» / «رصّها».
    private var spreadButton: some View {
        Button { toggleSpread() } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.down")
                    .font(.system(size: WaqarLook.text(13, .more), weight: .bold))
                    .rotationEffect(.degrees(spread ? 180 : 0))
                Text(spread ? tr("رصّها") : tr("اعرضها كلها"))
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(P.accent)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("wallet.spread")
    }

    /// The cards Wallet does not hold yet, added at once with Apple's button.
    @ViewBuilder
    private var rest: some View {
        let missing = list.filter { !inWallet.contains($0.id) }
        if !missing.isEmpty {
            VStack(spacing: 6) {
                Text(Self.missingLine(missing.count))
                    .font(.subheadline)
                    .foregroundStyle(P.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 30)
                addButton(id: "all", cards: missing)
                    .frame(height: 50)
                    .accessibilityLabel(missing.count == 7 ? tr("أضف البطاقات السبع إلى Apple Wallet") : tr("أضف البطاقات المتبقية إلى Apple Wallet"))
                    .accessibilityIdentifier("wallet.addAll")
            }
        }
    }

    /// The line above the button: how many cards are not in Wallet yet.
    static func missingLine(_ count: Int) -> String {
        switch count {
        case 7: return tr("تُضاف السبع دفعة واحدة")
        case 1: return tr("بقيت بطاقة واحدة")
        case 2: return tr("بقيت بطاقتان، تُضافان دفعة واحدة")
        default: return tr("بقيت {} بطاقات، تُضاف دفعة واحدة", count)
        }
    }

    private func addButton(id: String, cards: [WaqarWalletCard]) -> some View {
        AddPassButton { add(id: id, cards: cards) }
            .opacity(loading == id ? 0.4 : 1)
            .overlay { if loading == id { ProgressView() } }
            .disabled(loading != nil)
    }

    // MARK: - Actions

    /// D243: the panel's list changed while the page is open: the open card stays if it is still listed.
    private func arrange(_ ids: [String]) {
        if !ids.contains(open), let first = ids.first { open = first }
    }

    private static let glide = Animation.timingCurve(0.32, 0.9, 0.3, 1, duration: 0.62)

    /// A strip lifts a little, moves down under the pile and opens; the open card joins the pile. When all
    /// are spread, a tap on any card stacks them again with that one open. The open card itself does nothing.
    private func pick(_ id: String) {
        guard spread || id != open else { return }
        taps += 1
        let tap = taps, fromPile = !spread
        guard !reduceMotion else {
            open = id
            spread = false
            scrollRequest += 1
            return
        }
        Task { @MainActor in
            if fromPile {
                withAnimation(.easeOut(duration: 0.14)) { lifting = id }
                try? await Task.sleep(for: .milliseconds(140))
                guard tap == taps else { return }
                arriving = id
            }
            withAnimation(Self.glide) {
                lifting = nil
                open = id
                spread = false
            }
            try? await Task.sleep(for: .milliseconds(80))
            guard tap == taps else { return }
            scrollRequest += 1
            try? await Task.sleep(for: .milliseconds(480))
            guard tap == taps else { return }
            withAnimation(.easeOut(duration: 0.35)) { arriving = nil }
        }
    }

    private func toggleSpread() {
        taps += 1
        lifting = nil
        arriving = nil
        let stacking = spread
        withAnimation(reduceMotion ? nil : Self.glide) { spread.toggle() }
        if stacking { scrollRequest += 1 }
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
