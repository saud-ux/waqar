import AppIntents
import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D238 (owner, 2026-12-22): the approved widgets of app-designs 68 and 69 that are new kinds: «28» the
// day's prayers as a list (large), «29» and «32» the adhkar counted on the widget itself (large and medium),
// and «34» and «36» the listening widgets (large and small). Android draws the same designs
// (android/app/.../widget/WidgetDrawings.kt). The words come from the app's snapshot only.

/// The warm paper of the D238 designs, in light and dark.
struct D238Palette {
    let dark: Bool
    /// D270: on a dark colour of the person's, a light veil instead of charcoal.
    let veiled: Bool

    init(_ scheme: ColorScheme, veiled: Bool = false) {
        dark = scheme == .dark
        self.veiled = veiled
    }

    static func hex(_ value: UInt32, _ alpha: Double = 1) -> Color {
        // D243: a token's own value draws the control panel's colour (on the widget's next refresh).
        let value = WaqarPanelColors.widget(value)
        return Color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255, opacity: alpha)
    }

    var paper: Color { Self.hex(dark ? 0x1C1A17 : 0xFFF9EE) }
    var ink: Color { Self.hex(dark ? 0xEEE8DF : 0x25372B) }
    /// The charcoal look's muted brown is lost on a colour (D287).
    var muted: Color { veiled ? Self.hex(0xF4EFE4, 0.8) : Self.hex(dark ? 0xABA294 : 0x766E63) }
    var track: Color { veiled ? Color.white.opacity(0.18) : Self.hex(dark ? 0x35302A : 0xE8DEC9) }
    var gold: Color { Self.hex(dark ? 0xE3C27E : 0xCEAA62) }
    /// Gold words: the bar's gold is too pale to read on ivory.
    var goldText: Color { Self.hex(dark ? 0xE3C27E : 0x7E5A1E) }
    var key: Color { veiled ? Color.white.opacity(0.13) : Self.hex(dark ? 0x2C2823 : 0xF1E6CF) }
    /// The big counting button.
    var button: Color { Self.hex(dark ? 0x2F6244 : 0x254D32) }
    /// Buttons and the playing state of the listening widgets.
    var forest: Color { Self.hex(dark ? 0x9FC2A3 : 0x254D32) }
    var onForest: Color { Self.hex(dark ? 0x14251B : 0xFFF9EE) }
    static let cream = hex(0xFFF9EE)
    static let deepForest = hex(0x254D32)
}

struct D238PaperBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View { D238Palette(scheme).paper }
}

/// A bar that fills from the reading side (right in Arabic, left in English).
struct D238FillBar: View {
    let fraction: Double
    let track: Color
    let fill: Color
    var height: CGFloat = 5

    var body: some View {
        let f = min(1, max(0, fraction))
        Capsule().fill(track)
            .frame(height: height)
            .overlay {
                GeometryReader { g in
                    Capsule().fill(fill)
                        .frame(width: f > 0 ? max(height, g.size.width * f) : 0)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
    }
}

// MARK: - «28» مواقيت اليوم (large)

/// The six times of the day as a list; the coming one is larger, on forest, with its countdown.
struct PrayerListLargeView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.colorScheme) private var scheme

    private struct Row: Identifiable {
        let id: String
        let title: String
        let time: Date
        let symbol: String
    }

    private var rows: [Row]? {
        guard let today = facts.today else { return nil }
        var list = today.prayers.map { Row(id: $0.name, title: $0.title, time: $0.time, symbol: NextPrayerSky(prayer: $0.name).symbol) }
        if facts.shows("sun"), let sunrise = today.sunrise { list.append(Row(id: "الشروق", title: tr("الشروق"), time: sunrise, symbol: "sunrise")) }
        return list.sorted { $0.time < $1.time }
    }

