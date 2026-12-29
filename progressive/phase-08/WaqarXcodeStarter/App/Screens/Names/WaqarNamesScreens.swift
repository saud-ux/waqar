import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// The colours of the names' pages (D266): always dark, over the name's own photo, whatever the app's look.
private enum N {
    static let cream = Color(hex: 0xFFF9EC)
    static let soft = Color(hex: 0xDFE0D6)
    static let sand = Color(hex: 0xE4D4BD)
    static let forest = Color(hex: 0x183F29)
    static let green = Color(hex: 0x3F7D64)
    static let glass = Color(hex: 0xFFF9EC).opacity(0.09)
    static let edge = Color(hex: 0xFFF9EC).opacity(0.16)

    /// A name in Aref Ruqaa, or in the face and at the size the owner chose on the panel (D267).
    @MainActor static func name(_ size: CGFloat) -> Font { WaqarNameFace.current.font(size: size * WaqarNames.shared.panel.nameSize) }
}

/// The face of the names, on the pages and the card.
@MainActor
enum WaqarNameFace {
    static var current: WaqarShareFont { WaqarNames.shared.panel.font.flatMap(WaqarShareFont.init(rawValue:)) ?? .arefRuqaa }
}

/// The whole photo at the page's width, never enlarged, under a light veil; its end melts into the page's colour,
/// which is taken from it.
struct WaqarNamePhoto: View {
    let name: WaqarNamesOfAllah.Name
    let width: CGFloat
    @State private var image: UIImage?

