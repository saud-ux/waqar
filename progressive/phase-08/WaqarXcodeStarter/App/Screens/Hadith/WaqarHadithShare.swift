import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

/// A hadith's story card (D289), 9:16; every size follows its width, so the preview and the 1080×1920 picture look the same.
/// Nothing is ever cut: long words get smaller, and an explanation with no room is not offered.
struct WaqarHadithCard: View {
    let hadith: WaqarDailyHadith.Hadith
    let withExplanation: Bool
    let brand: WaqarShareBrand
    let width: CGFloat

    private static let photo: UIImage? = Bundle.main.path(forResource: "zad_page", ofType: "webp").flatMap(UIImage.init(contentsOfFile:))
    private static let cream = Color(hex: 0xFFF9EC)

    /// The longest texts a card shows whole and readable.
    static func offersExplanation(_ hadith: WaqarDailyHadith.Hadith) -> Bool {
        hadith.quote.unicodeScalars.count + hadith.explanation.unicodeScalars.count <= 900
    }

    private func w(_ percent: CGFloat) -> CGFloat { percent * width / 100 }
    private var length: Int { hadith.quote.unicodeScalars.count + (withExplanation ? hadith.explanation.unicodeScalars.count : 0) }
    private var size: CGFloat {
        switch length {
        case ...110: return 7.4
        case ...190: return 6.6
        case ...330: return 5.6
        case ...600: return 4.8
        default: return 4.1
        }
    }

    var body: some View {
        VStack(spacing: w(2.4)) {
            if !hadith.intro.isEmpty {
                Text(verbatim: hadith.intro.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(WaqarShareFont.amiri.font(size: w(size * 0.62)))
                    .opacity(0.85)
            }
            Text(verbatim: hadith.quote + hadith.after.trimmingCharacters(in: .whitespacesAndNewlines))
                .font(WaqarShareFont.amiri.font(size: w(size)))
                .lineSpacing(w(size * 0.3))
                .layoutPriority(2)
            Text(verbatim: hadith.attribution + " · " + hadith.grade)
                .font(.system(size: w(3), weight: .semibold))
                .foregroundStyle(Color(hex: 0xEFD9A6))
            if withExplanation {
                Rectangle().fill(Self.cream.opacity(0.4)).frame(width: w(14), height: max(w(0.25), 0.5)).padding(.vertical, w(1.2))
                Text(verbatim: hadith.explanation)
                    .font(.system(size: w(max(2.9, size * 0.64)), weight: .medium))
                    .lineSpacing(w(1.2))
                    .layoutPriority(1)
            }
            Text(verbatim: "المصدر: HadeethEnc.com").font(.system(size: w(2.5), weight: .medium)).opacity(0.75).padding(.top, w(1))
        }
        .minimumScaleFactor(0.4)
        .multilineTextAlignment(.center)
        .shadow(color: .black.opacity(0.5), radius: w(1.2), y: w(0.3))
        .padding(.horizontal, w(9))
        .padding(.top, w(20))
        .padding(.bottom, w(brand.isEmpty ? 20 : 32))
        .frame(width: width, height: width * 16 / 9)
        .background {
            ZStack {
                Color(hex: 0x151614)
                if let photo = Self.photo { Image(uiImage: photo).resizable().scaledToFill() }
                LinearGradient(colors: [Color(hex: 0x0D1216).opacity(length > 330 ? 0.7 : 0.5), Color(hex: 0x0D1216).opacity(length > 330 ? 0.75 : 0.45)],
                               startPoint: .top, endPoint: .bottom)
            }
        }
        .overlay(alignment: .bottom) { if !brand.isEmpty { mark.padding(.bottom, w(14)) } }
        .foregroundStyle(Self.cream)
        .clipped()
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// The logo over the name, as on the app's other cards (D120).
    private var mark: some View {
        VStack(spacing: w(1.2)) {
            if brand.logo {
                Image("WaqarAppIconSmall")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: w(7.5), height: w(7.5))
                    .clipShape(RoundedRectangle(cornerRadius: w(1.7), style: .continuous))
            }
            if brand.name { Text(verbatim: "وقار").font(.system(size: w(3.4), weight: .semibold)).opacity(0.9) }
        }
        .accessibilityHidden(true)
    }

    @MainActor func storyImage() -> UIImage? {
        let renderer = ImageRenderer(content: WaqarHadithCard(hadith: hadith, withExplanation: withExplanation, brand: brand, width: 360))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }
}

/// The card, «الحديث» or «الحديث والشرح», the logo and the name, then share or save.
struct WaqarHadithShareScreen: View {
    let hadith: WaqarDailyHadith.Hadith
    @AppStorage("waqar.hadith.cardExplanation") private var explanation = false
    @AppStorage(WaqarShareBrand.logoKey) private var brandLogo = false
    @AppStorage(WaqarShareBrand.nameKey) private var brandName = false
    @State private var sheetImage: WaqarSheetImage?
    @State private var notice: String?

    private typealias P = WaqarHorizonPalette

    private func card(_ width: CGFloat) -> WaqarHadithCard {
        WaqarHadithCard(hadith: hadith, withExplanation: explanation && WaqarHadithCard.offersExplanation(hadith),
                        brand: WaqarShareBrand(logo: brandLogo, name: brandName), width: width)
    }

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                card(max(40, min(geo.size.width * 0.76, geo.size.height * 9 / 16)))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("hadith.card")
            }
            .padding(.vertical, 6)
            VStack(spacing: 10) {
                if WaqarHadithCard.offersExplanation(hadith) {
                    Picker(tr("نص البطاقة"), selection: $explanation) {
                        Text(tr("الحديث")).tag(false)
                        Text(tr("الحديث والشرح")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("hadith.card.text")
                }
                HStack(spacing: 18) {
                    Toggle(tr("شعار وقار"), isOn: $brandLogo)
                    Toggle(tr("اسم وقار"), isOn: $brandName)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(P.ink)
                .tint(P.accent)
                HStack(spacing: 10) {
                    Button { if let image = card(360).storyImage() { sheetImage = WaqarSheetImage(image: image) } } label: {
                        Label(tr("مشاركة"), systemImage: "square.and.arrow.up")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(P.onAccent)
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(P.accent, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .accessibilityIdentifier("hadith.share.sheet")
                    Button(action: save) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 21, weight: .semibold))
                            .foregroundStyle(P.ink)
                            .frame(width: 54, height: 54)
                            .background(P.card, in: Circle())
                            .contentShape(Circle())
                    }
                    .accessibilityLabel(tr("حفظ الصورة"))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(P.page.ignoresSafeArea())
        .navigationTitle(tr("بطاقات للمشاركة"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: $sheetImage) { WaqarActivitySheet(image: $0.image).ignoresSafeArea() }
        .overlay(alignment: .bottom) {
            if let notice {
                Text(notice)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(P.onAccent)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(P.accent, in: Capsule())
                    .padding(.bottom, 96)
                    .transition(.opacity)
            }
        }
    }

    private func save() {
        guard let image = card(360).storyImage() else { return }
        Task {
            let message: String
            switch await WaqarPhotoSaver.save(image) {
            case .saved: message = tr("حُفظت في الصور")
            case .denied: message = tr("اسمح بإضافة الصور من الإعدادات")
            case .failed: message = tr("لم تُحفظ، حاول مرة أخرى")
            }
            withAnimation { notice = message }
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { if notice == message { notice = nil } }
        }
    }
}
