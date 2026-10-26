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
            WaqarSectionTitle(title: "الموقع")
            WaqarSurface {
                VStack(alignment: .leading, spacing: 14) {
                    Label("إعدادات الموقع", systemImage: "location")
                        .font(.headline)
                    Text("لا يطلب وقار صلاحية الموقع إلا بعد اختيارك. استخدم دائمًا لتحديثات السفر حيث يسمح iOS، أو أثناء الاستخدام لتحديث المدينة عند فتح التطبيق.")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    ViewThatFits {
                        HStack { locationButtons }
                        VStack(alignment: .leading) { locationButtons }
                    }
                    .buttonStyle(.bordered)
                    .tint(WaqarPalette.forest)
                }
                .foregroundStyle(WaqarPalette.ink)
            }
            WaqarSectionTitle(title: "الإشعارات")
            WaqarSurface {
                VStack(alignment: .leading, spacing: 12) {
                    Button("طلب إذن الإشعارات") {
                        Task { await session.requestNotificationPermission() }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(WaqarPalette.forest)
                    ForEach(WaqarNoticeKind.allCases, id: \.rawValue) { kind in
                        Toggle(label(for: kind), isOn: Binding(get: {
                            session.enabledNoticeKinds.contains(kind)
                        }, set: { _ in session.toggleNotice(kind) }))
                        .font(.subheadline)
                        .tint(WaqarPalette.forest)
                    }
                    Text("الإقامة تحتاج وقتًا يدويًا، والإفطار يتطلب تحديد يوم صيام مؤكد. لن تُجدولا تلقائيًا دون ذلك.")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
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

    @ViewBuilder private var locationButtons: some View {
        Button("أثناء الاستخدام") { session.chooseLocation(allowAlways: false) }
        Button("دائمًا") { session.chooseLocation(allowAlways: true) }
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

    private func label(for kind: WaqarNoticeKind) -> String {
        switch kind {
        case .adhan: return "الأذان"
        case .beforePrayer: return "قبل الصلاة"
        case .iqama: return "الإقامة"
        case .afterPrayer: return "أذكار بعد الصلاة"
        case .morningAdhkar: return "أذكار الصباح"
        case .eveningAdhkar: return "أذكار المساء"
        case .dailyQuran: return "الورد اليومي"
        case .lastThird: return "الثلث الأخير"
        case .friday: return "يوم الجمعة"
        case .iftar: return "الإفطار"
        }
    }
}
