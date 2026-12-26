import SwiftUI
import UIKit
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
    /// A drag or a scrub is going on: the preview follows it without cross-fading, and one step is kept at its end.
    @Published private(set) var isLive = false
    /// When the last drag or scrub ended (a pane swipe right after one is ignored).
    private(set) var liveEnded = Date.distantPast
    private var liveStart: WaqarWidgetStyleRecord?
    private let defaults: UserDefaults?
    private let reload: (String) -> Void

    /// Phase 1: the eight prayer widgets; the others are shown with their controls switched off («قريبًا»).
    var editable: Bool { card.styled }

    init(card: WaqarWidgetCard, defaults: UserDefaults? = WaqarWidgetPreviewData.group,
         reload: @escaping (String) -> Void = { WidgetCenter.shared.reloadTimelines(ofKind: $0) }) {
        self.card = card
        self.defaults = defaults
        self.reload = reload
        // History starts empty every time the editor opens (SPEC §7).
        let stored = WaqarWidgetStyles.record(for: card.kind, in: defaults)
        record = stored?.normalized(for: card) ?? .standard(for: card)
        saved = stored != nil
    }

    var controls: Set<WaqarWidgetControl> { WaqarWidgetRelevance.controls(card, record) }
    var style: WaqarWidgetStyle { record.style }

    /// One change: kept as one undo step and saved.
    func edit(_ change: (inout WaqarWidgetStyleRecord) -> Void) {
        guard editable else { return }
        let before = record
        var after = record
        change(&after)
        guard after != before else { return }
        record = after
        if liveStart == nil {
            history.changed(from: before, to: after, saved: saved)
            persist()
        }
    }

    /// A step of a drag or a scrub: shown at once, kept and saved when it ends.
    func live(_ change: (inout WaqarWidgetStyleRecord) -> Void) {
        guard editable else { return }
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
        if record != start { persist() }
    }

    func undo() {
        guard liveStart == nil, let step = history.undoStep() else { return }
        record = step.record
        if step.saved { persist() } else { forget() }
        show(tr("رجّعت آخر تغيير"))
    }

    /// «رجّع الشكل الأصلي» is offered while this widget is drawn with a saved look.
    var canRestoreOriginal: Bool { editable && saved }

    /// «رجّع الشكل الأصلي»: forgets the saved look (the phone draws the widget as before the page), shows the
    /// defaults, and keeps the look in «تراجع», which saves it again. No question asked: «تراجع» covers it.
    func restoreOriginal() {
        guard editable, liveStart == nil else { return }
        guard WaqarWidgetStyles.restoreOriginal(record, for: card, in: defaults, history: &history) else { return }
        saved = false
        record = .standard(for: card)
        reload(card.kind)
        show(tr("رجعت الويدجت لشكلها الأصلي"))
    }

    /// A tap on a part of the preview hides it.
    func hide(_ part: String) {
        guard let found = card.part(part), record.isOn(part, in: card) else { return }
        edit { $0.content[part] = false }
        show(tr("شلت «{}» · ترجّعه من «المحتوى»", tr(found.label)))
    }

    func toggle(_ part: String) {
        let on = record.isChosen(part, in: card)
        edit { $0.content[part] = !on }
    }

    var anyPartOff: Bool { card.parts.contains { !record.isChosen($0.id, in: card) } }

    func restoreAll() {
        edit { record in
            for part in card.parts { record.content[part.id] = true }
        }
        show(tr("رجعت كل الأجزاء"))
    }

    private func persist() {
        if WaqarWidgetStyles.save(record, for: card, to: defaults) { reload(card.kind) }
        saved = WaqarWidgetStyles.record(for: card.kind, in: defaults) != nil
    }

    /// Back to a step where nothing was saved: the widget is drawn as before the page again.
    private func forget() {
        if WaqarWidgetStyles.remove(kind: card.kind, from: defaults) { reload(card.kind) }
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
                    tabs
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                        .padding(.bottom, 4)
                    panes
                    restoreOriginalButton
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
        .overlay(alignment: .bottom) {
            toastView.animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: model.toast)
        }
        .accessibilityIdentifier("widgets.editor")
    }

    // MARK: - The pinned preview, the hint and «تراجع»

    private var previewScale: CGFloat {
        switch card.size {
        case .small: return 1
        case .medium: return 0.92
        case .large: return 0.66
        }
    }

    private var header: some View {
        VStack(spacing: 4) {
            TimelineView(.everyMinute) { context in
                WaqarWidgetPreview(card: card, record: model.editable ? model.record : nil,
                                   entry: WaqarWidgetPreviewData.entry(at: context.date), scale: previewScale)
                    .environment(\.waqarStyledTap, tapToHide)
                    .animation(model.isLive || reduceMotion ? nil : .easeInOut(duration: 0.44), value: model.record)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(WaqarWidgetBackdrop())
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(tr("معاينة {}", card.title))
            .accessibilityIdentifier("widgets.editor.preview")
            if model.editable {
                HStack(spacing: 8) {
                    Text(tr("اضغط أي جزء في الويدجت يختفي، وترجّعه من «المحتوى».")).font(.caption).foregroundStyle(T.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    undoButton
                }
                .frame(minHeight: 40)
                .padding(.top, 4)
            } else {
                HStack(spacing: 8) {
                    Text(tr("قريبًا")).font(.caption.weight(.bold)).foregroundStyle(T.onForest)
                        .padding(.horizontal, 9).padding(.vertical, 3)
                        .background(T.forest, in: Capsule())
                    Text(tr("تعديل هذي الويدجت جاي في تحديث قريب، وهي الحين على شكلها الحالي."))
                        .font(.caption).foregroundStyle(T.muted).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 40)
                .padding(.top, 4)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("widgets.editor.soon")
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .background(T.page)
    }

    /// A tap on a part of the preview hides it (styled widgets only).
    private var tapToHide: ((String) -> Void)? {
        guard model.editable else { return nil }
        let model = self.model
        return { part in model.hide(part) }
    }

    private var undoButton: some View {
        let can = model.history.canUndo
        return Button { model.undo() } label: {
            HStack(spacing: 6) {
                Image(systemName: rtl ? "arrow.uturn.right" : "arrow.uturn.left").font(.system(size: 14, weight: .bold))
                Text(tr("تراجع")).font(.system(size: 13, weight: .bold))
            }
            .foregroundStyle(T.forest)
            .padding(.horizontal, 12)
            .frame(minHeight: 38)
            .background(T.undo, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .padding(4)
            .contentShape(Rectangle())
        }
        .buttonStyle(WaqarPressStyle())
        .opacity(can ? 1 : 0)
        .offset(y: can || reduceMotion ? 0 : 4)
        .allowsHitTesting(can)
        .accessibilityHidden(!can)
        .accessibilityLabel(tr("تراجع"))
        .accessibilityHint(tr("رجّعت آخر تغيير"))
        .accessibilityIdentifier("widgets.editor.undo")
        .animation(ease, value: can)
    }

    // MARK: - Tabs

    private var tabs: some View {
        WaqarSlidingSegments(options: Tab.allCases, selection: tab, height: 50, radius: 12, spacing: 0,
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
        guard next != tab else { return }
        let all = Tab.allCases
        forward = (all.firstIndex(of: next) ?? 0) > (all.firstIndex(of: tab) ?? 0)
        if haptic { WaqarWidgetsHaptics.tick() }
        withAnimation(ease) { tab = next }
    }

    // MARK: - Panes

    private var panes: some View {
        // Laid out left to right so the swipe's direction is the finger's; the pane inside reads in the app's direction.
        ZStack(alignment: .top) {
            pane(tab)
                .environment(\.layoutDirection, .waqar)
                .id(tab)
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
                let all = Tab.allCases
                let index = all.firstIndex(of: tab) ?? 0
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
        .disabled(!model.editable)
        .opacity(model.editable ? 1 : 0.45)
    }

    /// «رجّع الشكل الأصلي», under every tab's pane while this widget has a saved look.
    @ViewBuilder private var restoreOriginalButton: some View {
        if model.canRestoreOriginal {
            Button {
                WaqarWidgetsHaptics.tick()
                withAnimation(ease) { model.restoreOriginal() }
            } label: {
                Text(tr("رجّع الشكل الأصلي"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(T.forest)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(WaqarPressStyle(scale: 0.98))
            .padding(.horizontal, 12)
            .padding(.bottom, 28)
            .accessibilityLabel(tr("رجّع الشكل الأصلي"))
            .accessibilityIdentifier("widgets.editor.restoreOriginal")
            .transition(.opacity)
        }
    }

    private var cardTransition: AnyTransition {
        reduceMotion ? .identity : .opacity.combined(with: .offset(y: -8))
    }

    // MARK: «الشكل»

    @ViewBuilder private var shapePane: some View {
        let style = model.style
        WaqarEditorCard(title: tr("الخلفية"),
                        note: tr("بالآيفون الشفافية تجي من الجوال: اضغط مطوّل على الشاشة ← تعديل ← «شفاف». ولما تختاره، يمشي على خيار «الأجزاء اللي داخلها».")) {
            WaqarSlidingSegments(options: WaqarWidgetRelevance.iOSBackgrounds, selection: style.bg, height: 72,
                                 identifier: { "widgets.editor.bg.\($0.rawValue)" },
                                 onSelect: { value, scrubbing in pick(scrubbing) { $0.style.choose(background: value) } },
                                 onScrubEnd: { model.endLive() }) { value, selected in
                WaqarIconOption(title: backgroundTitle(value), selected: selected) { backgroundChip(value) }
            }
        }
        if shown.contains(.parts) {
            WaqarEditorCard(title: tr("الأجزاء اللي داخلها"), small: tr("المربعات والأزرار")) {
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
        if shown.contains(.border) {
            WaqarEditorCard {
                Toggle(isOn: Binding(get: { model.style.border }, set: { on in model.edit { $0.style.border = on } })) {
                    Text(tr("إطار رفيع")).font(.system(size: 13.5))
                }
                .tint(T.forest)
                .padding(.vertical, 3)
                .accessibilityIdentifier("widgets.editor.border")
            }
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
            WaqarEditorCard(title: tr("لون المربعات"), small: tr("اللي فيها الصلوات")) {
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
            WaqarEditorCard(title: tr("لون الصلاة الجاية"), small: tr("اللي حولها إطار")) {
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
        WaqarEditorCard(title: tr("لون الكلام")) {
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
        WaqarEditorCard(title: tr("ظل للكلام"), small: tr("يوضّح الكلام فوق الصور")) {
            textSegments(S.Shadow.allCases, selection: style.tsh, id: "tsh",
                         title: { value in
                             switch value {
                             case .auto: return tr("تلقائي")
                             case .on: return tr("دايم")
                             case .off: return tr("بدون")
                             }
                         }) { $0.style.tsh = $1 }
        }
    }

    // MARK: «الخط والأرقام»

    @ViewBuilder private var digitsPane: some View {
        let style = model.style
        WaqarEditorCard(title: tr("الخط"), note: tr("آيات القرآن تبقى بخط المصحف دايم.")) {
            textSegments(S.Typeface.allCases, selection: style.font, id: "font",
                         title: { value in
                             switch value {
                             case .waqar: return tr("وقار")
                             case .plex: return tr("بسيط")
                             case .kufi: return tr("كوفي")
                             }
                         }) { $0.style.font = $1 }
        }
        slider(tr("حجم الكلام"), .size, value: style.size, range: S.sizeRange, standard: S.base.size, percent: true,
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
        WaqarEditorCard(title: tr("وش يطلع في «{}»", card.title), small: tr("{} من {} ظاهرة", "\(on)", "\(tiles.count)"),
                        note: tr("اضغط المربع يطفي، واضغطه مرة ثانية يشتغل.")) {
            VStack(spacing: 8) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(tiles) { part in tile(part) }
                }
                if model.anyPartOff {
                    Button { model.restoreAll() } label: {
                        Text(tr("رجّع كل الأجزاء"))
                            .font(WaqarBrandFont.numbers(size: 14, relativeTo: .body, weight: .bold, fallback: .body.weight(.bold)))
                            .foregroundStyle(T.forest)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(T.restore, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                    WaqarWidgetPreview(card: card, record: model.editable ? forced : nil,
                                       entry: WaqarWidgetPreviewData.entry(at: Date()), scale: tileScale)
                        .environment(\.waqarStyledFocus, part.id)
                        .allowsHitTesting(false)
                }
                .frame(maxWidth: .infinity, minHeight: 74)
                .frame(height: max(74, card.size.points.height * tileScale + 12))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .opacity(on ? 1 : 0.35)
                .grayscale(on ? 0 : 1)
                Text(tr(part.label))
                    .font(.system(size: 12.5, weight: .semibold))
                    .strikethrough(!on)
                    .foregroundStyle(on ? T.ink : T.muted)
                    .multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            .padding(6)
            .background(T.tile, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay {
                if on { RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(T.forest, lineWidth: 2) }
            }
            .overlay(alignment: .topLeading) {
                Text(on ? "✓" : "+")
                    .font(.system(size: 12, weight: .bold))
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
                        percent: Bool, id: String, apply: @escaping (inout WaqarWidgetStyleRecord, Int) -> Void) -> some View {
        WaqarEditorSlider(title: title, icon: icon, value: value, range: range, standard: standard,
                          shown: percent ? "\(value)%" : "\(value)", identifier: "widgets.editor.\(id)",
                          onLive: { next in model.live { apply(&$0, next) } },
                          onEnd: { model.endLive() },
                          onReset: { withAnimation(ease) { model.edit { apply(&$0, standard) } } })
    }

    private func backgroundTitle(_ value: S.Background) -> String {
        switch value {
        case .sky: return tr("سما الوقت")
        case .clear: return tr("شفافة")
        case .tint: return tr("ظل خفيف")
        case .glass: return tr("زجاج")
        case .solid: return tr("لون")
        }
    }

    private func partsTitle(_ value: S.Parts) -> String {
        switch value {
        case .fill: return tr("معبّاة")
        case .line: return tr("إطار بس")
        case .none: return tr("كلام بس")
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

    private var chip: RoundedRectangle { RoundedRectangle(cornerRadius: 9, style: .continuous) }

    @ViewBuilder private func backgroundChip(_ value: S.Background) -> some View {
        switch value {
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
                .font(.system(size: 13))
                .foregroundStyle(T.onForest)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 15).padding(.vertical, 8)
                .background(T.forest, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
