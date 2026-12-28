import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// The words of a name's card, ready to draw. A card is Arabic whatever the app's language is.
struct WaqarNameCardWords: Equatable {
    var ayah: String?
    var place: String?
    var tafsir: String?
    var source: String?

    var length: Int { (ayah?.count ?? 0) + (tafsir?.count ?? 0) }

    /// With a verse on the card, the short meaning is used only when it is about that verse.
    @MainActor
    init(name: WaqarNamesOfAllah.Name, verseIndex: Int, choice: WaqarNamesOfAllah.CardText, tafsirName: String, library: WaqarQuranLibrary) {
        guard let entry = name.verses.indices.contains(verseIndex) ? name.verses[verseIndex] : name.verses.first else {
            // A name from the Sunnah: its hadith, once the owner has added it (D267).
            if choice.hasTafsir { (tafsir, source) = (name.hadith, name.hadithSource) }
            return
        }
        func surahName(_ number: Int) -> String { WaqarSurahNames.plain(library.surah(number)?.nameArabic ?? "") }
        if choice.hasAyah, let words = library.verse(WaqarVerseKey(surah: entry.surah, ayah: entry.ayah)) {
            ayah = WaqarQuranLibrary.displayText(words.uthmaniText)
            place = "سورة \(surahName(entry.surah))، الآية \(entry.ayah)"
        }
        if choice.hasTafsir {
            let own = name.meaningSurah == entry.surah && name.meaningAyah == entry.ayah
            if let meaning = name.meaning, own || !choice.hasAyah {
                tafsir = meaning
                source = name.meaningSurah.map { "\(tafsirName)، \(surahName($0)) \(name.meaningAyah ?? 1)" } ?? name.meaningSource ?? tafsirName
            } else {
                tafsir = entry.tafsir
                source = "\(tafsirName)، \(surahName(entry.surah)) \(entry.ayah)"
            }
            if choice.hasAyah { source = tafsirName }
        }
    }
}

/// A name's story card (D266), 9:16; every size follows the card's width, so the preview and the shared 1080×1920
/// picture look the same. Nothing is ever cut: long words get smaller, over a darker photo.
struct WaqarNameCard: View {
    let name: WaqarNamesOfAllah.Name
    let words: WaqarNameCardWords
    let brand: WaqarShareBrand
    let photo: UIImage?
    let width: CGFloat

    private var height: CGFloat { width * 16 / 9 }
    private var length: Int { words.length }
    /// A share of the card's width.
    private func w(_ percent: CGFloat) -> CGFloat { percent * width / 100 }

    private func step(_ sizes: [(Int, CGFloat)], last: CGFloat) -> CGFloat { sizes.first { length <= $0.0 }?.1 ?? last }
    private var ayahSize: CGFloat { step([(60, 5.8), (120, 5.2), (260, 4.6), (420, 4.1), (700, 3.7)], last: 3.3) }
    private var tafsirSize: CGFloat { step([(80, 4.3), (250, 3.7), (420, 3.3), (700, 3)], last: 2.7) }
    private var nameSize: CGFloat { length == 0 ? 25 : length > 600 ? 16 : length > 250 ? 18 : 21 }

