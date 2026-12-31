import SwiftUI
import UIKit
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D268 «الصورة كاملة» (owner, 2026-12-28): «اسم اليوم», a NEW kind in small, medium and large, and on the Lock Screen as a
// circle and a card. The app writes the coming days' names to the App Group (WaqarNameWidgetPublisher); with none there it
// shows the verse of the day. Never rename the kind.

struct WaqarNameEntry: TimelineEntry {
    var date: Date
    var content: WaqarNameWidgetContent?
    var snapshot: WaqarWidgetSnapshot?
    var today: WaqarNameWidgetContent.Day? { content?.on(date) }
    /// The app has not been opened yet: there is neither a name nor a verse to show.
    var waits: Bool { today == nil && snapshot.flatMap { WaqarWidgetTimeline.dailyText(in: $0, at: date) }?.verse == nil }
}

struct WaqarNameProvider: TimelineProvider {
    private func entry(_ date: Date) -> WaqarNameEntry {
        WaqarLanguageStore.loadForWidgets()
        let group = UserDefaults(suiteName: WaqarWidgetStorage.appGroup)
        return WaqarNameEntry(date: date, content: WaqarNameWidgetContent.load(from: group), snapshot: WaqarWidgetStorage.load(from: group))
    }

    /// The phone's list of widgets, and the moment before a new widget is ready: today's name, or the sample until the app
    /// has been opened, never an empty card.
    private func shown() -> WaqarNameEntry {
        var now = entry(.now)
        if now.today == nil, var sample = WaqarNameWidgetContent.sample {
            sample.day = WaqarNameWidgetContent.key(now.date)
            now.content = WaqarNameWidgetContent(days: [sample], size: 1)
        }
        return now
    }

    func placeholder(in context: Context) -> WaqarNameEntry { shown() }
    func getSnapshot(in context: Context, completion: @escaping (WaqarNameEntry) -> Void) { completion(context.isPreview ? shown() : entry(.now)) }

    /// Now, then each of the next two midnights.
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaqarNameEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let nights = (1...2).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now)) }
        completion(Timeline(entries: ([now] + nights).map(entry), policy: .atEnd))
    }
}

/// The look saved on «الويدجت» (D260), or the approved widget with nothing saved.
struct WaqarNameLook {
    var record: WaqarWidgetStyleRecord?
    var ink: WaqarStyledInk?
    private let card = WaqarWidgetCatalog.card(WaqarWidgetCatalog.nameOfDay)

    init(_ record: WaqarWidgetStyleRecord?, scheme: ColorScheme) {
        self.record = record
        ink = record.map { WaqarStyledInk(style: $0.style, scheme: scheme) }
    }

    func on(_ part: String) -> Bool { card.flatMap { card in record.map { $0.isOn(part, in: card) } } ?? true }
    func part(_ id: String) -> WaqarStyledPart { WaqarStyledPart(id: id, label: card?.part(id)?.label ?? "") }
    var k: CGFloat { ink?.k ?? 1 }
    /// D293: in the middle of «إطار عاجي».
    var framed: Bool { record?.style.bg == .frame && !on("photo") }
    private var approved: Bool { record.map { on("photo") && $0.style.txt == .auto } ?? true }
    /// «تلقائي» over a photo is the approved cream.
    var words: Color { approved ? Color(red: 1, green: 0.976, blue: 0.925) : ink?.t ?? .white }
    var shadow: Color {
        guard let record, let ink else { return .black.opacity(0.5) }
        if on("photo"), record.style.tsh == .auto { return ink.darkText && record.style.txt != .auto ? .white.opacity(0.5) : .black.opacity(0.5) }
        return ink.shadow ? ink.shadowColor : .clear
    }
    /// The face around the name, which keeps its own.
    func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if let ink, let record, record.style.font != .waqar { return ink.body(size) }
        return .system(size: size * k, weight: weight)
    }
}

