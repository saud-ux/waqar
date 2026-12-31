import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

/// The colours of the hadiths' pages (D289): always dark, over one calm photo, whatever the app's look.
private enum H {
    static let cream = Color(hex: 0xFFF9EC)
    static let soft = Color(hex: 0xDFE0D6)
    static let sand = Color(hex: 0xE4D4BD)
    static let gold = Color(hex: 0xEFD9A6)
    static let forest = Color(hex: 0x183F29)
    static let page = Color(hex: 0x151614)
    static let glass = Color(hex: 0xFFF9EC).opacity(0.09)
    static let edge = Color(hex: 0xFFF9EC).opacity(0.16)
}

/// The photo of the card on Home, whole and at the page's width, so that the card's own photo stays when it opens (D291); its
/// end melts into the page.
private struct WaqarHadithPhoto: View {
    let width: CGFloat
    @Environment(\.colorScheme) private var scheme
    @AppStorage(WaqarAppearance.key) private var appearance = WaqarAppearance.standard.rawValue
    private static let kept = NSCache<NSString, UIImage>()

    private var photo: UIImage? {
        let look: WaqarZad.Look = scheme != .dark ? .light : appearance == WaqarAppearance.olive.rawValue ? .olive : .dark
        if let known = Self.kept.object(forKey: look.rawValue as NSString) { return known }
        let image: UIImage?
        switch look {
        case .dark: image = UIImage(named: "ShareBackground-18-dunes-stars")
        case .light, .olive:
            image = Bundle.main.path(forResource: look == .light ? "waqar_name_17" : "waqar_name_87", ofType: "webp").flatMap(UIImage.init(contentsOfFile:))
        }
        if let image { Self.kept.setObject(image, forKey: look.rawValue as NSString) }
        return image
    }

    var body: some View {
        ZStack {
            H.page
            if let photo { Image(uiImage: photo).resizable().scaledToFill() }
            LinearGradient(stops: [.init(color: Color(hex: 0x0D1216).opacity(0.65), location: 0), .init(color: Color(hex: 0x0D1216).opacity(0.5), location: 0.3),
                                   .init(color: Color(hex: 0x0D1216).opacity(0.6), location: 0.52), .init(color: H.page, location: 0.98)],
                           startPoint: .top, endPoint: .bottom)
        }
        .frame(width: width, height: width / WaqarNames.photoShape)
        .clipped()
        .accessibilityHidden(true)
    }
}

private struct WaqarHadithGlass: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous)
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(H.glass, in: shape)
            .overlay { shape.strokeBorder(H.edge, lineWidth: 1) }
    }
}

private extension View {
    /// Both pages: no bar of their own over the photo, and light buttons on it.
    func waqarHadithPage() -> some View {
        foregroundStyle(H.cream)
            .background(H.page.ignoresSafeArea())
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar(.hidden, for: .tabBar)
    }
}

/// One hadith's page: its whole text as published, its explanation, its benefits and where it is from. With `only` it was
/// opened from the list; without it, it is today's, with the topics on top.
struct WaqarHadithScreen: View {
    let list: WaqarDailyHadith
    let only: WaqarDailyHadith.Hadith?
    @EnvironmentObject private var session: WaqarSession
    @State private var topic: WaqarHadithTopic?
    @State private var showShare = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// D291: the hadith is there from the first moment; what is around it comes once the card has opened.
    @State private var isOpen = false

