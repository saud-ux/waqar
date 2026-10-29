import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// More tab: real settings that exist today, then the approved feature index (spec §22:
/// Hijri calendar, Ramadan, nearby mosques) clearly marked as not yet available.
struct MoreScreen: View {
    @EnvironmentObject private var session: WaqarSession

    var body: some View {
        WaqarPage {
            WaqarHeaderBanner(title: "المزيد")
            WaqarSectionTitle(title: "الصلاة والموقع")
            NavigationLink { PrayerSettingsView() } label: {
                WaqarSurface {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("إعدادات الصلاة والموقع", systemImage: "location").font(.headline)
                            Text(session.city ?? "لم يُحدّد الموقع بعد")
                                .font(.caption).foregroundStyle(WaqarPalette.muted)
                            Text("المدينة، طريقة الحساب، العصر، ومواعيد الإقامة.")
                                .font(.caption).foregroundStyle(WaqarPalette.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.left").foregroundStyle(WaqarPalette.muted).accessibilityHidden(true)
                    }
                    .foregroundStyle(WaqarPalette.ink)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("more.prayerSettings")
            WaqarSectionTitle(title: "الإشعارات")
            WaqarSurface {
                VStack(alignment: .leading, spacing: 12) {
                    WaqarNotificationPermissionRow()
                    NavigationLink { NotificationSettingsView() } label: {
                        HStack {
                            Label("أنواع التذكير وتوقيتها", systemImage: "bell.badge").font(.subheadline.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.left").foregroundStyle(WaqarPalette.muted).accessibilityHidden(true)
                        }
                        .foregroundStyle(WaqarPalette.ink)
                    }
                    .accessibilityIdentifier("more.notifications")
                }
            }
            WaqarSectionTitle(title: "ميزات وقار")
            featureCard(title: "التقويم الهجري", symbol: "calendar",
                        detail: "اليوم: \(WaqarDates.hijriToday(timeZone: session.currentTimeZone)) — وفق تقويم أم القرى. التقويم الكامل والمناسبات قريبًا.")
            featureCard(title: "رمضان", symbol: "moon.stars",
                        detail: "الإمساك والإفطار وخطة الختمة تُبنى على مواقيت مدينتك بعد اكتمال حساب الصلاة.")
            featureCard(title: "المساجد القريبة", symbol: "building.columns",
                        detail: "بحث حقيقي بالموقع أو المدينة؛ لن تُعرض أسماء أو مواقيت إقامة غير حقيقية.")
            NavigationLink {
                SourcesView()
            } label: {
                WaqarSurface {
                    HStack {
                        Label("المصادر والتراخيص", systemImage: "doc.text.magnifyingglass").font(.headline)
                        Spacer()
                        Image(systemName: "chevron.left").foregroundStyle(WaqarPalette.muted).accessibilityHidden(true)
                    }
                    .foregroundStyle(WaqarPalette.ink)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("more.sources")
            WaqarEmptyState(symbol: "checkmark.seal", title: "خصوصية البيانات",
                            explanation: "تُخزّن متابعة القرآن والختمة والصلاة على جهازك فقط. لا حساب ولا إعلانات ولا تتبّع.")
            if let message = session.errorMessage {
                WaqarEmptyState(symbol: "exclamationmark.triangle", title: "تنبيه", explanation: message)
            }
            Text("الإصدار \(appVersion)")
                .font(.footnote).foregroundStyle(WaqarPalette.muted)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("more.version")
        }
    }

    private func featureCard(title: String, symbol: String, detail: String) -> some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Label(title, systemImage: symbol).font(.headline)
                    Spacer(minLength: 8)
                    WaqarStatusBadge(text: "قريبًا")
                }
                Text(detail)
                    .font(.subheadline).foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(WaqarPalette.ink)
        }
        .accessibilityElement(children: .combine)
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return WaqarArabic.digits("\(version) (\(build))")
    }
}
