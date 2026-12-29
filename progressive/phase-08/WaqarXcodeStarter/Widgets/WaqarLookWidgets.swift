import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// Design 96 (owner, 2026-12-23): «ابيك تضيف ويدجيت رقم 1 وويدجيت رقم 4 كويدجت منفصل». Two large prayer
// widgets of their own, beside «مواقيت اليوم» (D238), drawn in the colours of the app's appearance:
// «فاتح», «داكن» and «زيتوني» (`WaqarWidgetLook`). Android draws the same designs
// (android/app/.../widget/WidgetDrawings.kt, `prayerTidy` and `prayerCount`).

/// The app's three looks: ivory by day, warm charcoal, and the olive night (WaqarHorizonPalette, D129).
struct WaqarLookPalette {
    let card: Color, ink: Color, muted: Color, soft: Color, rule: Color, gold: Color
    let heroTop: Color, heroBottom: Color, heroGold: Color
    static let onHero = D238Palette.hex(0xFFF9EC)

    init(_ scheme: ColorScheme, olive: Bool, own: WaqarOwnTweak? = nil) {
        if own?.veiled == true {
            let ink = D238Palette.hex(0xF4EFE4), gold = D238Palette.hex(0xE3C27E)
            card = .clear; self.ink = ink; muted = ink.opacity(0.7); soft = Color.white.opacity(0.12); rule = Color.white.opacity(0.14)
            self.gold = gold; heroTop = Color.white.opacity(0.16); heroBottom = Color.white.opacity(0.1); heroGold = gold
            return
        }
        let olive = olive && own?.scheme == nil
        let h = { (v: UInt32, a: Double) in D238Palette.hex(v, a) }
        switch (scheme == .dark, olive) {
        case (true, true):
            card = h(0x252F28, 1); ink = h(0xF1EBDD, 1); muted = h(0xB3AE9C, 1); soft = h(0x2F3A31, 1); rule = h(0xF1EBDD, 0.09)
            gold = h(0xD9B56E, 1); heroTop = h(0x33402F, 1); heroBottom = h(0x18221C, 1); heroGold = h(0xD9B56E, 1)
        case (true, false):
            card = h(0x1C1A17, 1); ink = h(0xEEE8DF, 1); muted = h(0xABA294, 1); soft = h(0x2A2620, 1); rule = h(0xEEE8DF, 0.09)
            gold = h(0xD9B56E, 1); heroTop = h(0x3A3226, 1); heroBottom = h(0x1E1B17, 1); heroGold = h(0xD9B56E, 1)
        default:
            card = h(0xFFFAF3, 1); ink = h(0x25372B, 1); muted = h(0x6B6459, 1); soft = h(0xE1E5D5, 1); rule = h(0x25372B, 0.1)
            gold = h(0xB5873F, 1); heroTop = h(0x2B5A3C, 1); heroBottom = h(0x183F29, 1); heroGold = h(0xE3C995, 1)
        }
    }

    var hero: LinearGradient { LinearGradient(colors: [heroTop, heroBottom], startPoint: .top, endPoint: .bottom) }
}

struct WaqarLookBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.waqarWidgetOlive) private var olive
    var body: some View { WaqarLookPalette(scheme, olive: olive).card }
}

/// One of the day's six times.
private struct LookRow: Identifiable {
    let id: String
    let name: String
    let title: String
    let time: Date
    let symbol: String
}

private extension WaqarWidgetFacts {
    var lookRows: [LookRow]? {
        guard let today else { return nil }
        var list = today.prayers.map { LookRow(id: $0.name, name: $0.name, title: $0.title, time: $0.time, symbol: NextPrayerSky(prayer: $0.name).symbol) }
        if shows("sun"), let sunrise = today.sunrise { list.append(LookRow(id: "الشروق", name: "الشروق", title: tr("الشروق"), time: sunrise, symbol: "sunrise")) }
        return list.sorted { $0.time < $1.time }
    }
}

/// The Hijri day and the city, as on «مواقيت اليوم».
private struct LookHeader: View {
    let facts: WaqarWidgetFacts
    let p: WaqarLookPalette

