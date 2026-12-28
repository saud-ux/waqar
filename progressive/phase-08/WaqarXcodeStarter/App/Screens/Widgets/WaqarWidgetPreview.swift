import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D260: «الويدجت» draws each widget with the widgets' own code (Widgets/*.swift, compiled in the app too), with the
// day the app wrote for the widgets, or the widget gallery's sample (marked «معاينة») before it has written one.

enum WaqarWidgetPreviewData {
    static var group: UserDefaults? { UserDefaults(suiteName: WaqarWidgetStorage.appGroup) }

    /// What the widgets read at `date`.
    static func entry(at date: Date) -> WaqarWidgetEntry {
        if let snapshot = WaqarWidgetStorage.load(from: group) {
            return WaqarWidgetEntry(date: date, snapshot: snapshot)
        }
        return WaqarWidgetEntry(date: date, snapshot: WaqarWidgetTimeline.sampleSnapshot(now: date), isSample: true)
    }
}

extension WaqarWidgetCard.Size {
    /// The widget's size on an iPhone, in points.
    var points: CGSize {
        switch self {
        case .small: return CGSize(width: 158, height: 158)
        case .medium: return CGSize(width: 338, height: 158)
        case .large: return CGSize(width: 338, height: 354)
        }
    }

    var family: WidgetFamily {
        switch self {
        case .small: return .systemSmall
        case .medium: return .systemMedium
        case .large: return .systemLarge
        }
    }
}

/// A widget as the Home Screen shows it, at `scale`: in `record`'s look, or as it is today without one.
struct WaqarWidgetPreview: View {
    let card: WaqarWidgetCard
    let record: WaqarWidgetStyleRecord?
    let entry: WaqarWidgetEntry
    var scale: CGFloat = 1

    var body: some View {
        let size = card.size.points
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        widget
            .frame(width: size.width, height: size.height)
            .containerShape(shape)
            .clipShape(shape)
            .scaleEffect(scale)
            .frame(width: size.width * scale, height: size.height * scale)
    }

    private var widget: some View {
        let facts = WaqarWidgetFacts(entry: entry)
        return ZStack {
            background(facts)
            content(facts).padding(16)
        }
        .environment(\.waqarLockTextScale, WaqarLockWidgetTextSize.stored.scale)
        .environment(\.layoutDirection, .waqar)
        .environment(\.locale, WaqarArabic.locale)
        .environment(\.waqarShownFamily, card.size.family)
        .waqarWidgetLook()
    }

    /// «اسم اليوم»: the coming days' names as the app wrote them for the widget.
    private var name: WaqarNameWidgetContent? { card.id == WaqarWidgetCatalog.nameOfDay ? WaqarNameWidgetContent.load(from: WaqarWidgetPreviewData.group) : nil }

    @ViewBuilder private func background(_ facts: WaqarWidgetFacts) -> some View {
        if let today = name?.on(entry.date) {
            WaqarNameGround(today: today, record: record, facts: facts, shape: .init(card.size.family) ?? .medium)
        } else if let record {
            WaqarStyledBackground(style: record.style, facts: facts)
        } else if let type = WaqarWidgetType(rawValue: card.kind) {
            waqarDailyBackground(type, family: card.size.family, facts: facts)
        } else {
            D238PaperBackground()
        }
    }

    @ViewBuilder private func content(_ facts: WaqarWidgetFacts) -> some View {
        let group = WaqarWidgetPreviewData.group
        if let content = name, let today = content.on(entry.date) {
            WaqarNameWords(today: today, record: record, size: CGFloat(content.size), family: card.size.family)
        } else if let record {
            WaqarStyledWidget(card: card, record: record, facts: facts, extras: .stored(in: group))
        } else if let type = WaqarWidgetType(rawValue: card.kind) {
            WaqarWidgetContentView(type: type, facts: facts)
        } else if card.kind == WaqarD238Kind.adhkarCounter {
            AdhkarCounterView(entry: WaqarAdhkarCounterEntry(date: entry.date, snapshot: entry.snapshot,
                                                             count: WaqarWidgetAdhkarCount.load(from: group), isSample: entry.isSample))
        } else if card.kind == WaqarD238Kind.listening {
            ListeningWidgetView(entry: WaqarListeningEntry(date: entry.date, state: WaqarWidgetListening.load(from: group)))
        } else if card.kind == WaqarPanelWidgetContent.kind {
            WaqarPanelWidgetView(entry: WaqarPanelWidgetEntry(date: entry.date, content: WaqarPanelWidgetContent.load(from: group),
                                                              snapshot: entry.snapshot, isSample: entry.isSample))
        }
    }
}

/// The soft dusk behind a widget preview, a stand-in for the wallpaper (the design's backdrop).
struct WaqarWidgetBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(stops: [.init(color: Color(red: 34 / 255, green: 64 / 255, blue: 111 / 255), location: 0),
                                   .init(color: Color(red: 53 / 255, green: 91 / 255, blue: 140 / 255), location: 0.38),
                                   .init(color: Color(red: 108 / 255, green: 134 / 255, blue: 174 / 255), location: 0.62),
                                   .init(color: Color(red: 199 / 255, green: 155 / 255, blue: 174 / 255), location: 0.82),
                                   .init(color: Color(red: 226 / 255, green: 181 / 255, blue: 185 / 255), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color(red: 1, green: 214 / 255, blue: 222 / 255).opacity(0.45), .clear],
                           center: UnitPoint(x: 0.3, y: 0.72), startRadius: 0, endRadius: 180)
        }
        .accessibilityHidden(true)
    }
}
