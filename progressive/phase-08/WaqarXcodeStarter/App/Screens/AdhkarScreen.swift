import SwiftUI

/// Adhkar tab (approved reference 03: category chips above the content card).
/// Texts, repetition counts and counters stay hidden until the Hisn al-Muslim review and
/// rights clearance are complete (Phase 05). The daily counter + history model already exists
/// in WaqarLocalStateCore and is tested; it is not shown without approved content.
struct AdhkarScreen: View {
    private struct Category: Identifiable {
        let id: String
        let title: String
        let symbol: String
    }

    private let categories: [Category] = [
        .init(id: "morning", title: "أذكار الصباح", symbol: "sun.max.fill"),
        .init(id: "evening", title: "أذكار المساء", symbol: "moon.stars.fill"),
        .init(id: "afterPrayer", title: "أذكار بعد الصلاة", symbol: "hands.sparkles.fill"),
        .init(id: "sleep", title: "أذكار النوم والاستيقاظ", symbol: "bed.double.fill"),
        .init(id: "mosque", title: "أذكار المسجد", symbol: "building.columns.fill"),
        .init(id: "duas", title: "أدعية متنوعة", symbol: "heart.text.square.fill"),
    ]

    @State private var selectedID = "morning"

    var body: some View {
        WaqarPage {
            WaqarHeaderBanner(title: "الأذكار والأدعية")
            chips
            if let selected = categories.first(where: { $0.id == selectedID }) {
                WaqarSurface {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Label(selected.title, systemImage: selected.symbol)
                                .font(.title3.weight(.bold))
                            Spacer(minLength: 8)
                            WaqarStatusBadge(text: "بانتظار الاعتماد")
                        }
                        Text("لا تظهر نصوص الأذكار ولا أعداد التكرار ولا العدّاد حتى تُراجع نصوصها ومصادرها ويُتحقق من ترخيص إعادة نشرها.")
                            .font(.subheadline).foregroundStyle(WaqarPalette.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(WaqarPalette.ink)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("adhkar.gate")
            }
            WaqarEmptyState(symbol: "checkmark.shield", title: "مراجعة حصن المسلم",
                            explanation: "فهرس الأذكار موجود في الحزمة، لكن لا تظهر النصوص أو أعداد التكرار حتى تُراجع ويُتحقق من ترخيص إعادة نشرها.")
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(categories) { category in
                    let isSelected = category.id == selectedID
                    Button { selectedID = category.id } label: {
                        VStack(spacing: 6) {
                            Image(systemName: category.symbol).font(.title3)
                                .accessibilityHidden(true)
                            Text(category.title).font(.caption.weight(isSelected ? .bold : .regular))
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
                    .accessibilityLabel(category.title)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
    }
}