    var body: some View {
        let page = Color(hex: name.tintRGB)
        let height = width / WaqarNames.photoShape
        ZStack {
            page
            if let shown = image ?? WaqarNames.cachedPhoto(name) {
                Image(uiImage: shown)
                    .resizable()
                    .frame(width: width, height: height)
            }
            Color(hex: 0x08120E).opacity(name.veil)
            LinearGradient(stops: [.init(color: page.opacity(0), location: 0.45), .init(color: page, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
        .task(id: name) { image = await WaqarNames.photo(name) }
    }
}

/// «اسم اليوم» on Home: a square beside the adhkar and the khatma.
struct WaqarNameTile: View {
    let name: WaqarNamesOfAllah.Name
    let open: () -> Void
    @ObservedObject private var store = WaqarNames.shared
    @State private var image: UIImage?

    var body: some View {
        Button(action: open) {
            ZStack {
                VStack(spacing: 2) {
                    Text(name.name)
                        .font(N.name(44))
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                    if let meaning = name.meaning, store.panel.shows(.meaning) {
                        Text(meaning)
                            .font(.system(size: WaqarLook.text(12, .names), weight: .semibold))
                            .lineSpacing(3)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.8)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, name.meaning == nil ? 0 : 14)
                Text(tr("اسم اليوم"))
                    .font(.system(size: WaqarLook.text(13, .names), weight: .semibold))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(14)
            }
            .foregroundStyle(N.cream)
            .frame(maxWidth: .infinity, minHeight: 192, maxHeight: .infinity)
            .background { picture }
            .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .shadow(color: WaqarHorizonPalette.shadow.opacity(0.10), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.name")
        .task(id: name) { image = await WaqarNames.photo(name) }
    }

    private var picture: some View {
        Color(hex: name.tintRGB)
            .overlay {
                if let shown = image ?? WaqarNames.cachedPhoto(name) {
                    Image(uiImage: shown).resizable().scaledToFill()
                }
            }
            .overlay {
                LinearGradient(colors: [Color(hex: 0x081410).opacity(0.22), Color(hex: 0x081410).opacity(0.64)],
                               startPoint: .top, endPoint: .bottom)
            }
            .clipped()
    }
}

/// One name's page: its photo, the name, when it is the name of the day, its verse and its tafsir. With `only` it was
/// opened from the list; without it, it starts at today's name with the strip of all of them on top.
struct WaqarNameScreen: View {
    let names: WaqarNamesOfAllah
    let only: WaqarNamesOfAllah.Name?
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    @ObservedObject private var reminder = WaqarNameReminder.shared
    @ObservedObject private var store = WaqarNames.shared
    /// D282: the names' published meanings in the app's language.
    @ObservedObject private var ownLanguage = WaqarOwnLanguageTexts.shared
    @State private var picked: WaqarNamesOfAllah.Name?
    @State private var verseIndex = 0
    @State private var showAll = false
    @State private var showShare = false

    private var zone: TimeZone { session.currentTimeZone }
    private var panel: WaqarPanelNames { store.panel }
    private var showsStrip: Bool { only == nil && panel.shows(.strip) }
    private var name: WaqarNamesOfAllah.Name { picked ?? only ?? names.ofDay(session.clock, timeZone: zone) }
    private var verse: WaqarNamesOfAllah.Verse? {
        name.verses.indices.contains(verseIndex) ? name.verses[verseIndex] : name.verses.first
    }

    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            let width = geo.size.width
            // The verse starts where the photo ends.
            let hero = max(190, width / WaqarNames.photoShape - 33 - top - (showsStrip ? 94 : 34))
            ScrollView {
                ZStack(alignment: .top) {
                    WaqarNamePhoto(name: name, width: width)
                        .id(name.id)
                        .transition(.opacity)
                    VStack(spacing: 0) {
                        if showsStrip { strip }
                        if panel.shows(.date) { dayLine }
                        title(height: hero)
                        texts
                    }
                    .padding(.top, top + 4)
                    .padding(.bottom, geo.safeAreaInsets.bottom + 28)
                }
                .frame(width: width)
            }
            .ignoresSafeArea()
        }
        .foregroundStyle(N.cream)
        .background(Color(hex: name.tintRGB).ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if panel.shows(.share) {
                    Button { showShare = true } label: {
                        Image(systemName: "square.and.arrow.up").foregroundStyle(N.cream)
                    }
                    .accessibilityLabel(tr("مشاركة"))
                    .accessibilityIdentifier("names.share")
                }
            }
        }
        .navigationDestination(isPresented: $showAll) { WaqarAllNamesScreen(names: names).waqarPage(.names) }
        .navigationDestination(isPresented: $showShare) {
            WaqarNameShareScreen(names: names, name: name, verseIndex: verseIndex).waqarPage(.share)
        }
        .accessibilityIdentifier("names.day")
    }

    private func choose(_ new: WaqarNamesOfAllah.Name) {
        withAnimation(.easeInOut(duration: 0.3)) {
            picked = new
            verseIndex = 0
        }
    }

    /// «الكل», then every name from today's on; the chosen one comes to the middle.
    private var strip: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 8) {
                    if panel.shows(.all) { allButton }
                    ForEach(names.fromToday(session.clock, timeZone: zone)) { entry in
                        let on = entry.id == name.id
                        Button { choose(entry) } label: {
                            Text(entry.name)
                                .font(N.name(19))
                                .lineLimit(1)
                                .padding(.horizontal, 13)
                                .frame(height: 44)
                                .background(N.cream.opacity(on ? 0.22 : 0.10), in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous)
                                        .strokeBorder(on ? N.cream : N.cream.opacity(0.2), lineWidth: 1)
                                }
                                .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .id(entry.id)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16)
            }
            .frame(height: 46)
            .onChange(of: name.id) { _, id in
                withAnimation(.easeInOut(duration: 0.25)) { reader.scrollTo(id, anchor: .center) }
            }
        }
    }

