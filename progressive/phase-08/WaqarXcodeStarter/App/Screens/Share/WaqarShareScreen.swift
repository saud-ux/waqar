import SwiftUI
import UIKit
import WaqarPresentationCore

/// «بطاقات للمشاركة» in More (owner, 2026-11-21, D101, layout «ب» D106): a large card with today's
/// text, one panel under it at a time («القالب · النص · الخط», the template first), and the share buttons
/// at the bottom while the card is in sight; once it scrolls away they fold into one «مشاركة» button in
/// the card's colour (D172). The last template and font are remembered, so a returning user shares in one tap.
struct WaqarShareScreen: View {
    enum Panel: String, CaseIterable, Identifiable {
        case template, text, font, recent
        var id: String { rawValue }
        var title: String {
            switch self {
            case .text: return "النص"
            case .template: return "القالب"
            case .font: return "الخط"
            case .recent: return "الأخيرة"
            }
        }
    }

    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    @EnvironmentObject private var listening: WaqarListening
    @AppStorage(WaqarShareFont.storageKey) private var fontChoice = WaqarShareFont.system.rawValue
    @AppStorage("waqar.share.template") private var templateID = WaqarShareTemplates.available.first?.id ?? ""
    @AppStorage(WaqarRecentShares.storageKey) private var recentRaw = "[]"
    /// «أضف للبطاقة» (D120): the logo and the name are off until the user adds them.
    @AppStorage(WaqarShareBrand.logoKey) private var brandLogo = false
    @AppStorage(WaqarShareBrand.nameKey) private var brandName = false
    @State private var kind: WaqarShareKind
    @State private var offset = 0
    /// The template is what the owner cares about most (2026-11-21, D107), so it opens first.
    @State private var panel: Panel = .template
    @State private var group: WaqarShareTemplate.Group = .waqar
    @State private var sheetImage: WaqarSheetImage?
    @State private var notice: String?
    /// The text's place on the card (D143): dragged up or down on the preview, kept for this visit.
    @State private var textShift: CGFloat = 0
    @GestureState private var liveShift: CGFloat = 0
    /// True from the moment a finger touches the card until it lifts (D171): the page does not
    /// scroll meanwhile, so it can no longer take a text drag over half way and leave the text stuck.
    @GestureState private var touchingCard = false
    /// D172: the card has scrolled (almost) out of sight, so the share buttons fold into one button.
    @State private var cardAway = false
    /// D172: the folded button was tapped, so the share buttons show again until one is used.
    @State private var peek = false
    /// The direction a drag on the card took in its first 10 points (D171), kept for the whole drag:
    /// up/down moves the text, sideways changes it. Nil between drags.
    @State private var dragAxis: Axis?
    private static let previewWidth: CGFloat = 196
    private static var previewHeight: CGFloat { previewWidth * 16 / 9 }
    private var shownShift: CGFloat { WaqarShareCard.clampedShift(textShift + liveShift, brand: brand) }
    private typealias P = WaqarHorizonPalette

    /// A text chosen elsewhere (the dhikr on the adhkar page), shown until another text is picked.
    @State private var pinned: WaqarShareItem?

    init(initialKind: WaqarShareKind = .ayah, pinned: WaqarShareItem? = nil) {
        _kind = State(initialValue: initialKind)
        _pinned = State(initialValue: pinned)
    }