/// The ground: the whole photo, dark only under the words, or what «الخلفية» says once the photo is off.
struct WaqarNameGround: View {
    let today: WaqarNameWidgetContent.Day
    let record: WaqarWidgetStyleRecord?
    let facts: WaqarWidgetFacts
    let shape: WaqarNameWidgetContent.Shape
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let look = WaqarNameLook(record, scheme: scheme)
        if let record, !look.on("photo") {
            WaqarStyledBackground(style: record.style, facts: facts)
        } else {
            photo.overlay {
                if let record, record.style.drawsBorder {
                    ContainerRelativeShape().strokeBorder(look.words.opacity(0.7), lineWidth: CGFloat(record.style.bw))
                }
            }
        }
    }

    private var photo: some View {
        Color(red: Double(today.tint >> 16 & 255) / 255, green: Double(today.tint >> 8 & 255) / 255, blue: Double(today.tint & 255) / 255)
            .overlay {
                if let file = WaqarNameWidgetContent.photo(today, shape), let image = UIImage(contentsOfFile: file.path) {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .overlay {
                LinearGradient(stops: [.init(color: .black.opacity(0), location: shape == .large ? 0.35 : 0.1), .init(color: .black.opacity(0.46), location: 0.62),
                                       .init(color: .black.opacity(0.68), location: 1)], startPoint: .top, endPoint: .bottom)
            }
    }
}

/// The label, the name, and in the medium and large sizes its verse; the page's previews draw it too.
struct WaqarNameWords: View {
    let today: WaqarNameWidgetContent.Day
    let record: WaqarWidgetStyleRecord?
    /// The names' size, as chosen on the panel (D267).
    let size: CGFloat
    let family: WidgetFamily
    @Environment(\.colorScheme) private var scheme

    private var large: Bool { family == .systemLarge }

    var body: some View {
        let look = WaqarNameLook(record, scheme: scheme)
        // The largest verse that fits whole; one too long to be read here is left out, never cut.
        ViewThatFits(in: .vertical) {
            if family != .systemSmall, today.verse != nil, look.on("verse") {
                ForEach((large ? [21, 19, 17, 15] : [18, 16, 14.5, 13.5]) as [CGFloat], id: \.self) { size in lines(look, verse: size * look.k) }
            }
            lines(look, verse: nil)
        }
        .frame(maxWidth: .infinity, maxHeight: large && !look.framed ? 215 : .infinity, alignment: look.framed ? .center : .bottomLeading)
        .frame(maxHeight: .infinity, alignment: look.framed ? .center : .bottomLeading)
        .multilineTextAlignment(look.framed ? .center : .leading)
        .foregroundStyle(look.words)
        .shadow(color: look.shadow, radius: 2.5, y: 1)
    }

    /// Only where the app is read from the left.
    private var latin: String? { LayoutDirection.waqar == .leftToRight ? today.latin : nil }

    private func lines(_ look: WaqarNameLook, verse size: CGFloat?) -> some View {
        VStack(alignment: look.framed ? .center : .leading, spacing: 0) {
            if look.on("title") { Text(tr("اسم اليوم")).font(look.font(12, .semibold)).modifier(look.part("title")) }
            Text(today.name)
                .font(WaqarNameWidgetFace.font((large ? 46 : family == .systemMedium ? 31 : 34) * self.size * look.k))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .fixedSize(horizontal: false, vertical: true)
                .waqarSaid(latin, beside: family == .systemMedium, font: look.font(large ? 17 : family == .systemMedium ? 15 : 13.5, .semibold))
            if let size, let text = today.verse {
                Text(text)
                    .arabicContent()
                    .font(.custom("kfgqpchafsv3", fixedSize: size))
                    .lineSpacing(1)
                    .fixedSize(horizontal: false, vertical: true)
                    .modifier(look.part("verse"))
                if look.on("place"), let place = today.place {
                    Text(place).font(look.font(11.5)).opacity(0.85).padding(.top, 2).modifier(look.part("place"))
                }
            }
        }
    }
}

/// The names' own face.
enum WaqarNameWidgetFace {
    static func font(_ size: CGFloat) -> Font {
        WaqarStyledFonts.ensure()
        return .custom("ArefRuqaa-Bold", fixedSize: size)
    }
}

struct WaqarNameWidgetView: View {
    let entry: WaqarNameEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var phoneScheme
    private var scheme: ColorScheme { WaqarWidgetLook.stored.scheme ?? phoneScheme }

    private var record: WaqarWidgetStyleRecord? {
        family.isAccessory ? nil : WaqarWidgetStyles.styledRecord(kind: WaqarNameWidgetContent.kind, in: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))?.1
    }

    var body: some View {
        Group {
            if let today = entry.today {
                switch family {
                case .accessoryCircular: circle(today)
                case .accessoryRectangular: card(today)
                default:
                    WaqarNameWords(today: today, record: record, size: CGFloat(entry.content?.size ?? 1), family: family)
                        .accessibilityElement(children: .combine)
                }
            } else {
                dailyVerse
            }
        }
        .environment(\.layoutDirection, .waqar)
        .environment(\.locale, WaqarArabic.locale)
        .widgetURL((entry.today == nil ? WaqarDeepLink.tab(.home) : .nameOfDay).url)
        .waqarWidgetGround(accessory: family.isAccessory) {
            if family.isAccessory { Color.clear }
            else if let today = entry.today {
                WaqarNameGround(today: today, record: record, facts: WaqarWidgetFacts(entry: WaqarWidgetEntry(date: entry.date, snapshot: entry.snapshot)),
                                shape: .init(family) ?? .medium)
            } else if entry.waits, let sample = WaqarNameWidgetContent.sample {
                WaqarNameGround(today: sample, record: nil, facts: WaqarWidgetFacts(entry: WaqarWidgetEntry(date: entry.date, snapshot: nil)),
                                shape: .init(family) ?? .medium)
            } else { D238Palette(scheme).paper }
        }
        .waqarWidgetLook(accessory: family.isAccessory)
    }

    private func face(_ size: CGFloat) -> Font { WaqarNameWidgetFace.font(size * CGFloat(entry.content?.size ?? 1)) }

    private func circle(_ today: WaqarNameWidgetContent.Day) -> some View {
        ZStack {
            AccessoryWidgetBackground()
            Text(today.name).font(face(26)).lineLimit(1).minimumScaleFactor(0.45).padding(.horizontal, 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("اسم اليوم") + tr("، ") + today.name)
    }

    private func card(_ today: WaqarNameWidgetContent.Day) -> some View {
        VStack(spacing: 0) {
            Text(tr("اسم اليوم")).font(.system(size: 13, weight: .semibold)).opacity(0.85)
            Text(today.name).font(face(36)).lineLimit(1).minimumScaleFactor(0.5).widgetAccentable()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var dailyVerse: some View {
        let text = entry.snapshot.flatMap { WaqarWidgetTimeline.dailyText(in: $0, at: entry.date) }
        if family.isAccessory {
            Text(tr("وقار")).font(.system(size: 17, weight: .bold))
        } else if entry.waits {
            // On the sample's photo: what this widget is, and what it needs.
            VStack(alignment: .leading, spacing: 3) {
                Text(tr("اسم اليوم")).font(.system(size: 19, weight: .bold))
                Text(tr("افتح وقار ليظهر اسم اليوم.")).font(.system(size: 13)).opacity(0.9).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Color(red: 1, green: 0.976, blue: 0.925))
            .shadow(color: .black.opacity(0.5), radius: 2.5, y: 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        } else {
            VStack(spacing: 4) {
                Text(tr("آية اليوم")).font(.system(size: 11, weight: .semibold)).foregroundStyle(D238Palette(scheme).goldText)
                if let verse = text?.verse {
                    DuaText(text: verse, isQuran: true, size: family == .systemSmall ? 16 : 19).foregroundStyle(D238Palette(scheme).ink)
                }
            }
        }
    }
}

private extension View {
    /// How the name is said: under it, or beside it in the medium size, which has no line to spare.
    @ViewBuilder func waqarSaid(_ latin: String?, beside: Bool, font: Font) -> some View {
        if let latin {
            let words = Text(latin).font(font).lineLimit(1).minimumScaleFactor(0.7)
            if beside { HStack(spacing: 12) { self; words } } else { VStack(alignment: .leading, spacing: 0) { self; words } }
        } else {
            self
        }
    }
}

struct NameOfDayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WaqarNameWidgetContent.kind, provider: WaqarNameProvider()) { WaqarNameWidgetView(entry: $0) }
            .configurationDisplayName(tr("اسم اليوم"))
            .description(tr("اسم من أسماء الله الحسنى كل يوم على صورته، ومعه آيته."))
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
    }
}