    private var allButton: some View {
        Button { showAll = true } label: {
            Label(tr("الكل"), systemImage: "square.grid.2x2.fill")
                .font(.system(size: WaqarLook.text(14, .names), weight: .semibold))
                .foregroundStyle(N.forest)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(N.cream, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("names.all")
    }

    /// The verse, its tafsir and the hadith at the owner's text size.
    private func sized(_ size: CGFloat, relativeTo style: Font.TextStyle, name: String? = nil) -> Font {
        let shown = size * panel.textSize
        return name.map { .custom($0, size: shown, relativeTo: style) } ?? (panel.textSize == 1 ? .system(style) : .system(size: shown))
    }

    private var dayLine: some View {
        Label(names.dayText(name, from: session.clock, timeZone: zone), systemImage: "calendar")
            .font(.system(size: WaqarLook.text(13, .names), weight: .semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.top, showsStrip ? 14 : 6)
    }

    private func title(height: CGFloat) -> some View {
        VStack(spacing: 4) {
            Text(name.nameFull ?? name.name)
                .font(N.name(72))
                .lineLimit(name.name.count > 12 ? 2 : 1)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.55)
                .padding(.top, 20)
                .accessibilityAddTraits(.isHeader)
            if let meaning = name.meaning, panel.shows(.meaning) {
                Text(meaning)
                    .font(sized(17, relativeTo: .headline).weight(.semibold))
                    .lineSpacing(5)
                    .multilineTextAlignment(.center)
                    .arabicContent()
                Text(meaningSource)
                    .font(.footnote)
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, minHeight: height)
    }

    private func place(_ surah: Int, _ ayah: Int) -> String { tr("سورة {}، الآية {}", library.surahShortName(surah), ayah) }

    private var meaningSource: String {
        guard let surah = name.meaningSurah, let ayah = name.meaningAyah else { return name.meaningSource ?? names.tafsirCredit }
        return names.tafsirCredit + tr("، ") + place(surah, ayah)
    }

    // MARK: - The verse, its tafsir and the reminder

    private var texts: some View {
        VStack(spacing: 12) {
            if name.explanation != nil || ownMeaning != nil, panel.shows(.meaning) { explanationCard }
            if name.verses.count > 1, panel.shows(.verse) { verses }
            if let verse, panel.shows(.verse) || showsTafsir(verse) { verseCard(verse) }
            if let hadith = name.hadith { sunnahCard(hadith) }
            if only == nil, panel.shows(.reminder) { reminderCard }
        }
        .padding(.horizontal, 16)
    }

    /// The name's meaning in the app's language, with the language it is in when that is another one.
    private var ownMeaning: String? { ownLanguage.names?[name.id]?.meaning.flatMap { $0.isEmpty ? nil : $0 } }

    /// The name's published explanation and where it is from; in another language its meaning first (D282).
    private var explanationCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr("المعنى"))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(N.sand)
                .accessibilityAddTraits(.isHeader)
            if let file = ownLanguage.names, let entry = file[name.id], let meaning = ownMeaning {
                VStack(alignment: .leading, spacing: 4) {
                    if file.language != WaqarWords.language.code {
                        Text(verbatim: "English").font(.caption.weight(.semibold)).foregroundStyle(N.soft)
                    }
                    if let said = entry.name, !said.isEmpty { Text(verbatim: said).font(sized(17, relativeTo: .body).weight(.semibold)) }
                    if let others = entry.sharedWith, !others.isEmpty { shared(others) }
                    Text(verbatim: meaning)
                        .font(sized(15, relativeTo: .subheadline))
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                    source(file.credit(name.id), file.link(name.id))
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.layoutDirection, file.isRightToLeft ? .rightToLeft : .leftToRight)
                .accessibilityIdentifier("names.ownMeaning")
                if name.explanation != nil { Rectangle().fill(N.cream.opacity(0.18)).frame(height: 1).padding(.vertical, 8) }
            }
            if let explanation = name.explanation {
                VStack(alignment: .leading, spacing: 4) {
                    if !name.meaningSharedWith.isEmpty { shared(name.meaningSharedWith) }
                    Text(verbatim: explanation)
                        .font(sized(17, relativeTo: .body))
                        .lineSpacing(8)
                        .fixedSize(horizontal: false, vertical: true)
                    source("المصدر: " + (name.source ?? ""), name.link)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .arabicContent()
                .accessibilityIdentifier("names.explanation")
            }
        }
        .modifier(WaqarNameGlass())
    }

    /// The source explains several names in one text, which may begin with another of them.
    private func shared(_ others: [String]) -> some View {
        Text(tr("الشرح مشترك مع: {}", others.joined(separator: tr("، "))))
            .font(.footnote)
            .foregroundStyle(N.soft)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The line that says where a text is from; it opens the source's page.
    @ViewBuilder private func source(_ text: String, _ link: URL?) -> some View {
        if let link {
            Link(destination: link) {
                Text(verbatim: text)
                    .font(.footnote)
                    .underline()
                    .foregroundStyle(N.soft)
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
            }
        } else {
            Text(verbatim: text).font(.footnote).foregroundStyle(N.soft)
        }
    }

    private var verses: some View {
        VStack(spacing: 12) {
            HStack {
                Text(tr("في القرآن"))
                    .font(.headline.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Text(tr("ورد في {}", name.verses.count == 2 ? tr("آيتين") : WaqarArabic.ayahs(name.verses.count)))
                    .font(.footnote)
            }
            .padding(.horizontal, 4)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(name.verses.enumerated()), id: \.offset) { index, entry in
                        let on = entry == verse
                        Button { verseIndex = index } label: {
                            Text(library.surahShortName(entry.surah))
                                .font(.system(size: WaqarLook.text(13, .names), weight: .semibold))
                                .foregroundStyle(on ? N.forest : N.cream)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 44)
                                .background(on ? N.cream : N.glass, in: Capsule())
                                .overlay { Capsule().strokeBorder(on ? N.cream : N.edge, lineWidth: 1) }
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
        }
    }

    private func showsTafsir(_ entry: WaqarNamesOfAllah.Verse) -> Bool {
        panel.shows(.tafsir) && !entry.tafsir.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func verseCard(_ entry: WaqarNamesOfAllah.Verse) -> some View {
        let words = library.verse(WaqarVerseKey(surah: entry.surah, ayah: entry.ayah))
        let tafsir = showsTafsir(entry)
        return VStack(alignment: .leading, spacing: 0) {
            if let words, panel.shows(.verse) {
                Text(WaqarQuranLibrary.displayText(words.uthmaniText)).arabicContent()
                    .font(sized(22, relativeTo: .title3, name: WaqarQuranLibrary.fontName))
                    .lineSpacing(9)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                Text(place(entry.surah, entry.ayah))
                    .font(.footnote)
                    .foregroundStyle(N.soft)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                if tafsir { Rectangle().fill(N.cream.opacity(0.18)).frame(height: 1).padding(.vertical, 14) }
            }
            if tafsir {
                Text(tr("الشرح"))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(N.sand)
                    .accessibilityAddTraits(.isHeader)
                Text(entry.tafsir)
                    .font(sized(15, relativeTo: .subheadline))
                    .lineSpacing(7)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .arabicContent()
                    .padding(.top, 6)
            }
            HStack {
                if tafsir {
                    Text(names.tafsirCredit)
                        .font(.footnote)
                        .foregroundStyle(N.soft)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if let words, panel.shows(.read) {
                    Button { router.openQuran(.reader(page: words.page, focus: words.key)) } label: {
                        Label(tr("اقرأ في المصحف"), systemImage: "book")
                            .font(.system(size: WaqarLook.text(13, .names), weight: .semibold))
                            .foregroundStyle(N.forest)
                            .lineLimit(1)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(N.cream, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("names.read")
                }
            }
            .padding(.top, 14)
        }
        .modifier(WaqarNameGlass())
    }

    /// The hadith is whole, however long: the page scrolls.
    private func sunnahCard(_ hadith: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr("الدليل من السنة"))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(N.sand)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: hadith)
                .font(sized(17, relativeTo: .body))
                .lineSpacing(8)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .arabicContent()
            if let attribution = name.hadithSource {
                source(attribution, name.hadithLink)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .arabicContent()
                    .padding(.top, 2)
            }
            if let grade = name.gradeToShow {
                Text(tr("درجة الحديث: {}", grade)).font(.footnote).foregroundStyle(N.soft)
            }
        }
        .modifier(WaqarNameGlass())
    }

    /// «8:00 ص», as the app writes its times.
    private var reminderTime: String {
        let hour = reminder.minutes / 60, minute = reminder.minutes % 60
        return "\((hour + 11) % 12 + 1):\(minute < 10 ? "0" : "")\(minute) " + WaqarArabic.half(hour: hour)
    }

    private var reminderCard: some View {
        let on = reminder.isOn && session.notificationAuthorization.allowsScheduling
        return VStack(spacing: 0) {
            Toggle(isOn: Binding(get: { on }, set: { turnReminder($0) })) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("ذكّرني باسم اليوم"))
                        .font(.subheadline.weight(.semibold))
                    Text(on ? tr("كل يوم {}", reminderTime) : tr("التذكير متوقف"))
                        .font(.footnote)
                        .foregroundStyle(N.soft)
                }
            }
            .tint(N.green)
            .accessibilityIdentifier("names.reminder")
            if on {
                Rectangle().fill(N.edge).frame(height: 1).padding(.vertical, 12)
                DatePicker(selection: reminderDate, displayedComponents: .hourAndMinute) {
                    Text(tr("وقت التذكير")).font(.subheadline.weight(.semibold))
                }
                .tint(N.sand)
                .environment(\.colorScheme, .dark)
                .accessibilityIdentifier("names.reminder.time")
            }
        }
        .animation(.easeInOut(duration: 0.2), value: on)
        .modifier(WaqarNameGlass())
    }

    /// The picker works in today's dates; only the hour and the minute are kept.
    private var reminderDate: Binding<Date> {
        Binding(get: { Calendar.current.date(bySettingHour: reminder.minutes / 60, minute: reminder.minutes % 60, second: 0, of: Date()) ?? Date() },
                set: { date in
                    let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                    Task { await reminder.setTime((parts.hour ?? 8) * 60 + (parts.minute ?? 0)) }
                })
    }

    /// Asks for the phone's permission the first time; once it was refused, only the phone's Settings can give it.
    private func turnReminder(_ on: Bool) {
        Task {
            if on {
                await session.requestNotificationPermission()
                guard session.notificationAuthorization.allowsScheduling else {
                    openPhoneSettings()
                    return
                }
            }
            await reminder.set(on)
        }
    }

    private func openPhoneSettings() {
        guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

private struct WaqarNameGlass: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(N.glass, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous).strokeBorder(N.edge, lineWidth: 1) }
    }
}

