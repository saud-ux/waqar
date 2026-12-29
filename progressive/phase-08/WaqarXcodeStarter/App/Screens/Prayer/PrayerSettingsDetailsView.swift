import AVFoundation
import SwiftUI
import UIKit
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

/// Shared premium setting row for the approved ivory/forest settings family.
private struct PrayerSettingsRouteRow: View {
    let title: String
    let detail: String
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(WaqarPalette.forest)
                .frame(width: 40, height: 40)
                .background(WaqarPalette.sageSoft, in: RoundedRectangle(cornerRadius: WaqarLook.corner(12)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WaqarPalette.ink)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 5)
            Image(systemName: "chevron.forward")
                .font(.caption.weight(.bold))
                .foregroundStyle(WaqarPalette.muted)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: WaqarLook.corner(17)))
        .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(17))
            .stroke(WaqarPalette.sand.opacity(0.3), lineWidth: 0.8))
        .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(17)))
        .accessibilityElement(children: .combine)
    }
}

private struct PrayerSettingsInfoPanel: View {
    let title: String
    let bodyText: String
    var symbol = "info.circle"

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(WaqarPalette.forest)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(bodyText)
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(WaqarPalette.ink)
        .padding(16)
        .background(WaqarPalette.sageSoft.opacity(0.6),
                    in: RoundedRectangle(cornerRadius: WaqarLook.corner(18)))
    }
}

/// Dark green-olive night or day cream, shared by «الموقع» and «صوت الأذان» (owner, 2026-11-19, D73/D74).
/// D126 (2026-11-26): the dark look is a deep green-olive night (from the «صوت الأذان» prototype)
/// with cream text, in place of the earlier night blue; the light look is unchanged.
enum WaqarSettingsSky {
    static let nightKey = "waqar.settingsPages.night"

    static func gradient(night: Bool) -> LinearGradient {
        night
            ? LinearGradient(colors: [Color(hex: 0x1C2620), Color(hex: 0x2C2A1F)], startPoint: .top, endPoint: .bottom)
            : LinearGradient(colors: [Color(hex: 0xFFF7E6), Color(hex: 0xF1E6CC), Color(hex: 0xE6D7B4)], startPoint: .top, endPoint: .bottom)
    }
    static func ink(night: Bool) -> Color { night ? Color(hex: 0xF1EBDD) : Color(hex: 0x16302A) }
    static func gold(night: Bool) -> Color { night ? Color(hex: 0xD9B56E) : Color(hex: 0xB5873F) }
    static func soft(night: Bool) -> Color { night ? Color.white.opacity(0.10) : Color.white.opacity(0.65) }

    /// D173: the sky of each prayer behind «صوت الأذان», the same families as the prayer times
    /// widget's tiles (D161): Fajr's night, Dhuhr's blue, Asr's gold, Maghrib's orange, Isha's violet.
    static func prayerSky(_ prayer: WaqarPrayer, night: Bool) -> [Color] {
        let hex: [UInt32]
        switch (prayer, night) {
        case (.fajr, true): hex = [0x0E1734, 0x2C2F5C, 0x5A4A6A]
        case (.dhuhr, true): hex = [0x173F62, 0x2F6690, 0x5E93B8]
        case (.asr, true): hex = [0x1E4766, 0x3E6C8A, 0x8C7A4E]
        case (.maghrib, true): hex = [0x1F1F3C, 0x5E3446, 0x9A5A35]
        case (.isha, true): hex = [0x111A33, 0x252A50, 0x43375A]
        case (.fajr, false): hex = [0xECE6F2, 0xDCD4E8, 0xCFC3DC]
        case (.dhuhr, false): hex = [0xEAF3FA, 0xD5E6F2, 0xC0D8EA]
        case (.asr, false): hex = [0xF6EFDF, 0xEADCBB, 0xDCC593]
        case (.maghrib, false): hex = [0xF8E8DC, 0xF0CDB2, 0xE6B58E]
        case (.isha, false): hex = [0xE8E7F3, 0xD6D4EA, 0xC5C1DF]
        }
        return hex.map { Color(hex: $0) }
    }
}

