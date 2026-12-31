import SwiftUI
import UIKit
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D260 (owner, 2026-12-26): «الويدجت», opened from «المزيد» (SPEC-ALL §2): the Lock Screen widgets' text size (D206,
// moved here from «المزيد») with a small Lock Screen preview, then every Home Screen widget of Waqar by category,
// each drawn live in its saved look with its name and size. A tap opens the widget's editor.

struct WaqarWidgetsHubScreen: View {
    /// D206: saved in the App Group, where the widget extension reads it (the same key as before).
    @AppStorage(WaqarLockWidgetTextSize.storageKey, store: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
    private var lockWidgetTextSize = WaqarLockWidgetTextSize.standard.rawValue
    @State private var saved: [String: WaqarWidgetStyleRecord] = [:]
    /// "kind" and "kind|family" of the widgets placed on this phone; nil until WidgetKit answers.
    @State private var placed: Set<String>?
    @State private var toast: WaqarWidgetToast?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private typealias T = WaqarWidgetsPalette

    var body: some View {
        ScrollView {
            TimelineView(.everyMinute) { context in
                let entry = WaqarWidgetPreviewData.entry(at: context.date)
                // Lazy: twenty-two live widgets at once held the page still as it opened.
                LazyVStack(alignment: .leading, spacing: 0) {
                    section(tr("شاشة القفل"))
                    lockCard(entry)
                    section(tr("الشاشة الرئيسية"), small: tr("اضغط أي ويدجت وعدّلها"))
                        .padding(.top, 10)
                    ForEach(WaqarWidgetCard.Category.allCases, id: \.self) { category in
                        categorySection(category, entry: entry)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 40)
        }
        .background(T.page.ignoresSafeArea())
        .foregroundStyle(T.ink)
        .navigationTitle(tr("الويدجت"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .overlay(alignment: .bottom) {
            toastView.animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: toast)
        }
        .onAppear {
            // Back from an editor: its saved look and «معدّلة».
            saved = WaqarWidgetStyles.load(from: WaqarWidgetPreviewData.group)
            refreshPlaced()
        }
        .accessibilityIdentifier("widgets.hub")
    }

    private func section(_ title: String, small: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(WaqarBrandFont.numbers(size: 13.5, relativeTo: .subheadline, weight: .bold, fallback: .subheadline.weight(.bold)))
                .foregroundStyle(T.muted)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 6)
            if let small { Text(small).font(.caption).foregroundStyle(T.muted) }
        }
        .padding(.horizontal, 8)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    // MARK: - «شاشة القفل»

    private var lockSize: WaqarLockWidgetTextSize { WaqarLockWidgetTextSize(rawValue: lockWidgetTextSize) ?? .standard }

    private func lockCard(_ entry: WaqarWidgetEntry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text("Aa")
                    .font(.system(size: WaqarLook.text(16, .widgets), weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 38, height: 38)
                    .background(LinearGradient(colors: [Color(hex: 0x7C8FB5), Color(hex: 0x4A5C86)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous))
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("خط ويدجت شاشة القفل")).font(.body.weight(.semibold)).foregroundStyle(T.ink)
                    Text(tr("لكل ويدجتات وقار على شاشة القفل")).font(.caption).foregroundStyle(T.muted)
                }
            }
            Picker(tr("خط ويدجت شاشة القفل"), selection: Binding(
                get: { lockSize },
                set: { new in
                    guard new.rawValue != lockWidgetTextSize else { return }
                    lockWidgetTextSize = new.rawValue
                    WidgetCenter.shared.reloadAllTimelines()
                    show(tr("خط ويدجت شاشة القفل: {}", new.title))
                })) {
                ForEach(WaqarLockWidgetTextSize.allCases) { size in
                    Text(size.title).tag(size)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("widgets.lockWidgetTextSize")
            lockPreview(entry)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(T.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
    }

    /// The Lock Screen with two of Waqar's Lock Screen widgets, drawn by their own code at the chosen size.
    private func lockPreview(_ entry: WaqarWidgetEntry) -> some View {
        let facts = WaqarWidgetFacts(entry: entry)
        let locale = WaqarArabic.locale
        let day = WaqarArabic.westernDigits(entry.date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale)))
        let clock = WaqarArabic.westernDigits(entry.date.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute().locale(locale)))
        return VStack(spacing: 6) {
            Text(day).font(.system(size: WaqarLook.text(13, .widgets), weight: .semibold)).opacity(0.92)
            Text(clock).font(.system(size: WaqarLook.text(60, .widgets), weight: .semibold).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
                .environment(\.layoutDirection, .leftToRight)
            HStack(spacing: 10) {
                LockQuranCircularView(facts: facts)
                    .frame(width: 66, height: 66)
                    .background(Color.white.opacity(0.16), in: Circle())
                LockPrayerRectangularView(facts: facts)
                    .padding(.horizontal, 11).padding(.vertical, 7)
                    .frame(width: 168, height: 66)
                    .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
            }
            .environment(\.waqarLockTextScale, lockSize.scale)
            .environment(\.layoutDirection, .waqar)
            .environment(\.locale, WaqarArabic.locale)
        }
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity, minHeight: 196)
        .background(WaqarWidgetBackdrop())
        .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("معاينة شاشة القفل"))
        .accessibilityIdentifier("widgets.lockPreview")
    }

    // MARK: - «الشاشة الرئيسية»

    @ViewBuilder private func categorySection(_ category: WaqarWidgetCard.Category, entry: WaqarWidgetEntry) -> some View {
        let cards = WaqarLook.arranged(.widgets, WaqarWidgetCatalog.cards) { $0.id }
            .filter { $0.category == category && ($0.id != WaqarWidgetCatalog.nameOfDay || WaqarNames.listsWidget)
                && ($0.id != WaqarWidgetCatalog.hadithOfDay || WaqarHadiths.shared.shown != nil) }
        section(tr(category.heading), small: "\(cards.count)")
        VStack(spacing: 10) {
            ForEach(Array(rows(cards).enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 10) {
                    ForEach(row) { card in
                        cardView(card, entry: entry)
                    }
                    if row.count == 1 && row[0].size != .medium {
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Two to a row; a medium widget takes the whole row.
    private func rows(_ cards: [WaqarWidgetCard]) -> [[WaqarWidgetCard]] {
        var out: [[WaqarWidgetCard]] = []
        var pending: WaqarWidgetCard?
        for card in cards {
            if card.size == .medium {
                if let waiting = pending { out.append([waiting]); pending = nil }
                out.append([card])
            } else if let waiting = pending {
                out.append([waiting, card])
                pending = nil
            } else {
                pending = card
            }
        }
        if let waiting = pending { out.append([waiting]) }
        return out
    }

    private func scale(_ size: WaqarWidgetCard.Size) -> CGFloat {
        switch size {
        case .small: return 0.62
        case .medium: return 0.66
        case .large: return 0.42
        }
    }

    /// The widget's saved look (nil: drawn as it is today, as on the phone).
    private func record(_ card: WaqarWidgetCard) -> WaqarWidgetStyleRecord? {
        saved[card.storeKey]
    }

    private func isChanged(_ card: WaqarWidgetCard) -> Bool {
        guard let record = record(card) else { return false }
        return !record.isDefault(for: card)
    }

    private func isPlaced(_ card: WaqarWidgetCard) -> Bool {
        guard let placed else { return false }
        if WaqarWidgetCatalog.kindsWithSizes.contains(card.kind) {
            return placed.contains("\(card.kind)|\(card.size.rawValue)")
        }
        return placed.contains(card.kind)
    }

    private func cardView(_ card: WaqarWidgetCard, entry: WaqarWidgetEntry) -> some View {
        let changed = isChanged(card), onPhone = isPlaced(card)
        return NavigationLink {
            WaqarWidgetEditorScreen(card: card)
        } label: {
            VStack(spacing: 0) {
                WaqarWidgetPreview(card: card, record: record(card), entry: entry, scale: scale(card.size))
                    .allowsHitTesting(false)
                    .frame(maxWidth: .infinity, minHeight: 124)
                    .padding(.vertical, 12)
                    .background(WaqarWidgetBackdrop())
                    .overlay(alignment: .topTrailing) {
                        if onPhone { badge(tr("في جوالك"), filled: false) }
                    }
                    .overlay(alignment: .topLeading) {
                        if changed { badge(tr("معدّلة"), filled: true) }
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.title)
                        .font(.system(size: WaqarLook.text(13, .widgets), weight: .semibold))
                        .foregroundStyle(T.ink)
                        .lineSpacing(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(card.size.word).font(.system(size: WaqarLook.text(11.5, .widgets))).foregroundStyle(T.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(T.card)
            .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
        }
        .buttonStyle(WaqarPressStyle(scale: 0.98))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([card.title, card.size.word, onPhone ? tr("في جوالك") : nil, changed ? tr("معدّلة") : nil]
            .compactMap { $0 }.joined(separator: "، "))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("widgets.card.\(card.id)")
    }

    private func badge(_ text: String, filled: Bool) -> some View {
        Text(text)
            .font(.system(size: WaqarLook.text(10.5, .widgets), weight: .bold))
            .foregroundStyle(filled ? T.onForest : Color(hex: 0x254D32))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(filled ? T.forest : Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: WaqarLook.corner(9), style: .continuous))
            .padding(7)
    }

    /// «في جوالك»: the Home Screen widgets of Waqar placed on this phone, as WidgetKit reports them.
    private func refreshPlaced() {
        WidgetCenter.shared.getCurrentConfigurations { result in
            guard case .success(let widgets) = result else { return }
            var found = Set<String>()
            for widget in widgets {
                found.insert(widget.kind)
                switch widget.family {
                case .systemSmall: found.insert("\(widget.kind)|small")
                case .systemMedium: found.insert("\(widget.kind)|medium")
                case .systemLarge: found.insert("\(widget.kind)|large")
                default: break
                }
            }
            DispatchQueue.main.async { placed = found }
        }
    }

    // MARK: - Toast

    private func show(_ text: String) {
        toast = WaqarWidgetToast(text: text)
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    @ViewBuilder private var toastView: some View {
        if let shown = toast {
            Text(shown.text)
                .font(.system(size: WaqarLook.text(13, .widgets)))
                .foregroundStyle(T.onForest)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 15).padding(.vertical, 8)
                .background(T.forest, in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
                .padding(.bottom, 30)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 10)))
                .id(shown.id)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .task(id: shown.id) {
                    try? await Task.sleep(nanoseconds: 1_700_000_000)
                    if toast == shown { toast = nil }
                }
        }
    }
}
