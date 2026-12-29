import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// D271: what the person chose for this card, and where they dragged the name and the words to (shares of its height).
struct WaqarNameCardLook: Equatable {
    /// Nil: the names' own face.
    var face: WaqarShareFont?
    var nameSize: CGFloat = 1
    var wordsSize: CGFloat = 1
    var nameShift: CGFloat = 0
    var wordsShift: CGFloat = 0
}

/// A name's story card (D266), 9:16; every size follows the card's width, so the preview and the shared 1080×1920
/// picture look the same. Nothing is ever cut: long words get smaller, over a darker photo.
struct WaqarNameCard: View {
    let name: WaqarNamesOfAllah.Name
    let words: WaqarNameCardWords
    let brand: WaqarShareBrand
    let photo: UIImage?
    let width: CGFloat
    var look = WaqarNameCardLook()
    /// Where the name and the words are without their shifts, for the page's drag; nil in the shared picture.
    var onPlaces: ((WaqarNameCardPlaces.Part, CGRect) -> Void)?

    private var height: CGFloat { width * 16 / 9 }
    private var length: Int { words.length }
    /// A share of the card's width.
    private func w(_ percent: CGFloat) -> CGFloat { percent * width / 100 }

    private func step(_ sizes: [(Int, CGFloat)], last: CGFloat) -> CGFloat { sizes.first { length <= $0.0 }?.1 ?? last }
    private var ayahSize: CGFloat { step([(60, 5.8), (120, 5.2), (260, 4.6), (420, 4.1), (700, 3.7)], last: 3.3) * look.wordsSize }
    private var tafsirSize: CGFloat { step([(80, 4.3), (250, 3.7), (420, 3.3), (700, 3)], last: 2.7) * look.wordsSize }
    private var nameSize: CGFloat { (length == 0 ? 25 : length > 600 ? 16 : length > 250 ? 18 : 21) * look.nameSize }

