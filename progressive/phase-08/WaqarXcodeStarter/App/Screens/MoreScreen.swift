import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// More tab, design «ج — اليوم الهجري» (D24, 2026-11-03): a Hijri-day card with the live week opens the
/// Umm al-Qura calendar; the real settings follow as one compact list; features not built yet stay
/// marked «قريبًا» (spec §22).
struct MoreScreen: View {
    @EnvironmentObject private var session: WaqarSession
    private typealias P = WaqarHorizonPalette

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("المزيد")
                        .font(.largeTitle.weight(.bold))
                        .padding(.horizontal, 4)
                        .accessibilityAddTraits(.isHeader)
                    hijriCard
                    settings
                    comingSoon
                    privacy
                    if let message = session.errorMessage {
                        Label(message, systemImage: "exclamationmark.triangle")
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .waqarHorizonCard(radius: 20)
                    }
                    Text("الإصدار \(appVersion)")
                        .font(.footnote).foregroundStyle(P.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                        .accessibilityIdentifier("more.version")
                }
                .foregroundStyle(P.ink)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(P.page.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0).background(P.page).accessibilityHidden(true)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: - Hijri day

    private var hijriCard: some View {
        let model = WaqarHijriCalendar(timeZone: session.currentTimeZone)
        let now = Date.now
        let today = model.day(now)
        let next = model.upcomingOccasions(from: now, count: 1).first
        let white = model.daysToNextWhiteDays(from: now)
        let letters = model.weekdayLetters
        return NavigationLink { WaqarHijriCalendarView() } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(model.weekdayName(now)) · \(model.gregorianText(now))")
                        .font(.footnote)
                        .foregroundStyle(P.onAccent.opacity(0.8))
                    Spacer(minLength: 8)
                    Label("التقويم", systemImage: "calendar")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(P.onAccent.opacity(0.14), in: Capsule())
                }
                Text("\(WaqarArabic.digits(today.day)) \(model.monthName(today)) \(WaqarArabic.digits(today.year)) هـ")
                    .font(.title.weight(.bold))
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    ForEach(model.week(of: now)) { day in
                        let isToday = day == today
                        VStack(spacing: 2) {
                            Text(letters[weekdayIndex(day, in: model, count: letters.count)])
                                .font(.caption2)
                                .opacity(isToday ? 1 : 0.7)
                            Text(WaqarArabic.digits(day.day))
                                .font(.subheadline.weight(.bold))
                        }
                        .foregroundStyle(isToday ? P.accent : P.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(isToday ? P.onAccent : P.onAccent.opacity(0.08),
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    if let next {
                        Label("أقرب مناسبة: \(next.day.occasion ?? "") · \(WaqarHijriCalendar.distance(next.daysAway))",
                              systemImage: "sparkles")
                    }
                    if let white {
                        Label(white == 0 ? "اليوم من الأيام البيض" : "الأيام البيض \(WaqarHijriCalendar.distance(white))",
                              systemImage: "moon")
                    }
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(P.onAccent.opacity(0.92))
            }
            .foregroundStyle(P.onAccent)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(
                LinearGradient(colors: [P.accent, Color(hex: 0x173B32)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: Color(hex: 0x142A20).opacity(0.16), radius: 18, y: 8)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("التقويم الهجري، \(model.fullText(today))")
        .accessibilityHint("يفتح التقويم والمناسبات")
        .accessibilityIdentifier("more.hijriCalendar")
    }

    private func weekdayIndex(_ day: WaqarHijriCalendar.Day, in model: WaqarHijriCalendar, count: Int) -> Int {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = model.calendar.timeZone
        return min(max(gregorian.component(.weekday, from: day.date) - 1, 0), count - 1)
    }

    // MARK: - Settings

    private var settings: some View {
        VStack(spacing: 0) {
            NavigationLink { PrayerSettingsView() } label: {
                row("الصلاة والموقع", detail: session.city ?? "لم يُحدّد الموقع بعد",
                    symbol: "location.fill", tint: P.accent)
            }
            .accessibilityIdentifier("more.prayerSettings")
            divider
            NavigationLink { NotificationSettingsView() } label: {
                row("الإشعارات", detail: notificationStatus, symbol: "bell.badge.fill", tint: Color(hex: 0xB5873F))
            }
            .accessibilityIdentifier("more.notifications")
            divider
            NavigationLink { SourcesView() } label: {
                row("المصادر والتراخيص", detail: "القرآن، الأذكار، المدن والخطوط",
                    symbol: "doc.text.magnifyingglass", tint: Color(hex: 0x4F6F8F))
            }
            .accessibilityIdentifier("more.sources")
        }
        .buttonStyle(.plain)
        .waqarHorizonCard(radius: 22)
    }

    private var comingSoon: some View {
        VStack(spacing: 0) {
            row("رمضان", detail: "الإمساك والإفطار وخطة الختمة", symbol: "moon.stars.fill",
                tint: Color(hex: 0x8A9A94), soon: true)
                .accessibilityElement(children: .combine)
            divider
            row("المساجد القريبة", detail: "بحث حقيقي بالموقع أو المدينة", symbol: "building.columns.fill",
                tint: Color(hex: 0x8A9A94), soon: true)
                .accessibilityElement(children: .combine)
        }
        .waqarHorizonCard(radius: 22)
    }

    private var privacy: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.title3)
                .foregroundStyle(P.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("بياناتك على جهازك فقط").font(.subheadline.weight(.semibold))
                Text("متابعة القرآن والختمة والصلاة تُحفظ على جهازك. لا حساب ولا إعلانات ولا تتبّع.")
                    .font(.footnote)
                    .foregroundStyle(P.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(P.soft, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var divider: some View { Divider().padding(.leading, 64) }

    private func row(_ title: String, detail: String, symbol: String, tint: Color, soon: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(tint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            if soon {
                Text("قريبًا")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(P.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(P.soft, in: Capsule())
            } else {
                Image(systemName: "chevron.left")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(P.muted)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private var notificationStatus: String {
        switch session.notificationAuthorization {
        case .notDetermined: return "لم يُطلب الإذن بعد"
        case .denied: return "متوقفة من إعدادات iOS"
        default: return "مسموح · المجدول الآن: \(WaqarArabic.digits(session.scheduledNoticeCount))"
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return WaqarArabic.digits("\(version) (\(build))")
    }
}