    var body: some View {
        let p = D238Palette(scheme, veiled: facts.own?.veiled ?? false)
        let h = WidgetHijriDate(date: facts.entry.date, zone: facts.zone ?? .current, offset: facts.snapshot?.hijriDayOffset ?? 0)
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(tr("{} {} {}", h.weekday, h.day, h.month))
                    .waqarFont(19, .bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .waqarPart("title")
                Spacer(minLength: 6)
                if let city = facts.city {
                    Text(city)
                        .waqarFont(13)
                        .foregroundStyle(p.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .waqarPart("city")
                }
            }
            .padding(.horizontal, 6)
            if let rows {
                VStack(spacing: 0) {
                    ForEach(rows) { row in line(row, p) }
                }
            } else {
                Spacer(minLength: 0)
                Text(tr("افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم."))
                    .waqarFont(14)
                    .foregroundStyle(p.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(p.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func line(_ row: Row, _ p: D238Palette) -> some View {
        let coming = facts.next?.time == row.time
        let past = !coming && row.time < facts.entry.date
        HStack(spacing: 10) {
            Image(systemName: row.symbol)
                .font(.system(size: coming ? 19 : 16, weight: .semibold))
                .foregroundStyle(coming || facts.own?.veiled == true ? NextPrayerSmallView.gold : WidgetHero.gold)
                .frame(width: 26)
                .accessibilityHidden(true)
                .waqarPart("icons")
            Text(row.title)
                .waqarFont(coming ? 21 : 18, coming ? .bold : .regular)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            if coming {
                HStack(spacing: 4) {
                    Text(tr("بعد"))
                        .waqarFont(13)
                    Text(timerInterval: facts.entry.date...max(row.time, facts.entry.date), countsDown: true)
                        .waqarFont(13, .bold, mono: true)
                        .multilineTextAlignment(.center)
                        .frame(width: 58)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.16), in: Capsule())
                .waqarPart("cd")
            }
            Text(facts.clock(row.time) ?? "—")
                .waqarFont(coming ? 21 : 20, .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(coming ? D238Palette.cream : p.ink)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            if coming { RoundedRectangle(cornerRadius: 15, style: .continuous).fill(facts.own?.veiled == true ? Color.white.opacity(0.16) : D238Palette.deepForest) }
        }
        .opacity(past ? 0.55 : 1)
    }
}

// MARK: - «29» and «32» ذكر ذكر (large and medium)

struct WaqarAdhkarCounterEntry: TimelineEntry {
    var date: Date
    var snapshot: WaqarWidgetSnapshot?
    var count: WaqarWidgetAdhkarCount?
    var isSample = false
}

struct WaqarAdhkarCounterProvider: TimelineProvider {
    private var group: UserDefaults? { UserDefaults(suiteName: WaqarWidgetStorage.appGroup) }

    /// The gallery's sample, clearly marked «معاينة».
    private func sample(_ now: Date) -> WaqarAdhkarCounterEntry {
        var snapshot = WaqarWidgetTimeline.sampleSnapshot(now: now)
        let list = WaqarWidgetAdhkarList(items: [WaqarWidgetDhikr(id: "MORNING_H91", text: "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ", count: 100)], total: 1)
        snapshot.widgetAdhkar = [WaqarWidgetAdhkarSection.morning.rawValue: list, WaqarWidgetAdhkarSection.evening.rawValue: list]
        return WaqarAdhkarCounterEntry(date: now, snapshot: snapshot, count: nil, isSample: true)
    }

    func placeholder(in context: Context) -> WaqarAdhkarCounterEntry {
        WaqarLanguageStore.loadForWidgets()
        return sample(.now)
    }

    func getSnapshot(in context: Context, completion: @escaping (WaqarAdhkarCounterEntry) -> Void) {
        WaqarLanguageStore.loadForWidgets()
        let stored = WaqarWidgetStorage.load(from: group)
        if stored?.widgetAdhkar == nil, context.isPreview {
            completion(sample(.now))
        } else {
            completion(WaqarAdhkarCounterEntry(date: .now, snapshot: stored, count: WaqarWidgetAdhkarCount.load(from: group)))
        }
    }

    /// The section changes at Fajr and Asr: the shared entry dates hold every stored prayer time.
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaqarAdhkarCounterEntry>) -> Void) {
        WaqarLanguageStore.loadForWidgets()
        let now = Date()
        let snapshot = WaqarWidgetStorage.load(from: group)
        let count = WaqarWidgetAdhkarCount.load(from: group)
        let dates = WaqarWidgetTimeline.entryDates(for: snapshot, now: now)
        let entries = dates.map { WaqarAdhkarCounterEntry(date: $0, snapshot: snapshot, count: count) }
        completion(Timeline(entries: entries, policy: .after(WaqarWidgetTimeline.refreshDate(for: dates, now: now))))
    }
}

struct AdhkarCounterView: View {
    let entry: WaqarAdhkarCounterEntry
    /// The app's page: this look (nil: WAQAR's own as it is), whatever is saved.
    var preview: (WaqarWidgetCard, WaqarWidgetStyleRecord)??
    @Environment(\.widgetFamily) private var widgetFamily
    /// D260: the app's «الويدجت» previews set the size; a real widget has none and keeps WidgetKit's.
    @Environment(\.waqarShownFamily) private var shownFamily
    private var family: WidgetFamily { shownFamily ?? widgetFamily }
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let styledLook = WaqarWidgetStyles.styledRecord(kind: WaqarD238Kind.adhkarCounter, size: family.waqarCardSize,
                                                        in: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
        let own = preview.map { WaqarOwnTweak($0) } ?? WaqarOwnTweak(styledLook)
        let p = D238Palette(own?.scheme ?? scheme, veiled: own?.veiled ?? false)
        let moment = WaqarWidgetAdhkarCount.section(at: entry.date, snapshot: entry.snapshot)
        let facts = WaqarWidgetFacts(entry: WaqarWidgetEntry(date: entry.date, snapshot: entry.snapshot, isSample: entry.isSample))
        // D260 phase 2: in the look saved on «الويدجت» for this size («عدّاد الأذكار» or «— متوسط»), else as before.
        if let styled = styledLook, own == nil, preview == nil {
            WaqarStyledWidget(card: styled.0, record: styled.1, facts: facts, extras: WaqarStyledExtras(count: entry.count))
                .environment(\.layoutDirection, .waqar)
                .environment(\.locale, WaqarArabic.locale)
                .widgetURL(WaqarDeepLink.adhkarSection(moment.section.lockSection).url)
                .waqarWidgetGround { WaqarStyledBackground(style: styled.1.style, facts: facts) }
                .waqarWidgetLook()
        } else {
            content(p, moment.section, moment.period)
                .foregroundStyle(p.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .waqarOwn(own)
                .environment(\.layoutDirection, .waqar)
                .environment(\.locale, WaqarArabic.locale)
                .widgetURL(WaqarDeepLink.adhkarSection(moment.section.lockSection).url)
                .waqarWidgetGround { WaqarOwnGround(own: own, facts: facts) { D238PaperBackground() } }
        }
    }

    @ViewBuilder private func content(_ p: D238Palette, _ section: WaqarWidgetAdhkarSection, _ period: String) -> some View {
        if let list = entry.snapshot?.countedAdhkar(section), !list.items.isEmpty {
            let count = WaqarWidgetAdhkarCount.current(stored: entry.count, period: period, list: list)
            if family == .systemLarge {
                large(p, section, list, count)
            } else {
                medium(p, section, list, count)
            }
        } else {
            VStack(spacing: 10) {
                HStack {
                    Text(section.title).waqarFont(17, .bold)
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 0)
                Text(tr("افتح وقار لتظهر الأذكار هنا."))
                    .waqarFont(14)
                    .foregroundStyle(p.muted)
                    .multilineTextAlignment(.center)
                Spacer(minLength: 0)
            }
        }
    }

    private func position(_ list: WaqarWidgetAdhkarList, _ count: WaqarWidgetAdhkarCount) -> String {
        let n = list.items.count
        let shown = count.done ? n : min(count.at + 1, n)
        return tr("{} من {}", WaqarArabic.digits(shown), WaqarArabic.digits(n))
    }

    private func current(_ list: WaqarWidgetAdhkarList, _ count: WaqarWidgetAdhkarCount) -> (dhikr: WaqarWidgetDhikr, left: Int) {
        let i = min(max(count.at, 0), list.items.count - 1)
        let left = count.left.indices.contains(i) ? count.left[i] : list.items[i].count
        return (list.items[i], left)
    }

    private func large(_ p: D238Palette, _ section: WaqarWidgetAdhkarSection, _ list: WaqarWidgetAdhkarList,
                       _ count: WaqarWidgetAdhkarCount) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(section.title).waqarFont(17, .bold).lineLimit(1).minimumScaleFactor(0.7).waqarPart("title")
                Spacer(minLength: 6)
                Text(position(list, count)).waqarFont(13).foregroundStyle(p.muted).waqarPart("step")
            }
            bars(p, list, count).padding(.top, 10).waqarPart("bar")
            if count.done {
                Spacer(minLength: 0)
                done(p, section, rest: list.rest, large: true)
                Spacer(minLength: 0)
            } else {
                let now = current(list, count)
                Text(now.dhikr.text)
                    .waqarFont(23, .semibold)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .minimumScaleFactor(0.35)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.vertical, 10)
                HStack(spacing: 0) {
                    arrow(p, step: -1).waqarPart("arrows")
                    Spacer(minLength: 8)
                    countButton(p, left: now.left, total: now.dhikr.count, size: 98)
                    Spacer(minLength: 8)
                    arrow(p, step: 1).waqarPart("arrows")
                }
            }
        }
    }

