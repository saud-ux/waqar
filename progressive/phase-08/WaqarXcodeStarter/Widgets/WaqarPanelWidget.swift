import SwiftUI
import UIKit
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D243: «من وقار», a NEW widget kind (small and medium) that draws what the control panel's `panel_widget` says:
// a picture with words, big words, or a number with its title. The app writes it to the shared App Group when it
// reads the key; with the key missing it shows the daily verse from the app's snapshot. Panel words are shown as
// written; the widget's own words go through tr().

struct WaqarPanelWidgetEntry: TimelineEntry {
    var date: Date
    var content: WaqarPanelWidgetContent?
    var snapshot: WaqarWidgetSnapshot?
    var isSample = false
}

struct WaqarPanelWidgetProvider: TimelineProvider {
    private var group: UserDefaults? { UserDefaults(suiteName: WaqarWidgetStorage.appGroup) }

    private func entry(_ date: Date) -> WaqarPanelWidgetEntry {
        WaqarLanguageStore.loadForWidgets()
        return WaqarPanelWidgetEntry(date: date, content: WaqarPanelWidgetContent.load(from: group),
                                     snapshot: WaqarWidgetStorage.load(from: group))
    }

    func placeholder(in context: Context) -> WaqarPanelWidgetEntry {
        WaqarLanguageStore.loadForWidgets()
        return WaqarPanelWidgetEntry(date: .now, content: nil, snapshot: WaqarWidgetTimeline.sampleSnapshot(now: .now), isSample: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (WaqarPanelWidgetEntry) -> Void) {
        var shown = entry(.now)
        if shown.content == nil, shown.snapshot == nil, context.isPreview {
            shown.snapshot = WaqarWidgetTimeline.sampleSnapshot(now: .now)
            shown.isSample = true
        }
        completion(shown)
    }

    /// The app reloads this kind when the panel's widget changes; otherwise once a day after local midnight,
    /// for the next day's verse.
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaqarPanelWidgetEntry>) -> Void) {
        let now = Date()
        let midnight = Calendar.current.nextDate(after: now, matching: DateComponents(hour: 0, minute: 1),
                                                 matchingPolicy: .nextTime) ?? now.addingTimeInterval(6 * 3600)
        completion(Timeline(entries: [entry(now), entry(midnight)], policy: .after(midnight.addingTimeInterval(60))))
    }
}

struct WaqarPanelWidgetView: View {
    let entry: WaqarPanelWidgetEntry
    /// The app's page: this look (nil: WAQAR's own as it is), whatever is saved.
    var preview: (WaqarWidgetCard, WaqarWidgetStyleRecord)??
    @Environment(\.widgetFamily) private var widgetFamily
    /// The app's previews set the size; a real widget has none and keeps WidgetKit's.
    @Environment(\.waqarShownFamily) private var shownFamily
    private var family: WidgetFamily { shownFamily ?? widgetFamily }
    @Environment(\.colorScheme) private var scheme

    private var small: Bool { family == .systemSmall }

