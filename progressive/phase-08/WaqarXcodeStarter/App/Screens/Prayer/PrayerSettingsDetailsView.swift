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

/// Location as «طريقتان» (D55, option «أ» of docs/design-proposals/2026-11-15-prayer-location-times/):
/// one question, a switch between a fixed city and the automatic location, and one card per way.
/// Explicit user actions only: do not request an iOS permission on page load or on the switch.
struct PrayerLocationSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.openURL) private var openURL

    private enum Way { case city, automatic }
    /// The card on show. Nil follows the saved mode; the switch only changes what is shown.
    @State private var way: Way?

    private var isAutomatic: Bool { session.locationMode == .automatic }
    private var shownWay: Way { way ?? (isAutomatic ? .automatic : .city) }
    private var permissionRefused: Bool {
        session.locationAuthorization == .denied || session.locationAuthorization == .restricted
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("من أين يأخذ وقار مواقيتك؟")
                    .font(.subheadline)
                    .foregroundStyle(WaqarPalette.muted)
                    .padding(.horizontal, 4)

                waySwitch

                Group {
                    if shownWay == .city { cityCard } else { automaticCard }
                }
                .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: .black.opacity(0.08), radius: 10, y: 5)

                Label("لا يطلب وقار صلاحية الموقع من نفسه. المدينة المختارة تبقى حتى تعود إلى التحديد التلقائي.",
                      systemImage: "lock")
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("الموقع")
        .navigationBarTitleDisplayMode(.large)
    }

    // MARK: - Switch

    private var waySwitch: some View {
        HStack(spacing: 4) {
            wayButton(.city, title: "مدينة أختارها", note: "تبقى ثابتة", id: "settings.way.city")
            wayButton(.automatic, title: "موقعي تلقائيًا", note: "بإذن iOS", id: "settings.way.automatic")
        }
        .padding(4)
        .background(WaqarPalette.sand.opacity(0.35), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
    }

    private func wayButton(_ target: Way, title: String, note: String, id: String) -> some View {
        let selected = shownWay == target
        return Button {
            withAnimation(.easeOut(duration: 0.2)) { way = target }
        } label: {
            VStack(spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(note).font(.caption2)
            }
            .foregroundStyle(selected ? WaqarPalette.forest : WaqarPalette.muted)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(selected ? WaqarPalette.cream : Color.clear,
                        in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .shadow(color: .black.opacity(selected ? 0.10 : 0), radius: 3, y: 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - A fixed city

    private var cityCard: some View {
        let chosen = !isAutomatic && session.city != nil
        return VStack(spacing: 0) {
            PrayerLocationField(symbol: "mappin")
            VStack(spacing: 10) {
                VStack(spacing: 2) {
                    Text(chosen ? "مدينتك الآن" : "لم تختر مدينة ثابتة")
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                    Text(chosen ? (session.city ?? "") : "مدينة أختارها")
                        .font(.title.bold())
                        .foregroundStyle(WaqarPalette.ink)
                        .multilineTextAlignment(.center)
                }
                .accessibilityElement(children: .combine)
                if chosen {
                    Label("مدينة مختارة، لا تتغير عند السفر", systemImage: "checkmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WaqarPalette.forest)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4)
                        .background(WaqarPalette.sageSoft, in: Capsule())
                } else {
                    Text("اختر مدينة لتبقى محفوظة حتى أثناء السفر. البحث يعمل بدون إنترنت.")
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                NavigationLink {
                    CityPickerView()
                } label: {
                    Text(chosen ? "تغيير المدينة" : "اختيار مدينة")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(LinearGradient(colors: [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.chooseCity")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .padding(.top, 4)
        }
    }

    // MARK: - The automatic location

    private var automaticCard: some View {
        VStack(spacing: 0) {
            PrayerLocationField(symbol: "location.fill")
            VStack(spacing: 10) {
                VStack(spacing: 2) {
                    Text(isAutomatic ? automaticDescription : "غير مستخدم الآن. اختر طريقة لتحديد موقعك.")
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(isAutomatic ? (session.city ?? "موقعي تلقائيًا") : "موقعي تلقائيًا")
                        .font(.title.bold())
                        .foregroundStyle(WaqarPalette.ink)
                        .multilineTextAlignment(.center)
                }
                .accessibilityElement(children: .combine)

                VStack(spacing: 0) {
                    automaticRow(title: "أثناء استخدام التطبيق",
                                 detail: "باختيارك فقط، بدقة المدينة",
                                 selected: isAutomatic && session.locationAuthorization == .whenInUse,
                                 id: "settings.locationWhenInUse") {
                        session.chooseLocation(allowAlways: false)
                    }
                    Divider()
                    automaticRow(title: "دائمًا، للتحديث عند السفر",
                                 detail: "وفق أذونات iOS؛ لا يضمن تحديثًا فوريًا",
                                 selected: isAutomatic && session.locationAuthorization == .always,
                                 id: "settings.locationAlways") {
                        session.chooseLocation(allowAlways: true)
                    }
                }
                .background(WaqarPalette.ivory, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                if permissionRefused {
                    Button {
                        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                        openURL(url)
                    } label: {
                        PrayerSettingsRouteRow(title: "فتح إعدادات الموقع في iOS",
                                               detail: "لا يمكن إعادة طلب إذن مرفوض من داخل التطبيق",
                                               symbol: "gearshape")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.openSystemSettings")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .padding(.top, 4)
        }
    }

    private func automaticRow(title: String, detail: String, selected: Bool, id: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(WaqarPalette.sand, lineWidth: 2).opacity(selected ? 0 : 1)
                    if selected {
                        Circle().fill(WaqarPalette.forest)
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 21, height: 21)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WaqarPalette.ink)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var automaticDescription: String {
        switch session.placeStatus {
        case .notSet: return "اسمح بتحديد موقعك لعرض المواقيت."
        case .locating: return "جاري تحديد المدينة…"
        case .lastKnown: return "يُستخدم آخر موقع موثوق محفوظ."
        case .unavailable(let message): return message
        case .resolved: return "يُحدَّد من موقعك، بدقة المدينة"
        }
    }
}

/// The top of a location card: decorative contour rings (not a map) behind a round glyph.
private struct PrayerLocationField: View {
    let symbol: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [WaqarPalette.sageSoft, WaqarPalette.cream], startPoint: .top, endPoint: .bottom)
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                for step in 1...6 {
                    let width = CGFloat(step) * size.width * 0.16
                    let height = CGFloat(step) * size.height * 0.30
                    let ring = Path(ellipseIn: CGRect(x: center.x - width / 2, y: center.y - height / 2,
                                                      width: width, height: height))
                    context.stroke(ring, with: .color(WaqarPalette.forest.opacity(0.20)), lineWidth: 1.2)
                }
            }
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(LinearGradient(colors: [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
                .shadow(color: Color(hex: 0x1F4A35).opacity(0.35), radius: 6, y: 4)
        }
        .frame(height: 96)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Prayer times as names and times only (D56, owner 2026-11-15): the five prayers and sunrise.
/// The prayer whose time it is now is a little larger and filled with its own colour.
/// Between the name and the time each prayer shows its regular sunnah (D57): one dot per rak'ah
/// in a «قبلها» column and a «بعدها» column on either side of the obligatory prayer's mark.
/// Tapping another prayer outlines it and writes its counts; tapping it again closes it.
/// The calculation method and the Asr rule moved to «إعدادات متقدمة».
struct PrayerTimesSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    /// A prayer the user tapped to read its sunnah counts; the current prayer always shows its own.
    @State private var selected: WaqarPrayer?

    private enum Entry: Hashable { case prayer(WaqarPrayer), sunrise }
    private static let order: [Entry] = [.prayer(.fajr), .sunrise, .prayer(.dhuhr), .prayer(.asr),
                                         .prayer(.maghrib), .prayer(.isha)]

    // One grid for the header and every row, so «قبلها» and «بعدها» stay in their columns.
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
                        columnHeader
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

    /// «السنّة قبلها · الفرض · السنّة بعدها» over the three middle columns.
    private var columnHeader: some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: Self.nameWidth, height: 1)
            HStack(spacing: 0) {
                Text("قبلها").frame(width: Self.sideWidth, alignment: .trailing)
                Text("الفرض").frame(width: Self.markWidth)
                Text("بعدها").frame(width: Self.sideWidth, alignment: .leading)
            }
            .frame(maxWidth: .infinity)
            Color.clear.frame(width: Self.timeWidth, height: 1)
        }
        .font(.system(size: 12, weight: .bold))
        .foregroundStyle(WaqarPalette.ink)
        .padding(.horizontal, 16)
        .accessibilityHidden(true)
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

                    Text("يُستخدم هذا التقدير فقط عندما لا يمكن حساب الشفق بصورة معتادة.")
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

/// «صوت الأذان», design «٣ مطوّر» of the 2026-11-19 canvas (owner, D73): a Lock Screen, each sound
/// shown as the adhan notification it would arrive with. Tap a notification to choose it, ▶ to hear
/// it (the waveform follows the clip), and «جرّب الإشعار الآن» drops the notification in with the
/// chosen sound. Night blue or day cream from the ☀︎/☾ button; the clock is in Rubik.
struct PrayerSoundInfoView: View {
    @EnvironmentObject private var session: WaqarSession
    @StateObject private var preview = WaqarAdhanPreview()
    @AppStorage("waqar.adhanSound.night") private var night = true
    @State private var prayer: WaqarPrayer = .dhuhr
    @State private var showBanner = false
    @State private var bannerTask: Task<Void, Never>?

    private static let bars: [CGFloat] = [8, 14, 22, 12, 18, 26, 16, 10, 20, 24, 14, 9, 18, 22, 12, 20, 26, 15, 10, 19, 23, 13, 8, 16, 21, 11, 17, 9]
    private var ink: Color { night ? .white : Color(hex: 0x16302A) }
    private var gold: Color { night ? Color(hex: 0xD9B56E) : Color(hex: 0xB5873F) }
    private var sky: LinearGradient {
        night
            ? LinearGradient(colors: [Color(hex: 0x3A4F7A), Color(hex: 0x24345A), Color(hex: 0x1D2A45)], startPoint: .top, endPoint: .bottom)
            : LinearGradient(colors: [Color(hex: 0xFFF7E6), Color(hex: 0xF1E6CC), Color(hex: 0xE6D7B4)], startPoint: .top, endPoint: .bottom)
    }
    private var title: String { "حان وقت صلاة " + prayer.arabicName }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                lockClock
                prayerChips
                ForEach(WaqarAdhanSound.allCases, id: \.self) { notificationCard($0) }
                Button(action: tryNow) {
                    Label("جرّب الإشعار الآن", systemImage: "bell")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Color(hex: 0xFFF9EC))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Color(hex: 0x1F4A32), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
                .accessibilityIdentifier("settings.adhanSound.try")
                NavigationLink {
                    NotificationSettingsView()
                } label: {
                    HStack {
                        Text("إعدادات التنبيهات").font(.subheadline.weight(.semibold))
                        Spacer()
                        Image(systemName: "chevron.left").font(.footnote.weight(.semibold)).opacity(0.6)
                    }
                    .foregroundStyle(ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(night ? Color.white.opacity(0.12) : Color.white.opacity(0.6),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.soundNotifications")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .foregroundStyle(ink)
        .background(sky.ignoresSafeArea())
        .overlay(alignment: .top) {
            if showBanner {
                banner
                    .padding(.horizontal, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.75), value: showBanner)
        .animation(.easeInOut(duration: 0.4), value: night)
        .navigationTitle("صوت الأذان")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { night.toggle() } label: {
                    Image(systemName: night ? "sun.max" : "moon")
                }
                .accessibilityLabel(night ? "خلفية فاتحة" : "خلفية داكنة")
                .accessibilityIdentifier("settings.adhanSound.theme")
            }
        }
        .onAppear { prayer = nextPrayer() }
        .onDisappear {
            preview.stop()
            bannerTask?.cancel()
        }
    }

    // MARK: Lock Screen

    private var lockClock: some View {
        VStack(spacing: 0) {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.subheadline)
                .opacity(0.8)
            Text(clock(for: prayer))
                .font(WaqarBrandFont.time(size: 70, relativeTo: .largeTitle, weight: .bold,
                                          fallback: .system(size: 70, weight: .semibold)))
                .monospacedDigit()
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityLabel("وقت " + prayer.arabicName)
        }
        .padding(.top, 8)
    }

    private var prayerChips: some View {
        HStack(spacing: 6) {
            ForEach(WaqarPrayer.allCases, id: \.self) { item in
                let on = item == prayer
                Button { prayer = item } label: {
                    Text(item.arabicName)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 11)
                        .frame(minHeight: 30)
                        .foregroundStyle(on ? (night ? Color(hex: 0x16302A) : Color(hex: 0xFFF9EC)) : ink)
                        .background(on ? (night ? Color(hex: 0xFFF9EC) : Color(hex: 0x16302A))
                                       : (night ? Color.white.opacity(0.14) : Color(hex: 0x16302A).opacity(0.08)),
                                    in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.bottom, 4)
    }

    // MARK: Notifications

    private func notificationCard(_ sound: WaqarAdhanSound) -> some View {
        let chosen = session.adhanSound == sound
        let playing = preview.playing == sound
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                appIcon
                VStack(alignment: .leading, spacing: 1) {
                    HStack {
                        Text("وقار")
                        Spacer()
                        Text("الآن")
                    }
                    .font(.caption2)
                    .opacity(0.6)
                    Text(title).font(.subheadline.weight(.bold))
                    Text(sound.resourceName == nil ? "صوت تنبيه النظام · بدون أذان" : sound.arabicName + " · " + sound.arabicDetail)
                        .font(.caption)
                        .opacity(0.75)
                        .lineLimit(1)
                }
                if sound.resourceName != nil {
                    Button { preview.toggle(sound) } label: {
                        Image(systemName: playing ? "pause.fill" : "play.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(playing || chosen ? Color(hex: 0xFFF9EC) : Color(hex: 0x1F4A32))
                            .frame(width: 36, height: 36)
                            .background(playing || chosen ? Color(hex: 0x1F4A32) : Color(hex: 0xE3EEE6), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(playing ? "إيقاف" : "استماع إلى " + sound.arabicName)
                    .accessibilityIdentifier("settings.adhanSound.play.\(sound.rawValue)")
                }
            }
            if sound.resourceName != nil && (chosen || playing) {
                waveform(playing: playing)
            }
            if chosen {
                Text("✓ هذا اللي يوصلك")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color(hex: 0x8A6A2E))
            }
        }
        .foregroundStyle(Color(hex: 0x16302A))
        .padding(12)
        .background(Color.white.opacity(chosen ? 0.96 : 0.72), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(gold, lineWidth: chosen ? 3 : 0))
        .shadow(color: .black.opacity(chosen ? 0.18 : 0.06), radius: chosen ? 12 : 4, y: chosen ? 6 : 2)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture { session.setAdhanSound(sound) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(sound.arabicName)
        .accessibilityValue(chosen ? "المختار" : "")
        .accessibilityAddTraits(chosen ? [.isSelected, .isButton] : .isButton)
        .accessibilityIdentifier("settings.adhanSound.\(sound.rawValue)")
        .animation(.easeInOut(duration: 0.25), value: chosen)
    }

    /// The bars fill gold as the preview plays; idle, they show the clip's shape.
    private func waveform(playing: Bool) -> some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !playing)) { _ in
            let fraction = playing ? preview.fraction : 0
            HStack(spacing: 10) {
                HStack(alignment: .center, spacing: 0) {
                    ForEach(Array(Self.bars.enumerated()), id: \.offset) { index, height in
                        let on = playing && Double(index) / Double(Self.bars.count) <= fraction
                        Capsule()
                            .fill(on ? Color(hex: 0xB5873F) : Color(hex: 0x16302A).opacity(0.16))
                            .frame(width: 3, height: height)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 28)
                Text(WaqarArabic.digits(String(format: "0:%02d", Int(preview.elapsed))))
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .frame(minWidth: 32)
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
        }
    }

    private var appIcon: some View {
        Image(systemName: "building.columns")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color(hex: 0xFFF9EC))
            .frame(width: 34, height: 34)
            .background(LinearGradient(colors: [Color(hex: 0x2B5A3C), Color(hex: 0x183F29)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .accessibilityHidden(true)
    }

    /// How the notification arrives: it drops in from the top with the chosen sound (in the app).
    private var banner: some View {
        HStack(spacing: 10) {
            appIcon
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text("وقار")
                    Spacer()
                    Text("الآن")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                Text(title).font(.subheadline.weight(.bold))
                Text(session.adhanSound.resourceName == nil ? "صوت تنبيه النظام" : "🔊 " + session.adhanSound.arabicName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(Color(hex: 0x111111))
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.adhanSound.banner")
    }

    private func tryNow() {
        bannerTask?.cancel()
        preview.stop()
        showBanner = true
        if session.adhanSound.resourceName != nil { preview.toggle(session.adhanSound) }
        bannerTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 4_500_000_000)
            guard !Task.isCancelled else { return }
            showBanner = false
        }
    }

    // MARK: Times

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
