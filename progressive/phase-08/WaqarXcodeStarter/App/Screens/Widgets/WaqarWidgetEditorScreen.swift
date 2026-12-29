import SwiftUI
import UIKit
import WaqarPresentationCore
import WidgetKit
import WaqarWords

// D260: the widget editor of «الويدجت» (approved-widget-editor SPEC, owner's build decisions 1 and 3): the widget's
// live preview pinned at the top with «تراجع», the tabs «الشكل · الألوان · الخط والأرقام · المحتوى», and the
// controls that change THIS widget. Every change is saved at once and reloads only this widget's kind; there is no
// save button. Nothing is written before the first change, so an untouched widget keeps its look of today.

/// The editor's working copy, its undo history and its saving.
final class WaqarWidgetEditorModel: ObservableObject {
    let card: WaqarWidgetCard
    @Published private(set) var record: WaqarWidgetStyleRecord
    @Published private(set) var history = WaqarWidgetStyleHistory()
    @Published private(set) var toast: WaqarWidgetToast?
    /// This kind has a saved look (it is drawn styled); false: it is drawn exactly as before the page.
    @Published private(set) var saved = false
    /// «تصميمي»: the last look the person made of this widget (D269).
    @Published private(set) var mine: WaqarWidgetStyleRecord?
    /// «تعديل»: the controls are open in the list's place.
    @Published var editing = false
    /// A drag or a scrub is going on: the preview follows it without cross-fading, and one step is kept at its end.
    @Published private(set) var isLive = false
    /// When the last drag or scrub ended (a pane swipe right after one is ignored).
    private(set) var liveEnded = Date.distantPast
    private var liveStart: WaqarWidgetStyleRecord?
    /// The day the widgets show, read once: reading it again for every picture and every step of a drag held the page still.
    private let day = WaqarWidgetPreviewData.entry(at: Date())
    func entry(at date: Date) -> WaqarWidgetEntry { WaqarWidgetEntry(date: date, snapshot: day.snapshot, isSample: day.isSample) }
    private let defaults: UserDefaults?
    private let reload: (String) -> Void

    init(card: WaqarWidgetCard, defaults: UserDefaults? = WaqarWidgetPreviewData.group,
         reload: @escaping (String) -> Void = { WidgetCenter.shared.reloadTimelines(ofKind: $0) }) {
        self.card = card
        self.defaults = defaults
        self.reload = reload
        // History starts empty every time the editor opens (SPEC §7).
        let stored = WaqarWidgetStyles.record(for: card.storeKey, in: defaults)
        record = stored?.normalized(for: card) ?? .waqar(for: card)
        saved = stored != nil
        mine = WaqarWidgetStyles.mine(for: card, in: defaults)
    }

    /// What the phone draws, nil for «تصميم وقار»; while the controls are open, what they start from.
    var drawn: WaqarWidgetStyleRecord? { saved || editing ? record : nil }
    var ready: WaqarWidgetReady? { saved ? WaqarWidgetReady.of(record, in: card) : nil }

    /// A look of the page's list; it is kept even when it equals the controls' starting point.
    func choose(_ look: WaqarWidgetStyleRecord) {
        guard liveStart == nil, !saved || look != record else { return }
        history.chosen(over: record, saved: saved)
        noteMine()
        record = look
        persist()
    }

    /// «تصميمي» as it was before the step just kept in the history.
    private func noteMine() {
        while history.mine.count < history.steps.count { history.mine.append(mine) }
        if history.mine.count > history.steps.count { history.mine.removeFirst(history.mine.count - history.steps.count) }
    }

    var controls: Set<WaqarWidgetControl> { WaqarWidgetRelevance.controls(card, record) }
    var style: WaqarWidgetStyle { record.style }

    /// One change: kept as one undo step and saved.
    func edit(_ change: (inout WaqarWidgetStyleRecord) -> Void) {
        let before = record
        var after = record
        change(&after)
        guard after != before else { return }
        record = after
        if liveStart == nil {
            history.changed(from: before, to: after, saved: saved)
            noteMine()
            persist()
        }
    }

    /// A step of a drag or a scrub: shown at once, kept and saved when it ends.
    func live(_ change: (inout WaqarWidgetStyleRecord) -> Void) {
        if liveStart == nil {
            liveStart = record
            isLive = true
        }
        var after = record
        change(&after)
        if after != record { record = after }
    }

