import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// Prayer tab (approved reference 04). Times appear only when computed for a real location
/// (full location, timetable comparison, iqama and notifications are Phase 06).
/// The tracker records only "performed" (أُدّيت) per prayer and local day — no other labels.
struct PrayerScreen: View {
    @EnvironmentObject private var session: WaqarSession

    var body: some View {
        WaqarPage {
            WaqarHeaderBanner(title: "الصلاة")
            locationCard
            WaqarNextPrayerCard(next: session.upcoming, timeZone: session.currentTimeZone)
            WaqarSectionTitle(title: "مواقيت اليوم")
            VStack(spacing: 8) {
                ForEach(session.dayTimeEntries()) { entry in row(entry) }
            }
            Text("أُدّيت اليوم: \(WaqarArabic.digits(session.performedTodayCount)) من ٥")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WaqarPalette.ink)
                .accessibilityIdentifier("prayer.performedSummary")
            WaqarEmptyState(symbol: "location.north.circle", title: "القبلة",
                            explanation: "واجهة البوصلة الحية واتجاه القبلة ستُربطان بحساسات الجهاز في مرحلة لاحقة؛ لا نعرض اتجاهًا غير محسوب.")
        }
    }

    private var locationCard: some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 10) {
                Label(session.city ?? "لم تُحدّد المدينة", systemImage: "location.fill")
                    .font(.title3.weight(.bold))
                Label(WaqarDates.hijriToday(timeZone: session.currentTimeZone), systemImage: "calendar")
                    .font(.footnote).foregroundStyle(WaqarPalette.muted)
                Text("مواقيت أم القرى — تحتاج مقارنة نهائية بالجداول المنشورة")
                    .font(.caption).foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if session.today == nil {
                    Text("فعّل الموقع لعرض المواقيت الفعلية. اختيار المدينة يدويًا سيُضاف في مرحلة لاحقة.")
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    ViewThatFits {
                        HStack { locationButtons }
                        VStack(alignment: .leading) { locationButtons }
                    }
                    .buttonStyle(.bordered)
                    .tint(WaqarPalette.forest)
                }
            }
            .foregroundStyle(WaqarPalette.ink)
        }
    }

    @ViewBuilder private var locationButtons: some View {
        Button("أثناء الاستخدام") { session.chooseLocation(allowAlways: false) }
        Button("دائمًا") { session.chooseLocation(allowAlways: true) }
    }

    private func row(_ entry: WaqarDayTimeEntry) -> some View {
        WaqarSurface(padding: 12) {
            HStack(spacing: 12) {
                Image(systemName: entry.symbol)
                    .font(.title3)
                    .foregroundStyle(entry.isNext ? WaqarPalette.forest : WaqarPalette.sage)
                    .frame(width: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.name).font(.headline.weight(entry.isNext ? .bold : .semibold))
                    if let time = entry.time {
                        Text(WaqarDates.time(time, timeZone: session.currentTimeZone))
                            .font(.subheadline.monospacedDigit())
                    } else {
                        Text("غير متاح حتى تحديد الموقع")
                            .font(.caption).foregroundStyle(WaqarPalette.muted)
                    }
                    if entry.isNext {
                        WaqarStatusBadge(text: "القادمة")
                    }
                }
                Spacer(minLength: 8)
                if let prayer = entry.prayer {
                    performedButton(prayer: prayer, performed: entry.isPerformed)
                }
            }
            .foregroundStyle(WaqarPalette.ink)
        }
        .overlay(RoundedRectangle(cornerRadius: 20)
            .stroke(entry.isNext ? WaqarPalette.forest.opacity(0.55) : .clear, lineWidth: 1.5))
    }

    private func performedButton(prayer: WaqarPrayer, performed: Bool) -> some View {
        Button {
            Task { await session.setPrayerPerformed(!performed, prayer: prayer) }
        } label: {
            Label("أُدّيت", systemImage: performed ? "checkmark.circle.fill" : "circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(performed ? WaqarPalette.forest : WaqarPalette.muted)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        // A plain String (not an interpolated LocalizedStringKey) so no bidi-isolation marks are added.
        .accessibilityLabel("أُدّيت صلاة " + prayer.arabicName)
        .accessibilityValue(performed ? "مسجّلة" : "غير مسجّلة")
        .accessibilityAddTraits(performed ? .isSelected : [])
        .accessibilityHint(performed ? "اضغط لإلغاء التسجيل" : "اضغط لتسجيل أداء الصلاة")
    }
}