    var body: some View {
        // D260 phase 2: in the look saved on «الويدجت», both sizes, else as before.
        if let styled = WaqarWidgetStyles.styledRecord(kind: WaqarPanelWidgetContent.kind,
                                                       in: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)), !styled.1.isOwn, preview == nil {
            let facts = WaqarWidgetFacts(entry: WaqarWidgetEntry(date: entry.date, snapshot: entry.snapshot, isSample: entry.isSample))
            WaqarStyledWidget(card: styled.0, record: styled.1, facts: facts, extras: WaqarStyledExtras(panel: entry.content))
                .environment(\.layoutDirection, .waqar)
                .environment(\.locale, WaqarArabic.locale)
                .widgetURL(entry.content?.url ?? WaqarDeepLink.tab(.home).url)
                .waqarWidgetGround { WaqarStyledBackground(style: styled.1.style, facts: facts) }
                .waqarWidgetLook()
        } else {
            today
        }
    }

    @ViewBuilder private var today: some View {
        let own = preview.map { WaqarOwnTweak($0) } ?? WaqarOwnTweak(WaqarWidgetStyles.styledRecord(
            kind: WaqarPanelWidgetContent.kind, in: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)))
        let p = D238Palette(scheme)
        Group {
            if let content = entry.content {
                switch content.style {
                case .photoText: photoText(content, p)
                case .bigText: bigText(content, p)
                case .numberTitle: numberTitle(content, p)
                }
            } else {
                dailyVerse(p)
            }
        }
        .waqarOwn(own)
        .environment(\.layoutDirection, .waqar)
        .environment(\.locale, WaqarArabic.locale)
        .widgetURL(entry.content?.url ?? WaqarDeepLink.tab(.home).url)
        .waqarWidgetGround { WaqarOwnGround(own: own, facts: WaqarWidgetFacts(entry: WaqarWidgetEntry(date: entry.date, snapshot: entry.snapshot, isSample: entry.isSample))) { picture.map(pictureBackground) ?? AnyView(p.paper) } }
    }

    /// The picture the app kept in the shared container, only for the photo style.
    private var picture: UIImage? {
        guard entry.content?.style == .photoText, entry.content?.image != nil,
              let file = WaqarPanelWidgetContent.imageFile, let data = try? Data(contentsOf: file) else { return nil }
        return UIImage(data: data)
    }

    private func pictureBackground(_ image: UIImage) -> AnyView {
        AnyView(ZStack {
            Image(uiImage: image).resizable().scaledToFill()
            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.62)], startPoint: .center, endPoint: .bottom)
        })
    }

    private func photoText(_ content: WaqarPanelWidgetContent, _ p: D238Palette) -> some View {
        let onPicture = picture != nil
        return VStack(alignment: .leading, spacing: 3) {
            Spacer(minLength: 0)
            if !content.title.isEmpty {
                Text(content.title).waqarFont(small ? 15 : 17, .bold).lineLimit(2)
            }
            if !content.body.isEmpty {
                Text(content.body).waqarFont(small ? 12 : 13).lineLimit(small ? 3 : 2).opacity(0.9)
            }
        }
        .minimumScaleFactor(0.75)
        .foregroundStyle(onPicture ? D238Palette.cream : p.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }

    private func bigText(_ content: WaqarPanelWidgetContent, _ p: D238Palette) -> some View {
        VStack(spacing: 6) {
            if !content.title.isEmpty {
                Text(content.title).waqarFont(11, .semibold).foregroundStyle(p.goldText).lineLimit(1)
            }
            Text(content.body.isEmpty ? content.title : content.body)
                .waqarFont(small ? 20 : 24, .bold)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
                .foregroundStyle(p.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func numberTitle(_ content: WaqarPanelWidgetContent, _ p: D238Palette) -> some View {
        VStack(spacing: 2) {
            Spacer(minLength: 0)
            if let number = content.number {
                Text(number)
                    .font(.system(size: small ? 46 : 54, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
                    .foregroundStyle(p.forest)
            }
            if !content.title.isEmpty {
                Text(content.title).waqarFont(small ? 14 : 16, .bold).foregroundStyle(p.ink).lineLimit(2)
            }
            if !content.body.isEmpty {
                Text(content.body).waqarFont(11.5).foregroundStyle(p.muted).lineLimit(small ? 2 : 3)
            }
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity)
    }

    /// Without the key: the daily verse from the app's snapshot, as «آية اليوم» shows it.
    private func dailyVerse(_ p: D238Palette) -> some View {
        let text = entry.snapshot.flatMap { WaqarWidgetTimeline.dailyText(in: $0, at: entry.date) }
        return VStack(spacing: 4) {
            Text(tr("آية اليوم"))
                .waqarFont(11, .semibold)
                .foregroundStyle(p.goldText)
            if let verse = text?.verse {
                DuaText(text: verse, isQuran: true, size: small ? 16 : 19).foregroundStyle(p.ink)
                if let reference = text?.verseReference {
                    Text(tr("سورة {}", WaqarPlainName.of(reference))).waqarFont(10.5).foregroundStyle(p.muted).lineLimit(1)
                }
            } else {
                Spacer(minLength: 0)
                Text(tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."))
                    .waqarFont(12).foregroundStyle(p.muted).multilineTextAlignment(.center)
                Spacer(minLength: 0)
            }
        }
    }
}

struct PanelWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WaqarPanelWidgetContent.kind, provider: WaqarPanelWidgetProvider()) { entry in
            WaqarPanelWidgetView(entry: entry).waqarWidgetLook()
        }
        .configurationDisplayName(tr("من وقار"))
        .description(tr("كلمة أو صورة أو رقم من وقار يتجدد دون تحديث، وآية اليوم إذا لم يكن هناك جديد."))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