/// Every name, three in a row, over today's photo.
struct WaqarAllNamesScreen: View {
    let names: WaqarNamesOfAllah
    @ObservedObject private var store = WaqarNames.shared
    @EnvironmentObject private var session: WaqarSession
    @State private var query = ""
    @State private var opened: WaqarNamesOfAllah.Name?

    var body: some View {
        let today = names.ofDay(session.clock, timeZone: session.currentTimeZone)
        let found = names.search(query)
        GeometryReader { geo in
            ScrollView {
                ZStack(alignment: .top) {
                    WaqarNamePhoto(name: today, width: geo.size.width)
                    VStack(spacing: 10) {
                        VStack(spacing: 2) {
                            Text(verbatim: names.title)
                                .font(N.name(38))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .accessibilityAddTraits(.isHeader)
                            Text(tr("اضغط على الاسم لقراءة آيته وشرحها"))
                                .font(.footnote.weight(.semibold))
                                .multilineTextAlignment(.center)
                        }
                        .padding(.bottom, 6)
                        if store.panel.shows(.search) { search }
                        if found.isEmpty {
                            Text(tr("لا يوجد اسم بهذا البحث"))
                                .font(.body)
                                .padding(.vertical, 40)
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                            ForEach(found) { entry in cell(entry, isToday: entry.id == today.id) }
                        }
                        if let book = names.listSource { listSource(book) }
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
        .foregroundStyle(N.cream)
        .background(Color(hex: today.tintRGB).ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .navigationDestination(item: $opened) { WaqarNameScreen(names: names, only: $0).waqarPage(.names) }
    }

    /// «مصدر الأسماء»: the book the list is from, at its end.
    private func listSource(_ book: WaqarNamesOfAllah.ListSource) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tr("مصدر الأسماء"))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(N.sand)
                .accessibilityAddTraits(.isHeader)
            Group {
                if let link = book.link {
                    Link(destination: link) { Text(verbatim: book.line).underline() }
                } else {
                    Text(verbatim: book.line)
                }
            }
            .font(.footnote)
            .foregroundStyle(N.soft)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .arabicContent()
        }
        .modifier(WaqarNameGlass())
        .padding(.top, 8)
        .accessibilityIdentifier("names.listSource")
    }

    private var search: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(N.soft).accessibilityHidden(true)
            TextField("", text: $query, prompt: Text(tr("ابحث عن اسم")).foregroundStyle(N.soft))
                .font(.callout)
                .autocorrectionDisabled()
                .accessibilityLabel(tr("ابحث عن اسم"))
                .accessibilityIdentifier("names.search")
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .background(N.glass, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous).strokeBorder(N.edge, lineWidth: 1) }
    }

    private func cell(_ entry: WaqarNamesOfAllah.Name, isToday: Bool) -> some View {
        Button { opened = entry } label: {
            Text(entry.name)
                .font(N.name(24))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(isToday ? N.forest : N.cream)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 74)
                .background(isToday ? N.cream : N.glass, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous).strokeBorder(N.edge, lineWidth: 1) }
                .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