    /// D186: bumped when the owner's backgrounds change, so the list redraws with them.
    @State private var remoteRevision = 0
    private var templates: [WaqarShareTemplate] { _ = remoteRevision; return WaqarShareTemplates.available }
    private var shareFont: WaqarShareFont { WaqarShareFont(rawValue: fontChoice) ?? .system }
    private var brand: WaqarShareBrand { WaqarShareBrand(logo: brandLogo, name: brandName) }
    private var template: WaqarShareTemplate? { templates.first { $0.id == templateID } ?? templates.first }
    private var items: [WaqarShareItem] {
        WaqarShareContent.items(for: kind, library: library, adhkar: WaqarContentCatalogs.sharedAdhkar)
    }
    private var position: (index: Int, count: Int)? {
        let count = items.count
        guard count > 0 else { return nil }
        let start = WaqarShareContent.todayIndex(count: count, now: .now, timeZone: session.currentTimeZone)
        return (((start + offset) % count + count) % count, count)
    }
    private var item: WaqarShareItem? { pinned ?? position.map { items[$0.index] } }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let template, let item {
                    preview(template: template, item: item)
                    brandToggles
                    Picker("الخيارات", selection: $panel) {
                        ForEach(panels) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("share.panel")
                    switch panel {
                    case .template: templatePanel(item: item)
                    case .text: textPanel
                    case .font: fontPanel(isQuran: item.isQuran)
                    case .recent: recentPanel
                    }
                } else {
                    Text(templates.isEmpty ? "القوالب تحت المراجعة، وبتتوفر قريبًا." : "المحتوى غير متاح الآن.")
                        .font(.subheadline)
                        .foregroundStyle(P.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            // D177: while the buttons are folded, the page keeps their room at the bottom, so it can
            // still scroll as far as before and the fold never pulls the page back by itself.
            .padding(.bottom, cardAway ? Self.dockRoom : 0)
        }
        .coordinateSpace(name: Self.scrollSpace)
        .scrollDisabled(touchingCard)
        .onChange(of: touchingCard) { _, touching in if !touching { dragAxis = nil } }
        .overlay {
            // D172: while the buttons are open from the folded button, a tap on the page folds them.
            if peek && cardAway {
                Color.black.opacity(0.001)
                    .onTapGesture { withAnimation(Self.fold) { peek = false } }
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if let card = foldedCard, !usesTabAccessory {
                WaqarShareFloatingButton(card: card) { withAnimation(Self.fold) { peek = true } }
                    .padding(.leading, 16)
                    .padding(.bottom, 12)
                    .transition(.scale(scale: 0.4, anchor: .bottomLeading).combined(with: .opacity))
            }
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle("بطاقات للمشاركة")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if let template, let item, !cardAway || peek {
                dock(template: template, item: item)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onAppear {
            if let template { group = template.group }
            router.shareCardAccessory = tabAccessoryCard
        }
        .onDisappear { router.shareCardAccessory = nil }
        // D172: the folded button's colour is read from the photo in the background, ahead of time.
        .task(id: templateID) { if let template { await WaqarShareTint.prepare(template) } }
        .task {
            if await WaqarRemoteBackgrounds.refresh() {
                WaqarShareTemplates.reloadRemote()
                remoteRevision += 1
            }
        }
        .onChange(of: tabAccessoryCard) { _, card in router.shareCardAccessory = card }
        .onChange(of: router.shareCardPeek) { withAnimation(Self.fold) { peek = true } }
        .onChange(of: kind) { offset = 0; pinned = nil }
        .onChange(of: offset) { pinned = nil }
        .sheet(item: $sheetImage) { WaqarActivitySheet(image: $0.image).ignoresSafeArea() }
        .overlay(alignment: .bottom) {
            if let notice {
                Text(notice)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(P.onAccent)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(P.accent, in: Capsule())
                    .padding(.bottom, 90)
                    .transition(.opacity)
                    .accessibilityIdentifier("share.notice")
            }
        }
    }

    // MARK: - Card

    /// Swipe the card sideways for the next or previous text; drag up or down to move the text
    /// itself (owner, 2026-11-26, D143). The shared image uses the same place.
    private func preview(template: WaqarShareTemplate, item: WaqarShareItem) -> some View {
        VStack(spacing: 8) {
            WaqarShareCard(template: template, item: item, kind: kind, width: Self.previewWidth,
                           textFont: shareFont, brand: brand, textShift: shownShift)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                // Only the card itself takes the drag (owner, 2026-11-28, D156): the empty sides of
                // the row scroll the page like everywhere else.
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: P.shadow.opacity(0.22), radius: 16, y: 8)
                .gesture(
                    // D171: the drag starts on touch, so the page stops scrolling before it can take
                    // the drag; its direction is fixed once, so a slanted start never freezes the text.
                    DragGesture(minimumDistance: 0)
                        .updating($touchingCard) { _, touching, _ in touching = true }
                        .updating($liveShift) { drag, state, _ in
                            let t = drag.translation
                            if (dragAxis ?? Self.axis(of: t)) == .vertical { state = t.height / Self.previewHeight }
                        }
                        .onChanged { drag in
                            if dragAxis == nil { dragAxis = Self.axis(of: drag.translation) }
                        }
                        .onEnded { drag in
                            let t = drag.translation
                            switch dragAxis ?? Self.axis(of: t) {
                            case .vertical:
                                textShift = WaqarShareCard.clampedShift(textShift + t.height / Self.previewHeight, brand: brand)
                            case .horizontal:
                                if t.width < -40 { offset += 1 } else if t.width > 40 { offset -= 1 }
                            case nil:
                                break
                            }
                            dragAxis = nil
                        }
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(item.text)
                .accessibilityIdentifier("share.preview")
                .accessibilityAction(named: "النص التالي") { offset += 1 }
                .accessibilityAction(named: "النص السابق") { offset -= 1 }
                .accessibilityAction(named: "رفع النص") { moveText(by: -0.05) }
                .accessibilityAction(named: "إنزال النص") { moveText(by: 0.05) }
                .frame(maxWidth: .infinity)
                // D177: how far the card has scrolled up, as a share of its height. The buttons fold once
                // a quarter of it has gone (the page is often too short to scroll the card out of sight,
                // which D172 waited for), and unfold only when the card is back near the top.
                .onGeometryChange(for: CGFloat.self) { proxy in
                    let frame = proxy.frame(in: .named(Self.scrollSpace))
                    return frame.height > 0 ? -frame.minY / frame.height : 0
                } action: { scrolled in
                    let away = cardAway ? scrolled > 0.06 : scrolled > 0.25
                    guard away != cardAway else { return }
                    withAnimation(Self.fold) {
                        cardAway = away
                        if !away { peek = false }
                    }
                }
            HStack(spacing: 8) {
                Text("اسحب النص لفوق أو لتحت")
                    .font(.caption)
                    .foregroundStyle(P.muted)
                if abs(textShift) > 0.005 {
                    Button("إرجاعه للوسط") {
                        withAnimation(.easeInOut(duration: 0.2)) { textShift = 0 }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(P.accent)
                    .accessibilityIdentifier("share.textCenter")
                }
            }
        }
    }

    /// The direction of a drag once it has gone 10 points; nil before that.
    private static func axis(of t: CGSize) -> Axis? {
        guard max(abs(t.width), abs(t.height)) >= 10 else { return nil }
        return abs(t.height) > abs(t.width) ? .vertical : .horizontal
    }

    /// D177: the scroll view's own space, so the card's position is measured against what is on screen.
    private static let scrollSpace = "share.scroll"
    /// D177: about the height of the share buttons' row.
    private static let dockRoom: CGFloat = 104

    /// D172: the spring of folding and unfolding the share buttons.
    private static let fold = Animation.spring(duration: 0.45, bounce: 0.22)

    /// D172: the system tab bar accessory carries the folded button on iOS 26.1 and later, unless
    /// the recitation player holds it; then the button floats on the page instead.
    private var usesTabAccessory: Bool { WaqarTabAccessory.isAvailable && listening.currentTrack == nil }

    /// The folded button, while the card is away and the buttons are not open.
    private var foldedCard: WaqarShareCardAccessory? {
        guard cardAway, !peek, let template, let item else { return nil }
        return WaqarShareCardAccessory(template: template, item: item, kind: kind)
    }

    private var tabAccessoryCard: WaqarShareCardAccessory? { usesTabAccessory ? foldedCard : nil }

    private func moveText(by step: CGFloat) {
        withAnimation(.easeInOut(duration: 0.2)) {
            textShift = WaqarShareCard.clampedShift(textShift + step, brand: brand)
        }
    }

    // MARK: - «أضف للبطاقة»

    /// Two independent choices under the card (D120): the logo, the name, both (stacked), or neither.
    private var brandToggles: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("أضف للبطاقة")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(P.muted)
            HStack(spacing: 8) {
                brandToggle(isOn: $brandLogo, title: "شعار وقار", id: "share.brand.logo") {
                    Image("WaqarAppIconSmall")
                        .resizable()
                        .frame(width: 30, height: 30)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                brandToggle(isOn: $brandName, title: "اسم وقار", id: "share.brand.name") {
                    Text("وقار")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(P.accent)
                        .frame(width: 30, height: 30)
                        .background(P.chip, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .waqarHorizonCard(radius: 18)
    }

    private func brandToggle<Icon: View>(isOn: Binding<Bool>, title: String, id: String,
                                         @ViewBuilder icon: () -> Icon) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.25)) { isOn.wrappedValue.toggle() }
        } label: {
            HStack(spacing: 10) {
                icon().accessibilityHidden(true)
                // No description line under the title (owner, 2026-11-27, D150).
                Text(title).font(.subheadline.weight(.semibold))
                Spacer(minLength: 4)
                Image(systemName: isOn.wrappedValue ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isOn.wrappedValue ? P.accent : P.muted.opacity(0.5))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(P.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(P.page, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isOn.wrappedValue ? P.accent : P.muted.opacity(0.25), lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isOn.wrappedValue ? "مضاف" : "غير مضاف")
        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    // MARK: - Panels

    private var textPanel: some View {
        VStack(spacing: 12) {
            Picker("نوع البطاقة", selection: $kind) {
                ForEach(WaqarShareKind.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("share.kind")
            HStack {
                stepButton("chevron.right", label: "النص السابق") { offset -= 1 }
                Spacer()
                if let position {
                    Text("النص \(WaqarArabic.digits(position.index + 1)) من \(WaqarArabic.digits(position.count))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(P.muted)
                }
                Spacer()
                stepButton("chevron.left", label: "النص التالي") { offset += 1 }
            }
        }
    }

    private func stepButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(P.chip, in: Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(P.ink)
        .accessibilityLabel(label)
    }

    /// The groups this build has templates for.
    private var groups: [WaqarShareTemplate.Group] {
        WaqarShareTemplate.Group.allCases.filter { g in templates.contains { $0.group == g } }
    }

    /// D103: «ثيم وقار» (the owner's designs) and «صور عامة» (photos), one strip at a time.
    private func templatePanel(item: WaqarShareItem) -> some View {
        let shown = groups.contains(group) ? group : (groups.first ?? .photos)
        return VStack(spacing: 10) {
            if groups.count > 1 {
                Picker("القوالب", selection: $group) {
                    ForEach(groups) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("share.group")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(templates.filter { $0.group == shown }) { option in
                        Button { templateID = option.id } label: {
                            WaqarShareCard(template: option, item: item, kind: kind, width: 74, textFont: shareFont, brand: brand,
                                           textShift: textShift)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(P.accent, lineWidth: option.id == template?.id ? 2.5 : 0)
                                        .padding(-3)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(option.name)
                        .accessibilityAddTraits(option.id == template?.id ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 6)
            }
            .accessibilityIdentifier("share.templates")
        }
    }

    /// D102: the typeface for duas and adhkar, each name written in its own font. Ayat keep the
    /// mushaf font, so with an ayah the chips are dimmed and say why.
    private func fontPanel(isQuran: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if isQuran {
                Text("الآيات بخط المصحف دايمًا. الخط اللي تختاره يطلع مع الأدعية والأذكار.")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(P.muted)
                    .padding(.horizontal, 6)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(WaqarShareFont.allCases) { option in
                        let selected = option == shareFont
                        Button { fontChoice = option.rawValue } label: {
                            Text(option.title)
                                .font(option.font(size: 17))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .foregroundStyle(selected ? P.onAccent : P.ink)
                                .background(selected ? P.accent : P.card, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("share.font." + option.rawValue)
                    }
                }
                .padding(.horizontal, 4)
            }
            .disabled(isQuran)
            .opacity(isQuran ? 0.45 : 1)
            .accessibilityIdentifier("share.fonts")
        }
    }

    // MARK: - Recent (D109)

    private var recent: [WaqarRecentShare] { WaqarRecentShares.decode(recentRaw) }

    /// «الأخيرة» appears once something has been shared.
    private var panels: [Panel] { recent.isEmpty ? [.template, .text, .font] : Panel.allCases }

    private struct RecentCard: Identifiable {
        let share: WaqarRecentShare
        let kind: WaqarShareKind
        let item: WaqarShareItem
        let template: WaqarShareTemplate
        var id: String { share.id }
    }

    /// The recent cards that can still be rebuilt from today's content and templates.
    private var recentCards: [RecentCard] {
        recent.compactMap { share in
            guard let kind = WaqarShareKind(rawValue: share.kind),
                  let item = WaqarShareContent.items(for: kind, library: library, adhkar: WaqarContentCatalogs.sharedAdhkar)
                    .first(where: { $0.id == share.itemID })
                    ?? share.text.map({ WaqarShareItem(id: share.itemID, text: $0, reference: nil, isQuran: false) }),
                  let template = templates.first(where: { $0.id == share.templateID }) else { return nil }
            return RecentCard(share: share, kind: kind, item: item, template: template)
        }
    }

    private var recentPanel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(recentCards) { entry in
                    Button { restore(entry.share, kind: entry.kind) } label: {
                        WaqarShareCard(template: entry.template, item: entry.item, kind: entry.kind, width: 74,
                                       textFont: WaqarShareFont(rawValue: entry.share.font) ?? .system, brand: brand)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(entry.item.text)
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
        }
        .accessibilityIdentifier("share.recent")
    }

    /// Puts the card back exactly: its kind, text, template and font.
    private func restore(_ share: WaqarRecentShare, kind newKind: WaqarShareKind) {
        let list = WaqarShareContent.items(for: newKind, library: library, adhkar: WaqarContentCatalogs.sharedAdhkar)
        guard let target = list.firstIndex(where: { $0.id == share.itemID }) else {
            // A dhikr shared from the adhkar page: show its saved text again.
            guard let text = share.text else { return }
            kind = newKind
            templateID = share.templateID
            fontChoice = share.font
            if let template { group = template.group }
            DispatchQueue.main.async {
                pinned = WaqarShareItem(id: share.itemID, text: text, reference: nil, isQuran: false)
            }
            return
        }
        let start = WaqarShareContent.todayIndex(count: list.count, now: .now, timeZone: session.currentTimeZone)
        kind = newKind
        templateID = share.templateID
        fontChoice = share.font
        if let template { group = template.group }
        // After `.onChange(of: kind)` has reset the offset.
        DispatchQueue.main.async { offset = target - start }
    }

    private func remember(_ item: WaqarShareItem, template: WaqarShareTemplate) {
        let share = WaqarRecentShare(kind: kind.rawValue, itemID: item.id, templateID: template.id, font: shareFont.rawValue,
                                     text: pinned == nil ? nil : item.text)
        recentRaw = WaqarRecentShares.encode(WaqarRecentShares.adding(share, to: recent))
    }

    // MARK: - Share

    private func dock(template: WaqarShareTemplate, item: WaqarShareItem) -> some View {
        let card = WaqarShareCard(template: template, item: item, kind: kind, width: 360, textFont: shareFont, brand: brand,
                                  textShift: WaqarShareCard.clampedShift(textShift, brand: brand))
        // One row of labelled round buttons, like the iOS share sheet (owner, 2026-11-27, D151):
        // Snapchat, Instagram Story (each only when installed), share, save. «نسخ» was removed (D172).
        return HStack(alignment: .top, spacing: 4) {
            // D148: Snapchat's Preview screen through Creative Kit Lite, when Snapchat is installed.
            if WaqarSnapchatCreativeKit.isAvailable {
                dockButton("camera.fill", title: "سناب", label: "سناب شات", id: "share.snapchat",
                           foreground: .black, background: AnyShapeStyle(Color(hex: 0xFFFC00))) {
                    guard let image = card.storyImage() else { return }
                    remember(item, template: template)
                    if !WaqarSnapchatCreativeKit.share(image) { show("ما قدرنا نفتح سناب شات") }
                }
            }
            if WaqarInstagramStories.isAvailable {
                dockButton("camera", title: "ستوري", label: "ستوري إنستقرام", id: "share.instagram",
                           foreground: .white, background: AnyShapeStyle(Self.instagramGradient)) {
                    guard let image = card.storyImage() else { return }
                    remember(item, template: template)
                    if WaqarInstagramStories.share(image), WaqarShareLinks.appStoreURL != nil {
                        show("الرابط منسوخ، أضفه بملصق الرابط")
                    }
                }
            }
            dockButton("square.and.arrow.up", title: "مشاركة", label: "مشاركة", id: "share.sheet",
                       foreground: P.onAccent, background: AnyShapeStyle(P.accent)) {
                if let image = card.storyImage() {
                    remember(item, template: template)
                    sheetImage = WaqarSheetImage(image: image)
                }
            }
            dockButton("square.and.arrow.down", title: "حفظ", label: "حفظ الصورة", id: "share.save",
                       foreground: P.ink, background: AnyShapeStyle(P.card)) {
                guard let image = card.storyImage() else { return }
                remember(item, template: template)
                Task {
                    switch await WaqarPhotoSaver.save(image) {
                    case .saved: show("انحفظت في الصور")
                    case .denied: show("اسمح بإضافة الصور من الإعدادات")
                    case .failed: show("ما انحفظت، حاول مرة ثانية")
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private static let instagramGradient = LinearGradient(
        colors: [Color(hex: 0xF9CE34), Color(hex: 0xEE2A7B), Color(hex: 0x6228D7)],
        startPoint: .bottomLeading, endPoint: .topTrailing)

    /// A round button with its name under it; the whole column is the tap target.
    private func dockButton(_ symbol: String, title: String, label: String, id: String,
                            foreground: Color, background: AnyShapeStyle,
                            action: @escaping () -> Void) -> some View {
        Button {
            action()
            // D172: opened from the folded button, the buttons fold again once one is used.
            if peek { withAnimation(Self.fold) { peek = false } }
        } label: {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.body.weight(.semibold))
                    .frame(width: 52, height: 52)
                    .foregroundStyle(foreground)
                    .background(background, in: Circle())
                Text(title)
                    .font(.caption)
                    .foregroundStyle(P.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private func show(_ message: String) {
        withAnimation { notice = message }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { if notice == message { notice = nil } }
        }
    }
}

/// Identifies one rendered image for `.sheet(item:)`.
struct WaqarSheetImage: Identifiable {
    let id = UUID()
    let image: UIImage
}