    private var hadith: WaqarDailyHadith.Hadith { only ?? list.ofDay(session.clock, timeZone: session.currentTimeZone) }

    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            ScrollView {
                ZStack(alignment: .top) {
                    WaqarHadithPhoto(width: geo.size.width)
                    VStack(spacing: 0) {
                        if only == nil {
                            strip.opacity(isOpen ? 1 : 0)
                            Text(WaqarDailyHadith.dayText(session.clock, timeZone: session.currentTimeZone))
                                .font(.system(size: WaqarLook.text(13, .names), weight: .semibold))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 16)
                                .padding(.top, 14)
                                .opacity(isOpen ? 1 : 0)
                        }
                        words.frame(minHeight: max(260, geo.size.height * 0.46))
                        cards.opacity(isOpen ? 1 : 0)
                    }
                    .padding(.top, top + 4)
                    .padding(.bottom, geo.safeAreaInsets.bottom + 28)
                }
                .frame(width: geo.size.width)
            }
            .ignoresSafeArea()
        }
        .waqarHadithPage()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if WaqarPanel.shared.config.allows(WaqarPanelSwitches.shareCards) {
                    Button { showShare = true } label: {
                        Image(systemName: "square.and.arrow.up").foregroundStyle(H.cream)
                    }
                    .accessibilityLabel(tr("مشاركة"))
                    .accessibilityIdentifier("hadith.share")
                }
            }
        }
        .navigationDestination(item: $topic) { WaqarAllHadithsScreen(list: list, topic: $0.index).waqarPage(.names) }
        .navigationDestination(isPresented: $showShare) { WaqarHadithShareScreen(hadith: hadith).waqarPage(.share) }
        .onAppear {
            guard !isOpen else { return }
            if only != nil || reduceMotion { isOpen = true } else { withAnimation(.easeOut(duration: 0.35).delay(0.3)) { isOpen = true } }
        }
        .accessibilityIdentifier("hadith.day")
    }

    /// «الكل», then the topics, in HadeethEnc's own words.
    private var strip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button { topic = WaqarHadithTopic(index: nil) } label: {
                    Label(tr("الكل"), systemImage: "square.grid.2x2.fill")
                        .font(.system(size: WaqarLook.text(14, .names), weight: .semibold))
                        .foregroundStyle(H.forest)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(H.cream, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
                }
                .accessibilityIdentifier("hadith.all")
                ForEach(list.topics.indices, id: \.self) { index in
                    let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous)
                    Button { topic = WaqarHadithTopic(index: index) } label: {
                        Text(verbatim: list.topics[index])
                            .font(.system(size: WaqarLook.text(14, .names), weight: .semibold))
                            .lineLimit(1)
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .background(H.cream.opacity(0.10), in: shape)
                            .overlay { shape.strokeBorder(H.cream.opacity(0.2), lineWidth: 1) }
                            .contentShape(shape)
                    }
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
        }
        .frame(height: 46)
    }

    private var words: some View {
        VStack(spacing: 10) {
            if !hadith.intro.isEmpty {
                Text(verbatim: hadith.intro.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(WaqarHadithFace.font(18, relativeTo: .body))
                    .opacity(0.85)
            }
            Text(verbatim: hadith.quote + hadith.after.trimmingCharacters(in: .whitespacesAndNewlines))
                .font(WaqarHadithFace.font(hadith.quote.unicodeScalars.count > 330 ? 21 : 29, relativeTo: .title))
                .lineSpacing(9)
            Text(verbatim: hadith.attribution + " · " + hadith.grade)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(H.gold)
                .padding(.top, 8)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
        .padding(.horizontal, 20)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .arabicContent()
        .textSelection(.enabled)
    }

    /// The published texts are Arabic, whatever the app's language is.
    private var cards: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                heading(tr("الشرح"))
                Text(verbatim: hadith.explanation).font(.body).lineSpacing(6)
            }
            .modifier(WaqarHadithGlass())
            if !hadith.hints.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    heading(tr("من فوائد الحديث"))
                    ForEach(hadith.hints.indices, id: \.self) { index in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(verbatim: "\(index + 1).").foregroundStyle(H.gold)
                            Text(verbatim: hadith.hints[index]).lineSpacing(5)
                        }
                        .font(.body)
                        .accessibilityElement(children: .combine)
                    }
                }
                .modifier(WaqarHadithGlass())
            }
            VStack(alignment: .leading, spacing: 8) {
                heading(tr("المصدر"))
                if let link = hadith.link {
                    Link(destination: link) { Text(verbatim: "HadeethEnc.com").font(.body.weight(.semibold)).underline() }
                        .frame(minHeight: 32)
                        .accessibilityIdentifier("hadith.source")
                }
                Text(verbatim: hadith.reference).font(.footnote).lineSpacing(4).foregroundStyle(H.soft)
            }
            .modifier(WaqarHadithGlass())
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 16)
        .arabicContent()
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(H.sand).accessibilityAddTraits(.isHeader)
    }
}

/// A topic by its place, or all of them.
struct WaqarHadithTopic: Hashable, Identifiable {
    let index: Int?
    var id: Int { index ?? -1 }
}

/// The hadiths of a topic, or all of them, with a search.
struct WaqarAllHadithsScreen: View {
    let list: WaqarDailyHadith
    let topic: Int?
    @State private var query = ""
    @State private var opened: WaqarDailyHadith.Hadith?

    var body: some View {
        let found = list.search(query, topic: topic)
        GeometryReader { geo in
            ScrollView {
                ZStack(alignment: .top) {
                    WaqarHadithPhoto(width: geo.size.width)
                    LazyVStack(spacing: 10) {
                        Group {
                            if let topic { Text(verbatim: list.topics[topic]) } else { Text(tr("كل الأحاديث")) }
                        }
                        .font(.title2.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                        search
                        if found.isEmpty { Text(tr("لا يوجد حديث بهذا البحث")).font(.body).padding(.vertical, 40) }
                        ForEach(found) { row($0) }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, geo.safeAreaInsets.top + 4)
                    .padding(.bottom, geo.safeAreaInsets.bottom + 28)
                }
                .frame(width: geo.size.width)
            }
            .scrollDismissesKeyboard(.immediately)
            .ignoresSafeArea(.container)
        }
        .waqarHadithPage()
        .navigationDestination(item: $opened) { WaqarHadithScreen(list: list, only: $0).waqarPage(.names) }
    }

    private var search: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").accessibilityHidden(true)
            TextField("", text: $query, prompt: Text(tr("ابحث عن حديث")).foregroundStyle(H.soft))
                .font(.callout)
                .autocorrectionDisabled()
                .accessibilityLabel(tr("ابحث عن حديث"))
                .accessibilityIdentifier("hadith.search")
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .background(H.glass, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous).strokeBorder(H.edge, lineWidth: 1) }
        .padding(.bottom, 4)
    }

    /// A long hadith is known by its published title, as the site lists it.
    private func row(_ item: WaqarDailyHadith.Hadith) -> some View {
        Button { opened = item } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: item.fitsCard ? item.quote : item.title)
                    .font(WaqarHadithFace.font(19, relativeTo: .body))
                    .lineSpacing(5)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: item.attribution).font(.caption).foregroundStyle(H.gold)
            }
            .modifier(WaqarHadithGlass())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .arabicContent()
    }
}
