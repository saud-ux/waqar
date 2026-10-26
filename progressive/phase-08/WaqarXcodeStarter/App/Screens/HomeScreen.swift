import SwiftUI
import WaqarPresentationCore
import WaqarPrayerCore

struct HomeScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @Binding var tab: WaqarTab

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        WaqarPage {
            skylineHeader
            upcomingCard
            todayStrip
            quickActions
            readingCard
            HStack(spacing: 10) {
                adhkarCard
                khatmaCard
            }
            WaqarEmptyState(symbol: "sun.horizon", title: "آية اليوم",
                            explanation: "ستظهر آية موثّقة بعد استيراد المصحف الرسمي والتحقق من النص.")
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var skylineHeader: some View {
        ZStack(alignment: .topLeading) {
            WaqarSkyline()
                .frame(height: 170)
                .clipShape(RoundedRectangle(cornerRadius: 23))
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("وقار").font(.title2.weight(.heavy))
                    Spacer()
                    Image(systemName: "location.fill")
                    Text(session.city ?? "حدّد موقعك")
                        .font(.subheadline.weight(.semibold))
                }
                Text("طمأنينة في يومك")
                    .font(.footnote)
            }
            .foregroundStyle(.white)
            .padding(18)
            .shadow(color: .black.opacity(0.25), radius: 6)
        }
        .accessibilityElement(children: .combine)
    }

    private var upcomingCard: some View {
        WaqarSurface {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "bell")
                    .font(.title2)
                    .frame(width: 49, height: 49)
                    .background(WaqarPalette.sageSoft, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text("الصلاة القادمة")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WaqarPalette.muted)
                    if let next = session.upcomingPrayer {
                        Text(next.name).font(.title2.weight(.bold))
                        Text(next.time, style: .timer)
                            .font(.title3.monospacedDigit().weight(.semibold))
                            .accessibilityLabel("الوقت المتبقي للصلاة")
                    } else {
                        Text("لم تُحدّد المواقيت بعد")
                            .font(.headline)
                        Text("فعّل الموقع لتحديث المواقيت")
                            .font(.footnote)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.left")
                    .foregroundStyle(WaqarPalette.muted)
            }
            .foregroundStyle(WaqarPalette.ink)
            .contentShape(Rectangle())
            .onTapGesture { tab = .prayer }
        }
    }

    private var todayStrip: some View {
        WaqarSurface(padding: 10) {
            HStack(spacing: 4) {
                ForEach(WaqarPrayer.allCases, id: \.rawValue) { prayer in
                    VStack(spacing: 5) {
                        Image(systemName: "sun.max.fill")
                            .font(.caption)
                            .foregroundStyle(WaqarPalette.sage)
                        Text(prayer.arabicName)
                            .font(.system(size: 11, weight: .semibold))
                        if let time = session.today?.times[prayer] {
                            Text(time, format: .dateTime.hour().minute())
                                .font(.system(size: 10, weight: .medium))
                                .monospacedDigit()
                        } else {
                            Text("—").font(.caption)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .foregroundStyle(WaqarPalette.ink)
        }
    }

    private var quickActions: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            quickAction("القرآن", symbol: "book.closed.fill", tab: .quran)
            quickAction("الأذكار", symbol: "hands.sparkles.fill", tab: .adhkar)
            quickAction("الصلاة", symbol: "building.columns.fill", tab: .prayer)
            quickAction("القبلة", symbol: "location.north.circle.fill", tab: .more)
        }
    }

    private func quickAction(_ title: String, symbol: String, tab target: WaqarTab) -> some View {
        Button { tab = target } label: {
            VStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(WaqarPalette.forest)
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(WaqarPalette.ink)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 73)
            .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var readingCard: some View {
        WaqarSurface {
            HStack(spacing: 12) {
                Image(systemName: "book.pages.fill")
                    .font(.title2)
                    .frame(width: 54, height: 54)
                    .background(WaqarPalette.sageSoft, in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 5) {
                    Text("متابعة القراءة").font(.caption).foregroundStyle(WaqarPalette.muted)
                    if let page = session.lastReadPage {
                        Text("الصفحة \(page)").font(.headline)
                    } else {
                        Text("لم تبدأ القراءة بعد").font(.subheadline.weight(.semibold))
                    }
                    Text("القرآن الرسمي قيد الاستيراد")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                }
                Spacer()
                Button { tab = .quran } label: {
                    Image(systemName: "chevron.left")
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .foregroundStyle(WaqarPalette.ink)
        }
    }

    private var adhkarCard: some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 9) {
                Label("أذكار الصباح", systemImage: "sun.max")
                    .font(.subheadline.weight(.bold))
                Text("تُتاح بعد مراجعة النصوص والمصادر")
                    .font(.caption).foregroundStyle(WaqarPalette.muted)
                Button("الأذكار") { tab = .adhkar }
                    .font(.caption.weight(.bold))
            }
            .foregroundStyle(WaqarPalette.ink)
        }
    }

    private var khatmaCard: some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 9) {
                Label("ختمة القرآن", systemImage: "checkmark.seal")
                    .font(.subheadline.weight(.bold))
                ProgressView(value: Double(session.confirmedPages), total: 604)
                    .tint(WaqarPalette.forest)
                Text("\(session.confirmedPages) من 604 صفحة مؤكدة")
                    .font(.caption).foregroundStyle(WaqarPalette.muted)
            }
            .foregroundStyle(WaqarPalette.ink)
        }
    }
}
