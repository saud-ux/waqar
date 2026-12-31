import SwiftUI
import WaqarAdhkarCore
import WaqarLocalStateCore
import WaqarPresentationCore
import WaqarPrayerCore
import WaqarQuranCore
import WaqarWords

/// WAQAR Home — the owner's approved 2026-11-06 Arabic RTL layout, developed on 2026-11-10 (D45,
/// mockup in docs/design-proposals/2026-11-10-home-evolution/time-fonts.html, option 3): the next
/// prayer and its countdown sit on the photo's sky, the city and date in the top corner, coloured
/// shortcut tiles, a «يومك» section, Western digits and the Rubik time face.
/// This is a presentation-only replacement of the old Ufuq Home screen.
/// Existing prayer/Quran/adhkar/session logic, all other tabs and every WidgetKit kind stay unchanged.
/// The supplied concept picture is a visual reference, not a source of fictitious prayer times.
struct HomeScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var tab: WaqarTab

    @State private var showCityPicker = false
    @State private var showNotifications = false
    @State private var showPrayerTimes = false
    /// D266: «اسم اليوم», from its square or its reminder.
    @State private var showName = false
    /// D289: «حديث اليوم», its page and its card to share.
    @State private var showHadith = false
    @State private var showHadithShare = false
    /// The next prayer's green in the strip of times.
    @Namespace private var strip
    /// The khatma's ring as it is drawn: it fills to the new pages when Home is seen again (D290).
    @State private var khatmaShown = 0.0
    /// The card a page opens out of.
    @Namespace private var zad
    @State private var selectedTimeID: String?
    /// True once the page has scrolled under the status bar; only then does the status bar get
    /// its own page-coloured backing. At rest the hero's sky runs up behind the clock.
    @State private var heroUnderStatusBar = false
    @Environment(\.colorScheme) private var colorScheme
    /// Frames are captured only for the owner's approved Home shortcut and tab animations (D20).
    @State private var revealFrames = WaqarFrameBox()
    /// D223: bumped when the owner's Home photos change, so the hero reads them again.
    @State private var ownersPhotoRevision = 0
    /// D240: the control panel's order, hidden cards, switches and announcement; its defaults are Home as it was.
    @ObservedObject private var panel = WaqarPanel.shared
    /// D242: a new Home photo published while the app is open shows at once.
    @ObservedObject private var live = WaqarLive.shared
    /// D267: «أسماء الله الحسنى» as the owner has it now.
    @ObservedObject private var names = WaqarNames.shared
    /// D289: «حديث اليوم», when it shows.
    @ObservedObject private var hadiths = WaqarHadiths.shared
    /// Read so that the cards' photos change with «زيتوني», which the phone's own dark look does not tell.
    @AppStorage(WaqarAppearance.key) private var appearance = WaqarAppearance.standard.rawValue
    /// D237: «صارت المواقيت حسب …» for a moment after a city is chosen.
    @State private var cityToast: String?

    private typealias C = WaqarApprovedHomeColors

    private var timeZone: TimeZone { session.currentTimeZone }

    /// Friday in the prayer location's time zone.
    private var isFriday: Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.weekday, from: session.clock) == 6
    }

    private var notificationsAllowed: Bool {
        switch session.notificationAuthorization {
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    private var localHour: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.hour, from: session.clock)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    hero
                    VStack(spacing: 12) {
                        let layout = panel.config.homeLayout
                        if let layout, layout.followsList {
                            // D243: the panel lists the top of Home too, so everything below the photo follows it.
                            let hasVerse = layout.items.contains { $0.id == "verse" }
                            ForEach(layout.items) { item in
                                homeItem(item, layout: layout)
                                if !hasVerse, item.id == "progress" { zadSection(verse: false) }
                            }
                        } else {
                            prayerTimesStrip
                                .padding(.top, -38)
                            ramadanCard
                            quickActions
                            // D240: the cards in the control panel's order, without the hidden ones (D243: and the owner's cards).
                            let dayItems = layout?.items ?? panel.config.homeSections.map(WaqarHomeItem.section)
                            let hasVerse = dayItems.contains { $0.id == "verse" }
                            if !dayItems.isEmpty || panel.announcement != nil {
                                yourDayTitle
                            }
                            if let notice = panel.announcement {
                                announcementCard(notice)
                            }
                            ForEach(dayItems) { item in
                                homeItem(item, layout: nil)
                                // The name and the hadith stay when the owner took the verse away.
                                if !hasVerse, item.id == "progress" { zadSection(verse: false) }
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 18)
                }
            }
            .coordinateSpace(.named(Self.scrollSpace))
            .background(C.page.ignoresSafeArea())
            .overlay(alignment: .bottom) {
                if let cityToast {
                    cityToastView(cityToast)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .onChange(of: session.cityChoiceCount) { showCityToast() }
            // Behind the status bar once the hero scrolls under it: the page colour fading into the
            // photo instead of a hard band across it (owner, 2026-11-26). D190: at rest in dark mode
            // the hero's own evening sky is dark enough for the bar's white text, so no band.
            .overlay(alignment: .top) {
                GeometryReader { geo in
                    let top = geo.safeAreaInsets.top
                    LinearGradient(stops: [.init(color: C.page, location: 0),
                                           .init(color: C.page.opacity(0.9), location: top / (top + 44)),
                                           .init(color: C.page.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: top + 44)
                        .offset(y: -top)
                }
                .frame(height: 0)
                .opacity(heroUnderStatusBar ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            // D122: Home uses the same native tab bar as every other tab (no custom floating bar).
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showPrayerTimes) {
                PrayerTimesSettingsView().waqarPage(.prayer)
            }
            .navigationDestination(isPresented: $showName) {
                if let list = names.shown {
                    WaqarNameScreen(names: list, only: nil).waqarPage(.names).waqarZoomTarget("name", in: zad, isOn: !reduceMotion)
                }
            }
            .navigationDestination(isPresented: $showHadith) {
                if let list = hadiths.shown {
                    WaqarHadithScreen(list: list, only: nil).waqarPage(.names).waqarZoomTarget("hadith", in: zad, isOn: !reduceMotion)
                }
            }
            .navigationDestination(isPresented: $showHadithShare) {
                if let hadith = hadithOfDay { WaqarHadithShareScreen(hadith: hadith).waqarPage(.share) }
            }
            .onChange(of: router.nameRequest, initial: true) { _, wanted in
                guard wanted else { return }
                router.nameRequest = false
                showName = names.shown != nil
            }
            .onChange(of: router.hadithRequest, initial: true) { _, wanted in
                guard wanted else { return }
                router.hadithRequest = false
                showHadith = hadiths.shown != nil
            }
            // D243: the screens and pages the owner's cards and announcement open.
            .waqarPanelDestinations()
            // D237: the owner's «تنزلق بنعومة» sheet (design 93 «١»).
            .sheet(isPresented: $showCityPicker) {
                CityPickerView(asSheet: true)
                    .environment(\.layoutDirection, .waqar)
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(24)
                    .presentationBackground(WaqarHorizonPalette.page)
            }
            .sheet(isPresented: $showNotifications) {
                NavigationStack { NotificationSettingsView().waqarPage(.settings) }
                    .environment(\.layoutDirection, .waqar)
            }
        }
        .accessibilityIdentifier("home.approvedDesign")
        // D223: the owner's Home photo for each look, from the feedback page.
        .task { if await WaqarRemoteHomePhotos.refresh() { ownersPhotoRevision += 1 } }
        // D240: the control panel's settings (D242: at most every 15 seconds; live changes come at once).
        .task { await panel.refresh() }
    }

    // MARK: - Hero: city and date in the corner, the next prayer and its countdown on the sky

    private static let heroHeight: CGFloat = 348
    /// The photo ends this far above the hero's bottom: just under the top of the prayer times
    /// card (which is pulled up 38pt), so the card overlaps the mosque's base.
    private static let heroPhotoLift: CGFloat = 34
    private static let heroTopVeil: Double = 0.28
    /// D190: the veil at the top of the scene; the dark (evening) veil is deeper.
    private var topVeil: Double { colorScheme == .dark ? 0.8 : Self.heroTopVeil }
    /// How far the scene reaches above the hero: past the tallest status bar (Dynamic Island, 62pt).
    private static let heroBleed: CGFloat = 70
    private static let scrollSpace = "home.scroll"

    private var hero: some View {
        ZStack(alignment: .top) {
            // D154 (owner, 2026-11-27): one full-width scene, no card, from the very top of the
            // screen (behind the clock and battery) down to the prayer times card. The box takes
            // exactly the offered width and the hero's height; the scene is its background, so it
            // can reach above the box without changing the layout or widening the page.
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: Self.heroHeight)
                .background(alignment: .bottom) { heroScene }
                // Pull-down overscroll above the scene: the same sky, flat.
                .background(alignment: .top) {
                    ZStack {
                        if let owners = ownersPhoto { Color(hex: owners.sky) } else { heroArt.sky }
                        skyTint
                        C.heroVeil.opacity(topVeil)
                    }
                    .frame(height: 400)
                    .offset(y: -(400 + Self.heroBleed))
                }
                // D252 (was D237's map): while the first place ever is found, the logo draws itself
                // on ivory over the photo.
                .overlay(alignment: .bottom) {
                    if showsFirstLocationLogo, let moment = session.firstLocationMoment {
                        // It starts under the status bar, not behind it: the clock and battery keep the
                        // photo behind them, so they read in every look (white icons on ivory would not).
                        WaqarFirstLocationLogo(moment: moment, areaTop: 64,
                                               areaHeight: Self.heroHeight - 38 - 64 - 6) {
                            session.finishFirstLocationMoment()
                        }
                        .frame(height: Self.heroHeight)
                    }
                }
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                heroHeader
                    .animation(.easeInOut(duration: 0.6), value: showsFirstLocationLogo)
                nextPrayer
                    // The logo takes the photo's place while it searches (D252).
                    .opacity(showsFirstLocationLogo ? 0 : 1)
                    .animation(.easeInOut(duration: 0.6), value: showsFirstLocationLogo)
                Spacer(minLength: 0)
            }
            .padding(.top, 14)
            // The hero has a fixed height, so its text stops growing at the largest standard size.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .frame(height: Self.heroHeight)
        .accessibilityElement(children: .contain)
        .onGeometryChange(for: Bool.self) { proxy in
            proxy.frame(in: .named(Self.scrollSpace)).minY < -10
        } action: { under in
            withAnimation(.easeInOut(duration: 0.2)) { heroUnderStatusBar = under }
        }
    }

    private var heroArt: WaqarHomeHeroArt { WaqarHomeHeroArt.current(dark: colorScheme == .dark) }

    /// D237: Reduce Motion shows the end state, Home itself, with no logo and no fade.
    private var showsFirstLocationLogo: Bool { session.firstLocationMoment != nil && !reduceMotion && WaqarLook.shows(.homeFirstLogo) }

    /// The header's inks. The first-location ground is ivory in light and dark alike (D252), so over it
    /// the header keeps its light-mode inks; dark mode's cream ones would not show.
    private var headerInk: Color { showsFirstLocationLogo ? Color(hex: 0x25372B) : C.heroInk }
    private var headerForest: Color { showsFirstLocationLogo ? Color(hex: 0x254D32) : C.heroForest }
    private var headerBellGold: Color { showsFirstLocationLogo ? Color(hex: 0xB5873F) : C.bellGold }

    /// The small radar beside the city while the place is being found; the usual arrow after.
    private var showsRadarIcon: Bool {
        session.firstLocationMoment != nil || (session.placeStatus == .locating && session.place == nil)
    }

    private func showCityToast() {
        guard let name = session.manualCity?.displayName else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.75)) { cityToast = name }
            try? await Task.sleep(for: .milliseconds(2100))
            guard cityToast == name else { return }
            withAnimation(reduceMotion ? nil : .easeIn(duration: 0.35)) { cityToast = nil }
        }
    }

    private func cityToastView(_ name: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "checkmark")
                .font(.system(size: WaqarLook.text(12, .home), weight: .bold))
                .accessibilityHidden(true)
            Text(tr("أصبحت المواقيت حسب {}", name))
                .font(.system(size: WaqarLook.text(12.5, .home), weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(WaqarPalette.forest, in: Capsule())
        .shadow(color: C.forestDeep.opacity(0.35), radius: 12, y: 10)
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.cityToast")
    }

    /// D223: the owner's photo for the current look, placed on the feedback page; nil keeps the app's own.
    private var ownersPhoto: (image: UIImage, sky: UInt32)? {
        _ = ownersPhotoRevision
        _ = live.homePhotos
        return WaqarRemoteHomePhotos.current(dark: colorScheme == .dark)
    }

    /// The photo's real sky (a cloud-only crop) fills everything, and the mosque photo, scaled to the
    /// screen width so it is never stretched, sits at the bottom and melts into it. The time-of-day
    /// tint, a light veil for the text and the fade into the page cover the whole scene at once, so
    /// there is no seam anywhere, including behind the status bar.
    private var heroScene: some View {
        let art = heroArt
        return ZStack(alignment: .bottom) {
            if let owners = ownersPhoto {
                // D223: the owner's photo already carries its own sky above it; only its colour fills
                // whatever is left at the very top.
                Color(hex: owners.sky)
                // Owner, 2026-12-23: fitted, a photo taller than the box left a strip of flat sky on
                // each side. It now fills the width (the height too, if it is wider), sits on the
                // bottom and loses a little sky at the top, never stretched: as Android's FillWidth.
                Color.clear
                    .overlay(alignment: .bottom) {
                        Image(uiImage: owners.image)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipped()
                    .padding(.bottom, Self.heroPhotoLift)
            } else {
                art.sky
                Color.clear
                    .overlay {
                        Image(art.skyImageName)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipped()
                Image(art.imageName)
                    .resizable()
                    .scaledToFit()
                    // The photo's own sky melts into the cloud fill above it: no top edge.
                    .mask {
                        LinearGradient(stops: [.init(color: .clear, location: 0),
                                               .init(color: .black, location: 0.24)],
                                       startPoint: .top, endPoint: .bottom)
                    }
                    // The mosque's base reaches the prayer times card, which overlaps it slightly.
                    .padding(.bottom, Self.heroPhotoLift)
            }
            skyTint
            // A light veil keeps the status bar, the header and the countdown readable on the
            // sky; the mosque below it stays clear.
            // D190: in dark mode the veil is an evening blue over the whole scene, deep behind the
            // status bar and the text, lighter over the mosque, so the hero reads as dusk, not as a
            // light photo under a dark shadow.
            LinearGradient(stops: colorScheme == .dark
                           ? [.init(color: C.heroVeil.opacity(topVeil), location: 0),
                              .init(color: C.heroVeil.opacity(0.66), location: 0.42),
                              .init(color: C.heroVeil.opacity(0.4), location: 0.7),
                              .init(color: C.heroVeil.opacity(0.22), location: 1)]
                           : [.init(color: C.heroVeil.opacity(topVeil), location: 0),
                              .init(color: C.heroVeil.opacity(0.16), location: 0.42),
                              .init(color: C.heroVeil.opacity(0), location: 0.62)],
                           startPoint: .top, endPoint: .bottom)
            // The scene melts into the page instead of ending on a hard edge.
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                LinearGradient(colors: [C.page.opacity(0), C.page], startPoint: .top, endPoint: .bottom)
                    .frame(height: 34)
                C.page.frame(height: Self.heroPhotoLift)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.heroHeight + Self.heroBleed)
        .clipped()
    }

    /// Quiet time-of-day colouring while preserving the photo.
    @ViewBuilder private var skyTint: some View {
        switch WaqarSkyPhase.current(next: session.upcoming) {
        case .night: Color(hex: 0x122344).opacity(0.22)
        case .day: Color(hex: 0xFFF6DB).opacity(0.10)
        case .sunset: Color.clear
        case .dusk: Color(hex: 0x31432E).opacity(0.14)
        }
    }

    private var bellButton: some View {
        Button { showNotifications = true } label: {
            // D219: clear glass, so the sky shows through it.
            WaqarBellGlyph(ink: headerForest, gold: headerBellGold)
                .frame(width: 25, height: 25)
                .frame(width: 44, height: 44)
                .background(Color.white.opacity(colorScheme == .dark ? 0.1 : 0.2), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.2 : 0.42), lineWidth: 1))
                .contentShape(Circle())
                .overlay(alignment: .topTrailing) {
                    // Only while the phone does not let the app notify, which is worth a tap.
                    if !notificationsAllowed {
                        Circle().fill(C.alert)
                            .frame(width: 8, height: 8)
                            .offset(x: -9, y: 9)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("إعدادات الإشعارات"))
    }

    private var brand: some View {
        VStack(spacing: 0) {
            Text("وقار")
                .font(.system(size: WaqarLook.text(24, .home), weight: .bold))
            Text("W A Q A R")
                .font(.system(size: WaqarLook.text(7.5, .home), weight: .bold, design: .serif))
        }
        .foregroundStyle(headerForest)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("وقار"))
    }

    private var heroHeader: some View {
        ZStack(alignment: .top) {
            HStack(alignment: .top, spacing: 8) {
                Button { showCityPicker = true } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            ZStack {
                                if showsRadarIcon {
                                    WaqarRadarGlyph()
                                        .frame(width: 14, height: 14)
                                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                                } else {
                                    Image(systemName: "location.fill")
                                        .font(.system(size: WaqarLook.text(10, .home), weight: .semibold))
                                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                                }
                            }
                            // Back to the arrow half a second after the first-location ground has gone (design 89).
                            .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.6).delay(showsRadarIcon ? 0 : 0.5),
                                       value: showsRadarIcon)
                            Text(session.city ?? tr("حدّد مدينتك"))
                                .font(.system(size: WaqarLook.text(14, .home), weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Image(systemName: "chevron.down")
                                .font(.system(size: WaqarLook.text(9, .home), weight: .bold))
                        }
                        if WaqarLook.shows(.homeHijri) {
                            Text(Self.western(WaqarDates.hijriToday(timeZone: timeZone)))
                                .font(.system(size: WaqarLook.text(10.5, .home), weight: .medium))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .foregroundStyle(headerInk)
                    .frame(maxWidth: 132, minHeight: 44, alignment: .topLeading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.city")

                Spacer(minLength: 0)

                if WaqarLook.shows(.homeBell) { bellButton }
            }

            if WaqarLook.shows(.homeBrand) { brand }
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Next prayer on the sky (real values + proper performed-state logic)

    private static var enteredPrayerWindow: TimeInterval { WaqarLook.number(.enteredMinutes) * 60 }

    private var nextPrayer: some View {
        TimelineView(.periodic(from: .now, by: 15)) { timeline in
            let entered = WaqarPrayerTimeline.current(in: session.days, now: timeline.date)
            // D71: no «أُدّيت»/«صليتها؟» any more; the entered prayer simply shows for 30 minutes.
            let recent = entered.flatMap { $0.time <= timeline.date &&
                timeline.date.timeIntervalSince($0.time) < Self.enteredPrayerWindow ? $0 : nil }
            VStack(spacing: 0) {
                if let recent {
                    // «أ» of docs/design-proposals/2026-11-15-home-elapsed/ (D58): the prayer and the
                    // live time since it entered sit side by side, each under its own word, so the
                    // block is three lines tall and the button stays clear of the dome.
                    HStack(alignment: .bottom, spacing: 14) {
                        VStack(spacing: 0) {
                            Text(tr("دخل وقت"))
                                .font(.system(size: WaqarLook.text(13, .home), weight: .medium))
                                .foregroundStyle(C.heroInk.opacity(0.82))
                            Text(recent.prayer.title)
                                .font(.system(size: WaqarLook.text(38, .home), weight: .bold))
                                .foregroundStyle(C.heroForest)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                                .accessibilityIdentifier("next.prayerName")
                        }
                        Rectangle()
                            .fill(C.heroForest.opacity(0.25))
                            .frame(width: 1.5, height: 44)
                            .padding(.bottom, 6)
                            .accessibilityHidden(true)
                        VStack(spacing: 0) {
                            Text(tr("منذ"))
                                .font(.system(size: WaqarLook.text(13, .home), weight: .medium))
                                .foregroundStyle(C.heroInk.opacity(0.82))
                                .accessibilityHidden(true)
                            WaqarElapsedText(since: recent.time)
                                .foregroundStyle(C.heroForest)
                                .accessibilityIdentifier("next.elapsed")
                        }
                    }
                    .padding(.top, 6)
                } else {
                    // «أ مطوّر ١» of the 2026-11-19 canvas (owner, D79): the prayer and the time left side
                    // by side, each under its own word, a fading line between, and under the countdown
                    // its units and a bar filling from the previous prayer to this one.
                    HStack(alignment: .center, spacing: 18) {
                        VStack(spacing: 0) {
                            Text(tr("الصلاة القادمة"))
                                .font(.system(size: WaqarLook.text(13, .home), weight: .medium))
                                .foregroundStyle(C.heroInk.opacity(0.82))
                            Text(session.upcoming?.prayer.title ?? "—")
                                .font(.system(size: WaqarLook.text(38, .home), weight: .bold))
                                .foregroundStyle(C.heroForest)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                                .accessibilityIdentifier("next.prayerName")
                        }
                        LinearGradient(colors: [C.heroForest.opacity(0), C.heroForest.opacity(0.35), C.heroForest.opacity(0)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(width: 1.5, height: 70)
                            .accessibilityHidden(true)
                        VStack(spacing: 2) {
                            Text(tr("متبقٍّ"))
                                .font(.system(size: WaqarLook.text(13, .home), weight: .medium))
                                .foregroundStyle(C.heroInk.opacity(0.82))
                                .accessibilityHidden(true)
                            if let next = session.upcoming {
                                WaqarNextPrayerCountdown(target: next.time, from: entered?.time)
                            } else {
                                Text("—").font(.system(size: WaqarLook.text(38, .home), weight: .bold)).foregroundStyle(C.heroForest)
                            }
                        }
                        .layoutPriority(1)
                    }
                    .padding(.top, 10)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            // The whole block opens the prayer times; its texts stay separate accessibility elements.
            .contentShape(Rectangle())
            .onTapGesture { showPrayerTimes = true }
            .accessibilityElement(children: .contain)
            .accessibilityAction(named: tr("عرض مواقيت الصلاة")) { showPrayerTimes = true }
        }
    }

    // MARK: - Six-time strip: performed prayers are checked, passed times are quieter

    private var prayerTimesStrip: some View {
        VStack(spacing: 6) {
            let entries = session.dayTimeEntries()
            let columns = Array(repeating: GridItem(.flexible(), spacing: 2),
                                count: typeSize.isAccessibilitySize ? 2 : 6)
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(entries) { entry in
                    let passed = !entry.isNext && (entry.time.map { $0 < session.clock } ?? false)
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) {
                            selectedTimeID = selectedTimeID == entry.id ? nil : entry.id
                        }
                    } label: {
                        VStack(spacing: 2) {
                            Text(entry.name)
                                .font(.system(size: WaqarLook.text(11, .home), weight: entry.isNext ? .bold : .medium))
                            Text(entry.time.map(stripTime) ?? "—")
                                .font(WaqarBrandFont.time(size: 13.5, relativeTo: .subheadline, weight: .medium,
                                                          fallback: .system(size: WaqarLook.text(13, .home), weight: .semibold).monospacedDigit()))
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)
                        }
                        .foregroundStyle(entry.isNext ? C.ivory : (passed ? C.muted : C.ink))
                        .frame(maxWidth: .infinity, minHeight: 60)
                        // D290: the green slides to the next prayer when a time comes in.
                        .background {
                            if entry.isNext {
                                RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous)
                                    .fill(C.forest)
                                    .matchedGeometryEffect(id: "next", in: strip)
                            }
                        }
                        .overlay {
                            if selectedTimeID == entry.id {
                                RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous)
                                    .strokeBorder(C.gold, lineWidth: entry.isNext ? 2 : 1.5)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(entry.time == nil)
                    .accessibilityIdentifier("home.time.\(entry.id)")
                    .accessibilityLabel(entry.name)
                    .accessibilityValue(stripAccessibilityValue(entry))
                    // D131, option «أ»: a small bubble under the tapped time, pointing at it. Added
                    // after the button's accessibility modifiers so it keeps its own id and label.
                    // Owner report 2026-11-26: the bubble covered the time. It now has a fixed height
                    // and is pushed fully below the button (its top 7 pt under the button's edge).
                    .overlay(alignment: .bottom) {
                        if selectedTimeID == entry.id, let time = entry.time, !typeSize.isAccessibilitySize {
                            timeBubble(time, name: entry.name)
                                .offset(y: Self.bubbleHeight + 7)
                                .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .top)))
                        }
                    }
                    .zIndex(selectedTimeID == entry.id ? 1 : 0)
                }
            }
            // Room for the bubble under the row; at accessibility sizes (two columns) it sits here instead.
            if let entry = entries.first(where: { $0.id == selectedTimeID }), let time = entry.time {
                if typeSize.isAccessibilitySize {
                    timeBubble(time, name: entry.name).padding(.vertical, 4)
                } else {
                    Color.clear.frame(height: Self.bubbleHeight + 10).accessibilityHidden(true)
                }
            }
        }
        .padding(8)
        .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: session.dayTimeEntries().first { $0.isNext }?.id)
        .background(C.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
        .shadow(color: C.shadow.opacity(0.12), radius: 10, y: 5)
    }

    /// «قبل 13 ساعة» / «بعد 34 د»: hours (rounded) beyond an hour, minutes under it. Upcoming is gold.
    private static let bubbleHeight: CGFloat = 24

    private func timeBubble(_ time: Date, name: String) -> some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let seconds = time.timeIntervalSince(context.date)
            let upcoming = seconds >= 0
            Text(Self.shortRelative(seconds))
                .font(.system(size: WaqarLook.text(11, .home), weight: .semibold))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(upcoming ? Color.white : C.card)
                .padding(.horizontal, 9)
                .frame(height: Self.bubbleHeight)
                .background(upcoming ? C.gold : C.ink, in: RoundedRectangle(cornerRadius: WaqarLook.corner(9), style: .continuous))
                .overlay(alignment: .top) {
                    Triangle().fill(upcoming ? C.gold : C.ink)
                        .frame(width: 10, height: 5)
                        .offset(y: -5)
                }
                .accessibilityLabel(tr("{}، {}", name, Self.shortRelative(seconds)))
                .accessibilityIdentifier("home.timeDetail")
        }
    }

    private static func shortRelative(_ seconds: Double) -> String {
        let minutes = Int((abs(seconds) / 60).rounded())
        guard minutes >= 1 else { return tr("الآن") }
        let span = minutes < 60 ? tr("{} د", minutes)
            : WaqarArabic.count(Int((Double(minutes) / 60).rounded()), singular: "ساعة", dual: "ساعتين", plural: "ساعات", one: "ساعة")
        return seconds >= 0 ? tr("بعد {}", span) : tr("قبل {}", span)
    }

    private func stripAccessibilityValue(_ entry: WaqarDayTimeEntry) -> String {
        var parts = [entry.time.map { WaqarDates.time($0, timeZone: timeZone) } ?? tr("الوقت غير متاح")]
        if entry.isNext { parts.append(tr("الصلاة القادمة")) }
        return parts.joined(separator: tr("، "))
    }

    private func stripTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm"
        return Self.western(formatter.string(from: date))
    }

    /// Western digits for Home (owner, 2026-11-10; replaces the Arabic-Indic digits of D34 on this
    /// screen only). VoiceOver values keep the locale's own formatting.
    private static func western(_ text: String) -> String {
        String(text.map { character -> Character in
            switch character {
            case "٠": return "0"
            case "١": return "1"
            case "٢": return "2"
            case "٣": return "3"
            case "٤": return "4"
            case "٥": return "5"
            case "٦": return "6"
            case "٧": return "7"
            case "٨": return "8"
            case "٩": return "9"
            case "٪": return "%"
            default: return character
            }
        })
    }

    // MARK: - Coloured shortcut tiles (option «أ», palette «أخضر وذهب»)

    /// Use eager stacks, not LazyVGrid, so VoiceOver finds each shortcut below the fold.
    /// Normal text sizes: equal tiles in one row. Accessibility: stacked.
    /// «المساجد» was removed with the nearby-mosques feature (owner, 2026-11-26, D144).
    private var quickActions: some View {
        // D243: the panel may change their order or leave some out.
        let shortcuts = panel.config.homeLayout?.shortcuts ?? WaqarPanelHome.shortcutIDs
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 9) {
                    ForEach(shortcuts, id: \.self) { shortcutTile($0) }
                }
            } else {
                HStack(spacing: 9) {
                    ForEach(shortcuts, id: \.self) { shortcutTile($0) }
                }
            }
        }
        .padding(.top, 1)
    }

    @ViewBuilder private func shortcutTile(_ id: String) -> some View {
        switch id {
        case "quran": quranQuickTile
        case "adhkar": adhkarQuickTile
        default: qiblaQuickTile
        }
    }

    private var quranQuickTile: some View {
        quickTile(tr("القرآن"), top: 0x3F8A63, bottom: 0x1F4A35) {
            Image(systemName: "book.fill")
                .font(.system(size: WaqarLook.text(29, .home)))
        } action: {
            open(.quran, shortcut: tr("القرآن"), symbol: "book.closed.fill")
        }
    }

    private var adhkarQuickTile: some View {
        quickTile(tr("الأذكار"), top: 0xD6A954, bottom: 0xA5742C) {
            WaqarBeadsGlyph()
        } action: {
            open(.adhkar, shortcut: tr("الأذكار"), symbol: "hands.sparkles.fill")
        }
    }

    private var qiblaQuickTile: some View {
        quickTile(tr("القبلة"), top: 0x8EA372, bottom: 0x587446) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.6), lineWidth: 2.5)
                Image(systemName: "cube.fill")
                    .font(.system(size: WaqarLook.text(16, .home)))
            }
        } action: {
            open(.qibla, shortcut: tr("القبلة"), symbol: "location.north.circle")
        }
        .accessibilityIdentifier("home.qibla")
    }

    /// One tile: its own gradient, two soft highlights, a white glyph and the name.
    private func quickTile<Glyph: View>(_ name: String, top: UInt32, bottom: UInt32,
                                        @ViewBuilder glyph: () -> Glyph,
                                        action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous)
        let icon = glyph()
        return Button(action: action) {
            VStack(spacing: 7) {
                icon
                    .frame(width: 38, height: 38)
                    .shadow(color: .black.opacity(0.16), radius: 2, y: 1)
                    .waqarTrackFrame(name, in: revealFrames)
                    .accessibilityHidden(true)
                Text(name)
                    .font(.system(size: WaqarLook.text(13, .home), weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .shadow(color: .black.opacity(0.18), radius: 1, y: 1)
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity, minHeight: 98)
            .background {
                shape
                    .fill(LinearGradient(colors: [Color(hex: top), Color(hex: bottom)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(alignment: .topLeading) {
                        Circle().fill(Color.white.opacity(0.16))
                            .frame(width: 74, height: 74)
                            .offset(x: -24, y: -28)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        Circle().fill(Color.white.opacity(0.10))
                            .frame(width: 46, height: 46)
                            .offset(x: 12, y: 18)
                    }
                    .clipShape(shape)
            }
            .shadow(color: Color(hex: bottom).opacity(0.32), radius: 8, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityHint(tr("يفتح قسم {}", name))
    }

    // MARK: - «يومك»: continue reading, then daily adhkar and the khatma

    /// One «يومك» card by its control panel id (D240); in the app's own order these are the cards Home always had.
    @ViewBuilder private func yourDaySection(_ section: String) -> some View {
        switch section {
        case "friday":
            // D113: on Fridays, a ready Friday card to send («ب٢»).
            if isFriday {
                WaqarFridayHomeCard(dayIndex: WaqarDailyContent.dayIndex(session.clock, timeZone: timeZone))
            }
        case "reading":
            readingCard
        case "progress":
            dailyProgress
        case "verse":
            zadSection(verse: true)
        default:
            EmptyView()
        }
    }

    /// D243: one part of Home below the photo by its panel id, or an owner's card. `layout` is nil while only the
    /// «يومك» cards follow the panel.
    @ViewBuilder private func homeItem(_ item: WaqarHomeItem, layout: WaqarHomeLayout?) -> some View {
        switch item {
        case .card(let card):
            ownerCard(card)
        case .section("prayer_times"):
            // The strip overlaps the photo only when it comes first, as it always did.
            prayerTimesStrip
                .padding(.top, layout?.items.first(where: { $0.id != "ramadan" || ramadanDay != nil })?.id == "prayer_times" ? -38 : 0)
        case .section("ramadan"):
            ramadanCard
        case .section("shortcuts"):
            quickActions
        case .section("title"):
            if layout?.titleHidden != true, layout?.hasDayItems == true || panel.announcement != nil {
                yourDayTitle
            }
            // The announcement stays right under «يومك».
            if let notice = panel.announcement {
                announcementCard(notice)
            }
        case .section(let id):
            yourDaySection(id)
        }
    }

    private var ramadanDay: Int? { WaqarRamadan.day(now: session.clock, timeZone: timeZone)?.day }

    /// During Ramadan only; D240 and D243 can each turn it off.
    @ViewBuilder private var ramadanCard: some View {
        if panel.config.isOn(WaqarAppConfig.ramadanHomeCard), panel.config.allows(WaqarPanelSwitches.ramadan),
           let day = ramadanDay {
            RamadanHomeCard(day: day)
        }
    }

    private var yourDayTitle: some View {
        Text(tr("يومك"))
            .font(.system(size: WaqarLook.text(17, .home), weight: .bold))
            .foregroundStyle(C.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 6)
            .padding(.top, 4)
            .accessibilityAddTraits(.isHeader)
    }

    /// D243: an owner's card, drawn like the «يومك» cards: its picture once it is on the phone, the words as written,
    /// and an arrow when a tap opens something.
    private func ownerCard(_ card: WaqarOwnerCard) -> some View {
        WaqarOpensButton(card.opens) { open in
            VStack(alignment: .leading, spacing: 12) {
                if let image = card.image {
                    WaqarPanelPicture(path: image, radius: 16)
                }
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        if !card.title.isEmpty {
                            Text(verbatim: tr(card.title))
                                .font(.system(size: WaqarLook.text(15, .home), weight: .bold))
                                .foregroundStyle(C.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !card.body.isEmpty {
                            Text(verbatim: tr(card.body))
                                .font(.system(size: WaqarLook.text(12.5, .home)))
                                .foregroundStyle(C.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if open {
                        Image(systemName: "chevron.forward")
                            .font(.system(size: WaqarLook.text(13, .home), weight: .semibold))
                            .foregroundStyle(C.muted)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(C.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .shadow(color: C.shadow.opacity(0.10), radius: 10, y: 4)
            .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.card.\(card.id)")
    }

    /// D240: the owner's announcement from the control panel, at the top of «يومك», in the card style of Home. Its
    /// words show as the owner wrote them; × closes it on this phone for good, and a new id shows again.
    private func announcementCard(_ notice: WaqarAnnouncement) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "megaphone.fill")
                .font(.system(size: WaqarLook.text(18, .home)))
                .foregroundStyle(Color.white)
                .frame(width: 40, height: 40)
                .background(LinearGradient(colors: [Color(hex: 0xD6A954), Color(hex: 0xA5742C)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: WaqarLook.corner(13), style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                if let image = notice.image {
                    WaqarPanelPicture(path: image, radius: WaqarLook.corner(12)).padding(.bottom, 4)
                }
                if !notice.title.isEmpty {
                    Text(verbatim: tr(notice.title))
                        .font(.system(size: WaqarLook.text(15, .home), weight: .bold))
                        .foregroundStyle(C.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !notice.body.isEmpty {
                    Text(verbatim: tr(notice.body))
                        .font(.system(size: WaqarLook.text(12.5, .home)))
                        .foregroundStyle(C.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let opens = panel.config.announcementOpens {
                    // D243: `opens` wins over `link`.
                    WaqarOpensButton(opens) { open in
                        if open {
                            Label(opens.isLink ? tr("افتح الرابط") : tr("افتح"),
                                  systemImage: opens.isLink ? "arrow.up.forward" : "chevron.forward")
                                .font(.system(size: WaqarLook.text(12, .home), weight: .semibold))
                                .foregroundStyle(C.forest)
                                .lineLimit(1)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 32)
                                .background(C.forest.opacity(0.1), in: Capsule())
                                .padding(.top, 4)
                        }
                    }
                    .accessibilityIdentifier("home.announcement.link")
                } else if let link = notice.link {
                    Link(destination: link) {
                        Label(tr("افتح الرابط"), systemImage: "arrow.up.forward")
                            .font(.system(size: WaqarLook.text(12, .home), weight: .semibold))
                            .foregroundStyle(C.forest)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 32)
                            .background(C.forest.opacity(0.1), in: Capsule())
                    }
                    .padding(.top, 4)
                    .accessibilityIdentifier("home.announcement.link")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 1)
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { panel.dismiss(notice) }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: WaqarLook.text(14, .home), weight: .semibold))
                    .foregroundStyle(C.muted)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("إغلاق"))
            .accessibilityIdentifier("home.announcement.close")
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(C.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
        .shadow(color: C.shadow.opacity(0.10), radius: 10, y: 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.announcement")
    }

    private var readingCard: some View {
        // D220: the page reading stopped at, drawn small as in the mushaf, the surah, and the play
        // button opposite it.
        Button { open(.quran) } label: {
            HStack(spacing: typeSize.isAccessibilitySize ? 12 : 18) {
                if library.isAvailable, WaqarLook.shows(.homeLeaf) {
                    let paper = RoundedRectangle(cornerRadius: WaqarLook.corner(5), style: .continuous)
                    WaqarMushafLeaf(page: session.readingPosition?.pageNumber ?? 1, width: typeSize.isAccessibilitySize ? 84 : 108)
                        .clipShape(paper)
                        .shadow(color: C.shadow.opacity(0.22), radius: 7, y: 5)
                        .rotationEffect(.degrees(-3))
                }
                VStack(alignment: .leading, spacing: 3) {
                    if let position = session.readingPosition {
                        Text(tr("وقفت هنا"))
                            .font(.system(size: WaqarLook.text(12, .home), weight: .medium))
                            .foregroundStyle(C.muted)
                        Text(library.surahTitle(position.surahNumber))
                            .font(.system(size: WaqarLook.text(21, .home), weight: .bold))
                            .foregroundStyle(C.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
                        Text(verbatim: tr("الصفحة {} من 604", position.pageNumber))
                            .font(.system(size: WaqarLook.text(12, .home)))
                            .foregroundStyle(C.muted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    } else {
                        Text(tr("ابدأ قراءة القرآن"))
                            .font(.system(size: WaqarLook.text(17, .home), weight: .bold))
                            .foregroundStyle(C.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(library.isAvailable ? tr("من سورة الفاتحة") : tr("بانتظار استيراد المصحف"))
                            .font(.system(size: WaqarLook.text(12, .home)))
                            .foregroundStyle(C.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "play.fill")
                    .font(.system(size: WaqarLook.text(20, .home)))
                    .foregroundStyle(Color.white)
                    .frame(width: 56, height: 56)
                    .background(LinearGradient(colors: [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: Circle())
                    .shadow(color: Color(hex: 0x1F4A35).opacity(0.3), radius: 6, y: 4)
                    .accessibilityHidden(true)
            }
            .padding(.leading, 16)
            .padding(.trailing, 30)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity)
            .background(C.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .shadow(color: C.shadow.opacity(0.10), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.continueReading")
        .accessibilityHint(tr("يتابع القرآن من آخر موضع قراءة محفوظ"))
    }

    @ViewBuilder private var dailyProgress: some View {
        // D289: «اسم اليوم» left this row for «زاد اليوم».
        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) {
                adhkarProgressCard
                khatmaProgressCard
            }
        } else {
            HStack(spacing: 10) {
                adhkarProgressCard
                khatmaProgressCard
            }
        }
    }

    private var showsEveningAdhkar: Bool {
        switch session.upcoming?.prayer {
        case .maghrib?, .isha?: return true
        case .fajr?: return localHour >= 12
        default: return false
        }
    }

    private var adhkarProgress: (done: Int, total: Int) {
        let section: WaqarAdhkarSection = showsEveningAdhkar ? .evening : .morning
        let period: WaqarAdhkarPeriod = showsEveningAdhkar ? .evening : .morning
        let items = WaqarContentCatalogs.sharedAdhkar?
            .releasedItems(in: section, verifiedQuranCorpus: library.isAvailable) ?? []
        let done = items.filter { session.adhkarCount(id: $0.id, period: period) >= $0.repeatCount }.count
        return (done, items.count)
    }

    private var adhkarProgressCard: some View {
        let state = adhkarProgress
        return Button { open(.adhkar) } label: {
            HStack(spacing: 10) {
                Image(systemName: showsEveningAdhkar ? "moon.stars.fill" : "sun.max.fill")
                    .font(.system(size: WaqarLook.text(20, .home)))
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
                    .background(LinearGradient(colors: [Color(hex: 0xD6A954), Color(hex: 0xA5742C)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(showsEveningAdhkar ? tr("أذكار المساء") : tr("أذكار الصباح"))
                        .font(.system(size: WaqarLook.text(14, .home), weight: .bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Text(verbatim: state.total > 0
                         ? tr("{} من {}", state.done, state.total)
                         : tr("بانتظار اعتماد الأذكار"))
                        .font(.system(size: WaqarLook.text(11, .home)))
                        .foregroundStyle(C.muted)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(C.ink)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(C.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .shadow(color: C.shadow.opacity(0.10), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.adhkarCard")
    }

    private func fillKhatma() {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.9)) { khatmaShown = session.khatmaFraction }
    }

    private var khatmaProgressCard: some View {
        Button { open(.quran) } label: {
            HStack(spacing: 10) {
                WaqarHorizonRing(fraction: khatmaShown) {
                    Text(Self.western(WaqarArabic.progressPercent(khatmaShown)))
                        .contentTransition(.numericText(value: khatmaShown))
                        .font(.system(size: WaqarLook.text(11, .home), weight: .bold))
                        .foregroundStyle(C.forest)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .padding(4)
                }
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("الختمة"))
                        .font(.system(size: WaqarLook.text(14, .home), weight: .bold))
                    Text(verbatim: tr("{} من 604", session.confirmedPages))
                        .font(.system(size: WaqarLook.text(11, .home)))
                        .foregroundStyle(C.muted)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(C.ink)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(C.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .shadow(color: C.shadow.opacity(0.10), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .onAppear { fillKhatma() }
        .onChange(of: session.khatmaFraction) { fillKhatma() }
        .accessibilityLabel(tr("ختمة القرآن"))
        .accessibilityValue(WaqarArabic.progressPercent(session.khatmaFraction))
    }

    // MARK: - «زاد اليوم»: the name, the hadith and the verse of the day (D289)

    private var zadLook: WaqarZad.Look {
        guard colorScheme == .dark else { return .light }
        return appearance == WaqarAppearance.olive.rawValue ? .olive : .dark
    }

    private var hadithOfDay: WaqarDailyHadith.Hadith? { hadiths.shown?.ofDay(session.clock, timeZone: timeZone) }

    /// What is hidden leaves its place to the others; with nothing to show there is no title either.
    @ViewBuilder private func zadSection(verse: Bool) -> some View {
        let name = names.panel.onHome ? names.shown?.ofDay(session.clock, timeZone: timeZone) : nil
        let hadith = hadiths.onHome ? hadithOfDay : nil
        if verse || name != nil || hadith != nil {
            Text(tr("زاد اليوم"))
                .font(.system(size: WaqarLook.text(17, .home), weight: .bold))
                .foregroundStyle(C.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
        }
        if let name {
            WaqarZadNameCard(name: name, look: zadLook) { showName = true }
                .waqarZoomSource("name", in: zad)
        }
        if let hadith {
            WaqarZadHadithCard(hadith: hadith, look: zadLook,
                               share: panel.config.allows(WaqarPanelSwitches.shareCards) ? { showHadithShare = true } : nil) { showHadith = true }
                .waqarZoomSource("hadith", in: zad)
        }
        if verse { dailyVerseCard }
    }

    // MARK: - Daily verse from the official bundled Mushaf

    private var dailyVerse: WaqarVerse? {
        guard library.isAvailable, !WaqarDailyContent.verses.isEmpty else { return nil }
        let list = WaqarDailyContent.verses
        return library.verse(list[WaqarDailyContent.dayIndex(session.clock,
                                      timeZone: timeZone) % list.count])
    }

    /// Tapping the daily verse (or «اقرأ في المصحف») opens the EXACT displayed ayah; «مشاركة» opens
    /// the share page on the same ayah (owner, 2026-11-21, D112).
    /// The same official Mushaf data backs the label and reader route.
    private var dailyVerseCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Button(action: openDailyVerse) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(tr("آية اليوم"))
                        .font(.system(size: WaqarLook.text(12, .home), weight: .semibold))

                    if let verse = dailyVerse {
                        Text(WaqarQuranLibrary.displayText(verse.uthmaniText)).arabicContent()
                            .font(.custom(WaqarQuranLibrary.fontName, size: 22, relativeTo: .title3))
                            .lineSpacing(9)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text(tr("ستظهر آية اليوم بعد استيراد النص الرسمي والتحقق منه."))
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(dailyVerse == nil)
            .accessibilityIdentifier("home.dailyVerse")
            .accessibilityHint(dailyVerse == nil
                ? tr("نص آية اليوم غير متاح حتى استيراد المصحف الرسمي")
                : tr("يفتح الآية المعروضة نفسها في المصحف"))

            if let verse = dailyVerse {
                HStack(spacing: 8) {
                    Text(verbatim: tr("{} • الآية {}", library.surahTitle(verse.surah), verse.ayah))
                        .font(.system(size: WaqarLook.text(11, .home), weight: .semibold))
                        .foregroundStyle(zadLook.source)
                    Spacer(minLength: 4)
                    // D240: the control panel can hide «مشاركة»; «اقرأ في المصحف» stays.
                    if panel.config.isOn(WaqarAppConfig.verseShare), panel.config.allows(WaqarPanelSwitches.shareCards) {
                        Button { router.openShare(.ayah) } label: {
                            WaqarZadPill(title: tr("مشاركة"), symbol: "square.and.arrow.up")
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("home.dailyVerse.share")
                    }
                    Button(action: openDailyVerse) {
                        WaqarZadPill(title: tr("اقرأ في المصحف"), symbol: "book")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.dailyVerse.read")
                }
            }
        }
        .padding(17)
        .frame(maxWidth: .infinity, minHeight: 172, alignment: .leading)
        .waqarZadCard(.verse, look: zadLook)
    }

    private func openDailyVerse() {
        guard let verse = dailyVerse else { return }
        // Set the reader route before the tab switch, exactly as a deep link does
        // (WaqarRouter.open(_:)): the Quran tab's NavigationStack renders with the
        // route already present, so it pushes the reader on its first appearance.
        router.quranRoute = .reader(page: verse.page, focus: verse.key)
        open(.quran)
    }

    /// The native tab selection binding still owns the actual transition and Reduce Motion.
    /// Shortcut gestures use the owner's approved icon-flight; card gestures use the fade.
    private func open(_ destination: WaqarTab, shortcut: String? = nil, symbol: String? = nil) {
        guard destination != tab else { tab = destination; return }
        let flight = shortcut.flatMap { name in
            symbol.flatMap { glyph in
                revealFrames.frame(name).map { WaqarReveal.FlyingIcon(frame: $0, symbol: glyph) }
            }
        }
        WaqarReveal.prepareFlight(flight)
        tab = destination
    }
}

/// «MM:SS» since `since`, ticking every second (the word «منذ» sits above it), for the first minutes after a prayer's time has entered.
/// Each digit sits in a cell as wide as the widest digit, so the text does not shift as it ticks.
private struct WaqarElapsedText: View {
    let since: Date

    var body: some View {
        TimelineView(.periodic(from: since, by: 1)) { context in
            let seconds = max(0, Int(context.date.timeIntervalSince(since)))
            let clock = [seconds / 60, seconds % 60].map { $0 < 10 ? "0\($0)" : "\($0)" }.joined(separator: ":")
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ForEach(Array(clock.enumerated()), id: \.offset) { _, character in
                    if character.isNumber {
                        ZStack {
                            ForEach(Array("0123456789"), id: \.self) { Text(String($0)).hidden() }
                            Text(String(character))
                        }
                    } else {
                        Text(String(character))
                    }
                }
            }
            .font(WaqarBrandFont.time(size: 38, relativeTo: .largeTitle, weight: .medium,
                                      fallback: .system(size: WaqarLook.text(38, .home), weight: .medium).monospacedDigit()))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // Clock digits read left to right even in the RTL layout.
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tr("منذ {} دقيقة و{} ثانية", seconds / 60, seconds % 60))
        }
    }
}

/// The photo behind the top of Home and the sky colour along its top edge (sampled from the image),
/// chosen by the time of day. Today every phase uses the sunset mosque (D154); a phase gets its own
/// photo by returning it here, and `skyTint` still colours each phase.
struct WaqarHomeHeroArt {
    let imageName: String
    /// A cloud-only crop of the same photo that fills the sky up to the top of the screen.
    let skyImageName: String
    let sky: Color

    /// D229: المسجد الحرام, the Kaaba by day in the light look and at night in the dark ones (Pexels
    /// 36573970 and 34956761, free licence).
    static let haramDay = WaqarHomeHeroArt(imageName: "WaqarHomeHeroHaramDay",
                                           skyImageName: "WaqarHomeHeroHaramDaySky",
                                           sky: Color(hex: 0xA3B5D1))
    static let haramNight = WaqarHomeHeroArt(imageName: "WaqarHomeHeroHaramNight",
                                             skyImageName: "WaqarHomeHeroHaramNightSky",
                                             sky: Color(hex: 0x39393A))

    static func current(dark: Bool) -> WaqarHomeHeroArt { dark ? .haramNight : .haramDay }
}

/// Local design tokens keep the new Home visual isolated from Quran, Adhkar,
/// Qibla and the existing widgets.
enum WaqarApprovedHomeColors {
    // Page and card are the app-wide tokens, so Home and the other tabs share one ground (D48).
    static let page = WaqarHorizonPalette.page
    static let card = WaqarHorizonPalette.card
    static let ivory = Color(hex: 0xFFF9EE)
    static let ink = Color(light: 0x25372B, dark: 0xF2EBDF)
    static let muted = Color(light: 0x766E63, dark: 0xC2B8A8)
    static let forest = Color(light: 0x254D32, dark: 0x9FC2A3)
    static let forestDeep = Color(hex: 0x183F29)
    static let sageSoft = Color(light: 0xE1E5D5, dark: 0x39463B)
    static let peach = Color(light: 0xEAD2B9, dark: 0x4D3D34)
    static let mist = Color(light: 0xB8D0CB, dark: 0x344945)
    static let sand = Color(light: 0xE4D4BD, dark: 0x494237)
    static let gold = Color(hex: 0xCEAA62)
    static let shadow = Color(hex: 0x4B3620)
    /// D190 (owner, 2026-12-06: dark mode's top «مب حلو وظل»): the hero is a light photo under a
    /// cream veil in light mode, and the same photo under an evening-blue veil with cream text in
    /// dark mode (an olive-night veil in «زيتوني»), so the status bar's white text never needs a
    /// dark band over the sky.
    static let heroVeil = Color(light: 0xF5E5D8, dark: 0x0E1526)
    static let heroInk = Color(light: 0x25372B, dark: 0xF6EEDF)
    static let heroForest = Color(light: 0x254D32, dark: 0xD9E8D0)
    static let bellGold = Color(light: 0xB5873F, dark: 0xE6C684)
    static let alert = Color(hex: 0xB5451F)
}

/// The bell of Home's notifications button (an original drawing on a 24-point square, D219).
private struct WaqarBellGlyph: View {
    let ink: Color
    let gold: Color

    var body: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height) / 24
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * unit, y: y * unit) }
            var bell = Path()
            bell.move(to: point(12, 3.1))
            bell.addCurve(to: point(6.1, 9.2), control1: point(8.5, 3.1), control2: point(6.1, 5.7))
            bell.addCurve(to: point(4.2, 15.4), control1: point(6.1, 12.7), control2: point(5.2, 14.2))
            bell.addCurve(to: point(5, 17.1), control1: point(3.6, 16.1), control2: point(4.1, 17.1))
            bell.addLine(to: point(19, 17.1))
            bell.addCurve(to: point(19.8, 15.4), control1: point(19.9, 17.1), control2: point(20.4, 16.1))
            bell.addCurve(to: point(17.9, 9.2), control1: point(18.8, 14.2), control2: point(17.9, 12.7))
            bell.addCurve(to: point(12, 3.1), control1: point(17.9, 5.7), control2: point(15.5, 3.1))
            bell.closeSubpath()
            context.stroke(bell, with: .color(ink), style: StrokeStyle(lineWidth: 1.8 * unit, lineJoin: .round))
            var clapper = Path()
            clapper.move(to: point(14.3, 19.7))
            clapper.addCurve(to: point(9.7, 19.7), control1: point(13.6, 21.84), control2: point(10.4, 21.84))
            clapper.closeSubpath()
            context.fill(clapper, with: .color(gold))
        }
        .accessibilityHidden(true)
    }
}

/// A string of prayer beads with its tassel: the adhkar shortcut's glyph (an original drawing).
private struct WaqarBeadsGlyph: View {
    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2 - side * 0.06)
            let radius = side * 0.34
            let bead = side * 0.075
            for index in 0..<10 {
                let angle = Double(index) / 10 * 2 * Double.pi - Double.pi / 2
                let point = CGPoint(x: center.x + radius * CGFloat(cos(angle)), y: center.y + radius * CGFloat(sin(angle)))
                context.fill(Path(ellipseIn: CGRect(x: point.x - bead, y: point.y - bead, width: bead * 2, height: bead * 2)),
                             with: .color(.white))
            }
            var tassel = Path()
            tassel.move(to: CGPoint(x: center.x, y: center.y + radius + bead))
            tassel.addLine(to: CGPoint(x: center.x, y: center.y + radius + side * 0.26))
            context.stroke(tassel, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: side * 0.06, lineCap: .round))
        }
    }
}

/// The time left to the next prayer as hours, minutes and seconds, each with its word under it,
/// and a thin bar that fills from the previous prayer to this one (D79).
private struct WaqarNextPrayerCountdown: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let target: Date
    let from: Date?
    private typealias C = WaqarApprovedHomeColors

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(target.timeIntervalSince(context.date).rounded(.up)))
            VStack(spacing: 6) {
                HStack(alignment: .top, spacing: 2) {
                    unit(left / 3600, tr("ساعة|عدّاد"), strong: true)
                    colon
                    unit(left / 60 % 60, tr("دقيقة|عدّاد"), strong: true)
                    colon
                    unit(left % 60, tr("ثانية|عدّاد"), strong: false)
                }
                .environment(\.layoutDirection, .leftToRight)
                // Owner report 2026-11-19: on a narrow hero the digits were proposed less than their
                // width and truncated to «…». The clock always keeps its full width; the prayer name
                // beside it is the one that shrinks (it has a minimum scale factor).
                .fixedSize()
                if let from, target > from {
                    let fraction = min(1, max(0, context.date.timeIntervalSince(from) / target.timeIntervalSince(from)))
                    Capsule()
                        .fill(C.heroForest.opacity(0.12))
                        .frame(width: 128, height: 4)
                        // Fills from the right, the way Arabic reads.
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(LinearGradient(colors: [C.gold, C.heroForest], startPoint: .leading, endPoint: .trailing))
                                .frame(width: 128 * fraction, height: 4)
                        }
                        .accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tr("متبقٍّ للصلاة"))
            .accessibilityValue(WaqarArabic.relativeTime(seconds: left))
            .accessibilityIdentifier("next.countdown")
        }
    }

    private var colon: some View {
        Text(":")
            .font(WaqarBrandFont.time(size: 34, relativeTo: .largeTitle, weight: .medium,
                                      fallback: .system(size: WaqarLook.text(34, .home), weight: .medium)))
            .foregroundStyle(C.heroForest.opacity(0.45))
            .accessibilityHidden(true)
    }

    private func unit(_ value: Int, _ word: String, strong: Bool) -> some View {
        VStack(spacing: 0) {
            Text(value < 10 ? "0\(value)" : "\(value)")
                .font(WaqarBrandFont.time(size: 38, relativeTo: .largeTitle, weight: .medium,
                                          fallback: .system(size: WaqarLook.text(38, .home), weight: .medium).monospacedDigit()))
                .monospacedDigit()
                .foregroundStyle(strong ? C.heroForest : C.heroForest.opacity(0.6))
                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                // D290: each digit rolls to the next one.
                .animation(reduceMotion ? nil : .snappy(duration: 0.4), value: value)
                .lineLimit(1)
            Text(word)
                .font(.system(size: WaqarLook.text(11, .home), weight: .semibold))
                .foregroundStyle(C.heroInk.opacity(strong ? 0.75 : 0.55))
        }
        .frame(minWidth: 46)
    }
}

/// The bubble's pointer, tip up.
private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}
