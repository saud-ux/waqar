import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

/// «بطاقات للمشاركة» (owner, 2026-12-23: design 100 «١ مرتّبة», after D224's design 45 «ب»), top to bottom: the
/// kinds, the card swiped sideways over the backgrounds of one group as large as its room allows, the dots under
/// it, the strip with every text of the kind in full, «ثيمات وقار» / «ثيمات عامة» kept apart with «الخط والشعار»
/// beside them, and the share buttons fixed at the bottom. «الخط والشعار» takes the place of the strip, the
/// switch and the buttons, so the card only grows smaller and stays whole; «تم» brings them back. The tab bar is
/// hidden here, as on the Umrah page. The last background, font, size and additions are remembered. A text
/// handed in (any dhikr from the adhkar page) comes first in its strip.
struct WaqarShareScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(WaqarShareFont.storageKey) private var fontChoice = WaqarShareFont.system.rawValue
    @AppStorage("waqar.share.template") private var templateID = WaqarShareTemplates.available.first?.id ?? ""
    @AppStorage(WaqarRecentShares.storageKey) private var recentRaw = "[]"
    /// «شعار وقار» and «اسم وقار» (D120): off until the user adds them.
    @AppStorage(WaqarShareBrand.logoKey) private var brandLogo = false
    @AppStorage(WaqarShareBrand.nameKey) private var brandName = false
    @AppStorage(WaqarShareLook.fridayNoteKey) private var fridayNote = true
    /// The Friday line's black or white on «سماء المدينة» (2026-12-26).
    @AppStorage(WaqarShareNoteInk.storageKey) private var noteInkRaw = WaqarShareNoteInk.black.rawValue
    @AppStorage(WaqarShareLook.sizeKey) private var textSize = WaqarShareLook.defaultSize

    @State private var kind: WaqarShareKind
    /// The text's place in the strip; nil until one is picked, which shows the text of the day.
    @State private var index: Int?
    /// A text that is not in the app's own lists, or one handed in when the page opened: the first in the
    /// strip of `extraKind`.
    @State private var extra: WaqarShareItem?
    @State private var extraKind: WaqarShareKind
    /// The strip shows the last shared cards instead of the texts (D109).
    @State private var showsRecent = false
    /// «الخط والشعار» is open in place of the lists and the share buttons.
    @State private var tools = false
    /// The text's place on the card (D143), kept for this visit.
    @State private var textShift: CGFloat = 0
    @State private var liveShift: CGFloat = 0
    /// The direction a drag on the card took in its first 10 points (D171), kept for the whole drag.
    @State private var dragAxis: Axis?
    @State private var dragStart: CGPoint?
    /// The background in the middle of the carousel.
    @State private var centered: String?
    @State private var sheetImage: WaqarSheetImage?
    @State private var notice: String?
    /// D186: bumped when the owner's backgrounds change, so the carousel redraws with them.
    @State private var remoteRevision = 0
    /// D242: backgrounds the owner publishes while this page is open show at once.
    @ObservedObject private var live = WaqarLive.shared
    /// Each kind's texts, read once for this visit (owner, 2026-12-23: «فيه ثقل يوم اتحرك بين القوائم»).
    @State private var lists = WaqarShareLists()

    private typealias P = WaqarHorizonPalette

    /// `pinned` is the hook for the adhkar page (D112, D224): any dhikr, shown first in the strip of `initialKind`.
    init(initialKind: WaqarShareKind = .ayah, pinned: WaqarShareItem? = nil) {
        _kind = State(initialValue: initialKind)
        _extra = State(initialValue: pinned)
        _extraKind = State(initialValue: initialKind)
        _index = State(initialValue: pinned == nil ? nil : 0)
    }

    private var templates: [WaqarShareTemplate] { _ = remoteRevision; return WaqarShareTemplates.available }
    private var template: WaqarShareTemplate? { templates.first { $0.id == templateID } ?? templates.first }
    private var shareFont: WaqarShareFont { WaqarShareFont(rawValue: fontChoice) ?? .system }
    private var brand: WaqarShareBrand { WaqarShareBrand(logo: brandLogo, name: brandName) }
    private var size: CGFloat { WaqarShareLook.size(textSize) }
    private var noteInk: WaqarShareNoteInk { WaqarShareNoteInk(stored: noteInkRaw) }
    private var shownShift: CGFloat { WaqarShareCard.clampedShift(textShift + liveShift, brand: brand) }
    private var isDark: Bool { colorScheme == .dark }

    /// The verses come from the mushaf's database: read once per kind, not on every redraw of the page.
    private func own(_ kind: WaqarShareKind) -> [WaqarShareItem] {
        let make = { WaqarShareContent.items(for: kind, library: library, adhkar: WaqarContentCatalogs.sharedAdhkar) }
        // Until the mushaf is open, nothing is kept, so its verses appear as soon as it is.
        return library.isAvailable ? lists.items(kind, make: make) : make()
    }

    /// The texts of `kind`, with the handed-in one first.
    private func strip(for kind: WaqarShareKind) -> [WaqarShareItem] {
        let list = own(kind)
        guard let extra, extraKind == kind else { return list }
        return [extra] + list.filter { $0 != extra }
    }

    private func chosen(in list: [WaqarShareItem]) -> Int? {
        guard !list.isEmpty else { return nil }
        if let index, list.indices.contains(index) { return index }
        let extras = extra != nil && extraKind == kind ? 1 : 0
        let count = list.count - extras
        guard count > 0 else { return 0 }
        return extras + WaqarShareContent.todayIndex(count: count, now: .now, timeZone: session.currentTimeZone)
    }

    var body: some View {
        let list = strip(for: kind)
        let at = chosen(in: list)
        VStack(spacing: 0) {
            if let template, let at {
                let item = list[at]
                kinds
                    .padding(.top, 4)
                carousel(item: item, chosen: template)
                if tools {
                    toolsPanel(item: item)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    VStack(spacing: 0) {
                        if showsRecent && !recentCards.isEmpty { recentStrip } else { textStrip(list, at: at) }
                        HStack(spacing: 8) {
                            groupSwitch(template.group)
                            toolsButton
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        dock(template: template, item: item)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            } else {
                Text(templates.isEmpty ? tr("القوالب قيد المراجعة، وستتوفر قريبًا.") : tr("المحتوى غير متاح الآن."))
                    .font(.subheadline)
                    .foregroundStyle(P.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                Spacer(minLength: 0)
            }
        }
        // The lists are for choosing: their words grow with the phone's text size only so far, and leave the
        // room to the card.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(P.page.ignoresSafeArea())
        .navigationTitle(tr("بطاقات للمشاركة"))
        .navigationBarTitleDisplayMode(.inline)
        // «تم» closes the tools first; then the back button is there again.
        .navigationBarBackButtonHidden(tools)
        // Owner, 2026-12-20: «بدون القائمة», like the Umrah page.
        .toolbar(.hidden, for: .tabBar)
        .onAppear { if centered == nil { centered = template?.id } }
        .onChange(of: centered) { _, id in
            liveShift = 0
            dragAxis = nil
            guard let id, id != templateID, templates.contains(where: { $0.id == id }) else { return }
            templateID = id
            textShift = 0
        }
        .onChange(of: brand) { _, new in textShift = WaqarShareCard.clampedShift(textShift, brand: new) }
        .onChange(of: live.shareBackgrounds) { _, _ in remoteRevision += 1 }
        // The other kinds are ready before their button is pressed.
        .task {
            for option in Self.kindOrder {
                await Task.yield()
                _ = own(option)
            }
        }
        .task {
            if await WaqarRemoteBackgrounds.refresh() {
                WaqarShareTemplates.reloadRemote()
                remoteRevision += 1
            }
        }
        .sheet(item: $sheetImage) { WaqarActivitySheet(image: $0.image).ignoresSafeArea() }
        .overlay(alignment: .bottom) {
            if let notice {
                Text(notice)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(P.onAccent)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(P.accent, in: Capsule())
                    .padding(.bottom, 96)
                    .transition(.opacity)
                    .accessibilityIdentifier("share.notice")
            }
        }
    }

    private static let glide = Animation.timingCurve(0.2, 0.8, 0.3, 1, duration: 0.28)

    // MARK: - The texts

    /// In the order of the approved design, one short word each.
    private static let kindOrder: [WaqarShareKind] = [.ayah, .dua, .dhikr, .friday]

    private func shortTitle(_ kind: WaqarShareKind) -> String {
        switch kind {
        case .ayah: return tr("آية")
        case .friday: return tr("الجمعة")
        default: return kind.title
        }
    }

    private var kinds: some View {
        HStack(spacing: 6) {
            ForEach(Self.kindOrder) { option in
                let on = option == kind && !showsRecent
                Button { choose(option) } label: {
                    Text(shortTitle(option))
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(on ? P.onAccent : P.ink)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(on ? P.accent : P.card, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("share.kind." + option.rawValue)
            }
            // «الأخيرة» appears once something has been shared (D109).
            if !recent.isEmpty {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showsRecent = true }
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(showsRecent ? P.onAccent : P.muted)
                        .frame(width: 44, height: 44)
                        .background(showsRecent ? P.accent : P.card, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("الأخيرة"))
                .accessibilityAddTraits(showsRecent ? .isSelected : [])
                .accessibilityIdentifier("share.recent")
            }
        }
        .padding(.horizontal, 16)
        .animation(.easeInOut(duration: 0.2), value: kind)
    }

    /// Only the buttons move (`kinds`); the texts and the cards change at once, without fading the photos.
    private func choose(_ new: WaqarShareKind) {
        if showsRecent { withAnimation(.easeInOut(duration: 0.2)) { showsRecent = false } }
        guard new != kind else { return }
        kind = new
        index = nil
        textShift = 0
    }

    private func pick(_ offset: Int) {
        withAnimation(.easeInOut(duration: 0.2)) {
            index = offset
            textShift = 0
        }
    }

    /// The next or the previous text of the strip (VoiceOver).
    private func step(_ by: Int) {
        let list = strip(for: kind)
        guard let at = chosen(in: list), !list.isEmpty else { return }
        pick(((at + by) % list.count + list.count) % list.count)
    }

    /// Every text of the kind, each whole on two lines (owner, 2026-12-20): never cut, never with dots.
    private func textStrip(_ list: [WaqarShareItem], at: Int) -> some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 9) {
                    ForEach(Array(list.enumerated()), id: \.offset) { offset, entry in
                        let on = offset == at
                        Button { pick(offset) } label: {
                            WaqarShareTile(item: entry)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 74)
                                .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
                                .overlay {
                                    if on {
                                        RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous)
                                            .strokeBorder(P.accent, lineWidth: 2.5)
                                    }
                                }
                                .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .id(offset)
                        .accessibilityLabel(entry.text)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            }
            // The chosen text in the middle, when the kind or the text changes.
            .task(id: "\(kind.rawValue)|\(at)|\(list.count)") {
                withAnimation(.easeInOut(duration: 0.25)) { reader.scrollTo(at, anchor: .center) }
            }
        }
        .accessibilityIdentifier("share.texts")
    }

    // MARK: - Recent (D109)

    private var recent: [WaqarRecentShare] { WaqarRecentShares.decode(recentRaw) }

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
                  let item = own(kind).first(where: { $0.id == share.itemID })
                    ?? share.text.map({ WaqarShareItem(id: share.itemID, text: $0, reference: nil, isQuran: false) }),
                  let template = templates.first(where: { $0.id == share.templateID }) else { return nil }
            return RecentCard(share: share, kind: kind, item: item, template: template)
        }
    }

    private var recentStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 9) {
                ForEach(recentCards) { entry in
                    Button { restore(entry) } label: {
                        HStack(spacing: 10) {
                            WaqarShareCard(template: entry.template, item: entry.item, kind: entry.kind, width: 34,
                                           textFont: WaqarShareFont(rawValue: entry.share.font) ?? .system, brand: brand,
                                           size: size, note: fridayNote, noteInk: noteInk)
                                .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(6), style: .continuous))
                            WaqarShareTile(item: entry.item)
                        }
                        .padding(.leading, 8)
                        .padding(.trailing, 14)
                        .frame(minHeight: 74)
                        .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(entry.item.text)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
        .accessibilityIdentifier("share.recentCards")
    }

    /// Puts the card back exactly: its kind, text, background and font.
    private func restore(_ entry: RecentCard) {
        templateID = entry.template.id
        centered = entry.template.id
        fontChoice = entry.share.font
        withAnimation(.easeInOut(duration: 0.2)) {
            kind = entry.kind
            showsRecent = false
            textShift = 0
            if !own(entry.kind).contains(entry.item) {
                extra = entry.item
                extraKind = entry.kind
            }
            index = strip(for: entry.kind).firstIndex(of: entry.item)
        }
    }

    private func remember(_ item: WaqarShareItem, template: WaqarShareTemplate) {
        let share = WaqarRecentShare(kind: kind.rawValue, itemID: item.id, templateID: template.id, font: shareFont.rawValue,
                                     text: item == extra ? item.text : nil)
        recentRaw = WaqarRecentShares.encode(WaqarRecentShares.adding(share, to: recent))
    }

    // MARK: - The card

    /// The backgrounds of the chosen group, swiped sideways; the one in the middle is the chosen one, and its
    /// text is dragged up or down (D143). The card takes all the height of its room, no wider than 72% of the
    /// page (design 100 «١»); the dots under it say which background of the group it is.
    private func carousel(item: WaqarShareItem, chosen: WaqarShareTemplate) -> some View {
        let group = templates.filter { $0.group == chosen.group }
        return GeometryReader { proxy in
            let dots: CGFloat = 24
            let above: CGFloat = 8
            let below: CGFloat = 14
            let cardHeight = max(min(proxy.size.height - dots - above - below, proxy.size.width * 0.72 * 16 / 9), 72)
            let cardWidth = cardHeight * 9 / 16
            let edge = max((proxy.size.width - cardWidth) / 2, 0)
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 14) {
                        ForEach(group) { option in
                            card(option, item: item, width: cardWidth, isChosen: option.id == chosen.id)
                                .id(option.id)
                                .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                    content.scaleEffect(phase.isIdentity ? 1 : 0.93)
                                }
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.top, above)
                    .padding(.bottom, below)
                }
                .contentMargins(.horizontal, edge, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $centered, anchor: .center)
                .frame(height: cardHeight + above + below)
                dotsRow(group, chosen: chosen)
                    .frame(height: dots)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // A new carousel for the other group, so it opens on its chosen background.
        .id(chosen.group)
    }

    @ViewBuilder
    private func card(_ option: WaqarShareTemplate, item: WaqarShareItem, width: CGFloat, isChosen: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(24), style: .continuous)
        let face = WaqarShareCard(template: option, item: item, kind: kind, width: width, textFont: shareFont, brand: brand,
                                  textShift: isChosen ? shownShift : 0, size: size, note: fridayNote, noteInk: noteInk)
            .clipShape(shape)
            .contentShape(shape)
            .shadow(color: P.shadow.opacity(0.28), radius: 12, y: 8)
        if isChosen {
            face
                // Sideways is the carousel's; up or down is the text's, fixed once at the start of the drag (D171).
                .simultaneousGesture(textDrag(height: width * 16 / 9))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(item.text)
                .accessibilityValue(tr(option.name))
                .accessibilityIdentifier("share.preview")
                .accessibilityAction(named: tr("النص التالي")) { step(1) }
                .accessibilityAction(named: tr("النص السابق")) { step(-1) }
                .accessibilityAction(named: tr("رفع النص")) { moveText(by: -0.05) }
                .accessibilityAction(named: tr("إنزال النص")) { moveText(by: 0.05) }
        } else {
            face
                .onTapGesture { withAnimation(.spring(duration: 0.35)) { centered = option.id } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tr(option.name))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { withAnimation(.spring(duration: 0.35)) { centered = option.id } }
        }
    }

    private func textDrag(height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { drag in
                // A new drag: its direction is fixed now, for the whole of it.
                if drag.startLocation != dragStart {
                    dragStart = drag.startLocation
                    dragAxis = Self.axis(of: drag.translation)
                }
                liveShift = dragAxis == .vertical ? drag.translation.height / height : 0
            }
            .onEnded { drag in
                if dragAxis == .vertical {
                    textShift = WaqarShareCard.clampedShift(textShift + drag.translation.height / height, brand: brand)
                }
                liveShift = 0
                dragAxis = nil
                dragStart = nil
            }
    }

    /// The direction of a drag once it has gone 10 points.
    private static func axis(of t: CGSize) -> Axis {
        abs(t.height) > abs(t.width) ? .vertical : .horizontal
    }

    private func moveText(by step: CGFloat) {
        withAnimation(.easeInOut(duration: 0.2)) {
            textShift = WaqarShareCard.clampedShift(textShift + step, brand: brand)
        }
    }

    /// One dot for each background of the group, the long one for the card in the middle (design 100 «١»). No
    /// line of words under the card any more: while the text is out of the middle, the way back to it stands in
    /// the dots' place, and a swipe to another background brings the dots back.
    private func dotsRow(_ group: [WaqarShareTemplate], chosen: WaqarShareTemplate) -> some View {
        let on = group.firstIndex { $0.id == (centered ?? chosen.id) } ?? 0
        let many = group.count > 24
        let dot: CGFloat = many ? 4 : 6
        return ZStack {
            if abs(textShift) > 0.005 {
                Button(tr("إرجاعه للوسط")) {
                    withAnimation(.easeInOut(duration: 0.2)) { textShift = 0 }
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(P.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 12)
                .accessibilityIdentifier("share.textCenter")
                .transition(.opacity)
            } else if group.count > 1 {
                HStack(spacing: many ? 3 : 5) {
                    ForEach(group.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == on ? P.accent : P.muted.opacity(0.35))
                            .frame(width: index == on ? dot * 8 / 3 : dot, height: dot)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: on)
                .accessibilityHidden(true)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - «ثيمات وقار» / «ثيمات عامة»

    private var groups: [WaqarShareTemplate.Group] {
        WaqarShareTemplate.Group.allCases.filter { g in templates.contains { $0.group == g } }
    }

    /// The owner's designs or the photos, never mixed (D103, D224).
    private func groupSwitch(_ selected: WaqarShareTemplate.Group) -> some View {
        HStack(spacing: 3) {
            ForEach(groups) { group in
                let on = group == selected
                Button { use(group) } label: {
                    Text(group.title)
                        .font(.footnote.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(!on ? P.muted : (isDark ? P.onAccent : P.ink))
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if on {
                                Capsule()
                                    .fill(isDark ? P.accent : P.card)
                                    .shadow(color: .black.opacity(0.14), radius: 2, y: 1)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("share.group." + group.rawValue)
            }
        }
        .padding(3)
        .background(P.track, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("share.group")
    }

    private func use(_ group: WaqarShareTemplate.Group) {
        guard group != template?.group, let first = templates.first(where: { $0.group == group }) else { return }
        templateID = first.id
        centered = first.id
        textShift = 0
    }

    // MARK: - «الخط والشعار»

    private var toolsButton: some View {
        Button {
            withAnimation(Self.glide) { tools = true }
        } label: {
            Label(tr("الخط والشعار"), systemImage: "textformat")
                .font(.footnote.weight(.bold))
                .foregroundStyle(P.ink)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(minHeight: 46)
                .background(P.card, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityIdentifier("share.tools")
    }

    /// In place of the lists and the share buttons, so nothing covers the card (D224).
    private func toolsPanel(item: WaqarShareItem) -> some View {
        VStack(spacing: 9) {
            HStack {
                Text(tr("الخط والشعار"))
                    .font(.headline.weight(.bold))
                    .foregroundStyle(P.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button {
                    withAnimation(Self.glide) { tools = false }
                } label: {
                    Text(tr("تم"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(P.onAccent)
                        .padding(.horizontal, 20)
                        .frame(minHeight: 44)
                        .background(P.accent, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("share.tools.done")
            }
            .padding(.horizontal, 20)
            if item.isQuran {
                Text(tr("الآيات دائمًا بخط المصحف، ويمكنك تكبيرها وتصغيرها"))
                    .font(.footnote)
                    .foregroundStyle(P.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .padding(.horizontal, 20)
            } else {
                fontStrip
            }
            sizeSlider
            HStack(spacing: 10) {
                choice(isOn: $brandLogo, title: tr("شعار وقار"), id: "share.brand.logo") {
                    Image("WaqarAppIconSmall")
                        .resizable()
                        .frame(width: 34, height: 34)
                        .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(9), style: .continuous))
                }
                choice(isOn: $brandName, title: tr("اسم وقار"), id: "share.brand.name") {
                    Text("وقار")
                        .font(.system(size: WaqarLook.text(12, .share), weight: .bold))
                        .foregroundStyle(P.accent)
                        .frame(width: 34, height: 34)
                        .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(9), style: .continuous))
                }
            }
            .padding(.horizontal, 16)
            // Only with Friday texts; on unless the user takes it off, and remembered (D224).
            if kind == .friday {
                choice(isOn: $fridayNote, title: tr("سطر سورة الكهف"), id: "share.fridayNote") { EmptyView() }
                    .padding(.horizontal, 16)
                // Only on «سماء المدينة», and only while the line is on (2026-12-26).
                if fridayNote, let template, WaqarShareNoteInk.offers(templateID: template.id) {
                    noteInkRow
                        .padding(.horizontal, 16)
                }
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 12)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: WaqarLook.corner(30), topTrailingRadius: WaqarLook.corner(30), style: .continuous)
                .fill(P.card)
                .shadow(color: .black.opacity(0.12), radius: 12, y: -4)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    /// «لون السطر»: the Friday line black, as before, or white, as two round swatches (2026-12-26).
    private var noteInkRow: some View {
        HStack(spacing: 8) {
            Text(tr("لون السطر"))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(P.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(WaqarShareNoteInk.allCases) { option in
                let on = option == noteInk
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { noteInkRaw = option.rawValue }
                } label: {
                    Circle()
                        .fill(Color(hex: option.rgb))
                        .frame(width: 28, height: 28)
                        .overlay { Circle().strokeBorder(P.muted.opacity(0.45), lineWidth: 1) }
                        .padding(4)
                        .overlay { Circle().strokeBorder(on ? P.accent : Color.clear, lineWidth: 2.5) }
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option == .black ? tr("أسود") : tr("أبيض"))
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("share.fridayNoteInk." + option.rawValue)
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(maxWidth: .infinity, minHeight: 54)
        .background(P.track, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("share.fridayNoteInk")
    }

    /// D102: each name is written in its own face.
    private var fontStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(WaqarLook.arranged(.shareFonts, Array(WaqarShareFont.allCases)) { $0.rawValue }) { option in
                    let on = option == shareFont
                    Button { fontChoice = option.rawValue } label: {
                        Text(option.title)
                            .font(option.font(size: 17))
                            .foregroundStyle(on ? P.onAccent : P.ink)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 46)
                            .background(on ? P.accent : P.track, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("share.font." + option.rawValue)
                }
            }
            .padding(.horizontal, 16)
        }
        .accessibilityIdentifier("share.fonts")
    }

    /// The small «أ» on the right and the large one on the left; the slider runs the same way in Arabic.
    private var sizeSlider: some View {
        HStack(spacing: 12) {
            Text("أ")
                .font(.footnote.weight(.bold))
                .accessibilityHidden(true)
            Slider(value: $textSize, in: WaqarShareLook.sizes, step: 0.05)
                .tint(P.accent)
                .accessibilityLabel(tr("حجم الخط"))
                .accessibilityIdentifier("share.size")
            Text("أ")
                .font(.title2.weight(.bold))
                .accessibilityHidden(true)
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 22)
        .frame(minHeight: 44)
    }

    /// One thing the card has or not (D120).
    private func choice<Icon: View>(isOn: Binding<Bool>, title: String, id: String,
                                    @ViewBuilder icon: () -> Icon) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.25)) { isOn.wrappedValue.toggle() }
        } label: {
            HStack(spacing: 10) {
                icon().accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(P.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isOn.wrappedValue ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isOn.wrappedValue ? P.accent : P.muted.opacity(0.6))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(P.track, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isOn.wrappedValue ? tr("مضاف") : tr("غير مضاف"))
        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    // MARK: - Share

    /// «مشاركة», then a round button for each other place, fixed at the bottom (D224). Snapchat and Instagram
    /// show only when they can be used.
    private func dock(template: WaqarShareTemplate, item: WaqarShareItem) -> some View {
        let card = WaqarShareCard(template: template, item: item, kind: kind, width: 360, textFont: shareFont, brand: brand,
                                  textShift: WaqarShareCard.clampedShift(textShift, brand: brand), size: size, note: fridayNote,
                                  noteInk: noteInk)
        return HStack(spacing: 10) {
            Button {
                guard let image = card.storyImage() else { return }
                remember(item, template: template)
                sheetImage = WaqarSheetImage(image: image)
            } label: {
                Label(tr("مشاركة"), systemImage: "square.and.arrow.up")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(P.onAccent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(P.accent, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("share.sheet")
            // D148: Snapchat's Preview screen through Creative Kit Lite, when Snapchat is installed.
            if WaqarSnapchatCreativeKit.isAvailable, WaqarLook.shows(.shareSnapchat) {
                roundButton("camera.fill", label: tr("سناب شات"), id: "share.snapchat",
                            foreground: .black, background: AnyShapeStyle(Color(hex: 0xFFFC00))) {
                    guard let image = card.storyImage() else { return }
                    remember(item, template: template)
                    if !WaqarSnapchatCreativeKit.share(image) { show(tr("لم نتمكن من فتح سناب شات")) }
                }
            }
            if WaqarInstagramStories.isAvailable, WaqarLook.shows(.shareInstagram) {
                roundButton("camera", label: tr("ستوري إنستقرام"), id: "share.instagram",
                            foreground: .white, background: AnyShapeStyle(Self.instagramGradient)) {
                    guard let image = card.storyImage() else { return }
                    remember(item, template: template)
                    if WaqarInstagramStories.share(image), WaqarShareLinks.appStoreURL != nil {
                        show(tr("الرابط منسوخ، أضفه بملصق الرابط"))
                    }
                }
            }
            roundButton("square.and.arrow.down", label: tr("حفظ الصورة"), id: "share.save",
                        foreground: P.ink, background: AnyShapeStyle(P.card), edge: true) {
                guard let image = card.storyImage() else { return }
                remember(item, template: template)
                Task {
                    switch await WaqarPhotoSaver.save(image) {
                    case .saved: show(tr("حُفظت في الصور"))
                    case .denied: show(tr("اسمح بإضافة الصور من الإعدادات"))
                    case .failed: show(tr("لم تُحفظ، حاول مرة أخرى"))
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    private static let instagramGradient = LinearGradient(
        colors: [Color(hex: 0xF9CE34), Color(hex: 0xEE2A7B), Color(hex: 0x6228D7)],
        startPoint: .bottomLeading, endPoint: .topTrailing)

    private func roundButton(_ symbol: String, label: String, id: String, foreground: Color, background: AnyShapeStyle,
                             edge: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: WaqarLook.text(21, .share), weight: .semibold))
                .foregroundStyle(foreground)
                .frame(width: 54, height: 54)
                .background(background, in: Circle())
                .overlay { Circle().strokeBorder(P.muted.opacity(edge ? 0.25 : 0), lineWidth: 1) }
                .contentShape(Circle())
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

/// One text in the strip, whole: the tile is as wide as two lines of it need, so nothing is ever cut or ended with
/// dots (owner, 2026-12-20, D224). Quran text keeps the mushaf's face. Passages handed in from the adhkar page
/// come on separate lines, so they are put in one paragraph here.
struct WaqarShareTile: View {
    let item: WaqarShareItem

    private var text: String { item.text.replacingOccurrences(of: "\n", with: " ") }
    private var lineSpacing: CGFloat { item.isQuran ? 6 : 4 }
    private var uiFont: UIFont {
        item.isQuran ? (UIFont(name: WaqarQuranLibrary.fontName, size: 18) ?? .systemFont(ofSize: 18)) : .systemFont(ofSize: 14)
    }

    var body: some View {
        Text(text)
            .font(item.isQuran ? .custom(WaqarQuranLibrary.fontName, fixedSize: 18) : .system(size: WaqarLook.text(14, .share)))
            .lineSpacing(lineSpacing)
            .multilineTextAlignment(.center)
            .foregroundStyle(WaqarHorizonPalette.ink)
            // No line limit: should the system break a line differently, the tile grows rather than cuts.
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: WaqarShareTileWidth.of(text, font: uiFont, lineSpacing: lineSpacing))
            .padding(.vertical, 6)
    }
}

/// The narrowest width, in steps of 6 points, at which a text takes two lines; worked out once per text.
@MainActor
enum WaqarShareTileWidth {
    private static var known: [String: CGFloat] = [:]

    static func of(_ text: String, font: UIFont, lineSpacing: CGFloat) -> CGFloat {
        let key = font.fontName + "|" + text
        if let width = known[key] { return width }
        let style = NSMutableParagraphStyle()
        style.lineSpacing = lineSpacing
        style.alignment = .center
        let words = NSAttributedString(string: text, attributes: [.font: font, .paragraphStyle: style])
        func box(_ width: CGFloat) -> CGRect {
            words.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                               options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        }
        func lines(_ width: CGFloat) -> Int {
            Int(((box(width).height + lineSpacing) / (font.lineHeight + lineSpacing)).rounded())
        }
        let oneLine = ceil(box(.greatestFiniteMagnitude).width)
        var width = max(92, ceil(oneLine / 2))
        while width < oneLine && lines(width) > 2 { width += 6 }
        // A little room, as SwiftUI can break a line a point earlier than UIKit measures.
        width = min(width, oneLine) + 6
        known[key] = width
        return width
    }
}

/// Identifies one rendered image for `.sheet(item:)`.
struct WaqarSheetImage: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// The texts of each kind for one visit of the page. A class, so filling it while the page is drawn changes
/// nothing the page watches.
@MainActor
final class WaqarShareLists {
    private var byKind: [WaqarShareKind: [WaqarShareItem]] = [:]

    func items(_ kind: WaqarShareKind, make: () -> [WaqarShareItem]) -> [WaqarShareItem] {
        if let known = byKind[kind] { return known }
        let made = make()
        if !made.isEmpty { byKind[kind] = made }
        return made
    }
}
