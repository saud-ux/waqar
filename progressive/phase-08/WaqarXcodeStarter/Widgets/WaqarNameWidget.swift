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
}

struct WaqarNameProvider: TimelineProvider {
    private func entry(_ date: Date) -> WaqarNameEntry {
        WaqarLanguageStore.loadForWidgets()
        let group = UserDefaults(suiteName: WaqarWidgetStorage.appGroup)
        return WaqarNameEntry(date: date, content: WaqarNameWidgetContent.load(from: group), snapshot: WaqarWidgetStorage.load(from: group))
    }

    func placeholder(in context: Context) -> WaqarNameEntry { entry(.now) }
    func getSnapshot(in context: Context, completion: @escaping (WaqarNameEntry) -> Void) { completion(entry(.now)) }

    /// Now, then each of the next three midnights.
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaqarNameEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let nights = (1...3).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now)) }
        completion(Timeline(entries: ([now] + nights).map(entry), policy: .atEnd))
    }
}

struct WaqarNameWidgetView: View {
    let entry: WaqarNameEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    private static let cream = Color(red: 1, green: 0.976, blue: 0.925)
    private var large: Bool { family == .systemLarge }

    var body: some View {
        Group {
            if let today = entry.today {
                switch family {
                case .accessoryCircular: circle(today)
                case .accessoryRectangular: card(today)
                default: words(today)
                }
            } else {
                dailyVerse
            }
        }
        .environment(\.layoutDirection, .waqar)
        .environment(\.locale, WaqarArabic.locale)
        .widgetURL((entry.today == nil ? WaqarDeepLink.tab(.home) : .nameOfDay).url)
        .containerBackground(for: .widget) {
            if family.isAccessory { Color.clear }
            else if let today = entry.today { photo(today) }
            else { D238Palette(scheme).paper }
        }
    }

    private func face(_ size: CGFloat) -> Font { .custom("ArefRuqaa-Bold", fixedSize: size * (entry.content?.size ?? 1)) }

    /// The whole photo, dark only under the words. A tinted Home Screen keeps it in its own colours where iOS allows it.
    private func photo(_ today: WaqarNameWidgetContent.Day) -> some View {
        Color(red: Double(today.tint >> 16 & 255) / 255, green: Double(today.tint >> 8 & 255) / 255, blue: Double(today.tint & 255) / 255)
            .overlay {
                if let file = today.photo, let folder = WaqarNameWidgetContent.folder,
                   let image = UIImage(contentsOfFile: folder.appendingPathComponent(file).path) {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .overlay {
                LinearGradient(stops: [.init(color: .black.opacity(0), location: large ? 0.35 : 0.1), .init(color: .black.opacity(0.46), location: 0.62),
                                       .init(color: .black.opacity(0.68), location: 1)], startPoint: .top, endPoint: .bottom)
            }
    }

    /// The largest verse that fits whole; one too long to be read here is left out, never cut.
    private func words(_ today: WaqarNameWidgetContent.Day) -> some View {
        ViewThatFits(in: .vertical) {
            if family != .systemSmall, today.verse != nil {
                ForEach(large ? [21, 19, 17, 15] : [18, 16, 14.5, 13.5], id: \.self) { size in lines(today, verse: size) }
            }
            lines(today, verse: nil)
        }
        .frame(maxWidth: .infinity, maxHeight: large ? 215 : .infinity, alignment: .bottomLeading)
        .frame(maxHeight: .infinity, alignment: .bottomLeading)
        .foregroundStyle(Self.cream)
        .shadow(color: .black.opacity(0.5), radius: 2.5, y: 1)
        .accessibilityElement(children: .combine)
    }

    /// Only where the app is read from the left.
    private func latin(_ today: WaqarNameWidgetContent.Day) -> String? { LayoutDirection.waqar == .leftToRight ? today.latin : nil }

    private func lines(_ today: WaqarNameWidgetContent.Day, verse size: CGFloat?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("اسم اليوم")).font(.system(size: 12, weight: .semibold))
            Text(today.name)
                .font(face(large ? 46 : family == .systemMedium ? 31 : 34))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .fixedSize(horizontal: false, vertical: true)
                .waqarSaid(latin(today), beside: family == .systemMedium, size: large ? 17 : family == .systemMedium ? 15 : 13.5)
            if let size, let text = today.verse { verse(text, today.place, size) }
        }
    }

    private func verse(_ text: String, _ place: String?, _ size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
                .arabicContent()
                .font(.custom("kfgqpchafsv3", fixedSize: size))
                .lineSpacing(1)
                .fixedSize(horizontal: false, vertical: true)
            if let place { Text(place).font(.system(size: 11.5)).opacity(0.85) }
        }
    }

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
        } else {
            VStack(spacing: 4) {
                Text(tr("آية اليوم")).font(.system(size: 11, weight: .semibold)).foregroundStyle(D238Palette(scheme).gold)
                if let verse = text?.verse {
                    DuaText(text: verse, isQuran: true, size: family == .systemSmall ? 16 : 19).foregroundStyle(D238Palette(scheme).ink)
                } else {
                    Text(tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."))
                        .font(.system(size: 12)).foregroundStyle(D238Palette(scheme).muted).multilineTextAlignment(.center)
                        .frame(maxHeight: .infinity)
                }
            }
        }
    }
}

private extension View {
    /// How the name is said: under it, or beside it in the medium size, which has no line to spare.
    @ViewBuilder func waqarSaid(_ latin: String?, beside: Bool, size: CGFloat) -> some View {
        if let latin {
            let words = Text(latin).font(.system(size: size, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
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