/// «الموقع» (D74, D222): the two ways as one switch, a drawn map of Saudi Arabia with the place as a
/// gold mark, the city's name and region, and today's five times with the next prayer in gold. A chosen
/// city has its quick cities below; the phone's own place has the card that is a sky, which turns the
/// travel updates on and off. Olive night, or warm sand by day (☀︎/☾).
struct PrayerLocationSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.openURL) private var openURL
    @AppStorage(WaqarSettingsSky.nightKey) private var night = true

    private enum Way { case city, automatic }
    /// The way on show. Nil follows the saved mode; the switch only changes what is shown.
    @State private var way: Way?
    @State private var pulse = false
    /// The user turned the travel updates on here. iOS asks for «Always» only once, so if it is still
    /// missing after that the way on is the phone's own settings.
    @State private var askedAlways = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isAutomatic: Bool { session.locationMode == .automatic }
    private var shownWay: Way { way ?? (isAutomatic ? .automatic : .city) }
    private var permissionRefused: Bool {
        session.locationAuthorization == .denied || session.locationAuthorization == .restricted
    }
    private var mayLocate: Bool {
        session.locationAuthorization == .whenInUse || session.locationAuthorization == .always
    }
    private var ink: Color { WaqarLocationSky.ink(night: night) }
    private var muted: Color { WaqarLocationSky.muted(night: night) }
    private var gold: Color { WaqarLocationSky.gold(night: night) }
    private var soft: Color { WaqarLocationSky.soft(night: night) }
    /// The place the map and times describe, only when it belongs to the way on show.
    private var shownPlace: WaqarResolvedPlace? {
        guard let place = session.place else { return nil }
        return (shownWay == .automatic) == isAutomatic ? place : nil
    }
    private var region: String? {
        if shownWay == .city { return session.manualCity?.regionDisplayName }
        guard let place = shownPlace, let point = WaqarCoordinates(latitude: place.latitude, longitude: place.longitude)
        else { return nil }
        return session.cityCatalog?.nearest(to: point)?.city.regionDisplayName
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                waySwitch
                SaudiMap(place: shownPlace, automatic: shownWay == .automatic, night: night, pulse: pulse)
                nameBlock
                if shownPlace != nil { timesStrip }
                if shownWay == .automatic { automaticPlace } else { cityChoice }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 24)
        }
        .foregroundStyle(ink)
        .background(WaqarLocationSky.gradient(night: night).ignoresSafeArea())
        .animation(.easeInOut(duration: 0.4), value: night)
        .navigationTitle(tr("الموقع"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // The page has its own light and dark, so its title follows it and not the phone.
            ToolbarItem(placement: .principal) {
                Text(tr("الموقع")).font(.headline).foregroundStyle(ink).accessibilityAddTraits(.isHeader)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { night.toggle() } label: { Image(systemName: night ? "sun.max" : "moon") }
                    .accessibilityLabel(night ? tr("خلفية فاتحة") : tr("خلفية داكنة"))
                    .accessibilityIdentifier("settings.location.theme")
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 2.4).repeatForever(autoreverses: false)) { pulse = true }
        }
    }

    // MARK: - Switch

    private var waySwitch: some View {
        HStack(spacing: 4) {
            wayButton(.automatic, title: tr("موقعي تلقائيًا"), id: "settings.way.automatic")
            wayButton(.city, title: tr("مدينة أختارها"), id: "settings.way.city")
        }
        .padding(4)
        .background(WaqarLocationSky.track(night: night),
                    in: RoundedRectangle(cornerRadius: WaqarLook.corner(15), style: .continuous))
    }

    private func wayButton(_ target: Way, title: String, id: String) -> some View {
        let selected = shownWay == target
        return Button {
            withAnimation(.easeOut(duration: 0.25)) { way = target }
        } label: {
            Text(title)
                .font(.subheadline.weight(selected ? .bold : .semibold))
                .foregroundStyle(selected && night ? Color(hex: 0x16302A) : ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected ? Color(hex: 0xFFF9EC) : Color.clear,
                            in: RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous))
                .shadow(color: .black.opacity(selected ? 0.12 : 0), radius: 3, y: 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Name and times

    private var nameBlock: some View {
        VStack(spacing: 0) {
            Text(caption)
                .font(.footnote)
                .foregroundStyle(muted)
                .multilineTextAlignment(.center)
            Text(shownPlace.flatMap { _ in session.city } ?? (shownWay == .city ? tr("لم تختر مدينة") : tr("موقعي تلقائيًا")))
                .font(.system(size: WaqarLook.text(38, .settings), weight: .bold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            if let region, shownPlace != nil {
                Text(region).font(.subheadline).foregroundStyle(muted)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.location.name")
    }

    private var caption: String {
        if shownWay == .city {
            return shownPlace == nil ? tr("اختر مدينة لتبقى مواقيتك لها حتى أثناء السفر") : tr("مواقيتك محسوبة لـ")
        }
        guard isAutomatic else { return tr("غير مستخدم الآن. شغّله من الأسفل.") }
        switch session.placeStatus {
        case .notSet: return tr("اسمح بتحديد موقعك لعرض المواقيت")
        case .locating: return tr("جارٍ تحديد المدينة…")
        case .lastKnown: return tr("آخر موقع موثوق محفوظ")
        case .unavailable(let message): return message
        case .resolved: return tr("يُحدَّد من موقعك الآن")
        }
    }

    /// The gold box is on the next prayer, and moves on by itself when its time comes (`session.clock`).
    private var timesStrip: some View {
        let next = session.upcoming?.prayer
        return HStack(spacing: 2) {
            ForEach(WaqarPrayer.allCases, id: \.self) { prayer in
                let isNext = prayer == next
                VStack(spacing: 0) {
                    Text(prayer.title)
                        .font(.caption)
                        .foregroundStyle(isNext ? WaqarLocationSky.onGold : muted)
                    Text(clock(session.today?.times[prayer]))
                        .font(WaqarBrandFont.time(size: 17, relativeTo: .subheadline, weight: .medium,
                                                  fallback: .system(size: WaqarLook.text(16, .settings), weight: .semibold).monospacedDigit()))
                        .foregroundStyle(isNext ? WaqarLocationSky.onGold : ink)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(gold.opacity(isNext ? 1 : 0), in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
                .animation(.easeInOut(duration: 0.4), value: isNext)
            }
        }
        .padding(6)
        .background(soft, in: RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))
        .environment(\.layoutDirection, .waqar)
        .accessibilityElement(children: .combine)
    }

    private func clock(_ date: Date?) -> String {
        guard let date else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = session.currentTimeZone
        formatter.dateFormat = "h:mm"
        return formatter.string(from: date)
    }

    // MARK: - A fixed city

    /// D243: the control panel's `quick_cities` (extra places included), else Riyadh, Makkah, Madinah, Jeddah,
    /// Dammam, Abha, Tabuk and Hail, by their numbers in the city list (WaqarPanelCities.ownQuick).
    private var quickCities: [Int] {
        WaqarPanelCities.quick(WaqarPanel.shared.config.value(WaqarPanelCities.quickKey)) { session.cityCatalog?.city(id: $0) != nil }
    }

    /// A city that is not one of the quick ones comes first while it is the chosen one.
    private var cities: [WaqarCity] {
        let ids = quickCities
        let quick = ids.compactMap { session.cityCatalog?.city(id: $0) }
        guard let chosen = session.manualCity, !ids.contains(chosen.id) else { return quick }
        return [chosen] + quick
    }

    private var cityChoice: some View {
        VStack(spacing: 14) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(cities) { city in cityButton(city) }
                }
                .padding(.horizontal, 16)
            }
            .padding(.horizontal, -16)   // the row runs to the edges of the screen
            NavigationLink {
                CityPickerView()
            } label: {
                Label(tr("كل المدن"), systemImage: "magnifyingglass")
                    .font(.callout.weight(.bold))
                    .foregroundStyle(WaqarLocationSky.onGold)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(gold, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.chooseCity")
        }
    }

    private func cityButton(_ city: WaqarCity) -> some View {
        let selected = city.id == session.manualCity?.id
        return Button {
            session.selectCity(city)
        } label: {
            Text(city.displayName)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(selected ? WaqarLocationSky.onGold : ink)
                .lineLimit(1)
                .padding(.horizontal, 17)
                .frame(minHeight: 44)
                .background(selected ? gold : soft, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.25), value: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("settings.city.\(city.id)")
    }

    // MARK: - The automatic location

    private var automaticPlace: some View {
        VStack(spacing: 10) {
            if isAutomatic, mayLocate {
                TravelCard(on: session.travelUpdatesOn, night: night, title: tr("حدّث موقعي وأنا مسافر"),
                           onDetail: tr("يتحدّث تلقائيًا حتى والتطبيق مغلق"), offDetail: tr("يتحدّث فقط عندما تفتح وقار")) {
                    askedAlways = !session.travelUpdatesOn
                    session.chooseLocation(allowAlways: askedAlways)
                }
                .accessibilityIdentifier("settings.locationAlways")
            } else {
                Button {
                    session.useCurrentLocation()
                } label: {
                    Label(tr("استخدم موقعي الآن"), systemImage: "location.fill")
                        .font(.callout.weight(.bold))
                        .foregroundStyle(WaqarLocationSky.onGold)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(gold, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.locationWhenInUse")
            }

            if permissionRefused || (askedAlways && session.locationAuthorization == .whenInUse) {
                Button {
                    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                    openURL(url)
                } label: {
                    Label(tr("فتح إعدادات الموقع في iOS"), systemImage: "gearshape")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(soft, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.openSystemSettings")
            }
        }
    }
}

/// Prayer times as names and times only (D56, owner 2026-11-15): the five prayers and sunrise.
/// The prayer whose time it is now is a little larger and filled with its own colour.
/// Between the name and the time each prayer shows its regular sunnah (D57): one dot per rak'ah
/// in a «قبلها» column and a «بعدها» column on either side of the obligatory prayer's mark. The
/// «قبلها · الفرض · بعدها» header over those columns was removed (owner, 2026-11-24, D85).
/// Tapping another prayer outlines it and writes its counts; tapping it again closes it.
/// The calculation method and the Asr rule moved to «إعدادات متقدمة».
struct PrayerTimesSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    /// A prayer the user tapped to read its sunnah counts; the current prayer always shows its own.
    @State private var selected: WaqarPrayer?

    private enum Entry: Hashable { case prayer(WaqarPrayer), sunrise }
    private static let order: [Entry] = [.prayer(.fajr), .sunrise, .prayer(.dhuhr), .prayer(.asr),
                                         .prayer(.maghrib), .prayer(.isha)]

    // One grid for every row, so «قبلها» and «بعدها» stay in their columns.
    private static let nameWidth: CGFloat = 70
    private static let sideWidth: CGFloat = 48
    private static let markWidth: CGFloat = 40
    private static let timeWidth: CGFloat = 86

    /// The regular sunnah prayers (السنن الرواتب), twelve rak'ahs a day, as shown to the owner and
    /// approved on 2026-11-15: 2 before Fajr, 4 before and 2 after Dhuhr, 2 after Maghrib, 2 after
    /// Isha, none for Asr. Display only; nothing is tracked.
    private static func sunnah(_ prayer: WaqarPrayer) -> (before: Int, after: Int) {
        switch prayer {
        case .fajr: return (2, 0)
        case .dhuhr: return (4, 2)
        case .asr: return (0, 0)
        case .maghrib: return (0, 2)
        case .isha: return (0, 2)
        }
    }

    var body: some View {
        ScrollView {
            if let day = session.today {
                TimelineView(.periodic(from: .now, by: 30)) { timeline in
                    let current = currentPrayer(day: day, now: timeline.date)
                    VStack(spacing: 8) {
                        ForEach(Self.order, id: \.self) { entry in
                            switch entry {
                            case .prayer(let prayer):
                                Button {
                                    withAnimation(.easeInOut(duration: 0.25)) {
                                        selected = (selected == prayer || prayer == current) ? nil : prayer
                                    }
                                } label: {
                                    row(name: prayer.title, time: day.times[prayer], sunnah: Self.sunnah(prayer),
                                        colors: Self.colors(prayer), isCurrent: prayer == current,
                                        isSelected: prayer == selected && prayer != current)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("settings.time.\(prayer)")
                                .accessibilityHint(tr("يعرض عدد السنن الرواتب لهذه الصلاة"))
                            case .sunrise:
                                row(name: tr("الشروق"), time: day.sunrise, sunnah: nil, colors: [],
                                    isCurrent: false, isSelected: false)
                                    .accessibilityIdentifier("settings.time.sunrise")
                            }
                        }
                    }
                    .animation(.easeInOut(duration: 0.3), value: current)
                }
                .padding(16)
            } else {
                VStack(spacing: 12) {
                    WaqarEmptyState(symbol: "clock.badge.questionmark",
                                    title: tr("المواقيت غير متاحة"),
                                    explanation: WaqarPrayerEmptyMessage.text(for: session))
                    // The only ways in once «أُدّيت» and «إعدادات متقدمة» left «المزيد» (D69, D71).
                    if session.place == nil {
                        NavigationLink(tr("حدّد موقعك أو مدينتك")) { PrayerLocationSettingsView().waqarPage(.prayer) }
                            .buttonStyle(.borderedProminent)
                            .tint(WaqarPalette.forest)
                            .accessibilityIdentifier("times.setLocation")
                    } else if case .needsUserChoice = session.methodResolution {
                        NavigationLink(tr("اختر طريقة الحساب")) { PrayerAdvancedSettingsView() }
                            .buttonStyle(.borderedProminent)
                            .tint(WaqarPalette.forest)
                            .accessibilityIdentifier("times.chooseMethod")
                    }
                }
                .padding(16)
            }
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle(tr("مواقيت الصلاة"))
        .navigationBarTitleDisplayMode(.large)
    }

    /// The prayer whose time has entered and not ended. Fajr ends at sunrise, so nothing is
    /// marked between sunrise and Dhuhr.
    private func currentPrayer(day: WaqarPrayerDay, now: Date) -> WaqarPrayer? {
        guard let current = WaqarPrayerTimeline.current(in: session.days, now: now)?.prayer else { return nil }
        if current == .fajr, let sunrise = day.sunrise, now >= sunrise { return nil }
        return current
    }

    /// `isCurrent` fills the row with the prayer's colour; `isSelected` (a tapped prayer) outlines
    /// it in that colour. Both write the counts under the dots.
    private func row(name: String, time: Date?, sunnah: (before: Int, after: Int)?, colors: [Color],
                     isCurrent: Bool, isSelected: Bool) -> some View {
        let quiet = sunnah == nil
        let detailed = isCurrent || isSelected
        let ink = isCurrent ? Color.white : (quiet ? WaqarPalette.muted : WaqarPalette.ink)
        let shape = RoundedRectangle(cornerRadius: detailed ? 22 : 18, style: .continuous)
        return HStack(spacing: 8) {
            Text(name)
                .font(.system(size: isCurrent ? 22 : 17, weight: detailed ? .bold : (quiet ? .regular : .semibold)))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(width: Self.nameWidth, alignment: .leading)

            Group {
                if let sunnah {
                    VStack(spacing: 4) {
                        HStack(spacing: 0) {
                            dots(sunnah.before, isCurrent: isCurrent)
                                .frame(width: Self.sideWidth, alignment: .trailing)
                            RoundedRectangle(cornerRadius: WaqarLook.corner(3), style: .continuous)
                                .fill(isCurrent ? Color.white : WaqarPalette.forest)
                                .frame(width: 11, height: 11)
                                .rotationEffect(.degrees(45))
                                .frame(width: Self.markWidth)
                            dots(sunnah.after, isCurrent: isCurrent)
                                .frame(width: Self.sideWidth, alignment: .leading)
                        }
                        if detailed {
                            Group {
                                if sunnah.before == 0 && sunnah.after == 0 {
                                    Text(tr("لا سنّة راتبة لها"))
                                } else {
                                    HStack(spacing: 0) {
                                        Text(verbatim: sunnah.before > 0 ? tr("{} قبلها", sunnah.before) : "")
                                            .frame(width: Self.sideWidth, alignment: .trailing)
                                        Color.clear.frame(width: Self.markWidth, height: 1)
                                        Text(verbatim: sunnah.after > 0 ? tr("{} بعدها", sunnah.after) : "")
                                            .frame(width: Self.sideWidth, alignment: .leading)
                                    }
                                }
                            }
                            .font(.system(size: WaqarLook.text(10.5, .settings), weight: .semibold))
                            .lineLimit(1)
                            .fixedSize()
                        }
                    }
                } else {
                    Color.clear.frame(height: 1)
                }
            }
            .frame(maxWidth: .infinity)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if let time {
                    Text(Self.clock(time, timeZone: session.currentTimeZone))
                        .font(WaqarBrandFont.time(size: isCurrent ? 24 : 19, relativeTo: .title3, weight: .medium,
                                                  fallback: .system(size: isCurrent ? 24 : 19, weight: .medium).monospacedDigit()))
                    Text(Self.period(time, timeZone: session.currentTimeZone))
                        .font(.system(size: WaqarLook.text(12, .settings)))
                        .opacity(0.8)
                } else {
                    Text("—")
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(width: Self.timeWidth, alignment: .trailing)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: isCurrent ? 82 : (isSelected ? 70 : 56))
        .background {
            if isCurrent, colors.count == 2 {
                shape.fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: colors[1].opacity(0.35), radius: 10, y: 6)
            } else {
                shape.fill(WaqarPalette.cream)
            }
        }
        .overlay {
            if isSelected, let edge = colors.first {
                shape.strokeBorder(edge, lineWidth: 2)
            }
        }
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(([time.map { WaqarDates.time($0, timeZone: session.currentTimeZone) } ?? tr("الوقت غير متاح")]
                             + (isCurrent ? [tr("وقتها الآن")] : [])
                             + Self.spoken(sunnah)).joined(separator: tr("، ")))
    }

    /// One dot per rak'ah.
    @ViewBuilder private func dots(_ count: Int, isCurrent: Bool) -> some View {
        if count > 0 {
            HStack(spacing: 3) {
                ForEach(0..<count, id: \.self) { _ in
                    Circle()
                        .fill(isCurrent ? Color.white : Color(hex: 0xC99A2E))
                        .frame(width: 7, height: 7)
                }
            }
        }
    }

    private static func spoken(_ sunnah: (before: Int, after: Int)?) -> [String] {
        guard let sunnah else { return [] }
        func rakahs(_ count: Int) -> String { WaqarArabic.count(count, singular: "ركعة", dual: "ركعتان", plural: "ركعات") }
        var parts: [String] = []
        if sunnah.before > 0 { parts.append(tr("السنّة قبلها {}", rakahs(sunnah.before))) }
        if sunnah.after > 0 { parts.append(tr("السنّة بعدها {}", rakahs(sunnah.after))) }
        return parts.isEmpty ? [tr("لا سنّة راتبة لها")] : parts
    }

    /// Each prayer's own colour, from the time of day it belongs to. Maghrib is «عنّابي»
    /// (owner, 2026-11-15; the first rose was rejected).
    private static func colors(_ prayer: WaqarPrayer) -> [Color] {
        switch prayer {
        case .fajr: return [Color(hex: 0x7C8FCB), Color(hex: 0x4A5C9E)]
        case .dhuhr: return [Color(hex: 0xC99A2E), Color(hex: 0x9C6F16)]
        case .asr: return [Color(hex: 0xDB9647), Color(hex: 0xAE6A22)]
        case .maghrib: return [Color(hex: 0xB9605F), Color(hex: 0x7C2F3C)]
        case .isha: return [Color(hex: 0x5B5FA3), Color(hex: 0x2D2F66)]
        }
    }

    private static func clock(_ date: Date, timeZone: TimeZone) -> String { format(date, timeZone: timeZone, "h:mm") }
    private static func period(_ date: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return WaqarArabic.half(hour: calendar.component(.hour, from: date))
    }

    private static func format(_ date: Date, timeZone: TimeZone, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

/// This screen only exposes advanced REAL settings, with no duplicate shortcut tiles.
/// Calculation controls remain REAL bindings to the WaqarSession store (moved here by D56).
struct PrayerAdvancedSettingsView: View {
    @EnvironmentObject private var session: WaqarSession

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PrayerSettingsInfoPanel(
                    title: tr("إعدادات متقدمة"),
                    bodyText: tr("اختر طريقة حساب المواقيت ووقت العصر، وخصّص الحساب في خطوط العرض العليا، وحدّد مواعيد الإقامة لمسجدك عند الحاجة."),
                    symbol: "slider.horizontal.3")

                Text(tr("طريقة حساب المواقيت"))
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)

                VStack(spacing: 0) {
                    Picker(selection: Binding(
                        get: { session.calculationSettings.method },
                        set: { session.setCalculationMethod($0) }
                    )) {
                        Text(tr("تلقائي (أم القرى داخل المملكة)"))
                            .tag(WaqarCalculationMethod?.none)
                        ForEach(WaqarCalculationMethod.allCases, id: \.self) { method in
                            Text(methodLabel(method)).tag(Optional(method))
                        }
                    } label: {
                        Label(tr("طريقة الحساب"), systemImage: "slider.horizontal.3")
                    }
                    .pickerStyle(.navigationLink)
                    .accessibilityIdentifier("settings.method")

                    Divider().padding(.vertical, 10)

                    Picker(selection: Binding(
                        get: { session.calculationSettings.asr },
                        set: { session.setAsrMethod($0) }
                    )) {
                        ForEach(WaqarAsrMethod.allCases, id: \.self) { method in
                            Text(method.title).tag(method)
                        }
                    } label: {
                        Label(tr("حساب وقت العصر"), systemImage: "sun.max")
                    }
                    .pickerStyle(.navigationLink)
                    .accessibilityIdentifier("settings.asr")
                }
                .tint(WaqarPalette.forest)
                .foregroundStyle(WaqarPalette.ink)
                .padding(16)
                .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: WaqarLook.corner(20)))

                Text(methodExplanation)
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)


                Text(tr("حساب الفجر والعشاء"))
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)

                VStack(alignment: .leading, spacing: 8) {
                    Picker(selection: Binding(
                        get: { session.calculationSettings.highLatitude },
                        set: { session.setHighLatitudeRule($0) }
                    )) {
                        ForEach(WaqarHighLatitudeRule.allCases, id: \.self) { rule in
                            Text(rule.title).tag(rule)
                        }
                    } label: {
                        Label(tr("خطوط العرض العليا"), systemImage: "globe.europe.africa")
                    }
                    .pickerStyle(.navigationLink)
                    .tint(WaqarPalette.forest)
                    .accessibilityIdentifier("settings.highLatitude")

                    Text(usesMoonsightingCommittee
                         ? tr("طريقة لجنة رؤية الهلال لها تقديرها الخاص للفجر والعشاء حسب الفصل، فلا يغيّرها هذا الخيار.")
                         : tr("يُستخدم هذا التقدير فقط عندما لا يمكن حساب الشفق بصورة معتادة."))
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WaqarPalette.cream,
                            in: RoundedRectangle(cornerRadius: WaqarLook.corner(19)))

                if session.highLatitudeApproximation {
                    PrayerSettingsInfoPanel(
                        title: tr("حساب تقريبي مستخدم اليوم"),
                        bodyText: tr("الفجر أو العشاء مقدّر بسبب خط العرض الحالي؛ راجع الطريقة المستخدمة."))
                }
                if session.ramadanIshaRule {
                    PrayerSettingsInfoPanel(
                        title: tr("قاعدة العشاء في رمضان"),
                        bodyText: tr("طبّقت طريقة الحساب المختارة قاعدتها الخاصة للعشاء في رمضان."))
                }

                Text(tr("إقامة الصلاة"))
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)
                NavigationLink {
                    IqamaSettingsView().waqarPage(.settings)
                } label: {
                    PrayerSettingsRouteRow(
                        title: tr("مواعيد الإقامة"),
                        detail: tr("اضبط موعدًا مستقلًا لكل صلاة حسب مسجدك"),
                        symbol: "building.columns")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.iqama")

                PrayerSettingsInfoPanel(
                    title: tr("تنبيه مهم"),
                    bodyText: tr("لا يفترض وقار توقيت الإقامة لأي مسجد. تبقى جميع قواعد الإقامة غير مفعّلة حتى تضبطها بنفسك."),
                    symbol: "exclamationmark.circle")
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle(tr("إعدادات متقدمة"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Adhan applies its own seasonal (and, from 55° north, one-seventh) rule for this method and
    /// ignores the high-latitude choice, so the page says so instead of offering a dead control.
    private var usesMoonsightingCommittee: Bool {
        if case .resolved(.moonsightingCommittee, _) = session.methodResolution { return true }
        return false
    }

    private var suggested: WaqarCalculationMethod? {
        if case .needsUserChoice(let suggested) = session.methodResolution { return suggested }
        return WaqarMethodPolicy.suggestedMethod(countryCode: session.place?.countryCode)
    }

    private func methodLabel(_ method: WaqarCalculationMethod) -> String {
        if method == suggested && session.place?.countryCode?.uppercased() != "SA" {
            return tr("{} — مقترحة لبلدك", method.title)
        }
        return method.title
    }

    private var methodExplanation: String {
        switch session.methodResolution {
        case .resolved(let method, source: .saudiDefault):
            return tr("داخل المملكة تُستخدم {} تلقائيًا، ويمكنك تغييرها.", method.title)
        case .resolved(let method, source: .userChoice):
            return tr("الطريقة المحفوظة: {}.", method.title)
        case .resolved(let method, source: .moroccoDefault):
            return tr("داخل المغرب تُستخدم طريقة {} تلقائيًا، ويمكنك تغييرها.", method.title)
        case .resolved(let method, source: .ukDefault):
            return tr("داخل المملكة المتحدة تُستخدم طريقة {} تلقائيًا، وهي الأقرب لجدول لندن الموحّد، ويمكنك تغييرها.", method.title)
        case .needsUserChoice:
            return tr("خارج المملكة لا يفترض وقار طريقة حساب؛ اختر طريقة معتمدة لبلدك.")
        }
    }
}

/// Focus is controlled by iOS, not by third-party apps via a public silent toggle.
/// This page cannot pretend to activate a system-wide Focus.
struct PrayerFocusGuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                PrayerSettingsInfoPanel(
                    title: tr("الهدوء وقت الصلاة"),
                    bodyText: tr("يمكنك استخدام وضع «التركيز» في الآيفون لتقليل الإشعارات غير الضرورية أثناء الصلاة."),
                    symbol: "moon.stars")

                WaqarSurface {
                    VStack(alignment: .leading, spacing: 13) {
                        Text(tr("ضبط التركيز في iOS"))
                            .font(.headline)
                            .foregroundStyle(WaqarPalette.ink)
                        Label(tr("افتح الإعدادات في الآيفون، ثم «التركيز»."), systemImage: "1.circle")
                        Label(tr("أنشئ وضع تركيز مخصصًا للصلاة وحدد التطبيقات المسموح بها."), systemImage: "2.circle")
                        Label(tr("اضبط تشغيله من داخل iOS حسب ما يناسبك."), systemImage: "3.circle")
                    }
                    .font(.subheadline)
                    .foregroundStyle(WaqarPalette.muted)
                }

                PrayerSettingsInfoPanel(
                    title: tr("لا يوجد تبديل وهمي"),
                    bodyText: tr("وقار لا يستطيع تشغيل وضع التركيز على مستوى الآيفون تلقائيًا، ولا يفعّله أو يعطّله دون تدخل المستخدم. الإرشادات هنا فقط."),
                    symbol: "hand.raised")
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle(tr("وضع التركيز"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// «صوت الأذان» as a full Lock Screen (owner, 2026-11-26, D127; the
/// [prototype](https://claude.ai/artifact/TLcVDxTUc2BmAbRDJcwjcX)): the date, the chosen prayer's adhan
/// as the clock, and one adhan notification with WAQAR's icon and the chosen clip's waveform. Swipe
/// the notification sideways to change the sound (dots under it show which); swipe anywhere else, or
/// use the page dots, to change the prayer. At the bottom: ▶ with a progress ring and 🔔, which drops
/// the notification in with its sound, as tapping the notification does (the sound menu between them
/// was removed, D173). «⋯» holds the background and «إعدادات التنبيهات».
/// D173 (owner, 2026-11-30, option «ب»): changing the prayer no longer slides the whole page. The
/// page stays; the clock's digits roll, the notification title and the prayer's name change in
/// place, the dot slides, and the background takes the sky of that prayer.
struct PrayerSoundInfoView: View {
    @EnvironmentObject private var session: WaqarSession
    @StateObject private var preview = WaqarAdhanPreview()
    /// D242: the app's own sounds and the panel's recordings on the phone; the list changes while the page is open.
    @ObservedObject private var soundList = WaqarAdhanSounds.shared
    @AppStorage(WaqarSettingsSky.nightKey) private var night = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var prayer: WaqarPrayer = .dhuhr
    @State private var showBanner = false
    @State private var bannerTask: Task<Void, Never>?
    @State private var showNotificationSettings = false
    /// Live drag of the notification (sound).
    @State private var noteOffset: CGFloat = 0
    /// D173: +1 when the last change moved on (Fajr → Isha), -1 when it went back; sets which way the
    /// digits roll and the prayer's name slides.
    @State private var stepDirection: CGFloat = 1
    /// True while a drag that began on the notification is changing the sound, so the page does not
    /// also change the prayer.
    @State private var draggingSound = false

    /// Loudness of each clip in 32 steps, measured from the bundled recordings, so each waveform
    /// has the shape of its own clip.
    private static let bars: [WaqarAdhanSound: [CGFloat]] = [
        .first: [18, 24, 23, 26, 33, 30, 20, 23, 28, 31, 30, 28, 19, 10, 14, 30, 28, 33, 31, 32, 23, 24, 34, 32, 34, 31, 30, 32, 30, 24, 16, 8],
        .second: [15, 24, 27, 23, 30, 32, 34, 26, 26, 25, 22, 21, 22, 24, 22, 23, 25, 28, 23, 21, 19, 19, 20, 22, 19, 19, 17, 13, 10, 9, 8, 7],
    ]
    private var ink: Color { WaqarSettingsSky.ink(night: night) }
    private var gold: Color { WaqarSettingsSky.gold(night: night) }
    private var soft: Color { WaqarSettingsSky.soft(night: night) }
    private var sounds: [WaqarAdhanChoice] { soundList.list }
    private var prayers: [WaqarPrayer] { WaqarPrayer.allCases }
    private var sound: WaqarAdhanChoice { session.adhanSound }

    /// The waveform's bars: measured for the app's own clips, read from the file for a recording (D242); nil for
    /// the system sound.
    private func levels(_ item: WaqarAdhanChoice) -> [CGFloat]? {
        if let own = item.builtIn { return Self.bars[own] }
        return soundList.levels(for: item)?.map { CGFloat($0) }
    }
    private var title: String { tr("حان وقت صلاة {}", prayer.title) }

    var body: some View {
        VStack(spacing: 0) {
            page
            controls.padding(.top, 10)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(ink)
        .background(prayerSky.ignoresSafeArea())
        .contentShape(Rectangle())
        .gesture(prayerSwipe)
        .overlay(alignment: .top) {
            if showBanner {
                banner
                    .padding(.horizontal, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: showBanner)
        .animation(.easeInOut(duration: 0.4), value: night)
        .navigationTitle(tr("صوت الأذان"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { moreMenu } }
        .navigationDestination(isPresented: $showNotificationSettings) { NotificationSettingsView().waqarPage(.settings) }
        .onAppear { prayer = nextPrayer() }
        .onDisappear {
            preview.stop()
            bannerTask?.cancel()
        }
    }

    // MARK: Lock Screen

    private var page: some View {
        VStack(spacing: 6) {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.subheadline.weight(.semibold))
                .opacity(0.75)
                .padding(.top, 8)
            Text(clock(for: prayer))
                .font(WaqarBrandFont.time(size: 84, relativeTo: .largeTitle, weight: .bold,
                                          fallback: .system(size: WaqarLook.text(84, .settings), weight: .semibold)))
                .monospacedDigit()
                // D173: the digits roll to the next prayer's time, like the Lock Screen clock.
                .contentTransition(.numericText(countsDown: stepDirection < 0))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityLabel(tr("وقت {}", prayer.title))
            notification
                .offset(x: noteOffset)
                .highPriorityGesture(soundSwipe)
                .padding(.top, 14)
            soundDots.padding(.top, 8)
            Text(sound.title).font(.caption.weight(.semibold)).opacity(0.7)
            Text(tr("اسحب الإشعار لتغيير الصوت · اضغطه لتجربته بالصوت"))
                .font(.caption)
                .opacity(0.55)
                .multilineTextAlignment(.center)
                .accessibilityHidden(true)
            Spacer(minLength: 12)
            pager
        }
    }

    /// The adhan notification as it will arrive: WAQAR's icon, the title, and the clip's waveform.
    private var notification: some View {
        let playing = preview.playing == sound
        return Button(action: tryNow) {
            HStack(alignment: .top, spacing: 10) {
                WaqarAppIconImage(size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(tr("وقار")).fontWeight(.bold)
                        Spacer()
                        Text(tr("الآن"))
                    }
                    .font(.caption)
                    .foregroundStyle(Color(hex: 0x6B6B6B))
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .contentTransition(.opacity)
                    if levels(sound) != nil { waveform(playing: playing).padding(.top, 6) }
                }
            }
            .foregroundStyle(Color(hex: 0x111111))
            .padding(12)
            .background(Color.white.opacity(night ? 0.9 : 0.94), in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .shadow(color: .black.opacity(night ? 0.3 : 0.10), radius: 16, y: 8)
            .environment(\.colorScheme, .light)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("{}، {}", title, sound.title))
        .accessibilityHint(tr("يعرض الإشعار بصوته. اسحب يمينًا أو يسارًا لتغيير الصوت"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: stepSound(1)
            case .decrement: stepSound(-1)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("settings.adhanSound.notification")
    }

    /// Bars of the clip's own shape; the part already heard turns gold, with «0:06 / 0:21».
    private func waveform(playing: Bool) -> some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !playing)) { _ in
            let bars = levels(sound) ?? []
            let fraction = playing ? preview.fraction : 0
            HStack(spacing: 10) {
                HStack(alignment: .center, spacing: 3) {
                    ForEach(Array(bars.enumerated()), id: \.offset) { index, height in
                        let on = playing && (Double(index) + 0.5) / Double(bars.count) <= fraction
                        Capsule()
                            .fill(on ? Color(hex: 0xB5873F) : Color(hex: 0x16302A).opacity(0.28))
                            .frame(maxWidth: 5)
                            .frame(height: height)
                    }
                }
                .frame(height: 36)
                Text(seconds(playing ? preview.elapsed : 0) + " / " + seconds(sound.clipLength))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .fixedSize()
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
        }
    }

    private var soundDots: some View {
        HStack(spacing: 2) {
            ForEach(sounds, id: \.id) { item in
                let on = item.id == sound.id
                Button { choose(item) } label: {
                    Capsule()
                        .fill(on ? gold : ink.opacity(0.25))
                        .frame(width: on ? 18 : 7, height: 7)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("settings.adhanSound.\(item.id)")
            }
        }
        .animation(.easeInOut(duration: 0.2), value: sound)
    }

    private var pager: some View {
        VStack(spacing: 8) {
            // D173: the name slides in from the side the finger came from, the old one out the other.
            ZStack {
                Text(prayer.title)
                    .font(.title2.weight(.bold))
                    .id(prayer)
                    .transition(.asymmetric(
                        insertion: .offset(x: stepDirection * 44).combined(with: .opacity),
                        removal: .offset(x: -stepDirection * 44).combined(with: .opacity)))
            }
            .frame(maxWidth: .infinity)
            .clipped()
            .environment(\.layoutDirection, .leftToRight)
            HStack(spacing: 2) {
                ForEach(prayers, id: \.self) { item in
                    let on = item == prayer
                    Button { goTo(item) } label: {
                        Capsule()
                            .fill(on ? ink : ink.opacity(0.25))
                            .frame(width: on ? 22 : 8, height: 8)
                            .frame(width: 30, height: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            // D167: Fajr's dot is at the left in every device language, then Dhuhr … Isha.
            .environment(\.layoutDirection, .leftToRight)
            Text(tr("اسحب يمينًا ويسارًا لتغيير الصلاة")).font(.caption).opacity(0.6).accessibilityHidden(true)
        }
    }

    // MARK: ▶  🔔

    private var controls: some View {
        HStack {
            Button {
                if sound.hasClip { preview.toggle(sound) } else { tryNow() }
            } label: {
                TimelineView(.animation(minimumInterval: 0.1, paused: preview.playing == nil)) { _ in
                    Image(systemName: preview.playing == sound ? "pause.fill" : "play.fill")
                        .font(.system(size: WaqarLook.text(22, .settings), weight: .semibold))
                        .frame(width: 62, height: 62)
                        .background(soft, in: Circle())
                        .overlay(Circle().strokeBorder(ink.opacity(0.12), lineWidth: 1))
                        .overlay(
                            Circle()
                                .trim(from: 0, to: preview.playing == sound ? preview.fraction : 0)
                                .stroke(gold, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .padding(-3)
                        )
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(preview.playing == sound ? tr("إيقاف") : tr("استماع إلى {}", sound.title))
            .accessibilityIdentifier("settings.adhanSound.play")
            Spacer()
            Button(action: tryNow) {
                Image(systemName: "bell")
                    .font(.system(size: WaqarLook.text(22, .settings), weight: .semibold))
                    .frame(width: 62, height: 62)
                    .background(soft, in: Circle())
                    .overlay(Circle().strokeBorder(ink.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("جرّب الإشعار الآن"))
            .accessibilityIdentifier("settings.adhanSound.try")
        }
        .padding(.horizontal, 12)
    }

    private var moreMenu: some View {
        Menu {
            Button { night.toggle() } label: {
                Label(night ? tr("خلفية فاتحة") : tr("خلفية داكنة"), systemImage: night ? "sun.max" : "moon")
            }
            .accessibilityIdentifier("settings.adhanSound.theme")
            Button { showNotificationSettings = true } label: {
                Label(tr("إعدادات التنبيهات"), systemImage: "bell.badge")
            }
            .accessibilityIdentifier("settings.soundNotifications")
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel(tr("خيارات صوت الأذان"))
    }

    /// How the notification arrives: it drops in from the top with the chosen sound (in the app).
    private var banner: some View {
        HStack(spacing: 10) {
            WaqarAppIconImage(size: 38)
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text(tr("وقار"))
                    Spacer()
                    Text(tr("الآن"))
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                Text(title).font(.subheadline.weight(.bold))
            }
        }
        .foregroundStyle(Color(hex: 0x111111))
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
        .environment(\.colorScheme, .light)
        .onTapGesture { showBanner = false }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.adhanSound.banner")
    }

    private func tryNow() {
        bannerTask?.cancel()
        preview.stop()
        showBanner = true
        if sound.hasClip { preview.toggle(sound) }
        bannerTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            showBanner = false
        }
    }

    // MARK: Swipes (sounds: the next one sits where reading goes, to the left in Arabic; prayers: D167, the next prayer sits to the right)

    /// 1 when a drag to the right moves on, as in Arabic; -1 when one to the left does.
    private static var reading: CGFloat { WaqarWords.isRightToLeft ? 1 : -1 }
    private static func isSideways(_ t: CGSize) -> Bool { abs(t.width) > abs(t.height) * 1.5 }
    private static func passes(_ v: DragGesture.Value) -> Bool {
        abs(v.translation.width) > 60 || (abs(v.translation.width) > 18 && abs(v.predictedEndTranslation.width) > 160)
    }

    private var soundSwipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { v in
                guard Self.isSideways(v.translation) else { return }
                draggingSound = true
                let onward = v.translation.width * Self.reading
                let atEdge = (onward > 0 && sound == sounds.last) || (onward < 0 && sound == sounds.first)
                noteOffset = v.translation.width * (atEdge ? 0.25 : 0.9)
            }
            .onEnded { v in
                if Self.isSideways(v.translation), Self.passes(v) { stepSound(v.translation.width * Self.reading > 0 ? 1 : -1) }
                withAnimation(.spring(response: 0.38, dampingFraction: 0.85)) { noteOffset = 0 }
                DispatchQueue.main.async { draggingSound = false }
            }
    }

    private var prayerSwipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { v in
                guard !draggingSound, Self.isSideways(v.translation), Self.passes(v),
                      let i = prayers.firstIndex(of: prayer) else { return }
                // D167 (owner, 2026-11-28): Fajr is the leftmost page in every device language, so a
                // swipe from right to left moves on (Fajr → Dhuhr → … → Isha).
                let next = i + (v.translation.width < 0 ? 1 : -1)
                guard prayers.indices.contains(next) else { return }
                goTo(prayers[next])
            }
    }

    /// D173: the page stays; what belongs to the prayer changes in place (rolling digits, the title,
    /// the name sliding in from the right when moving on (D167), the dot, the sky). Reduce Motion
    /// swaps it without movement.
    private func goTo(_ target: WaqarPrayer) {
        guard target != prayer, let from = prayers.firstIndex(of: prayer), let to = prayers.firstIndex(of: target) else { return }
        preview.stop()
        stepDirection = to > from ? 1 : -1
        guard !reduceMotion else { prayer = target; return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.82)) { prayer = target }
    }

    /// D173: the sky of the prayer on show, faded from one prayer to the next. Deep skies with the
    /// night background, soft ones with the light background, so the ink reads on both.
    private var prayerSky: some View {
        ZStack {
            ForEach(prayers, id: \.self) { item in
                LinearGradient(colors: WaqarSettingsSky.prayerSky(item, night: night), startPoint: .top, endPoint: .bottom)
                    .opacity(item == prayer ? 1 : 0)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: prayer)
    }

    private func stepSound(_ delta: Int) {
        // D242: a sound the panel took away is no longer in the list; a swipe then starts from the first.
        guard let i = sounds.firstIndex(where: { $0.id == sound.id }) else {
            if let first = sounds.first { choose(first) }
            return
        }
        guard sounds.indices.contains(i + delta) else { return }
        choose(sounds[i + delta])
    }

    private func choose(_ item: WaqarAdhanChoice) {
        guard item.id != session.adhanSoundID else { return }
        preview.stop()
        session.setAdhanSound(item)
    }

    // MARK: Times

    private func seconds(_ value: Double) -> String { String(format: "0:%02d", Int(value)) }

    private func nextPrayer() -> WaqarPrayer {
        guard let day = session.today else { return .dhuhr }
        return WaqarPrayer.allCases.first { (day.times[$0] ?? .distantPast) > Date() } ?? .fajr
    }

    private func clock(for prayer: WaqarPrayer) -> String {
        guard let time = session.today?.times[prayer] else { return "—:—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = session.currentTimeZone
        formatter.dateFormat = "h:mm"
        return formatter.string(from: time)
    }
}

/// Plays an adhan clip once inside the app (a bundled one, or a recording from the panel on the phone, D242),
/// so the user hears a choice before the next prayer. It never changes what a notification plays.
@MainActor
final class WaqarAdhanPreview: ObservableObject {
    @Published private(set) var playing: WaqarAdhanChoice?
    private var player: AVAudioPlayer?
    private var finish: Task<Void, Never>?

    /// Starts `sound`, or stops it when it is the one playing. The system sound has no clip.
    func toggle(_ sound: WaqarAdhanChoice) {
        let wasPlaying = playing == sound
        stop()
        guard !wasPlaying, let url = sound.playableURL, let next = try? AVAudioPlayer(contentsOf: url) else { return }
        player = next
        guard next.play() else { player = nil; return }
        playing = sound
        let seconds = next.duration
        finish = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64((seconds + 0.2) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    /// How far the playing clip is, 0…1, and its seconds so far (for the waveform).
    var fraction: Double {
        guard let player, player.duration > 0 else { return 0 }
        return min(1, player.currentTime / player.duration)
    }
    var elapsed: Double { player?.currentTime ?? 0 }

    func stop() {
        finish?.cancel()
        finish = nil
        player?.stop()
        player = nil
        playing = nil
    }
}
