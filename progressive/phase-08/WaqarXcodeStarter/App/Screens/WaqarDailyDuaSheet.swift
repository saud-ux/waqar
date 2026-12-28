import Combine
import SwiftUI
import UIKit
import WaqarAudioPlaybackCore
import WaqarPresentationCore
import WaqarWords

/// D263: «دعاء اليوم», opened by tapping the widget (owner's design «أدعية الأسبوع»: «انا اعتمدت هذا»).
/// Seven days, the six before the tapped day and the tapped day, each with the dua the widget's rotation
/// gave it, computed live (the widget snapshot only holds today onward). Swipe or tap a day; «استمع»
/// recites the ayah alone, «انسخ» and «شارك» give the dua with its reference.
struct WaqarDailyDuaSheet: View {
    /// The tapped widget day, "yyyy-MM-dd" in the prayer location's time zone.
    let localDay: String

    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var listening: WaqarListening
    @ObservedObject private var listen = WaqarDuaListen.shared
    @Environment(\.dismiss) private var dismiss

    @State private var days: [WaqarDailyContent.WeekDay] = []
    @State private var todayKey = ""
    @State private var selected = 0
    @State private var scrolled: Int?
    @State private var copied = false
    @State private var notice: String?
    @State private var noticeToken = 0
    @State private var activity: WaqarDhikrActivity?

    private typealias C = WaqarDuaSheetColors

