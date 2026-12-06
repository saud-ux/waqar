import AVFoundation
import SwiftUI
import UIKit
import WaqarPrayerCore
import WaqarPresentationCore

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
                .background(WaqarPalette.sageSoft, in: RoundedRectangle(cornerRadius: 12))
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
            Image(systemName: "chevron.left")
                .font(.caption.weight(.bold))
                .foregroundStyle(WaqarPalette.muted)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17)
            .stroke(WaqarPalette.sand.opacity(0.3), lineWidth: 0.8))
        .contentShape(RoundedRectangle(cornerRadius: 17))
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
                    in: RoundedRectangle(cornerRadius: 18))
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

/// «الموقع», design «١» of the 2026-11-19 canvas (owner, D74): night blue (☀︎/☾ for cream), the two
/// ways as one switch, a map of Saudi Arabia with the place as a gold dot (it moves when the city
/// changes; in the automatic way it pulses), the city's name and region, today's five times, and a
/// gold «غيّر المدينة». The automatic way keeps the iOS permission choice.
struct PrayerLocationSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.openURL) private var openURL
    @AppStorage(WaqarSettingsSky.nightKey) private var night = true

    private enum Way { case city, automatic }
    /// The way on show. Nil follows the saved mode; the switch only changes what is shown.
    @State private var way: Way?
    @State private var pulse = false

    private var isAutomatic: Bool { session.locationMode == .automatic }
    private var shownWay: Way { way ?? (isAutomatic ? .automatic : .city) }
    private var permissionRefused: Bool {
        session.locationAuthorization == .denied || session.locationAuthorization == .restricted
    }
    private var ink: Color { WaqarSettingsSky.ink(night: night) }
    private var gold: Color { WaqarSettingsSky.gold(night: night) }
    private var soft: Color { WaqarSettingsSky.soft(night: night) }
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
                    .frame(height: 230)
                    .accessibilityHidden(true)
                nameBlock
                if shownPlace != nil { timesStrip }
                if shownWay == .automatic { permissionBox } else { cityFooter }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 24)
        }
        .foregroundStyle(ink)
        .background(WaqarSettingsSky.gradient(night: night).ignoresSafeArea())
        .animation(.easeInOut(duration: 0.4), value: night)
        .navigationTitle("الموقع")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { night.toggle() } label: { Image(systemName: night ? "sun.max" : "moon") }
                    .accessibilityLabel(night ? "خلفية فاتحة" : "خلفية داكنة")
                    .accessibilityIdentifier("settings.location.theme")
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 2.4).repeatForever(autoreverses: false)) { pulse = true } }
    }

    // MARK: - Switch

    private var waySwitch: some View {
        HStack(spacing: 4) {
            wayButton(.automatic, title: "موقعي تلقائيًا", id: "settings.way.automatic")
            wayButton(.city, title: "مدينة أختارها", id: "settings.way.city")
        }
        .padding(4)
        .background(night ? Color.white.opacity(0.12) : Color(hex: 0x16302A).opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func wayButton(_ target: Way, title: String, id: String) -> some View {
        let selected = shownWay == target
        return Button {
            withAnimation(.easeOut(duration: 0.25)) { way = target }
        } label: {
            Text(title)
                .font(.subheadline.weight(selected ? .bold : .semibold))
                .foregroundStyle(selected ? Color(hex: 0x16302A) : ink.opacity(0.8))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected ? Color(hex: 0xFFF9EC) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 11, style: .continuous))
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
                .font(.caption)
                .opacity(0.7)
                .multilineTextAlignment(.center)
            Text(shownPlace.flatMap { _ in session.city } ?? (shownWay == .city ? "لم تختر مدينة" : "موقعي تلقائيًا"))
                .font(.system(size: 36, weight: .bold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            if let region, shownPlace != nil {
                Text(region).font(.subheadline).opacity(0.7)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.location.name")
    }

    private var caption: String {
        if shownWay == .city {
            return shownPlace == nil ? "اختر مدينة لتبقى مواقيتك لها حتى أثناء السفر" : "مواقيتك محسوبة لـ"
        }
        guard isAutomatic else { return "غير مستخدم الآن. اختر طريقة الإذن تحت." }
        switch session.placeStatus {
        case .notSet: return "اسمح بتحديد موقعك لعرض المواقيت"
        case .locating: return "جاري تحديد المدينة…"
        case .lastKnown: return "آخر موقع موثوق محفوظ"
        case .unavailable(let message): return message
        case .resolved: return "يُحدَّد من موقعك الآن"
        }
    }

    private var timesStrip: some View {
        HStack {
            ForEach(WaqarPrayer.allCases, id: \.self) { prayer in
                VStack(spacing: 2) {
                    Text(prayer.arabicName).font(.caption2).opacity(0.7)
                    Text(clock(session.today?.times[prayer]))
                        .font(WaqarBrandFont.time(size: 16, relativeTo: .subheadline, weight: .medium,
                                                  fallback: .system(size: 15, weight: .semibold).monospacedDigit()))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .background(soft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .environment(\.layoutDirection, .rightToLeft)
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

    private var cityFooter: some View {
        let chosen = !isAutomatic && session.city != nil
        return VStack(spacing: 10) {
            if chosen, let city = session.city {
                Label("لو سافرت، تبقى المواقيت لـ" + city, systemImage: "airplane")
                    .font(.caption)
                    .opacity(0.75)
                    .multilineTextAlignment(.center)
            }
            NavigationLink {
                CityPickerView()
            } label: {
                Text(chosen ? "غيّر المدينة" : "اختر مدينة")
                    .font(.body.weight(.bold))
                    .foregroundStyle(Color(hex: 0x1A1407))
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(gold, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.chooseCity")
        }
        .padding(.top, 6)
    }

    // MARK: - The automatic location

    private var permissionBox: some View {
        VStack(spacing: 10) {
            VStack(spacing: 0) {
                automaticRow(title: "أثناء استخدام التطبيق",
                             detail: "يتحدّث موقعك لما تفتح وقار",
                             selected: isAutomatic && session.locationAuthorization == .whenInUse,
                             id: "settings.locationWhenInUse") {
                    session.chooseLocation(allowAlways: false)
                }
                automaticRow(title: "دائمًا، للتحديث عند السفر",
                             detail: nil,
                             selected: isAutomatic && session.locationAuthorization == .always,
                             id: "settings.locationAlways") {
                    session.chooseLocation(allowAlways: true)
                }
            }
            .background(soft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            if permissionRefused {
                Button {
                    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                    openURL(url)
                } label: {
                    Label("فتح إعدادات الموقع في iOS", systemImage: "gearshape")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(soft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.openSystemSettings")
            }
        }
    }

    private func automaticRow(title: String, detail: String?, selected: Bool, id: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().strokeBorder(night ? Color.white.opacity(0.35) : WaqarPalette.sand, lineWidth: 2)
                        .opacity(selected ? 0 : 1)
                    if selected {
                        Circle().fill(gold)
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(Color(hex: 0x1A1407))
                    }
                }
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.bold))
                    if let detail { Text(detail).font(.caption).opacity(0.7) }
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A simplified outline of Saudi Arabia with the place as a gold dot, placed by its coordinates.
/// Decorative only (not a map service); the dot moves when the place changes.
private struct SaudiMap: View {
    let place: WaqarResolvedPlace?
    let automatic: Bool
    let night: Bool
    let pulse: Bool

    /// (longitude, latitude) points of the border, simplified.
    private static let outline: [(Double, Double)] = [
        (34.6, 28.1), (36.5, 29.4), (37.9, 30.0), (39.0, 32.0), (42.0, 31.1), (44.7, 29.2), (46.5, 29.1),
        (47.7, 28.5), (48.4, 28.5), (49.6, 27.0), (50.2, 26.2), (50.8, 24.7), (51.6, 24.2), (55.6, 22.7),
        (55.2, 20.0), (52.0, 19.0), (49.0, 18.6), (47.0, 17.0), (46.0, 17.3), (44.0, 17.4), (43.2, 17.0),
        (42.8, 16.4), (42.0, 18.5), (40.8, 19.8), (39.2, 21.5), (38.5, 23.7), (37.0, 25.0), (35.6, 27.3),
    ]
    /// Major cities, as faint reference dots.
    private static let landmarks: [(Double, Double)] = [
        (46.67, 24.71), (39.83, 21.42), (39.17, 21.54), (39.61, 24.47), (50.10, 26.43), (43.97, 26.33),
        (41.69, 27.52), (42.50, 18.22), (36.57, 28.38), (42.55, 16.89), (44.13, 17.49), (49.59, 25.38),
    ]

    private static func point(_ lon: Double, _ lat: Double, in size: CGSize) -> CGPoint {
        // Keep the country's proportions and centre it in the frame.
        let scale = min((size.width - 24) / 22, (size.height - 20) / 16.5)
        let originX = (size.width - 22 * scale) / 2
        let originY = (size.height - 16.5 * scale) / 2
        return CGPoint(x: originX + (lon - 34) * scale, y: originY + (32.5 - lat) * scale)
    }

    var body: some View {
        GeometryReader { geo in
            let gold = WaqarSettingsSky.gold(night: night)
            ZStack {
                Path { path in
                    for (index, pt) in Self.outline.enumerated() {
                        let p = Self.point(pt.0, pt.1, in: geo.size)
                        if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                    path.closeSubpath()
                }
                .fill(night ? Color.white.opacity(0.07) : Color.white.opacity(0.55))
                .overlay(
                    Path { path in
                        for (index, pt) in Self.outline.enumerated() {
                            let p = Self.point(pt.0, pt.1, in: geo.size)
                            if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
                        }
                        path.closeSubpath()
                    }
                    .stroke(night ? Color.white.opacity(0.38) : Color(hex: 0x16302A).opacity(0.25), lineWidth: 1.5)
                )
                ForEach(Array(Self.landmarks.enumerated()), id: \.offset) { _, pt in
                    Circle()
                        .fill(night ? Color.white.opacity(0.35) : Color(hex: 0x16302A).opacity(0.25))
                        .frame(width: 5, height: 5)
                        .position(Self.point(pt.0, pt.1, in: geo.size))
                }
                if let place, (16...33).contains(place.latitude), (34...56).contains(place.longitude) {
                    let p = Self.point(place.longitude, place.latitude, in: geo.size)
                    ZStack {
                        Circle()
                            .fill(gold.opacity(0.35))
                            .frame(width: 30, height: 30)
                            .scaleEffect(pulse ? 2.8 : 0.4)
                            .opacity(pulse ? 0 : 0.8)
                        Circle()
                            .fill(gold)
                            .frame(width: automatic ? 28 : 16, height: automatic ? 28 : 16)
                            .overlay {
                                if automatic {
                                    Image(systemName: "location.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(Color(hex: 0x1A1407))
                                }
                            }
                            .overlay(Circle().strokeBorder(night ? Color(hex: 0xFFF9EC) : .white, lineWidth: 3))
                            .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                    }
                    .position(p)
                    .animation(.spring(response: 0.7, dampingFraction: 0.8), value: place.latitude)
                    .animation(.spring(response: 0.7, dampingFraction: 0.8), value: place.longitude)
                }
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
                                    row(name: prayer.arabicName, time: day.times[prayer], sunnah: Self.sunnah(prayer),
                                        colors: Self.colors(prayer), isCurrent: prayer == current,
                                        isSelected: prayer == selected && prayer != current)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("settings.time.\(prayer)")
                                .accessibilityHint("يعرض عدد السنن الرواتب لهذه الصلاة")
                            case .sunrise:
                                row(name: "الشروق", time: day.sunrise, sunnah: nil, colors: [],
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
                                    title: "المواقيت غير متاحة",
                                    explanation: WaqarPrayerEmptyMessage.text(for: session))
                    // The only ways in once «أُدّيت» and «إعدادات متقدمة» left «المزيد» (D69, D71).
                    if session.place == nil {
                        NavigationLink("حدّد موقعك أو مدينتك") { PrayerLocationSettingsView() }
                            .buttonStyle(.borderedProminent)
                            .tint(WaqarPalette.forest)
                            .accessibilityIdentifier("times.setLocation")
                    } else if case .needsUserChoice = session.methodResolution {
                        NavigationLink("اختر طريقة الحساب") { PrayerAdvancedSettingsView() }
                            .buttonStyle(.borderedProminent)
                            .tint(WaqarPalette.forest)
                            .accessibilityIdentifier("times.chooseMethod")
                    }
                }
                .padding(16)
            }
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("مواقيت الصلاة")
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
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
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
                                    Text("لا سنّة راتبة لها")
                                } else {
                                    HStack(spacing: 0) {
                                        Text(verbatim: sunnah.before > 0 ? "\(sunnah.before) قبلها" : "")
                                            .frame(width: Self.sideWidth, alignment: .trailing)
                                        Color.clear.frame(width: Self.markWidth, height: 1)
                                        Text(verbatim: sunnah.after > 0 ? "\(sunnah.after) بعدها" : "")
                                            .frame(width: Self.sideWidth, alignment: .leading)
                                    }
                                }
                            }
                            .font(.system(size: 10.5, weight: .semibold))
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
                        .font(.system(size: 12))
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
        .accessibilityValue(([time.map { WaqarDates.time($0, timeZone: session.currentTimeZone) } ?? "الوقت غير متاح"]
                             + (isCurrent ? ["وقتها الآن"] : [])
                             + Self.spoken(sunnah)).joined(separator: "، "))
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
        func rakahs(_ count: Int) -> String { count == 2 ? "ركعتان" : "\(count) ركعات" }
        var parts: [String] = []
        if sunnah.before > 0 { parts.append("السنّة قبلها " + rakahs(sunnah.before)) }
        if sunnah.after > 0 { parts.append("السنّة بعدها " + rakahs(sunnah.after)) }
        return parts.isEmpty ? ["لا سنّة راتبة لها"] : parts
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
    private static func period(_ date: Date, timeZone: TimeZone) -> String { format(date, timeZone: timeZone, "a") }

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
                    title: "إعدادات متقدمة",
                    bodyText: "اختر طريقة حساب المواقيت ووقت العصر، وخصّص الحساب في خطوط العرض العليا، وحدّد مواعيد الإقامة لمسجدك عند الحاجة.",
                    symbol: "slider.horizontal.3")

                Text("طريقة حساب المواقيت")
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)

                VStack(spacing: 0) {
                    Picker(selection: Binding(
                        get: { session.calculationSettings.method },
                        set: { session.setCalculationMethod($0) }
                    )) {
                        Text("تلقائي (أم القرى داخل المملكة)")
                            .tag(WaqarCalculationMethod?.none)
                        ForEach(WaqarCalculationMethod.allCases, id: \.self) { method in
                            Text(methodLabel(method)).tag(Optional(method))
                        }
                    } label: {
                        Label("طريقة الحساب", systemImage: "slider.horizontal.3")
                    }
                    .pickerStyle(.navigationLink)
                    .accessibilityIdentifier("settings.method")

                    Divider().padding(.vertical, 10)

                    Picker(selection: Binding(
                        get: { session.calculationSettings.asr },
                        set: { session.setAsrMethod($0) }
                    )) {
                        ForEach(WaqarAsrMethod.allCases, id: \.self) { method in
                            Text(method.arabicName).tag(method)
                        }
                    } label: {
                        Label("حساب وقت العصر", systemImage: "sun.max")
                    }
                    .pickerStyle(.navigationLink)
                    .accessibilityIdentifier("settings.asr")
                }
                .tint(WaqarPalette.forest)
                .foregroundStyle(WaqarPalette.ink)
                .padding(16)
                .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 20))

                Text(methodExplanation)
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)


                Text("حساب الفجر والعشاء")
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)

                VStack(alignment: .leading, spacing: 8) {
                    Picker(selection: Binding(
                        get: { session.calculationSettings.highLatitude },
                        set: { session.setHighLatitudeRule($0) }
                    )) {
                        ForEach(WaqarHighLatitudeRule.allCases, id: \.self) { rule in
                            Text(rule.arabicName).tag(rule)
                        }
                    } label: {
                        Label("خطوط العرض العليا", systemImage: "globe.europe.africa")
                    }
                    .pickerStyle(.navigationLink)
                    .tint(WaqarPalette.forest)
                    .accessibilityIdentifier("settings.highLatitude")

                    Text(usesMoonsightingCommittee
                         ? "طريقة لجنة رؤية الهلال لها تقديرها الخاص للفجر والعشاء حسب الفصل، فلا يغيّرها هذا الخيار."
                         : "يُستخدم هذا التقدير فقط عندما لا يمكن حساب الشفق بصورة معتادة.")
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WaqarPalette.cream,
                            in: RoundedRectangle(cornerRadius: 19))

                if session.highLatitudeApproximation {
                    PrayerSettingsInfoPanel(
                        title: "حساب تقريبي مستخدم اليوم",
                        bodyText: "الفجر أو العشاء مقدّر بسبب خط العرض الحالي؛ راجع الطريقة المستخدمة.")
                }
                if session.ramadanIshaRule {
                    PrayerSettingsInfoPanel(
                        title: "قاعدة العشاء في رمضان",
                        bodyText: "طبّقت طريقة الحساب المختارة قاعدتها الخاصة للعشاء في رمضان.")
                }

                Text("إقامة الصلاة")
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)
                NavigationLink {
                    IqamaSettingsView()
                } label: {
                    PrayerSettingsRouteRow(
                        title: "مواعيد الإقامة",
                        detail: "اضبط موعدًا مستقلًا لكل صلاة حسب مسجدك",
                        symbol: "building.columns")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.iqama")

                PrayerSettingsInfoPanel(
                    title: "تنبيه مهم",
                    bodyText: "لا يفترض وقار توقيت الإقامة لأي مسجد. تبقى جميع قواعد الإقامة غير مفعّلة حتى تضبطها بنفسك.",
                    symbol: "exclamationmark.circle")
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("إعدادات متقدمة")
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
            return method.arabicName + " — مقترحة لبلدك"
        }
        return method.arabicName
    }

    private var methodExplanation: String {
        switch session.methodResolution {
        case .resolved(let method, source: .saudiDefault):
            return "داخل المملكة تُستخدم " + method.arabicName + " تلقائيًا، ويمكنك تغييرها."
        case .resolved(let method, source: .userChoice):
            return "الطريقة المحفوظة: " + method.arabicName + "."
        case .resolved(let method, source: .moroccoDefault):
            return "داخل المغرب تُستخدم طريقة " + method.arabicName + " تلقائيًا، ويمكنك تغييرها."
        case .resolved(let method, source: .ukDefault):
            return "داخل المملكة المتحدة تُستخدم طريقة " + method.arabicName + " تلقائيًا، وهي الأقرب لجدول لندن الموحّد، ويمكنك تغييرها."
        case .resolved(let method, source: .kuwaitDefault):
            return "داخل الكويت تُستخدم طريقة " + method.arabicName + " تلقائيًا، وهي المطابقة لتقويم العجيري المعتمد، ويمكنك تغييرها."
        case .resolved(let method, source: .uaeDefault):
            return "داخل الإمارات تُستخدم طريقة " + method.arabicName + " تلقائيًا، وهي الأقرب لمواقيت الهيئة العامة للشؤون الإسلامية والأوقاف، ويمكنك تغييرها."
        case .needsUserChoice:
            return "خارج المملكة لا يفترض وقار طريقة حساب؛ اختر طريقة معتمدة لبلدك."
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
                    title: "الهدوء وقت الصلاة",
                    bodyText: "يمكنك استخدام وضع «التركيز» في الآيفون لتقليل الإشعارات غير الضرورية أثناء الصلاة.",
                    symbol: "moon.stars")

                WaqarSurface {
                    VStack(alignment: .leading, spacing: 13) {
                        Text("ضبط التركيز في iOS")
                            .font(.headline)
                            .foregroundStyle(WaqarPalette.ink)
                        Label("افتح الإعدادات في الآيفون، ثم «التركيز».", systemImage: "1.circle")
                        Label("أنشئ وضع تركيز مخصصًا للصلاة وحدد التطبيقات المسموح بها.", systemImage: "2.circle")
                        Label("اضبط تشغيله من داخل iOS حسب ما يناسبك.", systemImage: "3.circle")
                    }
                    .font(.subheadline)
                    .foregroundStyle(WaqarPalette.muted)
                }

                PrayerSettingsInfoPanel(
                    title: "لا يوجد تبديل وهمي",
                    bodyText: "وقار لا يستطيع تشغيل وضع التركيز على مستوى الآيفون تلقائيًا، ولا يفعّله أو يعطّله دون تدخل المستخدم. الإرشادات هنا فقط.",
                    symbol: "hand.raised")
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("وضع التركيز")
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
    private var sounds: [WaqarAdhanSound] { WaqarAdhanSound.allCases }
    private var prayers: [WaqarPrayer] { WaqarPrayer.allCases }
    private var sound: WaqarAdhanSound { session.adhanSound }
    private var title: String { "حان وقت صلاة " + prayer.arabicName }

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
        .navigationTitle("صوت الأذان")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { moreMenu } }
        .navigationDestination(isPresented: $showNotificationSettings) { NotificationSettingsView() }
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
                                          fallback: .system(size: 84, weight: .semibold)))
                .monospacedDigit()
                // D173: the digits roll to the next prayer's time, like the Lock Screen clock.
                .contentTransition(.numericText(countsDown: stepDirection < 0))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityLabel("وقت " + prayer.arabicName)
            notification
                .offset(x: noteOffset)
                .highPriorityGesture(soundSwipe)
                .padding(.top, 14)
            soundDots.padding(.top, 8)
            Text(sound.arabicName).font(.caption.weight(.semibold)).opacity(0.7)
            Text("اسحب الإشعار لتغيير الصوت · اضغطه لتجربته بالصوت")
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
                        Text("وقار").fontWeight(.bold)
                        Spacer()
                        Text("الآن")
                    }
                    .font(.caption)
                    .foregroundStyle(Color(hex: 0x6B6B6B))
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .contentTransition(.opacity)
                    if Self.bars[sound] != nil { waveform(playing: playing).padding(.top, 6) }
                }
            }
            .foregroundStyle(Color(hex: 0x111111))
            .padding(12)
            .background(Color.white.opacity(night ? 0.9 : 0.94), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(night ? 0.3 : 0.10), radius: 16, y: 8)
            .environment(\.colorScheme, .light)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title + "، " + sound.arabicName)
        .accessibilityHint("يعرض الإشعار بصوته. اسحب يمين أو يسار لتغيير الصوت")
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
            let bars = Self.bars[sound] ?? []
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
            ForEach(sounds, id: \.self) { item in
                let on = item == sound
                Button { choose(item) } label: {
                    Capsule()
                        .fill(on ? gold : ink.opacity(0.25))
                        .frame(width: on ? 18 : 7, height: 7)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.arabicName)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("settings.adhanSound.\(item.rawValue)")
            }
        }
        .animation(.easeInOut(duration: 0.2), value: sound)
    }

    private var pager: some View {
        VStack(spacing: 8) {
            // D173: the name slides in from the side the finger came from, the old one out the other.
            ZStack {
                Text(prayer.arabicName)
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
                    .accessibilityLabel(item.arabicName)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            // D167: Fajr's dot is at the left in every device language, then Dhuhr … Isha.
            .environment(\.layoutDirection, .leftToRight)
            Text("اسحب يمين ويسار لتغيير الصلاة").font(.caption).opacity(0.6).accessibilityHidden(true)
        }
    }

    // MARK: ▶  🔔

    private var controls: some View {
        HStack {
            Button {
                if sound.resourceName != nil { preview.toggle(sound) } else { tryNow() }
            } label: {
                TimelineView(.animation(minimumInterval: 0.1, paused: preview.playing == nil)) { _ in
                    Image(systemName: preview.playing == sound ? "pause.fill" : "play.fill")
                        .font(.system(size: 22, weight: .semibold))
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
            .accessibilityLabel(preview.playing == sound ? "إيقاف" : "استماع إلى " + sound.arabicName)
            .accessibilityIdentifier("settings.adhanSound.play")
            Spacer()
            Button(action: tryNow) {
                Image(systemName: "bell")
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 62, height: 62)
                    .background(soft, in: Circle())
                    .overlay(Circle().strokeBorder(ink.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("جرّب الإشعار الآن")
            .accessibilityIdentifier("settings.adhanSound.try")
        }
        .padding(.horizontal, 12)
    }

    private var moreMenu: some View {
        Menu {
            Button { night.toggle() } label: {
                Label(night ? "خلفية فاتحة" : "خلفية داكنة", systemImage: night ? "sun.max" : "moon")
            }
            .accessibilityIdentifier("settings.adhanSound.theme")
            Button { showNotificationSettings = true } label: {
                Label("إعدادات التنبيهات", systemImage: "bell.badge")
            }
            .accessibilityIdentifier("settings.soundNotifications")
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel("خيارات صوت الأذان")
    }

    /// How the notification arrives: it drops in from the top with the chosen sound (in the app).
    private var banner: some View {
        HStack(spacing: 10) {
            WaqarAppIconImage(size: 38)
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text("وقار")
                    Spacer()
                    Text("الآن")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                Text(title).font(.subheadline.weight(.bold))
            }
        }
        .foregroundStyle(Color(hex: 0x111111))
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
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
        if sound.resourceName != nil { preview.toggle(sound) }
        bannerTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            showBanner = false
        }
    }

    // MARK: Swipes (sounds: RTL, the next sound sits to the left; prayers: D167, the next prayer sits to the right)

    private static func isSideways(_ t: CGSize) -> Bool { abs(t.width) > abs(t.height) * 1.5 }
    private static func passes(_ v: DragGesture.Value) -> Bool {
        abs(v.translation.width) > 60 || (abs(v.translation.width) > 18 && abs(v.predictedEndTranslation.width) > 160)
    }

    private var soundSwipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { v in
                guard Self.isSideways(v.translation) else { return }
                draggingSound = true
                let atEdge = (v.translation.width > 0 && sound == sounds.last) || (v.translation.width < 0 && sound == sounds.first)
                noteOffset = v.translation.width * (atEdge ? 0.25 : 0.9)
            }
            .onEnded { v in
                if Self.isSideways(v.translation), Self.passes(v) { stepSound(v.translation.width > 0 ? 1 : -1) }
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
        guard let i = sounds.firstIndex(of: sound), sounds.indices.contains(i + delta) else { return }
        choose(sounds[i + delta])
    }

    private func choose(_ item: WaqarAdhanSound) {
        guard item != sound else { return }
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

/// Plays a bundled adhan clip once inside the app, so the user hears a choice before the next
/// prayer. It never changes what a notification plays.
@MainActor
final class WaqarAdhanPreview: ObservableObject {
    @Published private(set) var playing: WaqarAdhanSound?
    private var player: AVAudioPlayer?
    private var finish: Task<Void, Never>?

    /// Starts `sound`, or stops it when it is the one playing. The system sound has no clip.
    func toggle(_ sound: WaqarAdhanSound) {
        let wasPlaying = playing == sound
        stop()
        guard !wasPlaying, let url = sound.bundledURL, let next = try? AVAudioPlayer(contentsOf: url) else { return }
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