    private func medium(_ p: D238Palette, _ section: WaqarWidgetAdhkarSection, _ list: WaqarWidgetAdhkarList,
                        _ count: WaqarWidgetAdhkarCount) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(tr("{} · {}", section.title, position(list, count)))
                        .waqarFont(12, .bold)
                        .foregroundStyle(p.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .waqarPart("title")
                    Spacer(minLength: 0)
                }
                if count.done {
                    done(p, section, rest: list.rest, large: false)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Text(current(list, count).dhikr.text)
                        .waqarFont(17, .semibold)
                        .multilineTextAlignment(.leading)
                        .lineSpacing(2)
                        .minimumScaleFactor(0.35)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }
                bars(p, list, count).waqarPart("bar")
            }
            if !count.done {
                let now = current(list, count)
                countButton(p, left: now.left, total: now.dhikr.count, size: 92)
            }
        }
    }

    private func bars(_ p: D238Palette, _ list: WaqarWidgetAdhkarList, _ count: WaqarWidgetAdhkarCount) -> some View {
        HStack(spacing: 5) {
            ForEach(Array(list.items.enumerated()), id: \.offset) { index, item in
                D238FillBar(fraction: 1 - Double(count.left.indices.contains(index) ? count.left[index] : item.count) / Double(item.count),
                            track: p.track, fill: p.gold)
            }
        }
        .accessibilityHidden(true)
    }

    /// The big button: what is left of this dhikr in a ring that fills as it is said.
    private func countButton(_ p: D238Palette, left: Int, total: Int, size: CGFloat) -> some View {
        let said = min(1, max(0, 1 - Double(left) / Double(max(total, 1))))
        return Button(intent: WaqarAdhkarCountIntent(step: 0)) {
            ZStack {
                Circle().fill(p.button).padding(size * 0.1)
                Circle().stroke(p.track, lineWidth: 6)
                Circle()
                    .trim(from: 0, to: said)
                    .stroke(p.gold, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .opacity(said > 0 ? 1 : 0)
                VStack(spacing: 0) {
                    Text(WaqarArabic.digits(left))
                        .waqarFont(size * 0.34, .bold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(tr("بقي")).waqarFont(12)
                }
                .foregroundStyle(D238Palette.cream)
                .padding(.horizontal, size * 0.16)
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("عدّ"))
        .accessibilityValue(tr("بقي {}", WaqarArabic.digits(left)))
    }

    private func arrow(_ p: D238Palette, step: Int) -> some View {
        Button(intent: WaqarAdhkarCountIntent(step: step)) {
            Image(systemName: step < 0 ? "chevron.backward" : "chevron.forward")
                .font(.system(size: 20, weight: .bold))
                .frame(width: 46, height: 46)
                .background(p.key, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(step < 0 ? tr("السابق") : tr("التالي"))
    }

    private func done(_ p: D238Palette, _ section: WaqarWidgetAdhkarSection, rest: Int, large: Bool) -> some View {
        let k: CGFloat = large ? 1 : 0.82
        return VStack(spacing: 8 * k) {
            Text(tr("تقبّل الله")).waqarFont(25 * k, .bold)
            Text(rest > 0 ? tr("أنهيت ما هنا، وبقي {} في التطبيق", WaqarArabic.digits(rest)) : tr("أنهيتها كلها"))
                .waqarFont(14 * k)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
            Link(destination: WaqarDeepLink.adhkarSection(section.lockSection).url) {
                Text(tr("أكملها في وقار"))
                    .waqarFont(15 * k, .bold)
                    .foregroundStyle(p.onForest)
                    .padding(.horizontal, 22 * k)
                    .frame(height: 44 * k)
                    .background(p.forest, in: Capsule())
            }
        }
    }
}

struct AdhkarCounterWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WaqarD238Kind.adhkarCounter, provider: WaqarAdhkarCounterProvider()) { entry in
            AdhkarCounterView(entry: entry).waqarWidgetLook()
        }
        .configurationDisplayName(tr("عدّاد الأذكار"))
        .description(tr("أذكار الصباح أو المساء بحسب الوقت، تعدّها من الويدجت نفسه."))
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

// MARK: - «34» قرّاؤك (large) and «36» the small listening widget

struct WaqarListeningEntry: TimelineEntry {
    var date: Date
    var state: WaqarWidgetListening?
    /// The day, for «سماء الوقت»: read once for a whole timeline.
    var snapshot: WaqarWidgetSnapshot? = nil
    var isSample = false
}

struct WaqarListeningProvider: TimelineProvider {
    private var group: UserDefaults? { UserDefaults(suiteName: WaqarWidgetStorage.appGroup) }

    private func sample(_ now: Date) -> WaqarListeningEntry {
        let names = [18: WaqarWords.surah(18) ?? "الكهف", 36: WaqarWords.surah(36) ?? "يس", 67: WaqarWords.surah(67) ?? "الملك"]
        let state = WaqarWidgetListening(reciterKey: WaqarWidgetListening.reciters[0], reciterName: tr("ياسر الدوسري"),
                                         surah: 18, surahName: names[18] ?? "", playing: false, started: true,
                                         position: 600, duration: 1500, measuredAt: now,
                                         favorites: [18, 36, 67].map { WaqarWidgetListening.Surah(number: $0, name: names[$0] ?? "") },
                                         reciterNames: [:])
        return WaqarListeningEntry(date: now, state: state, snapshot: WaqarWidgetStorage.load(from: group), isSample: true)
    }

    func placeholder(in context: Context) -> WaqarListeningEntry {
        WaqarLanguageStore.loadForWidgets()
        return sample(.now)
    }

    func getSnapshot(in context: Context, completion: @escaping (WaqarListeningEntry) -> Void) {
        WaqarLanguageStore.loadForWidgets()
        if let state = WaqarWidgetListening.load(from: group) {
            completion(WaqarListeningEntry(date: .now, state: state, snapshot: WaqarWidgetStorage.load(from: group)))
        } else if context.isPreview {
            completion(sample(.now))
        } else {
            completion(WaqarListeningEntry(date: .now, state: nil, snapshot: WaqarWidgetStorage.load(from: group)))
        }
    }

    /// While a surah plays, an entry every 20 seconds moves its ring and bar on; the app reloads the
    /// timeline whenever the recitation starts, pauses or changes.
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaqarListeningEntry>) -> Void) {
        WaqarLanguageStore.loadForWidgets()
        let now = Date()
        let state = WaqarWidgetListening.load(from: group)
        var dates = [now]
        if let state, let end = state.endsAt, end > now {
            let last = min(end, now.addingTimeInterval(30 * 60))
            var next = now.addingTimeInterval(20)
            while next < last {
                dates.append(next)
                next = next.addingTimeInterval(20)
            }
        }
        // «سماء الوقت» changes at the prayers (D287).
        let snapshot = WaqarWidgetStorage.load(from: group)
        let horizon = now.addingTimeInterval(state?.playing == true ? 30 * 60 : 6 * 3600)
        let prayers = (snapshot?.days ?? []).flatMap(\.prayers).map(\.time).filter { $0 > now && $0 < horizon }
        dates = Array(Set(dates + prayers)).sorted()
        let entries = dates.map { WaqarListeningEntry(date: $0, state: state, snapshot: snapshot) }
        let again = state?.playing == true ? now.addingTimeInterval(30 * 60) : now.addingTimeInterval(6 * 3600)
        completion(Timeline(entries: entries, policy: .after(again)))
    }
}

/// A reciter's photo, from the extension's own copy of the app's pictures.
struct ReciterPhoto: View {
    let key: String
    let size: CGFloat
    let radius: CGFloat

    var body: some View {
        Image("Reciter-" + key)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct ListeningWidgetView: View {
    let entry: WaqarListeningEntry
    /// The app's page: this look (nil: WAQAR's own as it is), whatever is saved.
    var preview: (WaqarWidgetCard, WaqarWidgetStyleRecord)??
    @Environment(\.widgetFamily) private var widgetFamily
    /// D260: the app's «الويدجت» previews set the size; a real widget has none and keeps WidgetKit's.
    @Environment(\.waqarShownFamily) private var shownFamily
    private var family: WidgetFamily { shownFamily ?? widgetFamily }
    @Environment(\.colorScheme) private var scheme

    private static let shortNames = [
        "yasser_aldossary": "ياسر", "maher_almuaiqly": "ماهر", "badr_alturki": "بدر",
        "ali_jaber": "علي جابر", "muhammad_alminshawi": "المنشاوي",
    ]
    private static let fallbackNames = [18: "الكهف", 36: "يس", 67: "الملك"]

    /// Before anything was played: the first reciter's Al-Kahf.
    private var state: WaqarWidgetListening {
        entry.state ?? WaqarWidgetListening(reciterKey: WaqarWidgetListening.reciters[0], reciterName: tr("ياسر الدوسري"),
                                            surah: 18, surahName: "", playing: false, started: false, position: 0,
                                            duration: 0, measuredAt: entry.date,
                                            favorites: WaqarWidgetListening.defaultFavorites.map { WaqarWidgetListening.Surah(number: $0, name: "") },
                                            reciterNames: [:])
    }

    private func surahName(_ number: Int, _ name: String) -> String {
        if !name.isEmpty { return WaqarPlainName.of(name) }
        return WaqarWords.surah(number) ?? Self.fallbackNames[number] ?? WaqarArabic.digits(number)
    }

    private var label: String {
        if state.playing { return tr("يتلو الآن") }
        return state.started ? tr("أكمل الاستماع") : tr("ابدأ الاستماع")
    }

    var body: some View {
        let styledLook = WaqarWidgetStyles.styledRecord(kind: WaqarD238Kind.listening, size: family.waqarCardSize,
                                                        in: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
        let own = preview.map { WaqarOwnTweak($0) } ?? WaqarOwnTweak(styledLook)
        let p = D238Palette(own?.scheme ?? scheme, veiled: own?.veiled ?? false)
        // D260 phase 2: in the look saved on «الويدجت» for this size («الاستماع» or «— صغير»), else as before.
        // The day's snapshot gives «سماء الوقت» its prayer.
        let facts = WaqarWidgetFacts(entry: WaqarWidgetEntry(date: entry.date, snapshot: entry.snapshot,
                                                             isSample: entry.isSample))
        if let styled = styledLook, own == nil, preview == nil {
            WaqarStyledWidget(card: styled.0, record: styled.1, facts: facts, extras: WaqarStyledExtras(listening: entry.state))
                .environment(\.layoutDirection, .waqar)
                .environment(\.locale, WaqarArabic.locale)
                .widgetURL(WaqarDeepLink.tab(.quran).url)
                .waqarWidgetGround { WaqarStyledBackground(style: styled.1.style, facts: facts) }
                .waqarWidgetLook()
        } else {
            Group {
                if family == .systemSmall { small(p) } else { large(p) }
            }
            .foregroundStyle(p.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .waqarOwn(own)
            .environment(\.layoutDirection, .waqar)
            .environment(\.locale, WaqarArabic.locale)
            .widgetURL(WaqarDeepLink.tab(.quran).url)
            .waqarWidgetGround { WaqarOwnGround(own: own, facts: facts) { D238PaperBackground() } }
        }
    }

    private func playButton(_ p: D238Palette, size: CGFloat) -> some View {
        Button(intent: WaqarListeningIntent(command: "toggle")) {
            Image(systemName: state.playing ? "pause.fill" : "play.fill")
                .font(.system(size: size * 0.4, weight: .bold))
                .foregroundStyle(p.onForest)
                .frame(width: size, height: size)
                .background(p.forest, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(state.playing ? tr("إيقاف") : tr("تشغيل"))
    }

    @ViewBuilder private func progress(_ p: D238Palette) -> some View {
        let s = state
        if s.playing, s.duration > 0, let end = s.endsAt, end > entry.date {
            ProgressView(timerInterval: end.addingTimeInterval(-s.duration)...end, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .tint(p.forest)
        } else {
            D238FillBar(fraction: s.fraction(at: entry.date), track: p.track, fill: p.forest)
        }
    }

    private func large(_ p: D238Palette) -> some View {
        let s = state
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                ReciterPhoto(key: s.reciterKey, size: 86, radius: 18)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(label).waqarFont(13.5).foregroundStyle(p.muted).lineLimit(1).waqarPart("status")
                    }
                    Text(tr("سورة {}", surahName(s.surah, s.surahName)))
                        .waqarFont(22, .bold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(s.reciterName)
                        .waqarFont(13.5)
                        .foregroundStyle(p.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .waqarPart("reciter")
                }
                Spacer(minLength: 0)
                playButton(p, size: 58)
            }
            progress(p).padding(.top, 12).waqarPart("bar")
            Spacer(minLength: 6)
            VStack(alignment: .leading, spacing: 6) {
            Text(tr("غيّر القارئ")).waqarFont(12.5).foregroundStyle(p.muted)
            HStack(spacing: 0) {
                ForEach(s.order ?? WaqarWidgetListening.reciters, id: \.self) { key in
                    Button(intent: WaqarListeningIntent(command: "reciter:" + key)) {
                        VStack(spacing: 4) {
                            ReciterPhoto(key: key, size: 50, radius: 25)
                                .padding(3)
                                .overlay(Circle().stroke(p.gold, lineWidth: key == s.reciterKey ? 2.5 : 0))
                            Text(tr(Self.shortNames[key] ?? ""))
                                .waqarFont(11.5, .bold)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(s.reciterNames[key] ?? tr(Self.shortNames[key] ?? ""))
                }
            }
            }
            .waqarPart("reciters")
            Spacer(minLength: 6)
            VStack(alignment: .leading, spacing: 6) {
            Text(tr("سورك المفضلة")).waqarFont(12.5).foregroundStyle(p.muted)
            HStack(spacing: 8) {
                ForEach(s.favorites, id: \.number) { favorite in
                    let on = favorite.number == s.surah
                    Button(intent: WaqarListeningIntent(command: "surah:" + String(favorite.number))) {
                        Text(surahName(favorite.number, favorite.name))
                            .waqarFont(15, .bold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(on ? D238Palette.cream : p.ink)
                            .padding(.horizontal, 6)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(on ? D238Palette.hex(p.dark ? 0x3F7D64 : 0x254D32) : p.key))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("سورة {}", surahName(favorite.number, favorite.name)))
                }
            }
            }
            .waqarPart("fav")
        }
    }

    private func small(_ p: D238Palette) -> some View {
        let s = state
        let fraction = s.fraction(at: entry.date)
        return VStack(spacing: 0) {
            ZStack {
                Circle().stroke(p.track, lineWidth: 5)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(p.gold, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .opacity(fraction > 0 ? 1 : 0)
                ReciterPhoto(key: s.reciterKey, size: 70, radius: 35)
            }
            .frame(width: 84, height: 84)
            .overlay(alignment: .bottomTrailing) {
                playButton(p, size: 34)
                    .overlay(Circle().stroke(p.veiled ? Color.clear : p.paper, lineWidth: 3))
            }
            Spacer(minLength: 4)
            Text(tr("سورة {}", surahName(s.surah, s.surahName)))
                .waqarFont(16, .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .waqarPart("surah")
            remaining(p, s).padding(.top, 2).waqarPart("times")
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func remaining(_ p: D238Palette, _ s: WaqarWidgetListening) -> some View {
        if s.playing, let end = s.endsAt, end > entry.date {
            HStack(spacing: 3) {
                Text(tr("بقي"))
                Text(timerInterval: entry.date...end, countsDown: true)
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .frame(width: 50)
            }
            .waqarFont(11.5)
            .foregroundStyle(p.muted)
        } else if s.duration > 0 {
            Text(tr("بقي {}", WaqarArabic.countdownClock(Int(max(0, s.duration - s.position)))))
                .waqarFont(11.5)
                .foregroundStyle(p.muted)
        } else {
            Text(label).waqarFont(11.5).foregroundStyle(p.muted)
        }
    }
}

struct ListeningWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WaqarD238Kind.listening, provider: WaqarListeningProvider()) { entry in
            ListeningWidgetView(entry: entry).waqarWidgetLook()
        }
        .configurationDisplayName(tr("قرّاؤك"))
        .description(tr("التلاوة التي تسمعها، تشغّلها وتوقفها وتغيّر القارئ أو السورة من الويدجت."))
        .supportedFamilies([.systemSmall, .systemLarge])
    }
}