    var body: some View {
        VStack(spacing: 0) {
            topBar
            if !days.isEmpty {
                chips
                pager
                dots
                Text(tr("اسحب يمينًا ويسارًا للأيام الماضية"))
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                actions
            } else {
                Spacer()
            }
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .overlay(alignment: .bottom) { WaqarDuaSheetNotice(text: notice) }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .onAppear(perform: load)
        .onDisappear { listen.stop() }
        .onChange(of: scrolled) { _, new in
            guard let new, new != selected else { return }
            selected = new
        }
        .onChange(of: selected) { _, _ in
            // Another day stops the ayah playing (D263).
            listen.stop()
            copied = false
        }
        .onChange(of: listen.problem) { _, problem in
            if let problem { show(problem) }
        }
        .sheet(item: $activity) { WaqarDhikrActivitySheet(items: $0.items).ignoresSafeArea() }
    }

    // MARK: - Data

    private var zone: TimeZone { session.currentTimeZone }

    private func load() {
        guard days.isEmpty else { return }
        // The same list as the widget (D243 panel list included), read from the mushaf here.
        let duas = WaqarDailyContent.duas(verse: { library.verse($0) }, surahName: surahName,
                                          adhkar: WaqarContentCatalogs.sharedAdhkar)
        days = WaqarDailyContent.week(endingAt: localDay, now: Date(), timeZone: zone, duas: duas)
        todayKey = WaqarWidgetTimeline.dayString(Date(), timeZone: zone)
        selected = max(0, days.count - 1)
        scrolled = selected
    }

    private func surahName(_ number: Int) -> String? {
        WaqarWords.surah(number) ?? library.surah(number)?.nameArabic
    }

    private var current: WaqarDailyContent.WeekDay? { days.indices.contains(selected) ? days[selected] : nil }

    private func isToday(_ day: WaqarDailyContent.WeekDay) -> Bool { day.localDay == todayKey }

    private func reference(_ dua: WaqarDailyContent.Dua) -> String {
        WaqarDailyContent.sheetReference(dua, surahName: surahName)
    }

    private func weekday(_ date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.component(.weekday, from: date) - 1
    }

    private func shortName(_ day: WaqarDailyContent.WeekDay) -> String {
        if isToday(day) { return tr("اليوم") }
        let names = [tr("أحد"), tr("اثنين"), tr("ثلاثاء"), tr("أربعاء"), tr("خميس"), tr("جمعة"), tr("سبت")]
        return names[weekday(day.date)]
    }

    private func fullName(_ date: Date) -> String {
        let names = [tr("الأحد"), tr("الاثنين"), tr("الثلاثاء"), tr("الأربعاء"), tr("الخميس"), tr("الجمعة"), tr("السبت")]
        return names[weekday(date)]
    }

    /// The Hijri day the app shows elsewhere (Umm al-Qura with the saved offset, D29/D72).
    private func hijriDay(_ date: Date) -> Int { WaqarHijriCalendar(timeZone: zone).day(date).day }

    // MARK: - Top bar and days

    private var topBar: some View {
        ZStack {
            Text(tr("دعاء اليوم"))
                .font(.system(size: WaqarLook.text(15.5, .home), weight: .bold))
                .foregroundStyle(WaqarPalette.ink)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button(tr("إغلاق")) { dismiss() }
                    .font(.system(size: WaqarLook.text(14.5, .home), weight: .medium))
                    .foregroundStyle(WaqarPalette.forest)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(C.card, in: Capsule())
                    .overlay { Capsule().strokeBorder(C.rule, lineWidth: 1) }
                    .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("dua.sheet.close")
                Spacer()
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }

    private var chips: some View {
        HStack(spacing: 6) {
            ForEach(days.indices, id: \.self) { index in
                chip(index)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
    }

    private func chip(_ index: Int) -> some View {
        let day = days[index]
        let on = index == selected
        let hijri = WaqarArabic.digits(hijriDay(day.date))
        let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous)
        return Button {
            withAnimation(.snappy) { selected = index; scrolled = index }
        } label: {
            VStack(spacing: 0) {
                Text(shortName(day))
                    .font(.system(size: WaqarLook.text(11.5, .home), weight: .medium))
                    .foregroundStyle(on ? Color(hex: 0xDDEBDF) : WaqarPalette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(hijri)
                    .font(.system(size: WaqarLook.text(17, .home), weight: .bold))
                    .foregroundStyle(on ? Color.white : WaqarPalette.ink)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(on ? WaqarPalette.forest : C.chip, in: shape)
            .overlay {
                if isToday(day) && !on { shape.strokeBorder(WaqarPalette.forest, lineWidth: 1.5) }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(fullName(day.date) + " " + hijri)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("dua.sheet.day.\(index)")
    }

    // MARK: - Pages

    /// A horizontal paging scroll view: it follows the layout direction, so in Arabic earlier days sit to the right.
    private var pager: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(days.indices, id: \.self) { index in
                        page(index)
                            .containerRelativeFrame([.horizontal, .vertical])
                            .id(index)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $scrolled)
            .onAppear { proxy.scrollTo(selected) }
        }
        .frame(maxHeight: .infinity)
    }

    private func page(_ index: Int) -> some View {
        let day = days[index]
        let content = VStack(spacing: 14) {
            Text(isToday(day) ? tr("دعاء اليوم") : tr("دعاء {}", fullName(day.date)))
                .font(.system(size: WaqarLook.text(15, .home), weight: .bold))
                .foregroundStyle(C.heading)
            if let dua = day.dua {
                Text(dua.text)
                    .arabicContent()
                    .font(dua.isQuran ? .custom(WaqarQuranLibrary.fontName, size: 28, relativeTo: .title2)
                                      : .system(size: WaqarLook.text(23, .home), weight: .medium))
                    .foregroundStyle(WaqarPalette.ink)
                    .multilineTextAlignment(.center)
                    .lineSpacing(dua.isQuran ? 16 : 10)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .accessibilityIdentifier(index == selected ? "dua.detail.fullText" : "dua.sheet.text.\(index)")
                Text(reference(dua))
                    .font(.subheadline)
                    .foregroundStyle(WaqarPalette.muted)
                    .multilineTextAlignment(.center)
            } else {
                Text(tr("لا يتوفر دعاء موثّق لهذا اليوم بعد. افتح وقار لتحديث المحتوى."))
                    .foregroundStyle(WaqarPalette.muted)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        // A long dua at a large text size scrolls inside its page.
        return ViewThatFits(in: .vertical) {
            content.frame(maxHeight: .infinity)
            ScrollView(.vertical, showsIndicators: false) { content }
        }
    }

    private var dots: some View {
        HStack(spacing: 5) {
            ForEach(days.indices, id: \.self) { index in
                Capsule()
                    .fill(index == selected ? C.gold : C.rule)
                    .frame(width: index == selected ? 18 : 6, height: 6)
            }
        }
        .animation(.snappy, value: selected)
        .padding(.top, 4)
        .padding(.bottom, 12)
        .accessibilityHidden(true)
    }

    // MARK: - Listen, copy, share

    private var actions: some View {
        let dua = current?.dua
        let key = dua?.verse
        let canListen = key.map { WaqarDuaListen.source(for: $0, lastReciter: lastReciter) != nil } ?? false
        let playing = key != nil && listen.playing == key
        return HStack(spacing: 8) {
            if canListen, let key, WaqarLook.shows(.duaListen) {
                Button {
                    if playing { listen.stop() } else { Task { await listen.play(key, listening: listening) } }
                } label: {
                    actionLabel(playing ? tr("إيقاف") : tr("استمع"), symbol: playing ? "pause.fill" : "play.fill", on: playing)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("dua.sheet.play")
            }
            if WaqarLook.shows(.duaCopy) {
                Button {
                    guard let dua else { return }
                    UIPasteboard.general.string = WaqarDailyContent.sheetShareText(dua, reference: reference(dua))
                    copied = true
                    show(tr("نُسخ الدعاء"))
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(1.6))
                        copied = false
                    }
                } label: {
                    actionLabel(tr("انسخ"), symbol: copied ? "checkmark" : "doc.on.doc", on: false)
                }
                .buttonStyle(.plain)
                .disabled(dua == nil)
                .opacity(dua == nil ? 0.45 : 1)
                .accessibilityIdentifier("dua.sheet.copy")
            }
            if WaqarLook.shows(.duaShare) {
                Button {
                    guard let dua else { return }
                    activity = WaqarDhikrActivity(items: [WaqarDailyContent.sheetShareText(dua, reference: reference(dua))])
                } label: {
                    actionLabel(tr("شارك"), symbol: "square.and.arrow.up", on: false)
                }
                .buttonStyle(.plain)
                .disabled(dua == nil)
                .opacity(dua == nil ? 0.45 : 1)
                .accessibilityIdentifier("dua.sheet.share")
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
    }

    private func actionLabel(_ title: String, symbol: String, on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous)
        return HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: WaqarLook.text(15, .home), weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: WaqarLook.text(14, .home), weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(on ? Color.white : WaqarPalette.ink)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(on ? WaqarPalette.forest : C.card, in: shape)
        .overlay { shape.strokeBorder(on ? WaqarPalette.forest : C.rule, lineWidth: 1) }
        .contentShape(shape)
    }

    /// The reciter the user last listened to (D263).
    private var lastReciter: String? { listening.currentReciterKey ?? listening.resume?.reciterKey }

    private func show(_ text: String) {
        noticeToken += 1
        let token = noticeToken
        withAnimation(.snappy) { notice = text }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.8))
            guard token == noticeToken else { return }
            withAnimation(.snappy) { notice = nil }
        }
    }
}

/// D263: the design's colours (light / dark); the rest come from `WaqarPalette`.
private enum WaqarDuaSheetColors {
    static let chip = Color(light: 0xEFE7D7, dark: 0x28251F)
    static let card = Color(light: 0xFFFDF6, dark: 0x1D1B18)
    static let gold = Color(light: 0xB5873F, dark: 0xD9B56E)
    static let heading = Color(light: 0x254D32, dark: 0x9FC2A3)
    static let rule = WaqarPalette.ink.opacity(0.12)
}

/// «نُسخ الدعاء» and the like, for a moment at the foot of the sheet.
private struct WaqarDuaSheetNotice: View {
    let text: String?

    var body: some View {
        if let text {
            Text(text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(Color(red: 30 / 255, green: 36 / 255, blue: 32 / 255).opacity(0.92), in: Capsule())
                .padding(.bottom, 96)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityAddTraits(.isStaticText)
                .allowsHitTesting(false)
        }
    }
}

// MARK: - «استمع»: one ayah

/// D263: recites one ayah from a timed recording (`WaqarAyahTimings`): from its start to the next ayah's start,
/// or the surah's end. It has its own `WaqarRecitationPlayer`, so the grant checks (D28) apply and the app's
/// listening (its place, widgets and Lock Screen) is left as it was; that recitation is paused first.
@MainActor
final class WaqarDuaListen: ObservableObject {
    static let shared = WaqarDuaListen()

    /// The ayah being recited; nil when stopped.
    @Published private(set) var playing: WaqarVerseKey?
    /// Why the ayah could not play, for the sheet's notice.
    @Published private(set) var problem: String?

    private var transport: WaqarStartAtTransport?
    private var player: WaqarRecitationPlayer?
    private var subscriptions = Set<AnyCancellable>()
    private var stopAt: Double = 0
    private var stopTask: Task<Void, Never>?
    private var token = 0

    struct Source: Equatable {
        let track: WaqarAudioTrack
        let start: Double
        let end: Double
    }

    /// The last reciter's recording when it has this surah's timings, else the first reciter's that has them
    /// (in the panel's order, D243). Nil hides «استمع».
    static func source(for key: WaqarVerseKey, lastReciter: String?) -> Source? {
        let keys = [lastReciter].compactMap { $0 } + WaqarAudioStorage.reciters.map(\.ownerKey)
        for reciter in keys {
            guard let track = WaqarAudioGrantRegistry.track(reciterKey: reciter, surah: key.surah),
                  WaqarAudioGrantRegistry.grant(for: track) != nil,
                  let timing = WaqarAyahTimings.timings(reciterKey: reciter, moshaf: track.mushafID, surah: key.surah),
                  timing.starts.indices.contains(key.ayah - 1) else { continue }
            let start = Double(timing.starts[key.ayah - 1]) / 1000
            let end = Double(timing.starts.indices.contains(key.ayah) ? timing.starts[key.ayah] : timing.end) / 1000
            guard end > start else { continue }
            return Source(track: track, start: start, end: end)
        }
        return nil
    }

    func play(_ key: WaqarVerseKey, listening: WaqarListening) async {
        stop()
        problem = nil
        guard let source = Self.source(for: key,
                                       lastReciter: listening.currentReciterKey ?? listening.resume?.reciterKey) else { return }
        if listening.isPlaying { listening.player.pause() }
        token += 1
        let mine = token
        playing = key
        stopAt = source.end
        let (player, transport) = makePlayer()
        // As RecitationsView: a touch after the ayah's start.
        transport.startAt = source.start + 0.05
        let local = await listening.localURL(for: source.track)
        guard mine == token else { return }   // stopped while the download was looked up
        player.play(source.track, localURL: local)
    }

    func stop() {
        token += 1
        stopTask?.cancel()
        stopTask = nil
        if playing != nil { player?.stop() }
        playing = nil
    }

    /// Made at the first «استمع», then kept: one more transport for the app, not one per sheet opened.
    private func makePlayer() -> (WaqarRecitationPlayer, WaqarStartAtTransport) {
        if let player, let transport { return (player, transport) }
        let transport = WaqarStartAtTransport()
        let player = WaqarRecitationPlayer(transport: transport, grantProvider: WaqarAudioGrantRegistry.grant)
        // @Published emits the new value before it is stored, so only the emitted values are used.
        player.$position.sink { [weak self] seconds in self?.progressed(seconds) }.store(in: &subscriptions)
        player.$state.sink { [weak self] state in self?.stateChanged(state) }.store(in: &subscriptions)
        (self.player, self.transport) = (player, transport)
        return (player, transport)
    }

    /// The position comes every half second: near the end, a timer stops it on time.
    private func progressed(_ seconds: Double) {
        guard playing != nil, let player, player.state == .playing || player.state == .buffering else { return }
        var end = stopAt
        // Never to the file's very end: every player of the app hears that a recording ended.
        if player.duration > 0 { end = min(end, player.duration - 0.3) }
        let remaining = end - seconds
        if remaining <= 0.05 {
            stop()
        } else if remaining < 0.6, stopTask == nil {
            let mine = token
            stopTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(remaining))
                guard let self, !Task.isCancelled, mine == self.token else { return }
                self.stop()
            }
        }
    }

    private func stateChanged(_ state: WaqarRecitationPlayer.State) {
        guard playing != nil else { return }
        switch state {
        case .unavailable(let reason), .failed(let reason):
            problem = reason
            stop()
        case .finished:
            stop()
        default:
            break
        }
    }
}

/// The app's AVPlayer transport, holding playback until the recording is ready and then starting it at
/// `startAt`, so the recitation before the ayah is never heard.
@MainActor
final class WaqarStartAtTransport: WaqarAudioTransport {
    var onEvent: ((WaqarTransportEvent) -> Void)?
    var startAt: Double = 0
    private let inner = WaqarAVPlayerTransport()
    private var ready = false
    private var wantsPlay = false

    init() {
        inner.onEvent = { [weak self] event in self?.handle(event) }
    }

    func load(_ url: URL) {
        ready = false
        inner.load(url)
    }

    func play() {
        if ready { inner.play() } else { wantsPlay = true }
    }

    func pause() {
        wantsPlay = false
        inner.pause()
    }

    func stop() {
        ready = false
        wantsPlay = false
        inner.stop()
    }

    func seek(to seconds: Double) { inner.seek(to: seconds) }

    private func handle(_ event: WaqarTransportEvent) {
        onEvent?(event)
        guard case .ready = event, !ready else { return }
        ready = true
        inner.seek(to: startAt)
        if wantsPlay {
            wantsPlay = false
            inner.play()
        }
    }
}
