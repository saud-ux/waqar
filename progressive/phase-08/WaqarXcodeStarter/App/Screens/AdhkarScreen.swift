import SwiftUI
import WaqarAdhkarCore
import WaqarLocalStateCore
import WaqarPresentationCore

/// Adhkar tab (approved reference 03: category chips above the content card).
/// Only entries that pass `AdhkarItem.mayPublish` (human text + repetition review, written rights,
/// release flag) are ever shown. Today none do, so every section stays "بانتظار الاعتماد".
struct AdhkarScreen: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @State private var selected: WaqarAdhkarSection = .morning
    private let catalog = WaqarContentCatalogs.adhkar()

    var body: some View {
        WaqarPage {
            WaqarHeaderBanner(title: "الأذكار والأدعية")
            chips
            let released = catalog?.releasedItems(in: selected, verifiedQuranCorpus: library.isAvailable) ?? []
            if released.isEmpty {
                gateCard
            } else {
                ForEach(released) { item in WaqarDhikrCard(item: item, section: selected) }
            }
            WaqarEmptyState(symbol: "checkmark.shield", title: "مراجعة حصن المسلم",
                            explanation: "فهرس الأذكار موجود في الحزمة، لكن لا تظهر النصوص أو أعداد التكرار حتى تُراجع ويُتحقق من ترخيص إعادة نشرها.")
        }
    }

    private var gateCard: some View {
        let pending = catalog?.candidates(in: selected).count ?? 0
        return WaqarSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Label(selected.titleArabic, systemImage: symbol(selected))
                        .font(.title3.weight(.bold))
                    Spacer(minLength: 8)
                    WaqarStatusBadge(text: "بانتظار الاعتماد")
                }
                Text("لا تظهر نصوص الأذكار ولا أعداد التكرار ولا العدّاد حتى تُراجع نصوصها ومصادرها ويُتحقق من ترخيص إعادة نشرها.")
                    .font(.subheadline).foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text("في هذا القسم \(WaqarArabic.digits(pending)) من المرشّحات قيد المراجعة؛ لم يُعتمد أيٌّ منها بعد.")
                    .font(.caption).foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(WaqarPalette.ink)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("adhkar.gate")
    }

    private func symbol(_ section: WaqarAdhkarSection) -> String {
        switch section {
        case .morning: return "sun.max.fill"
        case .evening: return "moon.stars.fill"
        case .afterPrayer: return "hands.sparkles.fill"
        case .sleepAndWaking: return "bed.double.fill"
        case .mosque: return "building.columns.fill"
        case .variousDuas: return "heart.text.square.fill"
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(WaqarAdhkarSection.allCases) { section in
                    let isSelected = section == selected
                    Button { selected = section } label: {
                        VStack(spacing: 6) {
                            Image(systemName: symbol(section)).font(.title3)
                                .accessibilityHidden(true)
                            Text(section.titleArabic).font(.caption.weight(isSelected ? .bold : .regular))
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(isSelected ? WaqarPalette.forest : WaqarPalette.ink)
                        .frame(minWidth: 92, minHeight: 72)
                        .padding(.horizontal, 6)
                        .background(isSelected ? WaqarPalette.sageSoft : WaqarPalette.cream,
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16)
                            .stroke(isSelected ? WaqarPalette.forest : WaqarPalette.sage.opacity(0.15),
                                    lineWidth: isSelected ? 1.5 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(section.titleArabic)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
    }
}

/// One APPROVED dhikr: authentic text, source, repetition count and a counter.
/// Morning and evening counters persist per local day (history kept by WaqarLocalStateCore);
/// other sections show the approved count without a stored counter.
struct WaqarDhikrCard: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    let item: AdhkarItem
    let section: WaqarAdhkarSection

    private var period: WaqarAdhkarPeriod? {
        switch section {
        case .morning: return .morning
        case .evening: return .evening
        default: return nil
        }
    }

    var body: some View {
        let count = period.map { session.adhkarCount(id: item.id, period: $0) } ?? 0
        let done = count >= item.repeatCount
        WaqarSurface {
            VStack(alignment: .leading, spacing: 12) {
                Text(item.titleAr).font(.headline)
                if let text = item.bodyAr {
                    Text(text).font(.title3).lineSpacing(8)
                } else if let ref = item.quranRef {
                    ForEach(ref.fromAyah...ref.toAyah, id: \.self) { ayah in
                        if let verse = library.verse(WaqarVerseKey(surah: ref.surah, ayah: ayah)) {
                            Text(verse.uthmaniText)
                                .font(.custom(WaqarQuranLibrary.fontName, size: 24, relativeTo: .title3))
                        }
                    }
                }
                Text("المصدر: \(item.source.work) — \(item.source.author)")
                    .font(.caption).foregroundStyle(WaqarPalette.muted)
                HStack {
                    Text("التكرار: \(WaqarArabic.digits(item.repeatCount))")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if let period {
                        Button {
                            Task { await session.incrementAdhkar(id: item.id, period: period, target: item.repeatCount) }
                        } label: {
                            Label(done ? "اكتمل" : "\(WaqarArabic.digits(count)) / \(WaqarArabic.digits(item.repeatCount))",
                                  systemImage: done ? "checkmark.circle.fill" : "plus.circle")
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.bordered)
                        .tint(WaqarPalette.forest)
                        .disabled(done)
                        .accessibilityLabel("عدّاد \(item.titleAr)")
                        .accessibilityValue("\(WaqarArabic.digits(count)) من \(WaqarArabic.digits(item.repeatCount))")
                    }
                }
            }
            .foregroundStyle(WaqarPalette.ink)
        }
    }
}
