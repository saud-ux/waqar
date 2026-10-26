import SwiftUI
import WaqarPrayerCore

struct PrayerScreen: View {
    @EnvironmentObject private var session: WaqarSession

    var body: some View {
        WaqarPage {
            WaqarSectionTitle(title: "الصلاة")
            WaqarSurface {
                VStack(alignment: .leading, spacing: 11) {
                    Text(session.city ?? "لم تُحدّد المدينة").font(.title3.weight(.bold))
                    Text("مواقيت أم القرى — تحتاج مقارنة نهائية بالجداول المنشورة")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                    if session.today == nil {
                        Text("فعّل الموقع لعرض المواقيت الفعلية، أو اختر المدينة يدويًا بعد إضافة قائمة المدن.")
                            .font(.subheadline).foregroundStyle(WaqarPalette.ink)
                        HStack {
                            Button("أثناء الاستخدام") { session.chooseLocation(allowAlways: false) }
                            Button("دائمًا") { session.chooseLocation(allowAlways: true) }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .foregroundStyle(WaqarPalette.ink)
            }
            WaqarSectionTitle(title: "مواقيت اليوم")
            ForEach(WaqarPrayer.allCases, id: \.rawValue) { prayer in
                WaqarSurface {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(prayer.arabicName).font(.headline)
                            if let time = session.today?.times[prayer] {
                                Text(time, format: .dateTime.hour().minute())
                                    .font(.subheadline.monospacedDigit())
                            } else {
                                Text("غير متاح حتى تحديد الموقع")
                                    .font(.caption).foregroundStyle(WaqarPalette.muted)
                            }
                        }
                        Spacer()
                        Toggle("أُدّيت", isOn: Binding(get: {
                            session.prayerPerformed(prayer)
                        }, set: { yes in
                            Task { await session.setPrayerPerformed(yes, prayer: prayer) }
                        }))
                        .labelsHidden()
                        Text("أُدّيت").font(.caption)
                    }
                    .foregroundStyle(WaqarPalette.ink)
                }
            }
            WaqarEmptyState(symbol: "location.north.circle", title: "القبلة",
                            explanation: "واجهة البوصلة الحية واتجاه القبلة ستُربطان بحساسات الجهاز في اختبار Xcode.")
        }
    }
}