    func endLive() {
        guard let start = liveStart else { return }
        liveStart = nil
        isLive = false
        liveEnded = Date()
        history.changed(from: start, to: record, saved: saved)
        noteMine()
        if record != start { persist() }
    }

    func undo() {
        guard liveStart == nil, let step = history.undoStep() else { return }
        let before = history.mine.popLast() ?? mine
        record = step.record
        if step.saved { persist() } else { forget() }
        WaqarWidgetStyles.keepMine(before, for: card, in: defaults)
        mine = before
        show(tr("تراجعت عن آخر تغيير"))
    }

    /// «تصميم وقار»: forgets the saved look (the phone draws the widget as before the page), shows the
    /// defaults, and keeps the look in «تراجع», which saves it again. No question asked: «تراجع» covers it.
    func restoreOriginal() {
        guard liveStart == nil else { return }
        guard WaqarWidgetStyles.restoreOriginal(record, for: card, in: defaults, history: &history) else { return }
        noteMine()
        saved = false
        // «تعديل» starts from WAQAR's own drawing (D270).
        record = .waqar(for: card)
        reload(card.kind)
        show(tr("عادت الويدجت إلى شكلها الأصلي"))
    }

    /// A tap on a part of the preview hides it.
    func hide(_ part: String) {
        guard let found = card.fitting(record).part(part), record.isOn(part, in: card) else { return }
        edit { $0.content[part] = false }
        show(tr("أزلت «{}» · أعِده من «المحتوى»", tr(found.label)))
    }

    func toggle(_ part: String) {
        let on = record.isChosen(part, in: card)
        edit { $0.content[part] = !on }
    }

    var anyPartOff: Bool { card.fitting(record).parts.contains { !record.isChosen($0.id, in: card) } }

    func restoreAll() {
        edit { record in
            for part in card.fitting(record).parts { record.content[part.id] = true }
        }
        show(tr("عادت كل الأجزاء"))
    }

    private func persist() {
        if WaqarWidgetStyles.save(record, for: card, to: defaults) { reload(card.kind) }
        saved = WaqarWidgetStyles.record(for: card.storeKey, in: defaults) != nil
        mine = WaqarWidgetStyles.mine(for: card, in: defaults)
    }

    /// Back to a step where nothing was saved: the widget is drawn as before the page again.
    private func forget() {
        if WaqarWidgetStyles.remove(kind: card.storeKey, from: defaults) { reload(card.kind) }
        saved = false
    }

    private func show(_ text: String) {
        toast = WaqarWidgetToast(text: text)
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    func dismissToast(_ shown: WaqarWidgetToast) {
        if toast == shown { toast = nil }
    }
}

struct WaqarWidgetToast: Equatable, Identifiable {
    let id = UUID()
    let text: String
}

struct WaqarWidgetEditorScreen: View {
    enum Tab: String, CaseIterable {
        case shape, colors, digits, content

        var title: String {
            switch self {
            case .shape: return tr("الشكل")
            case .colors: return tr("الألوان")
            case .digits: return tr("الخط والأرقام")
            case .content: return tr("المحتوى")
            }
        }
    }

    @StateObject private var model: WaqarWidgetEditorModel
    @State private var tab: Tab = .shape
    @State private var forward = true
    /// How many of the list's pictures are drawn.
    @State private var drawnLooks = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private typealias T = WaqarWidgetsPalette
    private typealias S = WaqarWidgetStyle

    init(card: WaqarWidgetCard) {
        _model = StateObject(wrappedValue: WaqarWidgetEditorModel(card: card))
    }

