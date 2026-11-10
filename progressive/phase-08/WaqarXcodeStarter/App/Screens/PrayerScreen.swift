import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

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
            arch
            progressCard
            timesCard
            if let line = methodLine {
                Text(line)
                    .font(.caption).foregroundStyle(P.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("prayer.methodLine")
            }
            qiblaLink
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
                NavigationLink { PrayerSettingsView() } label: {
                    Label("الإعدادات", systemImage: "slider.horizontal.3")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(P.accent)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(P.card, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("إعدادات الصلاة")
                .accessibilityIdentifier("prayer.settings")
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
        NavigationLink { PrayerSettingsView() } label: {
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

    // MARK: Sky

    private var arch: some View {
        TimelineView(.everyMinute) { context in
            WaqarQuranSky(now: context.date, day: session.today, timeZone: session.currentTimeZone,
                          hijriDay: WaqarHijriCalendar(timeZone: session.currentTimeZone).day(context.date).day) {
                courtyard(WaqarPrayerTimeline.next(in: session.days, now: context.date))
            }
        }
    }

    @ViewBuilder
    private func courtyard(_ next: (prayer: WaqarPrayer, time: Date)?) -> some View {
        VStack(spacing: 4) {
            Text("الصلاة القادمة")
                .font(.caption)
                .foregroundStyle(Color(hex: 0xE3C995))
            if let next {
                Text(next.prayer.arabicName)
                    .font(.system(size: 30, weight: .bold, design: .serif))
                    .accessibilityIdentifier("next.prayerName")
                // Counts down by itself; the timeline moves to the next prayer each minute.
                Text(next.time, style: .timer)
                    .font(WaqarBrandFont.numbers(size: 30, relativeTo: .title, weight: .bold,
                                                 fallback: .title.monospacedDigit().weight(.bold)))
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityLabel("الوقت المتبقي")
                    .accessibilityIdentifier("next.countdown")
                Text("تدخل " + WaqarDates.time(next.time, timeZone: session.currentTimeZone))
                    .font(.footnote)
                    .opacity(0.85)
            } else {
                Text("لم تُحدّد المواقيت بعد")
                    .font(.title3.weight(.bold))
                Text(WaqarPrayerEmptyMessage.text(for: session))
                    .font(.footnote)
                    .opacity(0.85)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Performed

    private var progressCard: some View {
        let prayers = session.dayTimeEntries().filter { $0.prayer != nil }
        return HStack(spacing: 12) {
            Text(verbatim: "أُدّيت اليوم: " + WaqarArabic.digits(session.performedTodayCount) + " من ٥")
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
        .shadow(color: WaqarHorizonPalette.shadow.opacity(0.06), radius: 8, y: 3)
    }

    // MARK: Times

    private var timesCard: some View {
        let entries = session.dayTimeEntries()
        return VStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                if index > 0 { Divider().overlay(P.track).padding(.horizontal, 14) }
                row(entry)
            }
        }
        .background(P.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: WaqarHorizonPalette.shadow.opacity(0.06), radius: 10, y: 4)
    }

    private func row(_ entry: WaqarDayTimeEntry) -> some View {
        // At accessibility text sizes the time and «أُدّيت» move under the name.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            HStack(spacing: 12) {
                Image(systemName: entry.symbol)
                    .font(.body)
                    .foregroundStyle(entry.isNext ? P.onAccent : P.accent)
                    .frame(width: 40, height: 40)
                    .background(entry.isNext ? P.accent : P.soft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(entry.name).font(.headline.weight(entry.isNext ? .bold : .semibold))
                        if entry.isNext { WaqarStatusBadge(text: "القادمة") }
                    }
                    if let note = note(for: entry) {
                        Text(note).font(.caption).foregroundStyle(P.muted)
                    }
                }
            }
            HStack(spacing: 12) {
                Spacer(minLength: 0)
                if let time = entry.time {
                    Text(WaqarDates.time(time, timeZone: session.currentTimeZone))
                        .font(WaqarBrandFont.numbers(size: 17, relativeTo: .body, weight: .semibold,
                                                     fallback: .body.monospacedDigit().weight(.semibold)))
                } else {
                    Text("غير متاح حتى تحديد الموقع")
                        .font(.caption).foregroundStyle(P.muted)
                }
                if let prayer = entry.prayer {
                    performedButton(prayer: prayer, performed: entry.isPerformed)
                } else {
                    Color.clear.frame(width: 86, height: 1).accessibilityHidden(true)
                }
            }
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(entry.isNext ? P.soft.opacity(0.6) : .clear)
    }

    /// Sunrise is not a prayer; a prayer shows the user's own iqama reminder time when they set one.
    private func note(for entry: WaqarDayTimeEntry) -> String? {
        guard let prayer = entry.prayer else { return "ليست صلاة" }
        guard session.enabledNoticeKinds.contains(.iqama), let adhan = entry.time,
              let iqama = session.iqamaRules[prayer]?.time(adhan: adhan, timeZone: session.currentTimeZone) else { return nil }
        return "تنبيه الإقامة " + WaqarDates.time(iqama, timeZone: session.currentTimeZone)
    }

    private func performedButton(prayer: WaqarPrayer, performed: Bool) -> some View {
        Button {
            // Read the authoritative session state at tap time, not the row's
            // captured snapshot (which can be stale after a cold relaunch).
            let nextValue = !session.prayerPerformed(prayer)
            Task { await session.setPrayerPerformed(nextValue, prayer: prayer) }
        } label: {
            Label("أُدّيت", systemImage: performed ? "checkmark.circle.fill" : "circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(performed ? P.onAccent : P.muted)
                .padding(.horizontal, 10)
                .frame(minWidth: 86, minHeight: 44)
                .background(performed ? P.accent : P.chip, in: Capsule())
        }
        .buttonStyle(.plain)
        // A plain String (not an interpolated LocalizedStringKey) so no bidi-isolation marks are added.
        .accessibilityLabel("أُدّيت صلاة " + prayer.arabicName)
        .accessibilityValue(performed ? "مسجّلة" : "غير مسجّلة")
        .accessibilityAddTraits(performed ? .isSelected : [])
        .accessibilityHint(performed ? "اضغط لإلغاء التسجيل" : "اضغط لتسجيل أداء الصلاة")
    }

    // MARK: Qibla

    private var qiblaLink: some View {
        NavigationLink { QiblaScreen() } label: {
            HStack(spacing: 12) {
                Image(systemName: "location.north.circle.fill")
                    .font(.title2)
                    .foregroundStyle(P.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text("القبلة").font(.headline)
                    Text("عرض البوصلة واتجاه القبلة من موقعك")
                        .font(.caption).foregroundStyle(P.muted)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.left").foregroundStyle(P.muted)
            }
            .foregroundStyle(P.ink)
            .padding(16)
            .background(P.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("prayer.qibla")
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