    var body: some View {
        let h = WidgetHijriDate(date: facts.entry.date, zone: facts.zone ?? .current, offset: facts.snapshot?.hijriDayOffset ?? 0)
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(tr("{} {} {}", h.weekday, h.day, h.month))
                .waqarFont(16, .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .waqarPart("title")
            if facts.entry.isSample { SampleBadge() }
            Spacer(minLength: 6)
            if let city = facts.city {
                Text(city)
                    .waqarFont(12.5)
                    .foregroundStyle(p.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .waqarPart("city")
            }
        }
        .padding(.horizontal, 4)
    }
}

private struct LookEmpty: View {
    let p: WaqarLookPalette
    var body: some View {
        VStack {
            Spacer(minLength: 0)
            Text(tr("افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم."))
                .waqarFont(14)
                .foregroundStyle(p.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

/// The time left until [next], counted by the system.
private func lookCountdown(_ facts: WaqarWidgetFacts, _ next: WaqarPrayerWidgetTime, size: CGFloat, width: CGFloat) -> some View {
    Text(timerInterval: facts.entry.date...max(next.time, facts.entry.date), countsDown: true)
        .waqarFont(size, .bold, mono: true)
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(width: width, alignment: .trailing)
}

// MARK: - «١» مواقيت اليوم — مرتّبة

/// The coming prayer in a short band with how long is left and a bar that fills; the other five below,
/// their times in one column; the ones that passed fade.
struct PrayerTidyLargeView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.colorScheme) private var scheme
    @Environment(\.waqarWidgetOlive) private var olive

    var body: some View {
        let p = WaqarLookPalette(scheme, olive: olive, own: facts.own)
        VStack(spacing: 0) {
            LookHeader(facts: facts, p: p)
            if let rows = facts.lookRows, let next = facts.next {
                band(next, p).padding(.top, 8)
                let others = rows.filter { $0.name != next.name }
                VStack(spacing: 0) {
                    ForEach(Array(others.enumerated()), id: \.element.id) { i, row in
                        line(row, p)
                        if i < others.count - 1 { Rectangle().fill(p.rule).frame(height: 1) }
                    }
                }
                .padding(.top, 4)
            } else {
                LookEmpty(p: p)
            }
        }
        .foregroundStyle(p.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .combine)
    }

    private func band(_ next: WaqarPrayerWidgetTime, _ p: WaqarLookPalette) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: NextPrayerSky(prayer: next.name).symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(p.heroGold)
                    .accessibilityHidden(true)
                    .waqarPart("icons")
                Text(next.title)
                    .waqarFont(22, .bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 6)
                Text(facts.clock(next.time) ?? "—")
                    .waqarFont(22, .bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            bar(next, p).waqarPart("bar")
            HStack {
                Text(tr("بقي"))
                    .waqarFont(12.5)
                    .opacity(0.85)
                    .waqarPart("left")
                Spacer(minLength: 6)
                lookCountdown(facts, next, size: 14, width: 80).waqarPart("cd")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .foregroundStyle(WaqarLookPalette.onHero)
        .background(p.hero, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// From the prayer that passed to the coming one, drawn by the system so it moves on its own.
    @ViewBuilder private func bar(_ next: WaqarPrayerWidgetTime, _ p: WaqarLookPalette) -> some View {
        if let previous = facts.previous, previous.time < next.time {
            ProgressView(timerInterval: previous.time...next.time, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .tint(p.heroGold)
        } else {
            D238FillBar(fraction: 0, track: Color.white.opacity(0.18), fill: p.heroGold)
        }
    }

    private func line(_ row: LookRow, _ p: WaqarLookPalette) -> some View {
        let past = row.time < facts.entry.date
        return HStack(spacing: 8) {
            Image(systemName: row.symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.gold)
                .frame(width: 22)
                .accessibilityHidden(true)
                .waqarPart("icons")
            Text(row.title)
                .waqarFont(15)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            Text(facts.clock(row.time) ?? "—")
                .waqarFont(15, .bold, mono: true)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 4)
        .frame(maxHeight: .infinity)
        .opacity(past ? 0.45 : 1)
    }
}

// MARK: - «٤» العدّ للصلاة القادمة

/// How long is left in large digits beside the coming prayer's name; the six below in two columns, the
/// coming one ringed in gold.
struct PrayerCountLargeView: View {
    let facts: WaqarWidgetFacts
    @Environment(\.colorScheme) private var scheme
    @Environment(\.waqarWidgetOlive) private var olive

    var body: some View {
        let p = WaqarLookPalette(scheme, olive: olive, own: facts.own)
        VStack(spacing: 0) {
            LookHeader(facts: facts, p: p)
            if let rows = facts.lookRows, let next = facts.next {
                band(next, p).padding(.top, 8)
                VStack(spacing: 7) {
                    ForEach(0..<(rows.count + 1) / 2, id: \.self) { r in
                        HStack(spacing: 7) {
                            cell(rows[2 * r], next, p)
                            if 2 * r + 1 < rows.count { cell(rows[2 * r + 1], next, p) } else { Color.clear }
                        }
                    }
                }
                .padding(.top, 10)
            } else {
                LookEmpty(p: p)
            }
        }
        .foregroundStyle(p.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .combine)
    }

    private func band(_ next: WaqarPrayerWidgetTime, _ p: WaqarLookPalette) -> some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("القادمة"))
                    .waqarFont(12)
                    .opacity(0.8)
                Text(next.title)
                    .waqarFont(24, .bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 0) {
                Text(tr("بقي"))
                    .waqarFont(12)
                    .opacity(0.8)
                    .waqarPart("left")
                lookCountdown(facts, next, size: 30, width: 136).waqarPart("cd")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .foregroundStyle(WaqarLookPalette.onHero)
        .background(p.hero, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func cell(_ row: LookRow, _ next: WaqarPrayerWidgetTime, _ p: WaqarLookPalette) -> some View {
        let coming = row.time == next.time
        let past = !coming && row.time < facts.entry.date
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return HStack(spacing: 6) {
            Image(systemName: row.symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(p.gold)
                .accessibilityHidden(true)
                .waqarPart("icons")
            Text(row.title)
                .waqarFont(14)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 2)
            Text(facts.clock(row.time) ?? "—")
                .waqarFont(14, .bold, mono: true)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(p.soft, in: shape)
        .overlay { if coming { shape.strokeBorder(p.gold, lineWidth: 2) } }
        .opacity(past ? 0.5 : 1)
    }
}