    private var card: WaqarWidgetCard { model.card }
    private var shown: Set<WaqarWidgetControl> { model.controls }
    private var rtl: Bool { LayoutDirection.waqar == .rightToLeft }
    private var ease: Animation? { reduceMotion ? nil : .timingCurve(0.32, 0.72, 0, 1, duration: 0.46) }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                Section {
                    if model.editing {
                        VStack(spacing: 0) {
                            editHeader
                            tabs
                                .padding(.horizontal, 12)
                                .padding(.top, 10)
                                .padding(.bottom, 4)
                            panes
                        }
                        .transition(reduceMotion ? .identity : .opacity.combined(with: .offset(y: 60)))
                    } else {
                        looks.transition(reduceMotion ? .identity : .opacity)
                    }
                } header: {
                    header
                }
            }
        }
        .background(T.page.ignoresSafeArea())
        .foregroundStyle(T.ink)
        .navigationTitle(card.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        // The tab bar would cover the controls.
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            // Only when there is something to undo: an empty item would still have its glass.
            if model.history.canUndo { ToolbarItem(placement: .topBarTrailing) { undoButton } }
        }
        .overlay(alignment: .bottom) {
            toastView.animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: model.toast)
        }
        .accessibilityIdentifier("widgets.editor")
        .task {
            guard drawnLooks == 0 else { return }
            try? await Task.sleep(for: .milliseconds(420))
            for count in 1...(2 + WaqarWidgetReady.allCases.count) {
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { drawnLooks = count }
                try? await Task.sleep(for: .milliseconds(45))
            }
        }
    }

    // MARK: - The pinned preview, the hint and «تراجع»

    private var previewScale: CGFloat {
        switch card.size {
        case .small: return 1
        case .medium: return 0.92
        case .large: return 0.6
        }
    }

    private var header: some View {
        VStack(spacing: 4) {
            TimelineView(.everyMinute) { context in
                WaqarWidgetPreview(card: card, record: model.drawn,
                                   entry: model.entry(at: context.date), scale: previewScale)
                    .environment(\.waqarStyledTap, model.editing ? tapToHide : nil)
                    .animation(model.isLive || reduceMotion ? nil : .easeInOut(duration: 0.44), value: model.record)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(WaqarWidgetBackdrop())
            .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(tr("معاينة {}", card.title))
            .accessibilityIdentifier("widgets.editor.preview")
        }
        .padding(.horizontal, 12)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .background(T.page)
    }

    /// A tap on a part of the preview hides it.
    private var tapToHide: ((String) -> Void)? {
        let model = self.model
        return { part in model.hide(part) }
    }

    private var undoButton: some View {
        Button { withAnimation(ease) { model.undo() } } label: {
            HStack(spacing: 6) {
                Image(systemName: rtl ? "arrow.uturn.right" : "arrow.uturn.left").font(.system(size: WaqarLook.text(14, .widgets), weight: .bold))
                Text(tr("تراجع")).font(.system(size: WaqarLook.text(13, .widgets), weight: .bold))
            }
            .foregroundStyle(T.forest)
            .padding(.horizontal, 4)
        }
        .accessibilityLabel(tr("تراجع"))
        .accessibilityIdentifier("widgets.editor.undo")
    }

    // MARK: - Tabs

    /// Only the tabs with something to change: WAQAR's own drawing keeps its colours, and «من وقار» its parts.
    private var availableTabs: [Tab] {
        Tab.allCases.filter { tab in
            switch tab {
            case .colors: return !model.record.isOwn
            case .content: return !card.fitting(model.record).parts.isEmpty
            case .shape, .digits: return true
            }
        }
    }
    private var shownTab: Tab { availableTabs.contains(tab) ? tab : .shape }

    private var tabs: some View {
        WaqarSlidingSegments(options: availableTabs, selection: shownTab, height: 50, radius: 12, spacing: 0,
                             barBackground: T.tabs, tileBackground: nil,
                             identifier: { "widgets.editor.tab.\($0.rawValue)" },
                             onSelect: { next, _ in select(next) }) { option, selected in
            Text(option.title)
                .font(WaqarBrandFont.numbers(size: 13, relativeTo: .subheadline, weight: .bold, fallback: .subheadline.weight(.bold)))
                .lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(selected ? T.onForest : T.muted)
                .padding(.horizontal, 6)
        }
        .accessibilityElement(children: .contain)
    }

    private func select(_ next: Tab, haptic: Bool = false) {
        guard next != shownTab else { return }
        let all = Tab.allCases
        forward = (all.firstIndex(of: next) ?? 0) > (all.firstIndex(of: tab) ?? 0)
        if haptic { WaqarWidgetsHaptics.tick() }
        withAnimation(ease) { tab = next }
    }

    // MARK: - Panes

    private var panes: some View {
        // Laid out left to right so the swipe's direction is the finger's; the pane inside reads in the app's direction.
        ZStack(alignment: .top) {
            pane(shownTab)
                .environment(\.layoutDirection, .waqar)
                .id(shownTab)
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(x: entryOffset)),
                                        removal: .opacity.animation(reduceMotion ? nil : .easeOut(duration: 0.12))))
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .simultaneousGesture(swipe)
        .environment(\.layoutDirection, .leftToRight)
    }

    /// A new pane glides in from the side of the tab it came from (SPEC §2.4).
    private var entryOffset: CGFloat {
        if reduceMotion { return 0 }
        return forward == rtl ? -14 : 14
    }

    /// SPEC §4: a sideways swipe of more than 45 pt changes the tab once; finger toward the reading end goes on.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onEnded { value in
                let dx = value.translation.width, dy = value.translation.height
                guard !model.isLive, Date().timeIntervalSince(model.liveEnded) > 0.35,
                      abs(dx) > 45, abs(dx) > abs(dy) else { return }
                let all = availableTabs
                let index = all.firstIndex(of: shownTab) ?? 0
                let next = index + ((dx > 0) == rtl ? 1 : -1)
                guard all.indices.contains(next) else { return }
                select(all[next], haptic: true)
            }
    }

    @ViewBuilder private func pane(_ tab: Tab) -> some View {
        VStack(spacing: 8) {
            switch tab {
            case .shape: shapePane
            case .colors: coloursPane
            case .digits: digitsPane
            case .content: contentPane
            }
        }
        .animation(ease, value: shown)
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 36)
    }

    // MARK: - The list of looks

    /// D269 (owner, 2026-12-29: «وابيك تحط خيار انه تستخدم الشكل الي حاطينه وقار», then «اعتمد 3»): each look with this
    /// widget's real drawing: «تصميم وقار» first, then the person's own and the ready ones. The chosen one has «تعديل»;
    /// what is changed there is kept in «تصميمي».
    private var looks: some View {
        VStack(spacing: 8) {
            choice(tr("تصميم وقار"), about: tr("التصميم الأصلي"), id: "waqar", at: 0, record: nil, chosen: !model.saved) { model.restoreOriginal() }
            if let mine = model.mine {
                choice(tr("تصميمي"), about: tr("آخر تعديل أجريته"), id: "mine", at: 1, record: mine, chosen: model.saved && model.ready == nil) { model.choose(mine) }
            }
            ForEach(WaqarWidgetReady.allCases) { ready in
                let record = ready.record(for: card)
                choice(tr(ready.label), about: tr(ready.about), id: ready.rawValue, at: 2 + (WaqarWidgetReady.allCases.firstIndex(of: ready) ?? 0), record: record, chosen: model.ready == ready) { model.choose(record) }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 28)
    }

    private func choice(_ title: String, about: String, id: String, at place: Int, record: WaqarWidgetStyleRecord?,
                        chosen: Bool, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous)
        return HStack(spacing: 12) {
            Button {
                WaqarWidgetsHaptics.tick()
                withAnimation(ease) { action() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 25))
                        .foregroundStyle(chosen ? T.forest : T.muted.opacity(0.5))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title).font(.callout.weight(.bold)).foregroundStyle(T.ink)
                        Text(about).font(.footnote).foregroundStyle(T.muted)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 63)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title + tr("، ") + about)
            .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : [.isButton])
            .accessibilityIdentifier("widgets.editor.look.\(id)")
            if chosen {
                Button {
                    WaqarWidgetsHaptics.tick()
                    withAnimation(ease) { model.editing = true }
                } label: {
                    Text(tr("تعديل"))
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(T.onForest)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(T.forest, in: RoundedRectangle(cornerRadius: WaqarLook.corner(13), style: .continuous))
                }
                .buttonStyle(WaqarPressStyle())
                .accessibilityIdentifier("widgets.editor.customize")
            }
            thumbnail(record, drawn: place < drawnLooks)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(T.card, in: shape)
        .overlay { if chosen { shape.strokeBorder(T.forest, lineWidth: 2) } }
    }

    /// The start of the widget at a size that can be read, rather than all of a wide one made tiny.
    /// They come one after another once the page has slid in, so it never stands still as it opens.
    private func thumbnail(_ record: WaqarWidgetStyleRecord?, drawn: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            if drawn {
                WaqarWidgetPreview(card: card, record: record, entry: model.entry(at: Date()), scale: card.size == .large ? 0.2 : 0.4)
                    .transition(.opacity)
            }
        }
            .frame(width: card.size == .medium ? 98 : 63, height: 63, alignment: .topLeading)
            .background(WaqarWidgetBackdrop())
            .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(13), style: .continuous))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var editHeader: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(tr("تعديل التصميم")).font(.headline.weight(.bold)).foregroundStyle(T.ink).accessibilityAddTraits(.isHeader)
                Text(tr("اضغط أي جزء في الويدجت ليختفي، وأعِده من «المحتوى».")).font(.caption).foregroundStyle(T.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button {
                WaqarWidgetsHaptics.tick()
                withAnimation(ease) { model.editing = false }
            } label: {
                Text(tr("تم"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(T.onForest)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 46)
                    .background(T.forest, in: RoundedRectangle(cornerRadius: WaqarLook.corner(13), style: .continuous))
            }
            .buttonStyle(WaqarPressStyle())
            .accessibilityIdentifier("widgets.editor.done")
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .padding(.top, 2)
    }

    private var cardTransition: AnyTransition {
        reduceMotion ? .identity : .opacity.combined(with: .offset(y: -8))
    }

    // MARK: «الشكل»

    @ViewBuilder private var shapePane: some View {
        let style = model.style
        if shown.contains(.bg) {
            WaqarEditorCard(title: tr("الخلفية"),
                            note: tr("الشفافية من إعداد الجوال: اضغط مطوّلًا على الشاشة ← تعديل ← «شفاف».")) {
                WaqarSlidingSegments(options: model.record.isOwn ? [.waqar, .solid] : WaqarWidgetRelevance.iOSBackgrounds, selection: style.bg, height: 72,
                                     identifier: { "widgets.editor.bg.\($0.rawValue)" },
                                     onSelect: { value, scrubbing in pick(scrubbing) { $0.style.choose(background: value) } },
                                     onScrubEnd: { model.endLive() }) { value, selected in
                    WaqarIconOption(title: backgroundTitle(value), selected: selected) { backgroundChip(value) }
                }
            }
            .transition(cardTransition)
        }
        if shown.contains(.parts) {
            WaqarEditorCard(title: tr("الأجزاء التي داخلها"), small: tr("المربعات والأزرار")) {
                WaqarSlidingSegments(options: S.Parts.allCases, selection: style.parts, height: 72,
                                     identifier: { "widgets.editor.parts.\($0.rawValue)" },
                                     onSelect: { value, scrubbing in pick(scrubbing) { $0.style.parts = value } },
                                     onScrubEnd: { model.endLive() }) { value, selected in
                    WaqarIconOption(title: partsTitle(value), selected: selected) { partsChip(value) }
                }
            }
            .transition(cardTransition)
        }
        if shown.contains(.op) {
            slider(tr("قوة الخلفية"), .opacity, value: style.op, range: S.opRange, standard: S.base.op, percent: true,
                   id: "op") { record, value in record.style.op = value }
                .transition(cardTransition)
        }
        if shown.contains(.solid) {
            WaqarEditorCard(title: tr("لون الخلفية")) {
                WaqarEditorSwatches(colours: S.solidSwatches, selected: style.solid, identifier: "widgets.editor.solid") { hex in
                    model.edit { $0.style.solid = hex.isEmpty ? S.base.solid : hex }
                }
            }
            .transition(cardTransition)
        }
        if shown.contains(.radius) {
            slider(tr("الزوايا"), .radius, value: style.radius, range: S.radiusRange, standard: S.base.radius, percent: false,
                   id: "radius") { record, value in record.style.radius = value }
                .transition(cardTransition)
        }
        if shown.contains(.bw) {
            slider(tr("سمك الإطار"), .borderWidth, value: style.bw, range: S.borderWidthRange, standard: S.base.bw, percent: false,
                   label: style.bw > 0 ? "\(style.bw)" : tr("بدون"),
                   id: "bw") { record, value in record.style.bw = value }
                .transition(cardTransition)
        }
    }

    // MARK: «الألوان»

    @ViewBuilder private var coloursPane: some View {
        let style = model.style
        if shown.contains(.acc) {
            WaqarEditorCard(title: tr("لون التمييز"), small: tr("للأزرار والأشرطة")) {
                WaqarEditorSwatches(colours: S.accentSwatches, selected: style.acc, identifier: "widgets.editor.acc") { hex in
                    model.edit { $0.style.acc = hex.isEmpty ? S.base.acc : hex }
                }
            }
            .transition(cardTransition)
        }
        if shown.contains(.cg) {
            WaqarEditorCard(title: tr("لون المربعات"), small: tr("التي فيها الصلوات")) {
                WaqarSlidingSegments(options: S.CellColor.allCases, selection: style.cg, height: 72,
                                     identifier: { "widgets.editor.cg.\($0.rawValue)" },
                                     onSelect: { value, scrubbing in pick(scrubbing) { $0.style.cg = value } },
                                     onScrubEnd: { model.endLive() }) { value, selected in
                    WaqarIconOption(title: value == .plain ? tr("عادي") : tr("تدرّج وقت كل صلاة"), selected: selected) {
                        cellChip(value)
                    }
                }
            }
            .transition(cardTransition)
        }
        if shown.contains(.mk) {
            // With «لون التمييز» hidden, «مثل التمييز» is hidden too and the accent's own circle reads as chosen (SPEC §5).
            let withAccent = shown.contains(.acc)
            WaqarEditorCard(title: tr("لون الصلاة القادمة"), small: tr("التي حولها إطار")) {
                WaqarEditorSwatches(colours: S.markerSwatches, selected: withAccent ? style.mk : style.markerColour,
                                    pill: withAccent ? tr("مثل التمييز") : nil, identifier: "widgets.editor.mk") { hex in
                    model.edit { $0.style.mk = hex }
                }
            }
            .transition(cardTransition)
        }
        if shown.contains(.mks) {
            WaqarEditorCard(title: tr("شكل تمييزها")) {
                WaqarSlidingSegments(options: S.Marker.allCases, selection: style.mks, height: 72,
                                     identifier: { "widgets.editor.mks.\($0.rawValue)" },
                                     onSelect: { value, scrubbing in pick(scrubbing) { $0.style.mks = value } },
                                     onScrubEnd: { model.endLive() }) { value, selected in
                    WaqarIconOption(title: markerTitle(value), selected: selected) { markerChip(value) }
                }
            }
            .transition(cardTransition)
        }
        WaqarEditorCard(title: tr("لون النص")) {
            textSegments(S.TextColor.allCases, selection: style.txt, id: "txt",
                         title: { value in
                             switch value {
                             case .auto: return tr("تلقائي")
                             case .w: return tr("أبيض")
                             case .d: return tr("غامق")
                             }
                         },
                         small: { $0 == .auto ? tr("حسب الخلفية") : nil }) { $0.style.txt = $1 }
        }
        WaqarEditorCard(title: tr("ظل للنص"), small: tr("يوضّح النص فوق الصور")) {
            textSegments(S.Shadow.allCases, selection: style.tsh, id: "tsh",
                         title: { value in
                             switch value {
                             case .auto: return tr("تلقائي")
                             case .on: return tr("دائمًا")
                             case .off: return tr("بدون")
                             }
                         }) { $0.style.tsh = $1 }
        }
    }

    // MARK: «الخط والأرقام»

    @ViewBuilder private var digitsPane: some View {
        let style = model.style
        WaqarEditorCard(title: tr("الخط"), note: tr("آيات القرآن تبقى بخط المصحف دائمًا.")) {
            textSegments(S.Typeface.allCases, selection: style.font, id: "font",
                         title: { value in
                             switch value {
                             case .waqar: return tr("وقار")
                             case .plex: return tr("بسيط")
                             case .kufi: return tr("كوفي")
                             }
                         }) { $0.style.font = $1 }
        }
        slider(tr("حجم النص"), .size, value: style.size, range: model.record.isOwn ? S.ownSizeRange : S.sizeRange, standard: S.base.size, percent: true,
               id: "size") { record, value in record.style.size = value }
        if shown.contains(.dig) {
            WaqarEditorCard(title: tr("الأرقام")) {
                textSegments(S.Digits.allCases, selection: style.dig, id: "dig",
                             title: { $0 == .en ? "123" : "١٢٣" }) { $0.style.dig = $1 }
            }
            .transition(cardTransition)
        }
        if shown.contains(.h24) {
            WaqarEditorCard(title: tr("الساعة")) {
                textSegments(S.Clock.allCases, selection: style.h24, id: "h24",
                             title: { $0 == .h12 ? tr("12 ساعة") : tr("24 ساعة") }) { $0.style.h24 = $1 }
            }
            .transition(cardTransition)
        }
    }

    // MARK: «المحتوى»

    @ViewBuilder private var contentPane: some View {
        let tiles = WaqarWidgetRelevance.tiles(card, model.record)
        let on = tiles.filter { model.record.isOn($0.id, in: card) }.count
        WaqarEditorCard(title: tr("ماذا يظهر في «{}»", card.title), small: tr("{} من {} ظاهرة", "\(on)", "\(tiles.count)"),
                        note: tr("اضغط المربع ليختفي، واضغطه مرة أخرى ليظهر.")) {
            VStack(spacing: 8) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(tiles) { part in tile(part) }
                }
                if model.anyPartOff {
                    Button { model.restoreAll() } label: {
                        Text(tr("أعِد كل الأجزاء"))
                            .font(WaqarBrandFont.numbers(size: 14, relativeTo: .body, weight: .bold, fallback: .body.weight(.bold)))
                            .foregroundStyle(T.forest)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(T.restore, in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
                    }
                    .buttonStyle(WaqarPressStyle(scale: 0.98))
                    .accessibilityIdentifier("widgets.editor.restore")
                    .transition(cardTransition)
                }
            }
            .padding(.top, 2)
        }
    }

    private var tileScale: CGFloat {
        switch card.size {
        case .small: return 0.8
        case .medium: return 0.43
        case .large: return 0.41
        }
    }

    private func tile(_ part: WaqarWidgetPart) -> some View {
        let on = model.record.isOn(part.id, in: card)
        var forced = model.record
        forced.content[part.id] = true
        return Button { model.toggle(part.id) } label: {
            VStack(spacing: 6) {
                ZStack {
                    LinearGradient(colors: [Color(hex: 0x2E4C78), Color(hex: 0xB48FA6)], startPoint: .top, endPoint: .bottom)
                    WaqarWidgetPreview(card: card, record: forced,
                                       entry: model.entry(at: Date()), scale: tileScale)
                        .environment(\.waqarStyledFocus, part.id)
                        .allowsHitTesting(false)
                }
                .frame(maxWidth: .infinity, minHeight: 74)
                .frame(height: max(74, card.size.points.height * tileScale + 12))
                .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(11), style: .continuous))
                .opacity(on ? 1 : 0.35)
                .grayscale(on ? 0 : 1)
                Text(tr(part.label))
                    .font(.system(size: WaqarLook.text(12.5, .widgets), weight: .semibold))
                    .strikethrough(!on)
                    .foregroundStyle(on ? T.ink : T.muted)
                    .multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            .padding(6)
            .background(T.tile, in: RoundedRectangle(cornerRadius: WaqarLook.corner(15), style: .continuous))
            .overlay {
                if on { RoundedRectangle(cornerRadius: WaqarLook.corner(15), style: .continuous).strokeBorder(T.forest, lineWidth: 2) }
            }
            .overlay(alignment: .topLeading) {
                Text(on ? "✓" : "+")
                    .font(.system(size: WaqarLook.text(12, .widgets), weight: .bold))
                    .foregroundStyle(on ? T.onForest : .white)
                    .frame(width: 22, height: 22)
                    .background(on ? T.forest : Color(red: 40 / 255, green: 36 / 255, blue: 30 / 255).opacity(0.55), in: Circle())
                    .padding(4)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .buttonStyle(WaqarPressStyle(scale: 0.98))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr(part.label))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : [.isButton])
        .accessibilityIdentifier("widgets.editor.tile.\(part.id)")
    }

    // MARK: - Building blocks

    /// A tap is one change; a scrub's steps are shown live and kept as one change when it ends.
    private func pick(_ scrubbing: Bool, _ change: (inout WaqarWidgetStyleRecord) -> Void) {
        if scrubbing { model.live(change) } else { model.edit(change) }
    }

    private func textSegments<V: Hashable>(_ options: [V], selection: V, id: String, title: @escaping (V) -> String,
                                           small: @escaping (V) -> String? = { _ in nil },
                                           apply: @escaping (inout WaqarWidgetStyleRecord, V) -> Void) -> some View {
        WaqarSlidingSegments(options: options, selection: selection, height: 48,
                             identifier: { "widgets.editor.\(id).\(String(describing: $0))" },
                             onSelect: { value, scrubbing in pick(scrubbing) { apply(&$0, value) } },
                             onScrubEnd: { model.endLive() }) { value, selected in
            WaqarTextOption(title: title(value), small: small(value), selected: selected)
        }
    }

    private func slider(_ title: String, _ icon: WaqarSliderIcon, value: Int, range: ClosedRange<Int>, standard: Int,
                        percent: Bool, label: String? = nil, id: String,
                        apply: @escaping (inout WaqarWidgetStyleRecord, Int) -> Void) -> some View {
        WaqarEditorSlider(title: title, icon: icon, value: value, range: range, standard: standard,
                          shown: label ?? (percent ? "\(value)%" : "\(value)"), identifier: "widgets.editor.\(id)",
                          onLive: { next in model.live { apply(&$0, next) } },
                          onEnd: { model.endLive() },
                          onReset: { withAnimation(ease) { model.edit { apply(&$0, standard) } } })
    }

    private func backgroundTitle(_ value: S.Background) -> String {
        switch value {
        case .waqar: return tr("خلفية وقار")
        case .sky: return tr("سماء الوقت")
        case .clear: return tr("شفافة")
        case .tint: return tr("ظل خفيف")
        case .glass: return tr("زجاج")
        case .solid: return tr("لون")
        }
    }

    private func partsTitle(_ value: S.Parts) -> String {
        switch value {
        case .fill: return tr("معبّأة")
        case .line: return tr("إطار فقط")
        case .none: return tr("نص فقط")
        }
    }

    private func markerTitle(_ value: S.Marker) -> String {
        switch value {
        case .line: return tr("إطار")
        case .thick: return tr("إطار عريض")
        case .fill: return tr("تعبئة")
        }
    }

    // The picture chips of the icon segments (SPEC §5.2).

    private var chip: RoundedRectangle { RoundedRectangle(cornerRadius: WaqarLook.corner(9), style: .continuous) }

    @ViewBuilder private func backgroundChip(_ value: S.Background) -> some View {
        switch value {
        case .waqar:
            chip.fill(Color(hex: 0xFFF9EE)).overlay(chip.strokeBorder(Color(hex: 0x254D32), lineWidth: 2))
        case .sky:
            chip.fill(LinearGradient(colors: [Color(hex: 0x2E5C8A), Color(hex: 0xC9A86A)],
                                     startPoint: UnitPoint(x: 0.33, y: 0), endPoint: UnitPoint(x: 0.67, y: 1)))
        case .clear:
            chip.strokeBorder(Color(hex: 0x8C8069), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
        case .tint:
            chip.fill(LinearGradient(colors: [Color(hex: 0x59626E), Color(hex: 0x2B323B)], startPoint: .top, endPoint: .bottom))
        case .glass:
            chip.fill(Color(hex: 0xF4F8FB)).overlay(chip.strokeBorder(Color(hex: 0xB4C1CD), lineWidth: 1.5))
        case .solid:
            chip.fill(waqarStyledHex(model.style.solid))
        }
    }

    @ViewBuilder private func partsChip(_ value: S.Parts) -> some View {
        switch value {
        case .fill: chip.fill(.foreground)
        case .line: chip.strokeBorder(.foreground, lineWidth: 2)
        case .none:
            Text("أبج").font(WaqarBrandFont.numbers(size: 14, relativeTo: .body, weight: .bold, fallback: .body.weight(.bold)))
        }
    }

    @ViewBuilder private func markerChip(_ value: S.Marker) -> some View {
        switch value {
        case .line: chip.strokeBorder(.foreground, lineWidth: 2)
        case .thick: chip.strokeBorder(.foreground, lineWidth: 5)
        case .fill: chip.fill(.foreground)
        }
    }

    @ViewBuilder private func cellChip(_ value: S.CellColor) -> some View {
        switch value {
        case .plain:
            chip.fill(Color(hex: 0x8AA3BD))
        case .sky:
            chip.fill(LinearGradient(stops: [.init(color: Color(hex: 0x2A2E55), location: 0),
                                             .init(color: Color(hex: 0xC08A6A), location: 0.35),
                                             .init(color: Color(hex: 0x7FA6CF), location: 0.6),
                                             .init(color: Color(hex: 0xA8674F), location: 0.82),
                                             .init(color: Color(hex: 0x2A2E55), location: 1)],
                                     startPoint: .trailing, endPoint: .leading))
        }
    }

    // MARK: - Toast

    @ViewBuilder private var toastView: some View {
        if let toast = model.toast {
            Text(toast.text)
                .font(.system(size: WaqarLook.text(13, .widgets)))
                .foregroundStyle(T.onForest)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 15).padding(.vertical, 8)
                .background(T.forest, in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 10)))
                .id(toast.id)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .task(id: toast.id) {
                    try? await Task.sleep(nanoseconds: 1_700_000_000)
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { model.dismissToast(toast) }
                }
        }
    }
}
