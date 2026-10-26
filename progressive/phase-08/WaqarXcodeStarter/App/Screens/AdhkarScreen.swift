import SwiftUI

struct AdhkarScreen: View {
    private let categories: [(String, String)] = [
        ("أذكار الصباح", "sunrise.fill"),
        ("أذكار المساء", "moon.stars.fill"),
        ("أذكار بعد الصلاة", "hands.sparkles.fill"),
        ("أذكار النوم والاستيقاظ", "bed.double.fill"),
        ("أذكار المسجد", "building.columns.fill"),
        ("أدعية متنوعة", "heart.text.square.fill")
    ]

    var body: some View {
        WaqarPage {
            WaqarSectionTitle(title: "الأذكار والأدعية")
            WaqarEmptyState(symbol: "checkmark.shield", title: "مراجعة حصن المسلم",
                            explanation: "فهرس الأذكار موجود في الحزمة، لكن لا تظهر النصوص أو أعداد التكرار حتى تُراجع ويُتحقق من ترخيص إعادة نشرها.")
            ForEach(categories.indices, id: \.self) { index in
                WaqarSurface {
                    HStack {
                        Image(systemName: categories[index].1)
                            .foregroundStyle(WaqarPalette.forest)
                            .frame(width: 38, height: 38)
                            .background(WaqarPalette.sageSoft, in: RoundedRectangle(cornerRadius: 10))
                        Text(categories[index].0).font(.headline).foregroundStyle(WaqarPalette.ink)
                        Spacer()
                        Text("بانتظار الاعتماد")
                            .font(.caption2).foregroundStyle(WaqarPalette.muted)
                    }
                }
            }
        }
    }
}
