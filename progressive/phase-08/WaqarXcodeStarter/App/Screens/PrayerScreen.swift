import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// Prayer times, option «ب — خط اليوم» of docs/design-proposals/2026-11-10-prayer-times/ (owner,
/// 2026-11-10, D48): the day as a timeline from Fajr to Isha; performed prayers are green, the next
/// one is a large night-coloured card with its countdown. It replaces the sky arch of D33:
/// Prayer times (D33, 2026-11-03): owner's choice «السماء والمسار» from the
/// [prayer times demo](https://claude.ai/artifact/X2du6fLMoeFZu9wCzb6QPJ), option أ, built on the same
/// sky as the Quran menu (`WaqarQuranSky`, D27): the sky of the moment with the day's path, and the
/// next prayer with its countdown in the courtyard. Below it: the day's performed count and the six
/// times with «أُدّيت» for the five prayers.
///
/// Times appear only when computed for a real place in that place's own time zone. The tracker
/// records only "performed" (أُدّيت) per local day; sunrise is a time marker with no tracker. An iqama
/// line appears only for the user's own iqama reminder rule, never as an official mosque time.
struct PrayerScreen: View {
    @EnvironmentObject private var session: WaqarSession
    /// Since D23 the screen is pushed from Home («المواقيت»), under the navigation bar's title.
    var embedded = false
    @Environment(\.dynamicTypeSize) private var typeSize
    private typealias P = WaqarHorizonPalette

    var body: some View {
        WaqarPage(embedded: embedded) {
            if !embedded { WaqarHeaderBanner(title: "الصلاة") }
            cityRow
            if needsMethodChoice { methodCard }
            if session.days.isEmpty { emptyCard }
            progressCard
            timeline
            if let line = methodLine {
                Text(line)
                    .font(.caption).foregroundStyle(P.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("prayer.methodLine")
            }
            // The Qibla row was removed on 2026-11-10 (owner): Qibla has its own tab.
        }
        .navigationTitle(embedded ? "مواقيت الصلاة" : "")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: City

    private var cityRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(session.city ?? "لم تُحدّد المدينة", systemImage: "location.fill")
                        .font(.title2.weight(.bold))
                        .labelStyle(CityLabelStyle())
                        .accessibilityIdentifier("prayer.city")
                    Text(WaqarDates.hijriToday(timeZone: session.currentTimeZone))
                        .font(.footnote).foregroundStyle(P.muted)
                }
                Spacer(minLength: 8)
            }
            if session.highLatitudeApproximation {
                Label("في خط العرض هذا يُقدَّر الفجر أو العشاء بقاعدة خطوط العرض العليا، فهو تقريبي.", systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if session.place == nil || session.days.isEmpty {
                ViewThatFits {
                    HStack { locationButtons }
                    VStack(alignment: .leading) { locationButtons }
                }
                .buttonStyle(.bordered)
                .tint(P.accent)
            }
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 4)
    }