    var body: some View {
        ZStack(alignment: .top) {
            Color(hex: name.tintRGB)
            picture
            VStack(spacing: 0) {
                Text(name.name)
                    .font(WaqarNameFace.current.font(size: w(nameSize)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxHeight: .infinity)
                if let ayah = words.ayah {
                    Text(ayah)
                        .font(.custom(WaqarQuranLibrary.fontName, fixedSize: w(ayahSize)))
                        .lineSpacing(w(ayahSize) * 0.45)
                        .minimumScaleFactor(0.45)
                        .layoutPriority(2)
                    source(words.place)
                }
                if words.ayah != nil, words.tafsir != nil {
                    Rectangle().fill(Color(hex: 0xFFF9EC).opacity(0.4)).frame(width: w(14), height: max(w(0.25), 0.5))
                        .padding(.vertical, w(2.4))
                }
                if let tafsir = words.tafsir {
                    Text(tafsir)
                        .font(.system(size: w(tafsirSize), weight: tafsir.count <= 80 ? .semibold : .medium))
                        .lineSpacing(w(tafsirSize) * 0.35)
                        .minimumScaleFactor(0.45)
                        .layoutPriority(2)
                    source(words.source)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.top, w(20))
            .padding(.bottom, w(brand.isEmpty ? 22 : 32))
            .padding(.horizontal, w(9))
            if !brand.isEmpty { brandMark }
        }
        .foregroundStyle(Color(hex: 0xFFF9EC))
        .frame(width: width, height: height)
        .clipped()
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func source(_ text: String?) -> some View {
        Text(text ?? "")
            .font(.system(size: w(2.8), weight: .medium))
            .opacity(0.85)
            .padding(.top, w(1))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var picture: some View {
        let page = Color(hex: name.tintRGB)
        let veil = length == 0 ? 0.18 : length > 600 ? 0.6 : length > 150 ? 0.42 : 0.3
        let fade: (Double, Double) = length > 600 ? (0.08, 0.72) : length > 150 ? (0.25, 0.84) : (0.52, 1)
        return ZStack {
            if let photo { Image(uiImage: photo).resizable() }
            Color(hex: 0x08120E).opacity(veil)
            LinearGradient(stops: [.init(color: page.opacity(0), location: fade.0), .init(color: page, location: fade.1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .frame(width: width, height: width / WaqarNames.photoShape)
    }

    /// The logo over the name, as on the app's other cards (D120).
    private var brandMark: some View {
        VStack(spacing: w(1.2)) {
            if brand.logo {
                Image("WaqarAppIconSmall")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: w(7.5), height: w(7.5))
                    .clipShape(RoundedRectangle(cornerRadius: w(1.7), style: .continuous))
                    .shadow(color: .black.opacity(0.3), radius: w(1.2), x: 0, y: w(0.4))
            }
            if brand.name {
                Text(verbatim: "وقار")
                    .font(.system(size: w(3.4), weight: .semibold))
                    .opacity(0.9)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, w(14))
        .accessibilityHidden(true)
    }

    /// The card as a 1080×1920 picture.
    @MainActor
    func storyImage() -> UIImage? {
        let renderer = ImageRenderer(content: WaqarNameCard(name: name, words: words, brand: brand, photo: photo, width: 360))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }
}

/// The card, what it says, «شعار وقار» and «اسم وقار», and the same places to share to as every other card.
struct WaqarNameShareScreen: View {
    let names: WaqarNamesOfAllah
    let name: WaqarNamesOfAllah.Name
    let verseIndex: Int
    @EnvironmentObject private var library: WaqarQuranLibrary
    @ObservedObject private var store = WaqarNames.shared
    /// Empty until the person chooses.
    @AppStorage("waqar.names.cardText") private var choiceRaw = ""
    @AppStorage(WaqarShareBrand.logoKey) private var brandLogo = false
    @AppStorage(WaqarShareBrand.nameKey) private var brandName = false
    @State private var photo: UIImage?
    @State private var sheetImage: WaqarSheetImage?
    @State private var notice: String?

    private typealias P = WaqarHorizonPalette

    private var choices: [WaqarNamesOfAllah.CardText] { store.panel.cardTexts(for: name) }
    private var choice: WaqarNamesOfAllah.CardText {
        let wanted = [WaqarNamesOfAllah.CardText(rawValue: choiceRaw), store.panel.firstCardText].compactMap { $0 }
        return wanted.first(where: choices.contains) ?? choices[0]
    }

    private func card(width: CGFloat) -> WaqarNameCard {
        WaqarNameCard(name: name,
                      words: WaqarNameCardWords(name: name, verseIndex: verseIndex, choice: choice, tafsirName: names.tafsirName, library: library),
                      brand: WaqarShareBrand(logo: brandLogo, name: brandName), photo: photo ?? WaqarNames.cachedPhoto(name), width: width)
    }

    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { geo in
                let width = min(geo.size.width * 0.76, geo.size.height * 9 / 16)
                card(width: max(width, 40))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("names.card")
            }
            .padding(.vertical, 6)
            if choices.count > 1 { choiceSwitch }
            if store.panel.shows(.brand) { brandChoices }
            dock
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(P.page.ignoresSafeArea())
        .navigationTitle(tr("بطاقات للمشاركة"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task { photo = await WaqarNames.photo(name) }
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

    private var brandChoices: some View {
        HStack(spacing: 10) {
            toggle($brandLogo, title: tr("شعار وقار"), id: "names.brand.logo") {
                Image("WaqarAppIconSmall")
                    .resizable()
                    .frame(width: 34, height: 34)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            toggle($brandName, title: tr("اسم وقار"), id: "names.brand.name") {
                Text(verbatim: "وقار")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(P.accent)
                    .frame(width: 34, height: 34)
                    .background(P.card, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
        }
    }

    private var choiceSwitch: some View {
        HStack(spacing: 3) {
            ForEach(choices) { option in
                let on = option == choice
                Button { withAnimation(.easeInOut(duration: 0.2)) { choiceRaw = option.rawValue } } label: {
                    Text(option.title(for: name))
                        .font(.footnote.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(on ? P.onAccent : P.muted)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(on ? P.accent : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("names.text." + option.rawValue)
            }
        }
        .padding(3)
        .background(P.track, in: Capsule())
    }

    private func toggle<Icon: View>(_ isOn: Binding<Bool>, title: String, id: String, @ViewBuilder icon: () -> Icon) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.25)) { isOn.wrappedValue.toggle() } } label: {
            HStack(spacing: 10) {
                icon().accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(P.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isOn.wrappedValue ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isOn.wrappedValue ? P.accent : P.muted.opacity(0.6))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(P.track, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isOn.wrappedValue ? tr("مضاف") : tr("غير مضاف"))
        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    // MARK: - Share

    private var dock: some View {
        HStack(spacing: 10) {
            Button { use { sheetImage = WaqarSheetImage(image: $0) } } label: {
                Label(tr("مشاركة"), systemImage: "square.and.arrow.up")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(P.onAccent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(P.accent, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("names.share.sheet")
            if WaqarSnapchatCreativeKit.isAvailable {
                roundButton("camera.fill", label: tr("سناب شات"), ink: .black, ground: AnyShapeStyle(Color(hex: 0xFFFC00))) { image in
                    if !WaqarSnapchatCreativeKit.share(image) { show(tr("لم نتمكن من فتح سناب شات")) }
                }
            }
            if WaqarInstagramStories.isAvailable {
                roundButton("camera", label: tr("ستوري إنستقرام"), ink: .white, ground: AnyShapeStyle(Self.instagram)) { image in
                    if WaqarInstagramStories.share(image), WaqarShareLinks.appStoreURL != nil { show(tr("الرابط منسوخ، أضفه بملصق الرابط")) }
                }
            }
            roundButton("square.and.arrow.down", label: tr("حفظ الصورة"), ink: P.ink, ground: AnyShapeStyle(P.card)) { image in
                Task {
                    switch await WaqarPhotoSaver.save(image) {
                    case .saved: show(tr("حُفظت في الصور"))
                    case .denied: show(tr("اسمح بإضافة الصور من الإعدادات"))
                    case .failed: show(tr("لم تُحفظ، حاول مرة أخرى"))
                    }
                }
            }
        }
    }

    private static let instagram = LinearGradient(colors: [Color(hex: 0xF9CE34), Color(hex: 0xEE2A7B), Color(hex: 0x6228D7)],
                                                  startPoint: .bottomLeading, endPoint: .topTrailing)

    private func roundButton(_ symbol: String, label: String, ink: Color, ground: AnyShapeStyle,
                             action: @escaping (UIImage) -> Void) -> some View {
        Button { use(action) } label: {
            Image(systemName: symbol)
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(ink)
                .frame(width: 54, height: 54)
                .background(ground, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// Draws the picture, with the photo read first when it was not yet.
    private func use(_ then: @escaping (UIImage) -> Void) {
        Task {
            if photo == nil { photo = await WaqarNames.photo(name) }
            if let image = card(width: 360).storyImage() { then(image) }
        }
    }

    private func show(_ message: String) {
        withAnimation { notice = message }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { if notice == message { notice = nil } }
        }
    }
}
