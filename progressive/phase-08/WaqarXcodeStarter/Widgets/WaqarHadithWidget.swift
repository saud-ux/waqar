import SwiftUI
import UIKit
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D293 (owner, 2026-12-31: «احعل الاساسي دائما الصور في حديث اليوم اسم الله ايه اليوم»): «حديث اليوم», a NEW kind in small, medium
// and large, and the photo that it and «آية اليوم» stand on. The app writes the coming days' hadiths to the App Group
// (WaqarHadithWidgetPublisher); with none there it shows the verse of the day. Never rename the kind.

/// The ground of a widget in a look of «الويدجت»: the photo of its card on Home in the app's look, or what «الخلفية» says.
struct WaqarDayGround: View {
    let card: WaqarWidgetCard
    let record: WaqarWidgetStyleRecord
    let facts: WaqarWidgetFacts
    /// The hadith's photo; the verse's without it.
    var hadith = false
    let shape: WaqarNameWidgetContent.Shape
    @Environment(\.colorScheme) private var scheme
    @Environment(\.waqarWidgetOlive) private var olive

    var body: some View {
        if card.id != WaqarWidgetCatalog.nameOfDay, WaqarWidgetCatalog.onPhoto.contains(card.id), record.isOn("photo", in: card) {
            styledRGB(0x22384E)
                .overlay {
                    if let image = Self.photo(hadith ? "hadith" : "verse", olive ? "olive" : scheme == .dark ? "dark" : "light", shape) {
                        Image(uiImage: image).resizable().scaledToFill()
                    }
                }
                .clipped()
                .overlay { LinearGradient(colors: [styledRGB(0x0B1822, 0.32), styledRGB(0x0B1822, 0.46)], startPoint: .top, endPoint: .bottom) }
                .overlay {
                    if record.style.drawsBorder {
                        ContainerRelativeShape().strokeBorder((record.style.txt == .d ? styledRGB(0x1E2A25) : .white).opacity(0.7), lineWidth: CGFloat(record.style.bw))
                    }
                }
                .accessibilityHidden(true)
        } else {
            WaqarStyledBackground(style: record.style, facts: facts)
        }
    }

    /// What the verse and the hadith are with nothing saved; nil for the widgets with a drawing of their own.
    static func approved(_ card: WaqarWidgetCard) -> WaqarWidgetStyleRecord? {
        card.id != WaqarWidgetCatalog.nameOfDay && WaqarWidgetCatalog.onPhoto.contains(card.id) ? .standard(for: card) : nil
    }

    static func approved(kind: String) -> (WaqarWidgetCard, WaqarWidgetStyleRecord)? {
        WaqarWidgetCatalog.styledCard(kind: kind).flatMap { card in approved(card).map { (card, $0) } }
    }

    /// «آية اليوم» is on its photo now, not on a sky that changes through the day.
    static var showsPhoto: Bool {
        guard let (card, record) = WaqarWidgetStyles.styledRecord(kind: WaqarWidgetCatalog.verseKind, in: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)) else { return true }
        return record.isOn("photo", in: card) || record.style.bg != .sky
    }

    /// The widget has it cut for each size (Widgets/DayPhotos, made by tools/build_day_photos.py): a widget has about 30 MB
    /// for everything. The app draws the card's own.
    private static func photo(_ kind: String, _ look: String, _ shape: WaqarNameWidgetContent.Shape) -> UIImage? {
        let name = "zad_\(look)_\(kind)"
        let url = Bundle.main.url(forResource: name + "." + shape.rawValue, withExtension: "jpg") ?? Bundle.main.url(forResource: name, withExtension: "webp")
        return url.flatMap { UIImage(contentsOfFile: $0.path) }
    }
}

struct WaqarHadithEntry: TimelineEntry {
    var date: Date
    var content: WaqarHadithWidgetContent?
    var snapshot: WaqarWidgetSnapshot?
    var today: WaqarHadithWidgetContent.Day? { content?.on(date) }
    /// The app has not been opened yet: there is neither a hadith nor a verse to show.
    var waits: Bool { today == nil && snapshot.flatMap { WaqarWidgetTimeline.dailyText(in: $0, at: date) }?.verse == nil }
}

struct WaqarHadithProvider: TimelineProvider {
    private func entry(_ date: Date) -> WaqarHadithEntry {
        WaqarLanguageStore.loadForWidgets()
        let group = UserDefaults(suiteName: WaqarWidgetStorage.appGroup)
        return WaqarHadithEntry(date: date, content: WaqarHadithWidgetContent.load(from: group), snapshot: WaqarWidgetStorage.load(from: group))
    }

    /// The phone's list of widgets: today's hadith, or the sample until the app has been opened.
    private func shown() -> WaqarHadithEntry {
        var now = entry(.now)
        if now.waits, var sample = WaqarHadithWidgetContent.sample {
            sample.day = WaqarNameWidgetContent.key(now.date)
            now.content = WaqarHadithWidgetContent(days: [sample])
        }
        return now
    }

    func placeholder(in context: Context) -> WaqarHadithEntry { shown() }
    func getSnapshot(in context: Context, completion: @escaping (WaqarHadithEntry) -> Void) { completion(context.isPreview ? shown() : entry(.now)) }

    /// Now, then each of the next two midnights.
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaqarHadithEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let nights = (1...2).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now)) }
        completion(Timeline(entries: ([now] + nights).map(entry), policy: .atEnd))
    }
}

struct WaqarHadithWidgetView: View {
    let entry: WaqarHadithEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let (card, record) = WaqarWidgetStyles.styledRecord(kind: WaqarHadithWidgetContent.kind, in: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
            ?? WaqarDayGround.approved(kind: WaqarHadithWidgetContent.kind) {
            let facts = WaqarWidgetFacts(entry: WaqarWidgetEntry(date: entry.date, snapshot: entry.snapshot))
            WaqarStyledWidget(card: card, record: record, facts: facts, extras: WaqarStyledExtras(hadith: entry.today?.text, waits: entry.waits))
                .accessibilityElement(children: .combine)
                .environment(\.layoutDirection, .waqar)
                .environment(\.locale, WaqarArabic.locale)
                .widgetURL((entry.today == nil ? WaqarDeepLink.tab(.home) : .hadithOfDay).url)
                .waqarWidgetGround {
                    WaqarDayGround(card: card, record: record, facts: facts, hadith: entry.today != nil || entry.waits, shape: .init(family) ?? .medium)
                }
                .waqarWidgetLook()
        }
    }
}

struct HadithOfDayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WaqarHadithWidgetContent.kind, provider: WaqarHadithProvider()) { WaqarHadithWidgetView(entry: $0) }
            .configurationDisplayName(tr("حديث اليوم"))
            .description(tr("حديث نبوي كل يوم على صورة، كاملًا كما ورد."))
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
