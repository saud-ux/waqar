import SwiftUI
import UIKit
import WaqarAudioCatalogCore
import WaqarAudioPlaybackCore
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// «فهرس المصحف المسموع» (owner-approved 2026-11-04, option هـ; prototype in
/// docs/design-proposals/2026-11-04-recitations/). The five owner-approved reciters stay in the
/// approved order as photo arches; the chosen one gets a card with «تابع» and «ابدأ من الفاتحة»
/// that shrinks to one line while the surahs scroll. Surahs are grouped by the juz they start in,
/// with search, «المنزّلة» and «جزء عمّ» filters, a juz index, «شغّل الجزء», and a full player
/// (repeat, sleep timer, previous/next). Availability still comes only from the bundled MP3Quran
/// snapshot and verified grants (D28); playback continues in the background (D63).
struct RecitationsView: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var listening: WaqarListening
    @EnvironmentObject private var router: WaqarRouter
    /// One playback session across Quran Home, reciters, favourites, downloads and this index.
    /// A second StateObject player would lose the active recitation on navigation.
    private var player: WaqarRecitationPlayer { listening.player }
    @State private var localURLs: [String: URL] = [:]
    @State private var downloading: Set<String> = []
    @State private var message: String?
    @AppStorage("waqar.recitations.reciter") private var selectedKey = "yasser_aldossary"
    /// Last surah played per reciter, as "key:surah" entries joined by ",".
    @AppStorage("waqar.recitations.last") private var lastPlayed = ""
    @State private var query = ""
    @State private var filter: RecitationFilter = .all
    @State private var compactHero = false
    /// D175: the photos move between the leading card and the row of the others.
    @Namespace private var photos
    @State private var showFullPlayer = false
    /// Surahs still to play after the current one («شغّل الجزء» and next/previous).
    @State private var queue: [Int] = []
    @State private var repeatOne = false
    @State private var sleep: SleepOption = .off
    @State private var sleepTask: Task<Void, Never>?
    /// D243: a panel photo that arrives is drawn at once.
    @ObservedObject private var pictures = WaqarPanelImages.shared
    /// The app-wide offline index is shared with WaqarListening as well.
    private var offline: WaqarOfflineAudioLibrary? { WaqarAudioStorage.offline }
    private typealias P = WaqarHorizonPalette

    /// Called by Quran Home tiles and the shared mini player.
    init(filter: RecitationFilter = .all, openPlayer: Bool = false) {
        _filter = State(initialValue: filter)
        _showFullPlayer = State(initialValue: openPlayer)
    }

    enum RecitationFilter: String, CaseIterable { case all, downloaded, amma }
    enum SleepOption: CaseIterable {
        case off, fifteen, thirty, endOfSurah
        var label: String {
            switch self {
            case .off: return tr("مؤقت الإيقاف")
            case .fifteen: return minutes == 15 ? tr("15 دقيقة") : WaqarArabic.count(minutes, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق")
            case .thirty: return minutes == 30 ? tr("30 دقيقة") : WaqarArabic.count(minutes, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق")
            case .endOfSurah: return tr("نهاية السورة")
            }
        }
        /// The panel can change both lengths (D267).
        var minutes: Int {
            switch self {
            case .fifteen: return Int(WaqarLook.number(.sleepShort))
            case .thirty: return Int(WaqarLook.number(.sleepLong))
            default: return 0
            }
        }
        var next: SleepOption {
            let all = Self.allCases
            return all[(all.firstIndex(of: self)! + 1) % all.count]
        }
    }

    /// D243: in the panel's order, as on every listening page.
    private var reciters: [ResolvedReciter] { WaqarAudioStorage.reciters }
    private var selected: ResolvedReciter? {
        reciters.first { $0.ownerKey == selectedKey && $0.status == .listed } ?? reciters.first { $0.status == .listed }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.4)
            surahIndex
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle(tr("التلاوات"))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { miniPlayer }
        .sheet(isPresented: $showFullPlayer) { fullPlayer }
        .task { await loadDownloads() }
        // Leaving the index must not stop playback from the Quran Home/shared player.
        .onAppear { router.presentPlayerHere = { showFullPlayer = true } }
        .onDisappear {
            sleepTask?.cancel()
            router.presentPlayerHere = nil
        }
        .onChange(of: player.state) { _, state in if state == .finished { playbackFinished() } }
        .alert(tr("تعذّر التنزيل"), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button(tr("حسنًا"), role: .cancel) { }
        } message: {
            Text(message ?? "")
        }
    }

    // MARK: - Header: reciter arches, card, search, filters

    /// D175 (owner, 2026-11-30, «ج٥ — المختار فوق»): the chosen reciter leads in the large card; the
    /// other reciters sit in one row under it. Tapping one of them moves its photo up into the card
    /// and the previous one's down into the row.
    private var header: some View {
        VStack(spacing: 10) {
            if let reciter = selected { hero(reciter) }
            HStack(alignment: .top, spacing: 4) {
                ForEach(reciters.filter { $0.ownerKey != selected?.ownerKey }, id: \.ownerKey) { reciter in
                    reciterArch(reciter)
                }
            }
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(P.muted).accessibilityHidden(true)
                TextField(tr("اسم السورة أو رقمها"), text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("recitations.search")
            }
            .font(.subheadline)
            .padding(.horizontal, 10)
            .frame(minHeight: 38)
            .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous))
            HStack(spacing: 6) {
                chip(tr("كل السور"), .all)
                chip(tr("المنزّلة"), .downloaded)
                chip(tr("جزء عمّ"), .amma)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .animation(.easeInOut(duration: 0.25), value: compactHero)
        .animation(.spring(response: 0.45, dampingFraction: 0.84), value: selectedKey)
    }

    /// Reciters added recently carry «جديد» for now (D175, D207).
    private static let newKeys: Set<String> = ["ali_jaber", "badr_alturki"]

    private func photo(_ key: String) -> Image? {
        WaqarPanelReciters.photo(key).map { Image(uiImage: $0) }
    }

    private func reciterArch(_ reciter: ResolvedReciter) -> some View {
        let listed = reciter.status == .listed
        let isSelected = listed && reciter.ownerKey == selected?.ownerKey
        return Button {
            guard listed else { return }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.84)) { selectedKey = reciter.ownerKey }
        } label: {
            VStack(spacing: 3) {
                ZStack {
                    if let image = photo(reciter.ownerKey) {
                        image.resizable().scaledToFill()
                    } else {
                        LinearGradient(colors: [Color(hex: 0xF4ECD8), Color(hex: 0xE7D7B2)], startPoint: .top, endPoint: .bottom)
                        Text(String(reciter.title.prefix(1)))
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Color(hex: 0x6E5530))
                    }
                }
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous)
                    .strokeBorder(isSelected ? P.gold : P.track, lineWidth: isSelected ? 2.5 : 1))
                .matchedGeometryEffect(id: "photo." + reciter.ownerKey, in: photos)
                .grayscale(listed ? 0 : 1)
                Text(shortName(reciter.title))
                    .font(.caption2.weight(isSelected ? .bold : .semibold))
                    .foregroundStyle(isSelected ? P.accent : P.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(listed ? surahs(reciter.availableSurahs.count) : tr("غير متاح"))
                    .font(.system(size: WaqarLook.text(9.5, .listening)))
                    .foregroundStyle(P.muted)
                if WaqarLook.shown.isNew(reciter.ownerKey, own: Self.newKeys.contains(reciter.ownerKey)) {
                    Text(tr("جديد"))
                        .font(.system(size: WaqarLook.text(8.5, .listening), weight: .bold))
                        .foregroundStyle(P.onAccent)
                        .padding(.horizontal, 6)
                        .background(P.accent, in: Capsule())
                }
            }
            .opacity(listed ? 1 : 0.5)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("{}، {}", reciter.title, availabilityText(reciter)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("reciter.\(reciter.ownerKey)")
    }

    private func surahs(_ count: Int) -> String {
        WaqarArabic.digits(count) + " " + WaqarArabic.unit(count, singular: "سورة", plural: "سور")
    }

    private func ayahs(_ count: Int) -> String {
        WaqarArabic.digits(count) + " " + WaqarArabic.unit(count, singular: "آية", plural: "آيات")
    }

    /// «الدوسري» from «ياسر الدوسري», «المنشاوي» from «محمد صديق المنشاوي»; «ابن X» for «… بن X».
    private func shortName(_ name: String) -> String {
        let parts = name.split(separator: " ")
        if WaqarWords.isArabic, parts.count >= 3, parts[parts.count - 2] == "بن" { return "ابن " + parts[parts.count - 1] }
        return parts.last.map(String.init) ?? name
    }

    @ViewBuilder private func hero(_ reciter: ResolvedReciter) -> some View {
        if compactHero { compactCard(reciter) } else { fullHero(reciter) }
    }

    /// The card once the surah list scrolls under it: a small player for this reciter's surah,
    /// with how much is left and a progress line (design option «هـ», 2026-11-19).
    private func compactCard(_ reciter: ResolvedReciter) -> some View {
        let current = player.currentTrackID.flatMap(trackFromID).flatMap { $0.reciterKey == reciter.ownerKey ? $0 : nil }
        let last = lastSurah(for: reciter)
        let surah = current?.surahNumber ?? last ?? firstSurah(reciter)
        // Where it stopped: the live player, else the saved resume point for this surah.
        let saved = listening.resume.flatMap { $0.reciterKey == reciter.ownerKey && $0.surah == surah ? $0 : nil }
        let position = current != nil ? player.position : (saved?.position ?? 0)
        let duration = current != nil ? player.duration : (saved?.duration ?? 0)
        let playing = current != nil && (player.state == .playing || player.state == .buffering || player.state == .loading)
        var subtitle = reciter.title
        if duration > 0, position > 0 { subtitle += tr(" · بقي {}", clock(max(0, duration - position))) }
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Group {
                    if let image = photo(reciter.ownerKey) {
                        image.resizable().scaledToFill()
                    } else {
                        LinearGradient(colors: [Color(hex: 0xF4ECD8), Color(hex: 0xE7D7B2)], startPoint: .top, endPoint: .bottom)
                    }
                }
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous))
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(library.surahTitle(surah))
                        .font(.custom(WaqarQuranLibrary.fontName, size: 18, relativeTo: .subheadline))
                        .lineLimit(1)
                    Text(subtitle).font(.caption).opacity(0.82).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    if current != nil {
                        switch player.state {
                        case .playing, .buffering, .loading: player.pause()
                        case .paused: player.resume()
                        default: play(surah)
                        }
                    } else if saved != nil {
                        remember(surah, for: reciter.ownerKey)
                        Task { await listening.resumeLast() }
                    } else {
                        play(surah)
                    }
                } label: {
                    Image(systemName: playing ? "pause.fill" : "play.fill")
                        .font(.system(size: WaqarLook.text(16, .listening), weight: .bold))
                        .foregroundStyle(Color(hex: 0x1A1407))
                        .frame(width: 44, height: 44)
                        .background(Color(hex: 0xD9B56E), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(playing ? tr("إيقاف مؤقت") : tr("تابع {}", plainName(surah)))
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 68)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(P.onHero.opacity(0.18))
                    Rectangle().fill(Color(hex: 0xD9B56E))
                        .frame(width: duration > 0 ? geo.size.width * min(1, position / duration) : 0)
                }
            }
            .frame(height: 4)
            .opacity(duration > 0 && position > 0 ? 1 : 0)
            .accessibilityHidden(true)
        }
        .foregroundStyle(P.onHero)
        .background(LinearGradient(colors: [P.heroTop, P.heroBottom], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recitations.reciterCard")
    }

    /// D175: laid out in one row, the reciter's photo beside the name, so the card leads the page.
    /// D137, option «ز» (owner, 2026-11-26): the reciter's own photo, blurred and darkened, as the
    /// card's ground (like the full player); the photo itself sharp in the middle, the name, and one
    /// gold button: «تابع: …» for the last surah, or «ابدأ الاستماع». «من الفاتحة» stays as a small
    /// link only when the last surah is another one, so the card never shows two buttons that say the
    /// same thing.
    private func fullHero(_ reciter: ResolvedReciter) -> some View {
        let last = lastSurah(for: reciter)
        let first = firstSurah(reciter)
        let image = photo(reciter.ownerKey)
        // D175: one row, the photo at the leading side and the name, count and button beside it.
        return HStack(spacing: 12) {
            Group {
                if let image {
                    image.resizable().scaledToFill()
                } else {
                    LinearGradient(colors: [Color(hex: 0xF4ECD8), Color(hex: 0xE7D7B2)], startPoint: .top, endPoint: .bottom)
                }
            }
            .frame(width: 84, height: 84)
            .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous)
                .strokeBorder(Color.white.opacity(0.6), lineWidth: 2))
            .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
            .matchedGeometryEffect(id: "photo." + reciter.ownerKey, in: photos)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(reciter.title).font(.title3.weight(.bold)).lineLimit(1).minimumScaleFactor(0.75)
                    if WaqarLook.shown.isNew(reciter.ownerKey, own: Self.newKeys.contains(reciter.ownerKey)) {
                        Text(tr("جديد"))
                            .font(.system(size: WaqarLook.text(9, .listening), weight: .bold))
                            .foregroundStyle(P.onAccent)
                            .padding(.horizontal, 7)
                            .background(P.accent, in: Capsule())
                    }
                }
                Text(tr("رواية حفص عن عاصم · {}", surahs(reciter.availableSurahs.count)))
                    .font(.caption).opacity(0.8)
                if let last {
                    heroButton(tr("تابع: {}", plainName(last)), primary: true) { play(last) }
                        .padding(.top, 7)
                    if last != first {
                        Button { play(first) } label: {
                            Text(tr("أو ابدأ من {}", plainName(first)))
                                .font(.caption.weight(.semibold))
                                .opacity(0.8)
                                .frame(minHeight: 26)
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    heroButton(tr("ابدأ الاستماع"), primary: true) { play(first) }
                        .padding(.top, 7)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(P.onHero)
        .padding(14)
        .frame(maxWidth: .infinity)
        .background {
            if let image {
                image.resizable().scaledToFill()
                    .blur(radius: 24)
                    .brightness(-0.3)
                    .saturation(1.15)
                    .overlay(Color.black.opacity(0.12))
            } else {
                LinearGradient(colors: [P.heroTop, P.heroBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recitations.reciterCard")
    }

    private func heroButton(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(primary ? "▶ " + title : title)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(minHeight: 32)
                .foregroundStyle(primary ? Color(hex: 0x1A1407) : P.onHero)
                .background(primary ? Color(hex: 0xD9B56E) : P.onHero.opacity(0.15), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func chip(_ title: String, _ value: RecitationFilter) -> some View {
        let on = filter == value
        return Button { filter = value } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .frame(minHeight: 32)
                .foregroundStyle(on ? P.onAccent : P.ink)
                .background(on ? P.accent : P.card, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: - Surah index by juz

    private struct JuzGroup: Identifiable {
        let juz: Int
        let surahs: [WaqarSurahInfo]
        var id: Int { juz }
    }

    private var groups: [JuzGroup] {
        guard let reciter = selected else { return [] }
        let matching = library.surahs.filter { surah in
            switch filter {
            case .all: break
            case .downloaded:
                guard let track = WaqarAudioGrantRegistry.track(reciterKey: reciter.ownerKey, surah: surah.number),
                      localURLs[track.id] != nil else { return false }
            case .amma: if surah.number < 78 { return false }
            }
            return matchesQuery(surah)
        }
        let byJuz = Dictionary(grouping: matching) { library.juz(forPage: $0.firstPage) }
        return byJuz.keys.sorted().map { JuzGroup(juz: $0, surahs: byJuz[$0] ?? []) }
    }

    private func matchesQuery(_ surah: WaqarSurahInfo) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return true }
        let western = String(q.map { ch -> Character in
            if let v = ch.wholeNumberValue, !ch.isASCII { return Character(String(v)) }
            return ch
        })
        if let number = Int(western) { return String(surah.number).hasPrefix(String(number)) }
        return WaqarSurahNames.searchable(surah.nameArabic).contains(WaqarSurahNames.searchable(q))
    }

    private func plainName(_ surah: Int) -> String { library.surahShortName(surah) }

    private var surahIndex: some View {
        ScrollViewReader { proxy in
            // The juz index is an overlay, not a ZStack sibling: as a sibling its 13 buttons set a
            // minimum height for the list, and with the full card and the mini player on a phone the
            // screen overflowed and slid the reciters up under the title (owner's screenshot, 2026-11-27).
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    // The card shrinks once this strip scrolls out of view (works on iOS 17).
                    Color.clear
                        .frame(height: 24)
                        .onAppear { compactHero = false }
                        .onDisappear { compactHero = true }
                    if groups.isEmpty {
                        Text(filter == .downloaded ? tr("لم تنزّل سورًا لهذا القارئ بعد. اضغط ↓ بجانب أي سورة.")
                                                   : tr("لا توجد سورة بهذا الاسم."))
                            .font(.subheadline).foregroundStyle(P.muted)
                            .frame(maxWidth: .infinity).padding(.vertical, 40)
                    }
                    ForEach(groups) { group in juzSection(group).id("juz-\(group.juz)") }
                }
                .padding(.leading, 30)
                .padding(.trailing, 14)
                .padding(.bottom, 16)
            }
            .overlay(alignment: .leading) { juzIndex(proxy) }
        }
    }

    private static let juzMarks = [1, 3, 5, 8, 10, 13, 15, 18, 20, 23, 25, 28, 30]

    /// When the list is short (full card, mini player, small phone), fewer marks; with no room, none.
    private func juzIndex(_ proxy: ScrollViewProxy) -> some View {
        ViewThatFits(in: .vertical) {
            juzMarksColumn(Self.juzMarks, proxy)
            juzMarksColumn([1, 10, 20, 30], proxy)
            Color.clear.frame(width: 28, height: 0)
        }
        .frame(maxHeight: .infinity)
    }

    private func juzMarksColumn(_ marks: [Int], _ proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 0) {
            ForEach(marks, id: \.self) { juz in
                Button {
                    // The first shown juz at or after the mark.
                    if let target = groups.map(\.juz).first(where: { $0 >= juz }) {
                        withAnimation(.easeInOut(duration: 0.3)) { proxy.scrollTo("juz-\(target)", anchor: .top) }
                    }
                } label: {
                    Text(WaqarArabic.digits(juz))
                        .font(.system(size: WaqarLook.text(10, .listening), weight: .semibold))
                        .foregroundStyle(P.muted)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("انتقل إلى الجزء {}", WaqarArabic.digits(juz)))
                if juz != marks.last { Spacer(minLength: 0) }
            }
        }
        .padding(.vertical, 10)
        .frame(width: 28)
    }

    private static let juzOrdinals = ["", "الأول", "الثاني", "الثالث", "الرابع", "الخامس", "السادس", "السابع", "الثامن",
        "التاسع", "العاشر", "الحادي عشر", "الثاني عشر", "الثالث عشر", "الرابع عشر", "الخامس عشر", "السادس عشر",
        "السابع عشر", "الثامن عشر", "التاسع عشر", "العشرون", "الحادي والعشرون", "الثاني والعشرون",
        "الثالث والعشرون", "الرابع والعشرون", "الخامس والعشرون", "السادس والعشرون", "السابع والعشرون",
        "الثامن والعشرون", "التاسع والعشرون", "الثلاثون"]

    private func juzSection(_ group: JuzGroup) -> some View {
        let reciter = selected
        let playable = group.surahs.filter { reciter?.offersSurah($0.number) == true && track(for: $0.number) != nil }
        let saved = group.surahs.filter { track(for: $0.number).map { localURLs[$0.id] != nil } ?? false }.count
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(tr("الجزء {}", (WaqarWords.isArabic && Self.juzOrdinals.indices.contains(group.juz) ? Self.juzOrdinals[group.juz] : WaqarArabic.digits(group.juz))))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(P.goldInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(P.goldSoft, in: RoundedRectangle(cornerRadius: WaqarLook.corner(8), style: .continuous))
                    .accessibilityAddTraits(.isHeader)
                Text(surahs(group.surahs.count)
                     + (saved > 0 ? tr(" · {} منزّلة", WaqarArabic.digits(saved)) : ""))
                    .font(.caption2).foregroundStyle(P.muted)
                Spacer(minLength: 4)
                if let first = playable.first {
                    Button {
                        play(first.number, then: playable.dropFirst().map(\.number))
                    } label: {
                        Label(tr("شغّل الجزء"), systemImage: "play.fill").font(.caption2.weight(.bold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(P.accent)
                    .frame(minHeight: 32)
                }
            }
            .padding(.top, 14)
            VStack(spacing: 0) {
                ForEach(Array(group.surahs.enumerated()), id: \.element.number) { index, surah in
                    surahRow(surah)
                    if index < group.surahs.count - 1 { Divider().padding(.leading, 12).opacity(0.5) }
                }
            }
            .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
        }
    }

    private func track(for surah: Int) -> WaqarAudioTrack? {
        guard let reciter = selected, reciter.offersSurah(surah) else { return nil }
        return WaqarAudioGrantRegistry.track(reciterKey: reciter.ownerKey, surah: surah)
    }

    private func surahRow(_ surah: WaqarSurahInfo) -> some View {
        let track = track(for: surah.number)
        let current = track.map(isCurrent) ?? false
        let title = library.surahTitle(surah.number)
        return HStack(spacing: 10) {
            Text(WaqarArabic.digits(surah.number))
                .font(.system(size: WaqarLook.text(11, .listening), weight: .bold))
                .foregroundStyle(P.goldInk)
                .frame(width: 30, height: 30)
                .background(P.goldSoft, in: WaqarOctagon())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.custom(WaqarQuranLibrary.fontName, size: 17, relativeTo: .body))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(ayahs(surah.ayahCount)
                     + tr(" · ص {}", WaqarArabic.digits(surah.firstPage))
                     + (track == nil ? tr(" · غير مسجّلة لهذا القارئ") : ""))
                    .font(.caption2)
                    .foregroundStyle(P.muted)
            }
            Spacer(minLength: 4)
            if let track {
                // No gaps between the three, so the surah name keeps its room on narrow phones.
                HStack(spacing: 0) {
                    favoriteButton(surah.number, title: title)
                    downloadButton(track, title: title)
                    playButton(track, title: title)
                }
            }
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(current ? P.soft : Color.clear)
        .opacity(track == nil ? 0.45 : 1)
    }

    private func availabilityText(_ reciter: ResolvedReciter) -> String {
        switch reciter.status {
        case .listed:
            return tr("رواية حفص عن عاصم · {} متاحة", surahs(reciter.availableSurahs.count))
        case .missingFromCatalog:
            return tr("غير متوفر في المصدر — لم نعثر على تسجيلات موثّقة لهذا القارئ")
        default:
            return tr("بيانات المصدر غير مكتملة")
        }
    }

    private func isCurrent(_ track: WaqarAudioTrack) -> Bool { player.currentTrackID == track.id }

    private func playButton(_ track: WaqarAudioTrack?, title: String) -> some View {
        let playing = track.map { isCurrent($0) && (player.state == .playing || player.state == .buffering || player.state == .loading) } ?? false
        return Button {
            guard let track else { return }
            if isCurrent(track) {
                switch player.state {
                case .playing, .buffering, .loading: player.pause()
                case .paused: player.resume()
                default: player.play(track, localURL: localURLs[track.id])
                }
            } else {
                play(track.surahNumber)
            }
        } label: {
            Image(systemName: playing ? "pause.circle.fill" : "play.circle")
                .font(.title3)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .foregroundStyle(track == nil ? P.muted : P.accent)
        .disabled(track == nil)
        .accessibilityLabel(playing ? tr("إيقاف مؤقت {}", title) : tr("تشغيل {}", title))
        .accessibilityValue(track == nil ? tr("غير متاح: بانتظار إذن البث المكتوب من المصدر") : "")
    }

    /// D236: marks the surah for «المفضلة» (`RecitationFavoritesView`), as on Android.
    private func favoriteButton(_ surah: Int, title: String) -> some View {
        let marked = listening.isFavorite(surah)
        return Button { listening.toggleFavorite(surah) } label: {
            Image(systemName: marked ? "heart.fill" : "heart")
                .font(.title3)
                .foregroundStyle(marked ? P.gold : P.muted)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(marked ? tr("إزالة {} من المفضلة", title) : tr("إضافة {} إلى المفضلة", title))
        .accessibilityIdentifier("recitations.favorite.\(surah)")
    }

    @ViewBuilder private func downloadButton(_ track: WaqarAudioTrack, title: String) -> some View {
        if downloading.contains(track.id) {
            ProgressView()
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel(tr("جارٍ تنزيل {}", title))
        } else if localURLs[track.id] != nil {
            Menu {
                Button(tr("حذف التنزيل"), role: .destructive) { Task { await delete(track) } }
            } label: {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(P.accent)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(tr("{} منزّلة، اضغط للحذف", title))
        } else {
            Button { Task { await download(track) } } label: {
                Image(systemName: "arrow.down.circle")
                    .font(.title3)
                    .foregroundStyle(P.muted)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .disabled(offline == nil)
            .accessibilityLabel(tr("تنزيل {} للاستماع دون اتصال", title))
        }
    }

    // MARK: - Mini player

    @ViewBuilder private var miniPlayer: some View {
        if !WaqarTabAccessory.isAvailable, let id = player.currentTrackID, let track = trackFromID(id) {
            VStack(spacing: 6) {
                if player.duration > 0 {
                    ProgressView(value: min(player.position, player.duration), total: player.duration)
                        .tint(P.accent)
                        .accessibilityLabel(tr("موضع التلاوة"))
                }
                HStack(spacing: 10) {
                    Button { showFullPlayer = true } label: {
                        HStack(spacing: 10) {
                            reciterThumb(track.reciterKey, width: 34, height: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(library.surahTitle(track.surahNumber))
                                    .font(.custom(WaqarQuranLibrary.fontName, size: 16, relativeTo: .subheadline))
                                Text(statusLine(track)).font(.caption).foregroundStyle(P.muted).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(tr("يفتح شاشة التشغيل الكاملة"))
                    .accessibilityIdentifier("recitation.openFullPlayer")
                    if case .failed = player.state {
                        Button(tr("إعادة المحاولة")) { player.retry() }.font(.caption.weight(.semibold))
                    } else {
                        Button {
                            if player.state == .paused { player.resume() } else { player.pause() }
                        } label: {
                            Image(systemName: player.state == .paused ? "play.fill" : "pause.fill")
                                .foregroundStyle(P.onAccent)
                                .frame(width: 40, height: 40)
                                .background(P.accent, in: Circle())
                        }
                        .accessibilityLabel(player.state == .paused ? tr("متابعة") : tr("إيقاف مؤقت"))
                    }
                    Button { stopAll() } label: {
                        Image(systemName: "xmark").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(tr("إيقاف التلاوة"))
                }
            }
            .foregroundStyle(P.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.regularMaterial)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("recitation.miniPlayer")
        }
    }

    @ViewBuilder private func reciterThumb(_ key: String, width: CGFloat, height: CGFloat) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: width / 2, bottomLeadingRadius: width / 5,
                                           bottomTrailingRadius: width / 5, topTrailingRadius: width / 2, style: .continuous)
        Group {
            if let image = photo(key) {
                image.resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Color(hex: 0xF4ECD8), Color(hex: 0xE7D7B2)], startPoint: .top, endPoint: .bottom)
            }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .accessibilityHidden(true)
    }

    // MARK: - Full player

    private var fullPlayer: some View {
        let track = player.currentTrackID.flatMap(trackFromID)
        let name = track.flatMap { t in reciters.first { $0.ownerKey == t.reciterKey }?.title } ?? ""
        let surah = track.flatMap { library.surah($0.surahNumber) }
        let timing = track.flatMap { WaqarAyahTimings.timings(reciterKey: $0.reciterKey, moshaf: $0.mushafID, surah: $0.surahNumber) }
        return VStack(spacing: 16) {
                HStack {
                    Text(name).font(.footnote.weight(.semibold))
                    Spacer()
                    Text(tr("رواية حفص عن عاصم")).font(.footnote)
                }
                .opacity(0.85)
                .padding(.top, 8)
                if let key = track?.reciterKey {
                    // Smaller when the verses follow the recitation, so they get the room.
                    let width: CGFloat = timing == nil ? 150 : 96
                    reciterThumb(key, width: width, height: width * 1.17)
                        .overlay(UnevenRoundedRectangle(topLeadingRadius: width / 2, bottomLeadingRadius: width / 5,
                                                        bottomTrailingRadius: width / 5, topTrailingRadius: width / 2, style: .continuous)
                            .strokeBorder(Color(hex: 0xD9B56E), lineWidth: 3))
                        .shadow(color: .black.opacity(0.35), radius: 16, y: 10)
                }
                if let surah {
                    VStack(spacing: 2) {
                        Text(library.surahTitle(surah.number))
                            .font(.custom(WaqarQuranLibrary.fontName, size: 28, relativeTo: .title))
                        Text(tr("{} · من الصفحة {}", ayahs(surah.ayahCount), WaqarArabic.digits(surah.firstPage)))
                            .font(.caption).opacity(0.8)
                    }
                    if let timing {
                        liveVerses(surah.number, timing: timing)
                    } else {
                        openingCard(surah.number)
                    }
                }
                VStack(spacing: 4) {
                    if player.duration > 0 {
                        Slider(value: Binding(get: { min(player.position, player.duration) }, set: { player.seek(to: $0) }),
                               in: 0...max(player.duration, 1))
                            .tint(Color(hex: 0xD9B56E))
                            .accessibilityLabel(tr("موضع التلاوة"))
                        HStack {
                            Text(clock(player.position))
                            Spacer()
                            Text("-" + clock(max(0, player.duration - player.position)))
                        }
                        .font(.caption2.monospacedDigit()).opacity(0.75)
                    } else if let track {
                        Text(statusLine(track)).font(.caption).opacity(0.8)
                    }
                }
                // D135, option «د» made compact (owner, 2026-11-26): one row of five — previous surah,
                // 5 s back, play, 5 s forward, next surah — and under it two small labelled pills,
                // repeat and the sleep timer, so the verses get the room.
                HStack {
                    Button { step(-1) } label: { Image(systemName: "backward.end.fill").frame(width: 40, height: 40) }
                        .accessibilityLabel(tr("السورة السابقة"))
                    Spacer(minLength: 0)
                    Button { player.seek(to: player.position - 5) } label: {
                        Image(systemName: "gobackward.5").frame(width: 40, height: 40)
                    }
                    .disabled(player.duration <= 0)
                    .accessibilityLabel(tr("رجوع ٥ ثوانٍ"))
                    .accessibilityIdentifier("player.back5")
                    Spacer(minLength: 0)
                    Button {
                        switch player.state {
                        case .paused: player.resume()
                        case .finished, .idle: if let surah = track?.surahNumber { play(surah) }
                        default: player.pause()
                        }
                    } label: {
                        Image(systemName: player.state == .paused || player.state == .finished ? "play.fill" : "pause.fill")
                            .font(.title3)
                            .foregroundStyle(P.heroBottom)
                            .frame(width: 54, height: 54)
                            .background(Color(hex: 0xFFF9EC), in: Circle())
                    }
                    .accessibilityLabel(player.state == .paused ? tr("متابعة") : tr("إيقاف مؤقت"))
                    Spacer(minLength: 0)
                    Button { player.seek(to: player.position + 5) } label: {
                        Image(systemName: "goforward.5").frame(width: 40, height: 40)
                    }
                    .disabled(player.duration <= 0)
                    .accessibilityLabel(tr("تقديم ٥ ثوانٍ"))
                    .accessibilityIdentifier("player.forward5")
                    Spacer(minLength: 0)
                    Button { step(1) } label: { Image(systemName: "forward.end.fill").frame(width: 40, height: 40) }
                        .accessibilityLabel(tr("السورة التالية"))
                }
                .font(.title3)
                .padding(.horizontal, 6)
                .environment(\.layoutDirection, .leftToRight)
                HStack(spacing: 10) {
                    playerPill(repeatOne ? tr("تكرار السورة") : tr("تكرار"), symbol: repeatOne ? "repeat.1" : "repeat", on: repeatOne) {
                        repeatOne.toggle()
                    }
                    .accessibilityLabel(repeatOne ? tr("إيقاف تكرار السورة") : tr("تكرار السورة"))
                    if WaqarLook.shows(.sleepTimer) {
                        playerPill(sleep == .off ? tr("مؤقت") : tr("يتوقف بعد {}", sleep.label),
                                   symbol: sleep == .off ? "moon" : "moon.fill", on: sleep != .off) {
                            setSleep(sleep.next)
                        }
                        .accessibilityLabel(tr("مؤقت الإيقاف"))
                        .accessibilityValue(sleep == .off ? tr("متوقف") : sleep.label)
                    }
                }
                Spacer(minLength: 0)
        }
        .foregroundStyle(P.onHero)
        .padding(.horizontal, 22)
        .padding(.top, 18)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // A background, not a ZStack layer: the filled photo must never widen the screen's layout.
        .background {
            ZStack {
                if let key = track?.reciterKey, let image = photo(key) {
                    image.resizable().scaledToFill().blur(radius: 30).brightness(-0.35).saturation(1.1)
                } else {
                    LinearGradient(colors: [P.heroTop, P.heroBottom], startPoint: .top, endPoint: .bottom)
                }
                Color.black.opacity(0.15)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("recitation.fullPlayer")
    }

    /// The surah with the recitation, flowing like a mushaf page (owner's choice, 2026-11-19), from
    /// published per-ayah timings only. Each ayah is appended when the reciter reaches it and the
    /// ones already recited stay exactly where they are: the text is start-aligned, so adding an
    /// ayah never moves the words before it. The ayah being recited has a gold highlight; tapping a
    /// recited ayah plays from it.
    private func liveVerses(_ surah: Int, timing: WaqarAyahTimings.Surah) -> some View {
        let current = WaqarAyahTimings.ayah(at: player.position, in: timing)
        return ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 6) {
                    Text(library.surahTitle(surah))
                        .font(.custom(WaqarQuranLibrary.fontName, size: 16, relativeTo: .footnote))
                        .foregroundStyle(Color(hex: 0x6E5530))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 2)
                        .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(8)).stroke(Color(hex: 0xD9C9AA), lineWidth: 1.5))
                    if library.shouldShowBasmalaHeading(beforeSurah: surah), let basmala = library.basmalaHeading {
                        Text(basmala).font(.custom(WaqarQuranLibrary.fontName, size: 20, relativeTo: .body))
                    }
                    if let current {
                        Text(recitedText(surah, through: current))
                            .font(.custom(WaqarQuranLibrary.fontName, size: 21, relativeTo: .body))
                            .lineSpacing(10)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .tint(Color(hex: 0x16302A))
                            .environment(\.openURL, OpenURLAction { url in
                                guard url.scheme == "waqar-ayah", let ayah = Int(url.lastPathComponent),
                                      timing.starts.indices.contains(ayah - 1) else { return .discarded }
                                player.seek(to: Double(timing.starts[ayah - 1]) / 1000 + 0.05)
                                if player.state == .paused { player.resume() }
                                return .handled
                            })
                            .accessibilityLabel(recitedSpoken(surah, through: current))
                            .accessibilityHint(tr("اضغط آية لتشغيل التلاوة منها"))
                    } else {
                        Text(tr("تظهر كل آية حين يبدأ القارئ بها"))
                            .font(.caption).foregroundStyle(Color(hex: 0x5A6F68))
                    }
                    Color.clear.frame(height: 1).id("live-end")
                }
                .foregroundStyle(Color(hex: 0x16302A))
                .padding(14)
            }
            // No bottom anchor: it pushed a short passage (the first ayahs) to the card's foot and left
            // the top empty (owner, 2026-11-26). Text starts at the top; once it outgrows the card,
            // scrolling to the end keeps the verse being recited in view.
            .onAppear { DispatchQueue.main.async { proxy.scrollTo("live-end", anchor: .bottom) } }
            .onChange(of: current) { _, _ in
                withAnimation(.easeInOut(duration: 0.5)) { proxy.scrollTo("live-end", anchor: .bottom) }
            }
        }
        .frame(maxHeight: .infinity)
        .background(Color(hex: 0xFFFDF6), in: RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous).strokeBorder(Color(hex: 0xE7D7B2), lineWidth: 1.5))
        .environment(\.colorScheme, .light)
        .accessibilityIdentifier("recitation.liveVerses")
    }

    /// Ayahs 1 through `current` as one paragraph; each ayah is a link (tap to play from it) and the
    /// current one carries the gold highlight.
    private func recitedText(_ surah: Int, through current: Int) -> AttributedString {
        var text = AttributedString()
        for ayah in 1...current {
            guard let verse = library.verse(WaqarVerseKey(surah: surah, ayah: ayah)) else { continue }
            var part = AttributedString(WaqarQuranLibrary.displayText(verse.uthmaniText))
            part.link = URL(string: "waqar-ayah://ayah/\(ayah)")
            if ayah == current { part.backgroundColor = Color(hex: 0xD9B56E).opacity(0.38) }
            text += part
            text += AttributedString(" ")
        }
        return text
    }

    private func recitedSpoken(_ surah: Int, through current: Int) -> String {
        (1...current).compactMap { library.verse(WaqarVerseKey(surah: surah, ayah: $0))?.imlaeiText }.joined(separator: "، ")
    }

    /// The surah's opening in the official text: the Basmala heading (not for al-Tawbah) and ayah 1.
    @ViewBuilder private func openingCard(_ surah: Int) -> some View {
        let first = library.verse(WaqarVerseKey(surah: surah, ayah: 1))
        VStack(spacing: 4) {
            Text(library.surahTitle(surah))
                .font(.custom(WaqarQuranLibrary.fontName, size: 15, relativeTo: .footnote))
                .foregroundStyle(Color(hex: 0x6E5530))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 2)
                .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(8)).stroke(Color(hex: 0xD9C9AA), lineWidth: 1.5))
            if library.shouldShowBasmalaHeading(beforeSurah: surah), let basmala = library.basmalaHeading {
                Text(basmala).font(.custom(WaqarQuranLibrary.fontName, size: 17, relativeTo: .body))
            }
            if let first {
                Text(WaqarQuranLibrary.displayText(first.uthmaniText)).arabicContent()
                    .font(.custom(WaqarQuranLibrary.fontName, size: 17, relativeTo: .body))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
            }
        }
        .foregroundStyle(Color(hex: 0x16302A))
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Color(hex: 0xFFFDF6), in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
        .environment(\.colorScheme, .light)
    }

    // MARK: - Playback flow

    private func firstSurah(_ reciter: ResolvedReciter) -> Int {
        reciter.availableSurahs.first { WaqarAudioGrantRegistry.track(reciterKey: reciter.ownerKey, surah: $0) != nil } ?? 1
    }

    private func lastSurah(for reciter: ResolvedReciter) -> Int? {
        lastPlayed.split(separator: ",").compactMap { entry -> Int? in
            let parts = entry.split(separator: ":")
            guard parts.count == 2, parts[0] == reciter.ownerKey, let n = Int(parts[1]), reciter.offersSurah(n) else { return nil }
            return n
        }.first
    }

    private func remember(_ surah: Int, for key: String) {
        var entries = lastPlayed.split(separator: ",").map(String.init).filter { !$0.hasPrefix(key + ":") }
        entries.append(key + ":" + String(surah))
        lastPlayed = entries.joined(separator: ",")
    }

    /// Plays a surah of the selected reciter; `then` queues the next ones («شغّل الجزء»).
    private func play(_ surah: Int, then next: [Int] = []) {
        guard let reciter = selected, let track = track(for: surah) else { return }
        queue = next
        remember(surah, for: reciter.ownerKey)
        player.play(track, localURL: localURLs[track.id])
    }

    private func step(_ direction: Int) {
        guard let reciter = selected, let id = player.currentTrackID, let current = trackFromID(id) else { return }
        let ordered = reciter.availableSurahs.filter { track(for: $0) != nil }
        guard let index = ordered.firstIndex(of: current.surahNumber) else { return }
        let target = index + direction
        guard ordered.indices.contains(target) else { return }
        play(ordered[target])
    }

    private func playbackFinished() {
        if sleep == .endOfSurah { setSleep(.off); return }
        if repeatOne, let id = player.currentTrackID, let track = trackFromID(id) {
            player.play(track, localURL: localURLs[track.id])
            return
        }
        if let next = queue.first { play(next, then: Array(queue.dropFirst())) }
    }

    private func setSleep(_ option: SleepOption) {
        sleep = option
        sleepTask?.cancel()
        let minutes = Double(option.minutes)
        guard minutes > 0 else { return }
        sleepTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(minutes * 60 * 1_000_000_000))
            guard !Task.isCancelled else { return }
            player.pause()
            sleep = .off
        }
    }

    private func stopAll() {
        queue = []
        setSleep(.off)
        player.stop()
    }

    private func statusLine(_ track: WaqarAudioTrack) -> String {
        let name = WaqarAudioStorage.reciterName(track.reciterKey)
        switch player.state {
        case .loading, .buffering: return tr("{} · جارٍ التحميل…", name)
        case .paused: return tr("{} · متوقفة مؤقتًا", name)
        case .finished: return tr("{} · انتهت", name)
        case .failed(let reason), .unavailable(let reason): return reason
        default:
            guard player.duration > 0 else { return name }
            return name + " · " + clock(player.position) + " / " + clock(player.duration)
        }
    }

    /// A small labelled pill under the transport row (repeat, sleep timer); gold when on.
    private func playerPill(_ title: String, symbol: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(on ? Color(hex: 0xD9B56E) : P.onHero)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.white.opacity(on ? 0.16 : 0.10), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func clock(_ seconds: Double) -> String {
        let total = Int(seconds.rounded(.down))
        return WaqarArabic.digits(String(format: "%d:%02d", total / 60, total % 60))
    }

    // MARK: - Downloads

    private func trackFromID(_ id: String) -> WaqarAudioTrack? {
        let parts = id.components(separatedBy: "__")
        guard parts.count == 3, let surah = Int(parts[2]) else { return nil }
        return WaqarAudioGrantRegistry.track(reciterKey: parts[0], surah: surah)
    }

    private func loadDownloads() async {
        guard let offline else { return }
        var found: [String: URL] = [:]
        for recording in await offline.savedRecordings() {
            guard let track = trackFromID(recording.trackID),
                  let url = try? await offline.localPlaybackURL(track: track, grant: WaqarAudioGrantRegistry.grant(for: track))
            else { continue }
            found[track.id] = url
        }
        localURLs = found
    }

    private func download(_ track: WaqarAudioTrack) async {
        guard let offline else { return }
        downloading.insert(track.id)
        defer { downloading.remove(track.id) }
        let grant = WaqarAudioGrantRegistry.grant(for: track)
        do {
            try await offline.download(track: track, grant: grant)
            if let url = try await offline.localPlaybackURL(track: track, grant: grant) { localURLs[track.id] = url }
        } catch {
            message = tr("تحقّق من الاتصال ثم أعد المحاولة.")
        }
    }

    private func delete(_ track: WaqarAudioTrack) async {
        guard let offline else { return }
        if isCurrent(track) { player.stop() }
        try? await offline.delete(trackID: track.id)
        localURLs[track.id] = nil
    }
}

/// Eight-sided frame for surah numbers, as in the mushaf index.
struct WaqarOctagon: Shape {
    func path(in rect: CGRect) -> Path {
        let c = min(rect.width, rect.height) * 0.3
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + c, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - c, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + c))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
        p.addLine(to: CGPoint(x: rect.maxX - c, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + c, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - c))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c))
        p.closeSubpath()
        return p
    }
}
