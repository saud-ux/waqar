import SwiftUI
import WaqarPrayerCore

struct MoreScreen: View {
    @EnvironmentObject private var session: WaqarSession

    var body: some View {
        WaqarPage {
            WaqarSectionTitle(title: "المزيد")
            WaqarSurface {
                VStack(alignment: .leading, spacing: 14) {
                    Label("إعدادات الموقع", systemImage: "location")
                        .font(.headline)
                    Text("لا يطلب وقار صلاحية الموقع إلا بعد اختيارك. استخدم دائمًا لتحديثات السفر حيث يسمح iOS، أو أثناء الاستخدام لتحديث المدينة عند فتح التطبيق.")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                    HStack {
                        Button("أثناء الاستخدام") { session.chooseLocation(allowAlways: false) }
                        Button("دائمًا") { session.chooseLocation(allowAlways: true) }
                    }
                    .buttonStyle(.bordered)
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
                    }
                    Text("الإقامة تحتاج وقتًا يدويًا، والإفطار يتطلب تحديد يوم صيام مؤكد. لن تُجدولا تلقائيًا دون ذلك.")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                }
            }
            WaqarEmptyState(symbol: "checkmark.seal", title: "خصوصية البيانات",
                            explanation: "تُخزّن متابعة القرآن والختمة والصلاة محليًا. مشاركة بيانات الـWidgets تتطلب تفعيل App Group في Xcode.")
            if let message = session.errorMessage {
                WaqarEmptyState(symbol: "exclamationmark.triangle", title: "تنبيه", explanation: message)
            }
        }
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