    /// The pin in gold beside the city name.
    private struct CityLabelStyle: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 6) {
                configuration.icon.font(.body).foregroundStyle(WaqarHorizonPalette.gold)
                configuration.title
            }
        }
    }

    @ViewBuilder private var locationButtons: some View {
        Button("تحديد الموقع") { session.chooseLocation(allowAlways: false) }
            .accessibilityIdentifier("prayer.useLocation")
        NavigationLink("اختيار المدينة") { CityPickerView() }
            .accessibilityIdentifier("prayer.chooseCity")
    }

    private var needsMethodChoice: Bool {
        guard session.place != nil, case .needsUserChoice = session.methodResolution else { return false }
        return true
    }

    private var methodCard: some View {
        NavigationLink { PrayerAdvancedSettingsView() } label: {
            VStack(alignment: .leading, spacing: 6) {
                Label("اختر طريقة الحساب", systemImage: "list.bullet.rectangle").font(.headline)
                Text("خارج المملكة لا يفترض وقار طريقة حساب. اختر الطريقة المعتمدة في بلدك لعرض المواقيت.")
                    .font(.caption).foregroundStyle(P.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(P.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(P.goldSoft, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("prayer.chooseMethod")
    }

    private var methodLine: String? {
        guard case .resolved(let method, _) = session.methodResolution, !session.days.isEmpty else { return nil }
        var line = "محسوبة بطريقة " + method.arabicName
        if method == .ummAlQura {
            line += "؛ وقد تختلف عن جدول تقويم أم القرى الرسمي بدقيقة"
            if session.ramadanIshaRule { line += "، والعشاء في رمضان بعد المغرب بساعتين" }
        }
        return line + "."
    }

    // MARK: Performed

    private var progressCard: some View {
        let prayers = session.dayTimeEntries().filter { $0.prayer != nil }
        return HStack(spacing: 12) {
            Text(verbatim: "أُدّيت اليوم: " + WaqarArabic.digits(session.performedTodayCount) + " من 5")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(P.ink)
                .accessibilityIdentifier("prayer.performedSummary")
            Spacer(minLength: 8)
            HStack(spacing: 5) {
                ForEach(prayers) { entry in
                    Capsule()
                        .fill(entry.isPerformed ? P.accent : P.track)
                        .frame(width: 22, height: 7)
                }
            }
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(P.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: WaqarHorizonPalette.shadow.opacity(0.07), radius: 8, y: 4)
    }

    /// Why no times are shown yet, in place of the timeline's times.
    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("لم تُحدّد المواقيت بعد").font(.headline)
            Text(WaqarPrayerEmptyMessage.text(for: session))
                .font(.footnote)
                .foregroundStyle(P.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(P.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(P.goldSoft, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: Timeline

    private var timeline: some View {
        let entries = session.dayTimeEntries()
        return VStack(spacing: 10) {
            ForEach(entries) { entry in
                HStack(alignment: .top, spacing: 12) {
                    node(entry)
                        .padding(.top, entry.isNext ? 20 : 12)
                    if entry.isNext { nextCard(entry) } else { card(entry) }
                }
            }
        }
        // The line of the day behind the nodes.
        .background(alignment: .leading) {
            Capsule()
                .fill(P.track)
                .frame(width: 2)
                .padding(.vertical, 24)
                .padding(.leading, 12)
                .accessibilityHidden(true)
        }
    }

    /// Green with a check when performed, gold with a halo for the next prayer, hollow otherwise.
    private func node(_ entry: WaqarDayTimeEntry) -> some View {
        ZStack {
            if entry.isPerformed {
                Circle().fill(LinearGradient(colors: [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(Color.white)
            } else if entry.isNext {
                Circle().fill(Color(hex: 0xD6A954).opacity(0.28)).padding(-5)
                Circle().fill(Color(hex: 0xD6A954))
            } else {
                Circle().fill(P.page)
                Circle().stroke(P.muted.opacity(0.45), lineWidth: 2)
            }
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }

    private func card(_ entry: WaqarDayTimeEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(entry.name).font(.headline)
                Spacer(minLength: 4)
                timeText(entry, size: 19)
            }
            detailRow(entry, onDark: false)
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(P.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: WaqarHorizonPalette.shadow.opacity(0.07), radius: 8, y: 4)
    }

    /// The next prayer: a larger night-coloured card with the countdown.
    private func nextCard(_ entry: WaqarDayTimeEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("الصلاة القادمة")
                .font(.caption)
                .foregroundStyle(Color(hex: 0xE3C995))
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(entry.name)
                    .font(.title2.weight(.bold))
                    .accessibilityIdentifier("next.prayerName")
                Spacer(minLength: 4)
                timeText(entry, size: 26)
            }
            if let time = entry.time {
                HStack(spacing: 6) {
                    Text("بعد")
                    // Counts down by itself.
                    Text(time, style: .timer)
                        .font(WaqarBrandFont.time(size: 17, relativeTo: .body, weight: .medium,
                                                  fallback: .body.monospacedDigit().weight(.semibold)))
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityLabel("الوقت المتبقي")
                        .accessibilityIdentifier("next.countdown")
                }
                .font(.subheadline)
            }
            detailRow(entry, onDark: true)
        }
        .foregroundStyle(P.onHero)
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Color(hex: 0x2D2F66), Color(hex: 0x4B4680)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color(hex: 0x2D2F66).opacity(0.3), radius: 10, y: 6)
    }

    /// The note (iqama reminder, or «ليست صلاة») and the performed button; stacked at accessibility sizes.
    private func detailRow(_ entry: WaqarDayTimeEntry, onDark: Bool) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            VStack(alignment: .leading, spacing: 3) {
                if let note = note(for: entry) {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(onDark ? P.onHero.opacity(0.85) : P.muted)
                }
                if let prayer = entry.prayer, let sunnah = Self.sunnahText(prayer) {
                    Label(sunnah, systemImage: "plus.circle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(onDark ? Color(hex: 0xE3C995) : Color(hex: 0x8A6A2E))
                        .accessibilityLabel("السنة الراتبة: " + sunnah)
                        .accessibilityIdentifier("prayer.sunnah." + prayer.rawValue)
                }
            }
            Spacer(minLength: 0)
            if let prayer = entry.prayer {
                performedButton(prayer: prayer, performed: entry.isPerformed, onDark: onDark)
            }
        }
    }

    /// «2:44 م» with a small day-period marker, or the reason no time is shown.
    @ViewBuilder private func timeText(_ entry: WaqarDayTimeEntry, size: CGFloat) -> some View {
        if let time = entry.time {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(Self.clock(time, format: "h:mm", timeZone: session.currentTimeZone))
                    .font(WaqarBrandFont.time(size: size, relativeTo: .title3, weight: .medium,
                                              fallback: .title3.monospacedDigit().weight(.semibold)))
                Text(Self.clock(time, format: "a", timeZone: session.currentTimeZone))
                    .font(.caption2)
                    .opacity(0.75)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(WaqarDates.time(time, timeZone: session.currentTimeZone))
        } else {
            Text("غير متاح حتى تحديد الموقع")
                .font(.caption)
                .opacity(0.8)
        }
    }

    private static func clock(_ date: Date, format: String, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    /// The regular sunnah prayers (السنن الرواتب), twelve rak'ahs a day, as approved by the owner on
    /// 2026-11-15 and shown on each prayer since 2026-11-19 (D70): 2 before Fajr, 4 before and 2
    /// after Dhuhr, 2 after Maghrib, 2 after Isha, none for Asr. Display only; nothing is tracked.
    static func sunnahText(_ prayer: WaqarPrayer) -> String? {
        switch prayer {
        case .fajr: return "ركعتان قبلها"
        case .dhuhr: return WaqarArabic.digits(4) + " ركعات قبلها، وركعتان بعدها"
        case .asr: return nil
        case .maghrib: return "ركعتان بعدها"
        case .isha: return "ركعتان بعدها"
        }
    }

    /// Sunrise is not a prayer; a prayer shows the user's own iqama reminder time when they set one.
    private func note(for entry: WaqarDayTimeEntry) -> String? {
        guard let prayer = entry.prayer else { return "ليست صلاة" }
        guard session.enabledNoticeKinds.contains(.iqama), let adhan = entry.time,
              let iqama = session.iqamaRules[prayer]?.time(adhan: adhan, timeZone: session.currentTimeZone) else { return nil }
        return "تنبيه الإقامة " + WaqarDates.time(iqama, timeZone: session.currentTimeZone)
    }

    private func performedButton(prayer: WaqarPrayer, performed: Bool, onDark: Bool) -> some View {
        Button {
            // Read the authoritative session state at tap time, not the row's
            // captured snapshot (which can be stale after a cold relaunch).
            let nextValue = !session.prayerPerformed(prayer)
            Task { await session.setPrayerPerformed(nextValue, prayer: prayer) }
        } label: {
            Label(performed ? "أُدّيت" : "أُدّيت؟", systemImage: performed ? "checkmark.circle.fill" : "circle")
                .font(.footnote.weight(.bold))
                .foregroundStyle(performed ? (onDark ? Color(hex: 0xE3C995) : Color(hex: 0x3F8A63))
                                           : (onDark ? P.onHero : P.accent))
                .padding(.horizontal, 12)
                .frame(minHeight: 34)
                .background(performed ? Color.clear : (onDark ? Color.white.opacity(0.16) : P.soft), in: Capsule())
                // The visible pill is compact; the touch target stays 44 points high.
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // A plain String (not an interpolated LocalizedStringKey) so no bidi-isolation marks are added.
        .accessibilityLabel("أُدّيت صلاة " + prayer.arabicName)
        .accessibilityValue(performed ? "مسجّلة" : "غير مسجّلة")
        .accessibilityAddTraits(performed ? .isSelected : [])
        .accessibilityHint(performed ? "اضغط لإلغاء التسجيل" : "اضغط لتسجيل أداء الصلاة")
    }
}

/// Why no times are shown, in plain Arabic (never invented times).
enum WaqarPrayerEmptyMessage {
    @MainActor
    static func text(for session: WaqarSession) -> String {
        if session.place == nil {
            if case .unavailable(let message) = session.placeStatus { return message }
            if session.placeStatus == .locating { return "جارٍ تحديد موقعك…" }
            return "حدّد موقعك أو اختر مدينتك لعرض المواقيت الفعلية."
        }
        if case .needsUserChoice = session.methodResolution {
            return "اختر طريقة الحساب المعتمدة في بلدك من إعدادات الصلاة."
        }
        if session.calculationUnavailable {
            return "لا تُحسب مواقيت موثوقة لهذا اليوم في موقعك (الشمس لا تشرق أو لا تغرب)."
        }
        return "لا توجد مواقيت محسوبة حاليًا."
    }
}
