import SwiftUI
import WaqarPresentationCore
import WaqarPrayerCore

/// Approved Home order (references/02_HOME_LAYOUT): skyline header with city, date and settings →
/// next prayer → day strip → four shortcuts → continue reading → adhkar + khatma → verse of the day.
struct HomeScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var tab: WaqarTab

    var body: some View {
        WaqarPage {
            VStack(spacing: 0) {
                skylineHeader
                WaqarNextPrayerCard(next: session.upcoming, timeZone: session.currentTimeZone,
                                    emptyMessage: WaqarPrayerEmptyMessage.text(for: session))
                    .padding(.horizontal, 8)
                    .padding(.top, -56)
            }
            WaqarDayTimesStrip(entries: session.dayTimeEntries(), timeZone: session.currentTimeZone)
            quickActions
            readingCard
            progressCards
            WaqarEmptyState(symbol: "sun.horizon", title: "آية اليوم",
                            explanation: "ستظهر آية موثّقة بعد استيراد المصحف الرسمي والتحقق من النص.")
        }
    }

    /// The skyline is a background, so the header grows with Dynamic Type instead of letting the
    /// city and date overflow (seen at accessibility sizes in a CI screenshot). The bottom padding
    /// leaves room for the next-prayer card that overlaps the header.
    private var skylineHeader: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Label(session.city ?? "حدّد موقعك", systemImage: "location.fill")
                    .font(.headline)
                    .accessibilityIdentifier("home.city")
                Label(WaqarDates.hijriToday(timeZone: session.currentTimeZone), systemImage: "calendar")
                    .font(.footnote)
            }
            Spacer(minLength: 8)
            Button { tab = .more } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.22), in: Circle())
            }
            .accessibilityLabel("الإعدادات والمزيد")
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.28), radius: 5)
        // The header still follows Dynamic Type but stops growing at accessibility1, so at the
        // largest sizes it no longer pushes the next-prayer card off screen (P04 screenshot 07).
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(16)
        .padding(.bottom, 72)
        .frame(maxWidth: .infinity, minHeight: 196, alignment: .topLeading)
        .background { WaqarSkyline() }
        .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
    }

    private var quickActions: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10),
                            count: typeSize.isAccessibilitySize ? 2 : 4)
        return LazyVGrid(columns: columns, spacing: 10) {
            quickAction("القرآن", symbol: "book.fill", target: .quran)
            quickAction("الأذكار", symbol: "hands.sparkles.fill", target: .adhkar)
            quickAction("مواقيت الصلاة", symbol: "clock.fill", target: .prayer)
            NavigationLink { QiblaScreen() } label: {
                quickActionLabel("القبلة", symbol: "location.north.circle.fill")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.qibla")
        }
    }

    private func quickAction(_ title: String, symbol: String, target: WaqarTab) -> some View {
        Button { tab = target } label: { quickActionLabel(title, symbol: symbol) }
            .buttonStyle(.plain)
    }

    private func quickActionLabel(_ title: String, symbol: String) -> some View {
        VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(WaqarPalette.forest)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WaqarPalette.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
            .padding(.vertical, 6)
            .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(WaqarPalette.sage.opacity(0.12)))
    }

    private var readingCard: some View {
        Button { tab = .quran } label: {
            WaqarSurface {
                HStack(spacing: 14) {
                    Image(systemName: "book.pages.fill")
                        .font(.title2)
                        .foregroundStyle(WaqarPalette.forest)
                        .frame(width: 54, height: 54)
                        .background(WaqarPalette.sageSoft, in: RoundedRectangle(cornerRadius: 14))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("متابعة القراءة").font(.caption.weight(.semibold)).foregroundStyle(WaqarPalette.muted)
                        if let position = session.readingPosition {
                            Text("الصفحة \(WaqarArabic.digits(position.pageNumber))").font(.headline)
                            Text("\(library.surahTitle(position.surahNumber)) · الآية \(WaqarArabic.digits(position.ayahNumber))")
                                .font(.caption)
                            ProgressView(value: Double(position.pageNumber), total: 604)
                                .tint(WaqarPalette.forest)
                                .accessibilityHidden(true)
                        } else {
                            Text("لم تبدأ القراءة بعد").font(.headline)
                            Text(library.isAvailable ? "ابدأ القراءة من سورة الفاتحة." : "تُتاح القراءة بعد استيراد المصحف الرسمي.")
                                .font(.caption).foregroundStyle(WaqarPalette.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.left")
                        .foregroundStyle(WaqarPalette.muted)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(WaqarPalette.ink)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("يفتح القرآن")
    }

    @ViewBuilder private var progressCards: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 10) { adhkarCard; khatmaCard }
        } else {
            HStack(alignment: .top, spacing: 10) { adhkarCard; khatmaCard }
        }
    }

    private var adhkarCard: some View {
        Button { tab = .adhkar } label: {
            WaqarSurface {
                VStack(alignment: .leading, spacing: 9) {
                    Label("أذكار الصباح", systemImage: "sun.max.fill")
                        .font(.subheadline.weight(.bold))
                    Text("تُتاح بعد مراجعة النصوص والمصادر")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    WaqarStatusBadge(text: "بانتظار الاعتماد")
                }
                .foregroundStyle(WaqarPalette.ink)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("يفتح الأذكار")
        .accessibilityIdentifier("home.adhkarCard")
    }

    private var khatmaCard: some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 9) {
                Label("ختمة القرآن", systemImage: "checkmark.seal")
                    .font(.subheadline.weight(.bold))
                HStack(spacing: 10) {
                    WaqarProgressRing(fraction: session.khatmaFraction) {
                        Text(WaqarArabic.progressPercent(session.khatmaFraction))
                            .font(.caption2.weight(.bold))
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.6)
                            .padding(4)
                    }
                    .frame(width: 52, height: 52)
                    Text("\(WaqarArabic.digits(session.confirmedPages)) من ٦٠٤ صفحات مؤكدة")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(WaqarPalette.ink)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(WaqarArabic.progressPercent(session.khatmaFraction))
    }
}