    var body: some View {
        ZStack(alignment: .top) {
            Color(hex: name.tintRGB)
            picture
            VStack(spacing: 0) {
                Text(name.name)
                    .font((look.face ?? WaqarNameFace.current).font(size: w(nameSize)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .placed(.name, in: self)
                    .offset(y: look.nameShift * height)
                    .frame(maxHeight: .infinity)
                if words.ayah != nil || words.tafsir != nil {
                    VStack(spacing: 0) { underWords }
                        .placed(.words, in: self)
                        .offset(y: look.wordsShift * height)
                        .layoutPriority(2)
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
        .coordinateSpace(name: Self.space)
        .clipped()
        .environment(\.layoutDirection, .rightToLeft)
    }

    fileprivate static let space = "names.card"

    @ViewBuilder private var underWords: some View {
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
        let renderer = ImageRenderer(content: WaqarNameCard(name: name, words: words, brand: brand, photo: photo, width: 360, look: look))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }
}

private extension View {
    /// Tells the page where this part of the card stands, without its shift.
    @ViewBuilder func placed(_ part: WaqarNameCardPlaces.Part, in card: WaqarNameCard) -> some View {
        if let tell = card.onPlaces {
            background {
                GeometryReader { box in
                    let frame = box.frame(in: .named(WaqarNameCard.space))
                    Color.clear
                        .onAppear { tell(part, frame) }
                        .onChange(of: frame) { _, new in tell(part, new) }
                }
            }
        } else {
            self
        }
    }
}

/// D271: the card's two parts and how far each may go: the name stays on the card and above the words, and the words never
/// leave their foot downwards. In shares of the card's height.
struct WaqarNameCardPlaces: Equatable {
    enum Part { case name, words }

    var name: ClosedRange<CGFloat>?
    var words: ClosedRange<CGFloat>?

    mutating func set(_ part: Part, _ frame: CGRect, shift: CGFloat, height: CGFloat) {
        guard height > 0 else { return }
        let top = frame.minY / height - shift
        let range = top...(top + frame.height / height)
        switch part {
        case .name: name = range
        case .words: words = range
        }
    }

    func clamped(name nameShift: CGFloat, words wordsShift: CGFloat) -> (name: CGFloat, words: CGFloat) {
        guard let name else { return (0, 0) }
        let ceiling = min(0.07, name.lowerBound)
        let tall = name.upperBound - name.lowerBound
        var foot: CGFloat = 0.82
        var under: CGFloat = 0
        if let words {
            under = min(0, max(wordsShift, min(0, ceiling + tall - words.lowerBound)))
            foot = words.lowerBound + under
        }
        let own = min(max(nameShift, ceiling - name.lowerBound), max(ceiling - name.lowerBound, foot - name.upperBound))
        return (own, under)
    }

    /// Whether a finger at `y` takes the words rather than the name.
    func isWords(_ y: CGFloat, name nameShift: CGFloat, words wordsShift: CGFloat) -> Bool {
        guard let name, let words else { return false }
        return y > (name.upperBound + nameShift + words.lowerBound + wordsShift) / 2
    }
}

/// The card, what it says, and the same places to share to as every other card. D271 (owner, 2026-12-29: «تعطيه الخاصيات
/// كلها اني انزله وارقيه واغير خط اسم الله»): the name is dragged up and down, and so are the words under it; «الخط
/// والشعار» has the name's face, both sizes, «شعار وقار» and «اسم وقار».
struct WaqarNameShareScreen: View {
    let names: WaqarNamesOfAllah
    let name: WaqarNamesOfAllah.Name
    let verseIndex: Int
    @EnvironmentObject private var library: WaqarQuranLibrary
    @ObservedObject private var store = WaqarNames.shared
    /// Empty until the person chooses.
    @AppStorage("waqar.names.cardText") private var choiceRaw = ""
    /// Empty: the names' own face.
    @AppStorage("waqar.names.cardFont") private var faceRaw = ""
    @AppStorage("waqar.names.cardNameSize") private var nameSize = 1.0
    @AppStorage("waqar.names.cardWordsSize") private var wordsSize = 1.0
    @State private var nameShift: CGFloat = 0
    @State private var wordsShift: CGFloat = 0
    @State private var places = WaqarNameCardPlaces()
    /// The shifts a drag began with, and whether it moves the words.
    @State private var drag: (name: CGFloat, words: CGFloat, isWords: Bool)?
    @State private var tools = false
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

    private var face: WaqarShareFont { WaqarShareFont(rawValue: faceRaw) ?? WaqarNameFace.current }
    private var isMoved: Bool { abs(nameShift) > 0.004 || abs(wordsShift) > 0.004 }

    private func card(width: CGFloat, onPlaces: ((WaqarNameCardPlaces.Part, CGRect) -> Void)? = nil) -> WaqarNameCard {
        WaqarNameCard(name: name,
                      words: WaqarNameCardWords(name: name, verseIndex: verseIndex, choice: choice, tafsirName: names.tafsirCredit, library: library),
                      brand: WaqarShareBrand(logo: brandLogo, name: brandName), photo: photo ?? WaqarNames.cachedPhoto(name), width: width,
                      look: WaqarNameCardLook(face: face, nameSize: nameSize, wordsSize: wordsSize, nameShift: nameShift, wordsShift: wordsShift),
                      onPlaces: onPlaces)
    }

    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { geo in
                let width = min(geo.size.width * 0.76, geo.size.height * 9 / 16)
                let height = max(width, 40) * 16 / 9
                card(width: max(width, 40)) { part, frame in
                    places.set(part, frame, shift: part == .name ? nameShift : wordsShift, height: height)
                }
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
                    .contentShape(Rectangle())
                    .gesture(move(height: height))
                    .accessibilityAction(named: Text(tr("رفع الاسم"))) { shift(name: nameShift - 0.05, words: wordsShift) }
                    .accessibilityAction(named: Text(tr("إنزال الاسم"))) { shift(name: nameShift + 0.05, words: wordsShift) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("names.card")
            }
            .padding(.vertical, 6)
            placeLine
            if tools {
                toolsPanel
            } else {
                VStack(spacing: 10) {
                    if choices.count > 1 { choiceSwitch }
                    toolsButton
                    dock
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(P.page.ignoresSafeArea())
        .navigationTitle(tr("بطاقات للمشاركة"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        // «تم» closes the tools first; then the back button is there again.
        .navigationBarBackButtonHidden(tools)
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

    // MARK: - Moving, and «الخط والشعار»

    private func shift(name: CGFloat, words: CGFloat) {
        (nameShift, wordsShift) = places.clamped(name: name, words: words)
    }

    private func move(height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                let start = drag ?? (nameShift, wordsShift, places.isWords(value.startLocation.y / height, name: nameShift, words: wordsShift))
                drag = start
                let by = value.translation.height / height
                shift(name: start.name + (start.isWords ? 0 : by), words: start.words + (start.isWords ? by : 0))
            }
            .onEnded { _ in drag = nil }
    }

    /// One line under the card: what can be done with it, or the way back once it was.
    private var placeLine: some View {
        ZStack {
            if isMoved {
                Button(tr("إعادته إلى مكانه")) {
                    withAnimation(.easeInOut(duration: 0.2)) { nameShift = 0; wordsShift = 0 }
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(P.accent)
                .accessibilityIdentifier("names.share.back")
            } else {
                Text(tr("اسحب الاسم إلى الأعلى أو الأسفل")).font(.footnote).foregroundStyle(P.muted)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(height: 30)
    }

    private var toolsButton: some View {
        Button { withAnimation(.easeInOut(duration: 0.3)) { tools = true } } label: {
            Label(tr("الخط والشعار"), systemImage: "textformat")
                .font(.footnote.weight(.bold))
                .foregroundStyle(P.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 46)
                .background(P.card, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("names.share.tools")
    }

    private var toolsPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(tr("الخط والشعار")).font(.headline.weight(.bold)).foregroundStyle(P.ink).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button { withAnimation(.easeInOut(duration: 0.3)) { tools = false } } label: {
                    Text(tr("تم"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(P.onAccent)
                        .padding(.horizontal, 20)
                        .frame(minHeight: 44)
                        .background(P.accent, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("names.share.tools.done")
            }
            .padding(.horizontal, 20)
            heading(tr("خط الاسم"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(WaqarLook.arranged(.shareFonts, Array(WaqarShareFont.allCases)) { $0.rawValue }) { option in
                        let on = option == face
                        Button { faceRaw = option.rawValue } label: {
                            Text(option.title)
                                .font(option.font(size: 17))
                                .foregroundStyle(on ? P.onAccent : P.ink)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 46)
                                .background(on ? P.accent : P.track, in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .accessibilityIdentifier("names.font." + option.rawValue)
                    }
                }
                .padding(.horizontal, 16)
            }
            heading(tr("حجم الاسم"))
            sizeBar($nameSize, in: 0.6...1.4, label: tr("حجم الاسم"))
            if places.words != nil, choice != .none {
                heading(tr("حجم النص"))
                sizeBar($wordsSize, in: 0.75...1.25, label: tr("حجم النص"))
            }
            if store.panel.shows(.brand) { brandChoices.padding(.horizontal, 16).padding(.top, 4) }
        }
        .padding(.vertical, 12)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
                .fill(P.card)
                .shadow(color: .black.opacity(0.12), radius: 12, y: -4)
                .ignoresSafeArea(edges: .bottom)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(P.muted).padding(.horizontal, 20)
    }

    /// Between the small «أ» and the large one.
    private func sizeBar(_ value: Binding<Double>, in range: ClosedRange<Double>, label: String) -> some View {
        HStack(spacing: 12) {
            Text("أ").font(.footnote.weight(.bold)).accessibilityHidden(true)
            Slider(value: value, in: range, step: 0.05).tint(P.accent).accessibilityLabel(label)
            Text("أ").font(.title2.weight(.bold)).accessibilityHidden(true)
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 22)
        .frame(minHeight: 44)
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
