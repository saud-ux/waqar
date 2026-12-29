import SwiftUI
import WaqarAdhkarCore
import WaqarLocalStateCore
import WaqarPresentationCore
import WaqarWords

/// Adhkar tab in «وضع التركيز» (owner choice D22, 2026-11-03) with the large counter of design «ج»
/// (D54, 2026-11-10): the section is picked from a small menu, the progress is a segmented bar, one
/// dhikr per screen, and a big counting circle sits at the bottom, under the thumb. When a
/// dhikr is complete: a light success haptic, a gold ring with a check mark and a short burst, then
/// the next dhikr slides in by itself.
///
/// Hisn al-Muslim as approved by the owner (D16); only entries that pass `AdhkarItem.mayPublish`.
/// Quran passages inside a dhikr are shown from the bundled KFGQPC text, never typed text.
struct AdhkarScreen: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var router: WaqarRouter
    /// D243: the panel's changes to the sections and entries show at once, where the person is.
    @ObservedObject private var panel = WaqarPanel.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: WaqarAdhkarSection = .morning
    /// Time-based suggestion from verified prayer schedule. This NEVER marks a prayer performed.
    @State private var selectedPrayerContext: WaqarAfterPrayerContext?
    @State private var suggestedPrayerContext: WaqarAfterPrayerContext?
    @State private var suggestedPrayerTime: Date?
    @State private var prayerSelectionIsManual = false
    /// The dhikr on screen (or `endID` on the closing page); nil means the first one.
    @State private var currentID: String?
    /// The last dhikr the user reached in each section today, so switching lists resumes where they
    /// were — but only once they have started that list; an untouched list opens at its first dhikr
    /// (owner, 2026-11-04). Cleared at the local day boundary with everything else.
    @State private var lastPositionBySection: [WaqarAdhkarSection: String] = [:]
    /// Counts for sections without a stored daily counter (kept only while the app is open).
    @State private var localCounts: [String: Int] = [:]
    /// The local day these in-memory values belong to; when it rolls over, they reset so each day
    /// starts fresh (owner, 2026-11-04). Morning/evening stored counters already key on the day.
    @State private var dayKey = ""
    @State private var celebration = 0
    /// D180: adhkar too long for the space above the full counter; their counter is one bar.
    @State private var longItems: Set<String> = []
    /// H92's optional 1-time form is persisted for this local day; no silent reduction of 10.
    @AppStorage("waqar.adhkar.h92.oneWhenTired.v1") private var oneWhenTiredState: String = ""
    /// D182: no enlargement (0, the dhikr fits its page) or a larger fixed text size chosen with «أ−» / «أ+», kept for every dhikr.
    @AppStorage("waqar.adhkar.textSize.v1") private var textSizeLevel = WaqarDhikrTextSize.fitLevel
    /// D230: «شارك الذكر» is open for this dhikr.
    @State private var sharing: WaqarDhikrShareSubject?
    /// «خصّص البطاقة» was chosen: the cards page opens once the sheet has gone.
    @State private var cardAfterSheet: WaqarShareItem?
    /// The share cards page over this page, with the dhikr first in its strip; back returns here.
    @State private var cardRequest: WaqarShareRequest?
    /// The page appears again when the cards page closes; the after-prayer choice is kept then.
    @State private var backFromCards = false
    /// D230: a link's dhikr, waiting for its section (and prayer) to be shown before the page moves to it.
    @State private var pendingDhikr: (id: String, section: WaqarAdhkarSection, prayer: WaqarAfterPrayerContext?)?
    /// The dhikr that came in a link: «وصلك هذا الذكر» stays on its page until the user moves on.
    @State private var received: String?
    /// D282: the published meaning under each dhikr in another language, and the person's switch for it.
    @ObservedObject private var ownLanguage = WaqarOwnLanguageTexts.shared
    @ObservedObject private var meaningsShown = WaqarMeanings.shared
    @AppStorage(WaqarOwnLanguageTexts.showsKey) private var showsMeaning = true
    /// The whole meaning of a dhikr whose page has no room for all of it.
    @State private var wholeMeaning: WaqarWholeMeaning?
    /// D272: «التسبيح» is open.
    @State private var showsTasbih = false
    private var catalog: AdhkarCatalog? { WaqarContentCatalogs.sharedAdhkar }
    /// D243: the sections in the panel's order, without the hidden ones.
    private var shownSections: [WaqarAdhkarSection] { WaqarPanelAdhkar.current.sections }

    private typealias P = WaqarHorizonPalette
    private static let endID = "adhkar.end"
    /// Height kept clear for the full counter dock at the bottom of a page (the closing page too).
    private static let dockClearance = WaqarAdhkarCounterLayout.fullClearance

    /// D180: a long dhikr's page keeps only the bar's height clear.
    private func clearance(for item: AdhkarItem) -> CGFloat {
        longItems.contains(item.id) ? WaqarAdhkarCounterLayout.barClearance : Self.dockClearance
    }

    var body: some View {
        // D230: a stack of its own, so the share cards page opened from «خصّص البطاقة» goes back to the dhikr.
        NavigationStack {
            content
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $cardRequest) { request in
                    WaqarShareScreen(initialKind: request.kind, pinned: request.pinned).waqarPage(.share)
                }
        }
        .sheet(item: $sharing, onDismiss: {
            guard let card = cardAfterSheet else { return }
            cardAfterSheet = nil
            backFromCards = true
            cardRequest = WaqarShareRequest(kind: .dhikr, pinned: card)
        }) { subject in
            WaqarDhikrShareSheet(subject: subject) { card in
                cardAfterSheet = card
                sharing = nil
            }
        }
        .sheet(item: $wholeMeaning) { WaqarWholeMeaningSheet(meaning: $0.meaning) }
        .fullScreenCover(isPresented: $showsTasbih) { WaqarTasbihScreen() }
        .onChange(of: router.dhikrShareRequest) { _, _ in openShare() }
        .onChange(of: router.tasbihRequest, initial: true) { _, asked in
            guard asked else { return }
            router.tasbihRequest = false
            showsTasbih = true
        }
        .onChange(of: cardRequest == nil) { _, closed in router.adhkarCardsOpen = !closed }
    }

    private var content: some View {
        let items = visibleItems(in: selected)
        return VStack(spacing: 0) {
            header(items)
            if selected == .afterPrayer && selectedPrayerContext == nil {
                afterPrayerPrompt
                Spacer(minLength: 0)
            } else if items.isEmpty {
                gateCard.padding(16)
                Spacer(minLength: 0)
            } else {
                pager(items)
            }
        }
        .background(P.page.ignoresSafeArea())
        .onAppear {
            resetIfNewDay()
            keepShownSection()
            applySectionRequest()
            // Back from the cards page, the page is as the user left it.
            if selected == .afterPrayer && !backFromCards { refreshAfterPrayerSuggestion(force: true) }
            backFromCards = false
            applyDhikrRequest()
            publishShareItem()
        }
        .onChange(of: router.adhkarSectionRequest) { _, _ in applySectionRequest() }
        // D243: a section the panel hides gives way to the first one shown.
        .onChange(of: shownSections) { _, _ in keepShownSection() }
        // D243: the dhikr on screen was hidden by the panel: the page goes on to the one after it. The list
        // and prayer lead, so a change of list is left to the handlers above.
        .onChange(of: [selected.rawValue, selectedPrayerContext?.rawValue ?? ""] + items.map(\.id)) { old, new in
            guard old.prefix(2) == new.prefix(2), let id = currentID, id != Self.endID else { return }
            let before = old.dropFirst(2), now = new.dropFirst(2)
            guard !now.contains(id) else { return }
            let after = before.drop { $0 != id }.dropFirst()
            currentID = after.first { now.contains($0) } ?? (now.isEmpty ? nil : Self.endID)
        }
        .onChange(of: router.dhikrRequest) { _, _ in applyDhikrRequest() }
        // Switching lists resumes the last dhikr reached in the new list, or its first one if the
        // user has not started it yet.
        .onChange(of: selected) { _, newSection in
            let prayerBefore = selectedPrayerContext
            if newSection == .afterPrayer {
                // Opening the category selects the latest entered prayer automatically.
                // Manual choices remain accessible from the row of prayer chips.
                prayerSelectionIsManual = false
                refreshAfterPrayerSuggestion(force: true)
                currentID = nil
            } else {
                currentID = lastPositionBySection[newSection]
            }
            // D230: a link's dhikr in this section; after prayer, its prayer is chosen first.
            if let pending = pendingDhikr, pending.section == newSection {
                if newSection == .afterPrayer, let prayer = pending.prayer, prayer != selectedPrayerContext {
                    prayerSelectionIsManual = prayer != suggestedPrayerContext
                    selectedPrayerContext = prayer
                }
                // Without a change of prayer, no other step follows: the page moves now.
                if newSection != .afterPrayer || selectedPrayerContext == prayerBefore { finishDhikrRequest() }
            }
            publishShareItem()
        }
        .onChange(of: selectedPrayerContext) { _, newPrayer in
            if selected == .afterPrayer {
                currentID = nil
                lastPositionBySection[.afterPrayer] = nil
                if let pending = pendingDhikr, pending.section == .afterPrayer, pending.prayer == newPrayer { finishDhikrRequest() }
            }
            publishShareItem()
        }
        // Remember where the user is in the current list, to resume it when they come back.
        .onChange(of: currentID) { _, newID in
            lastPositionBySection[selected] = newID
            if let shown = received, shown != newID { received = nil }
            publishShareItem()
        }
        // Session clock advances at prayer transitions and local midnight, not on a polling timer.
        // It also changes when the calculation/location is refreshed.
        .onChange(of: session.clock) { _, _ in
            resetIfNewDay()
            if selected == .afterPrayer { refreshAfterPrayerSuggestion() }
        }
    }

    private func keepShownSection() {
        if !shownSections.contains(selected), let first = shownSections.first { selected = first }
    }

    /// D185: the Lock Screen circle, card or control opened a section. It is selected once; the
    /// after-prayer list then picks the prayer that just entered, as when the user opens it.
    private func applySectionRequest() {
        guard let request = router.adhkarSectionRequest else { return }
        router.adhkarSectionRequest = nil
        let section: WaqarAdhkarSection
        switch request {
        case .morning: section = .morning
        case .afterPrayer: section = .afterPrayer
        case .evening: section = .evening
        case .sleep: section = .sleepAndWaking
        }
        guard shownSections.contains(section) else { return }   // D243: hidden by the panel
        if section == selected, section == .afterPrayer {
            prayerSelectionIsManual = false
            refreshAfterPrayerSuggestion(force: true)
        }
        selected = section
    }

    /// D230: a `https://waqarapp.com/d/<ID>` link opened the app. Its section is selected (after prayer, the
    /// prayer that just came in if the dhikr suits it, or the first one it suits), then the page moves to it.
    /// An id that is not on any page leaves the adhkar tab as it is.
    private func applyDhikrRequest() {
        guard let id = router.dhikrRequest else { return }
        router.dhikrRequest = nil
        guard let entry = catalog?.entries.first(where: { $0.id == id }),
              let section = WaqarAdhkarSection.section(forSourceCategory: entry.categoryId),
              shownSections.contains(section),
              catalog?.releasedItems(in: section, verifiedQuranCorpus: library.isAvailable).contains(where: { $0.id == id }) == true
        else { return }
        // The link's dhikr comes first: the share sheet or the cards page give way to it.
        sharing = nil
        cardAfterSheet = nil
        cardRequest = nil
        var prayer: WaqarAfterPrayerContext?
        if section == .afterPrayer {
            let automatic = currentAutomaticPrayer()?.prayer
            prayer = [selectedPrayerContext, automatic].compactMap { $0 }
                .first { WaqarDhikrPresentation.isSuitableAfterPrayer(entry, prayer: $0) }
                ?? WaqarAfterPrayerContext.allCases.first { WaqarDhikrPresentation.isSuitableAfterPrayer(entry, prayer: $0) }
        }
        pendingDhikr = (id: id, section: section, prayer: prayer)
        if selected != section {
            selected = section   // onChange(of: selected) goes on from here
        } else if section == .afterPrayer, let prayer, prayer != selectedPrayerContext {
            prayerSelectionIsManual = prayer != suggestedPrayerContext
            selectedPrayerContext = prayer   // onChange(of: selectedPrayerContext) goes on from here
        } else {
            finishDhikrRequest()
        }
    }

    private func finishDhikrRequest() {
        guard let pending = pendingDhikr else { return }
        pendingDhikr = nil
        lastPositionBySection[pending.section] = pending.id
        received = pending.id
        currentID = pending.id
    }

    /// D230: what «شارك الذكر» shares: the dhikr on screen, in the words its page shows, with its count.
    /// D243: «شارك الذكر», unless the panel turned it off; then straight to the cards page, if that is on.
    private func openShare() {
        if panel.config.allows(WaqarPanelSwitches.dhikrShare) {
            sharing = shareSubject()
        } else if panel.config.allows(WaqarPanelSwitches.shareCards), let card = router.adhkarShareItem {
            backFromCards = true
            cardRequest = WaqarShareRequest(kind: .dhikr, pinned: card)
        }
    }

    private func shareSubject() -> WaqarDhikrShareSubject? {
        let items = visibleItems(in: selected)
        guard selected != .afterPrayer || selectedPrayerContext != nil, currentID != Self.endID,
              let item = items.first(where: { $0.id == currentID }) ?? items.first else { return nil }
        var step: String?
        var times = usesOneWhenTired(item) ? item.repeatCount : targetCount(for: item)
        if item.id == "AFTER_PRAYER_H66" {
            let shown = WaqarDhikrPresentation.afterPrayerIstighfarStep(at: count(of: item))
            step = shown.text
            times = shown.target
        }
        guard let words = WaqarDhikrMessage.words(for: item, section: selected, library: library, step: step) else { return nil }
        return WaqarDhikrShareSubject(id: item.id, words: words, count: times, sectionTitle: selected.shownTitle,
                                      source: WaqarDhikrMessage.sourceLine(item), card: router.adhkarShareItem)
    }

    /// Tells the tab bar which dhikr «مشاركة» shares (D112): the one on screen, Quran passages included
    /// since D133, unless it is the closing page or the after-prayer list before a prayer is chosen.
    private func publishShareItem() {
        let items = visibleItems(in: selected)
        let showing = selected != .afterPrayer || selectedPrayerContext != nil
        let current = currentID == Self.endID ? nil : (items.first { $0.id == currentID } ?? items.first)
        router.adhkarShareItem = showing ? current.flatMap { item in
            // D134: a staged dhikr shares only the words on screen now («أستغفر الله», then
            // «اللهم أنت السلام…»), never the whole entry with its notes.
            if item.id == "AFTER_PRAYER_H66" {
                let step = WaqarDhikrPresentation.afterPrayerIstighfarStep(at: count(of: item))
                return WaqarShareContent.stepItem(id: item.id, text: step.text)
            }
            return WaqarShareContent.item(for: item, section: selected, library: library)
        } : nil
    }

    /// Clears the in-memory counters and the per-section positions when the local day changes, so the
    /// adhkar begin again each day. Also seeds `dayKey` on first appearance.
    private func resetIfNewDay() {
        let today = session.todayKey
        guard today != dayKey else { return }
        dayKey = today
        localCounts = [:]
        lastPositionBySection = [:]
        currentID = nil
        prayerSelectionIsManual = false
        suggestedPrayerContext = nil
        suggestedPrayerTime = nil
    }

    /// Uses the prayer timetable for the selected city, including yesterday's Isha
    /// when today's Fajr has not begun. Without a resolved city/method it returns nil.
    private func currentAutomaticPrayer(now: Date = Date())
        -> (prayer: WaqarAfterPrayerContext, time: Date)? {
        guard let zone = session.place?.timeZone,
              let today = session.prayerDay(on: now)
        else { return nil }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)
        var availableDays = [today]
        if let yesterday, let previous = session.prayerDay(on: yesterday) {
            availableDays.append(previous)
        }
        let entries: [(prayer: WaqarAfterPrayerContext, time: Date)] = availableDays.flatMap { day in
            day.times.compactMap { entry -> (prayer: WaqarAfterPrayerContext, time: Date)? in
                guard let kind = WaqarAfterPrayerContext(rawValue: entry.key.rawValue) else { return nil }
                return (prayer: kind, time: entry.value)
            }
        }
        return WaqarDhikrPresentation.lastEnteredPrayer(at: now, entries: entries)
    }

    private func refreshAfterPrayerSuggestion(force: Bool = false) {
        let automatic = currentAutomaticPrayer()
        let changed = suggestedPrayerContext != automatic?.prayer
            || suggestedPrayerTime != automatic?.time

        suggestedPrayerContext = automatic?.prayer
        suggestedPrayerTime = automatic?.time

        // Preserve a user's explicit choice until a NEW adhan has entered, or until
        // they re-open the section. Avoid silently reverting their manual choice.
        if force || changed || !prayerSelectionIsManual {
            prayerSelectionIsManual = false
            selectedPrayerContext = automatic?.prayer
        }
    }

    // MARK: - Header

    private func header(_ items: [AdhkarItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Text(tr("الأذكار"))
                    .font(.largeTitle.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("adhkar.title")
                Spacer(minLength: 8)
                // D112: before iOS 26.1 there is no tab bar slot for «مشاركة», so it sits here.
                if !WaqarTabAccessory.isAvailable, router.adhkarShareItem != nil, panel.config.showsDhikrShare {
                    // D230: «شارك الذكر», the words first and the card a swipe away.
                    Button { router.dhikrShareRequest += 1 } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .background(P.card, in: Circle())
                            .shadow(color: P.shadow.opacity(0.1), radius: 6, y: 3)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("شارك هذا الذكر"))
                    .accessibilityIdentifier("adhkar.share")
                }
                sectionPicker
                Button { showsTasbih = true } label: {
                    WaqarBeadsMark()
                        .frame(width: 24, height: 24)
                        .foregroundStyle(P.accent)
                        .frame(width: 44, height: 44)
                        .background(P.card, in: Circle())
                        .shadow(color: P.shadow.opacity(0.1), radius: 6, y: 3)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("التسبيح"))
                .accessibilityIdentifier("adhkar.tasbih")
            }
            if selected == .afterPrayer {
                afterPrayerStatus
                afterPrayerPicker
            }
            if !items.isEmpty { progressRow(items) }
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    /// D182: «أ−» «تكبير» «أ+» (the middle word was «ملاءمة» until the owner chose «تكبير»); once enlarged it shows the size, e.g. «١١٢٪». One adjustable element for VoiceOver (swipe up / down).
    private var textSizeControl: some View {
        let level = WaqarDhikrTextSize.clamped(textSizeLevel)
        let value = WaqarDhikrTextSize.percent(forLevel: level).map { WaqarArabic.digits($0) + (WaqarWords.isArabic ? "٪" : "%") } ?? tr("تكبير")
        return HStack(spacing: 0) {
            Button { changeTextSize(by: -1) } label: {
                Text(tr("أ−")).frame(width: 38, height: 30).contentShape(Rectangle())
            }
            .disabled(level == WaqarDhikrTextSize.fitLevel)
            Text(value)
                .font(.caption.monospacedDigit())
                .foregroundStyle(P.muted)
                .lineLimit(1)
                .fixedSize()
                .frame(minWidth: 44)
            Button { changeTextSize(by: 1) } label: {
                Text(tr("أ+")).frame(width: 38, height: 30).contentShape(Rectangle())
            }
            .disabled(level == WaqarDhikrTextSize.largestLevel)
        }
        .font(.footnote.weight(.bold))
        .foregroundStyle(P.accent)
        .buttonStyle(.plain)
        .background(P.card, in: Capsule())
        .shadow(color: P.shadow.opacity(0.07), radius: 4, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("حجم خط الأذكار"))
        .accessibilityValue(level == WaqarDhikrTextSize.fitLevel ? tr("بلا تكبير، يصغر الذكر الطويل ليظهر كاملًا") : value)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: changeTextSize(by: 1)
            case .decrement: changeTextSize(by: -1)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("adhkar.textSize")
    }

    private func changeTextSize(by step: Int) {
        let next = WaqarDhikrTextSize.clamped(textSizeLevel + step)
        guard next != textSizeLevel else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { textSizeLevel = next }
    }

    /// Completed and current position are different: e.g. 3 done, current 4/23.
    private func progressRow(_ items: [AdhkarItem]) -> some View {
        let done = items.filter { count(of: $0) >= targetCount(for: $0) }.count
        let index = currentID.flatMap { id in items.firstIndex(where: { $0.id == id }) } ?? 0
        let position = currentID == Self.endID ? items.count : index + 1
        return VStack(spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(tr("الذكر {}/{}", WaqarArabic.digits(position), WaqarArabic.digits(items.count)))
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundStyle(P.ink)
                    .accessibilityLabel(tr("الذكر رقم {} من {}", WaqarArabic.digits(position), WaqarArabic.digits(items.count)))
                    .accessibilityIdentifier("adhkar.currentPosition")
                Spacer(minLength: 8)
                // D182: the text size control sits at the end of this row; at the largest text sizes,
                // where both do not fit, «أنجزت» gives way (the gold segments below still show it).
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        Text(done == items.count ? tr("أتممتها، تقبّل الله منك") :
                             tr("أنجزت {} من {}", WaqarArabic.digits(done), WaqarArabic.digits(items.count)))
                            .font(.footnote)
                            .foregroundStyle(P.muted)
                            .lineLimit(1)
                            .accessibilityIdentifier("adhkar.progress")
                        textSizeControl
                    }
                    textSizeControl
                }
            }
            // One segment per dhikr: gold when complete, dark for the one on screen.
            HStack(spacing: items.count > 40 ? 1 : 3) {
                ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
                    let complete = count(of: item) >= targetCount(for: item)
                    Capsule()
                        .fill(complete ? P.gold : (offset == index && currentID != Self.endID ? P.ink : P.track))
                        .frame(height: 5)
                }
            }
            .accessibilityHidden(true)
        }
    }

    /// The sections in one menu (design «ج»), instead of the row of chips; nine since D254.
    private var sectionPicker: some View {
        Menu {
            Picker(tr("القسم"), selection: $selected) {
                ForEach(shownSections) { section in
                    Label(section.shownTitle, systemImage: symbol(section)).tag(section)
                }
            }
            if ownLanguage.adhkar != nil {
                Toggle(tr("إظهار المعنى"), isOn: $showsMeaning)
                    .accessibilityIdentifier("adhkar.showMeaning")
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: symbol(selected))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 26, height: 26)
                    .background(LinearGradient(colors: sectionColors(selected),
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: WaqarLook.corner(9), style: .continuous))
                Text(selected.shownTitle)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(P.muted)
            }
            .foregroundStyle(P.ink)
            .padding(.leading, 8)
            .padding(.trailing, 12)
            .frame(minHeight: 44)
            .background(P.card, in: Capsule())
            .shadow(color: P.shadow.opacity(0.1), radius: 6, y: 3)
        }
        .accessibilityLabel(tr("القسم: {}", selected.shownTitle))
        .accessibilityHint(tr("اختر قسمًا آخر من الأذكار"))
        .accessibilityIdentifier("adhkar.sectionPicker")
    }

    private func sectionColors(_ section: WaqarAdhkarSection) -> [Color] {
        switch section {
        case .morning: return [Color(hex: 0xE9C25E), Color(hex: 0xC6952B)]
        case .evening: return [Color(hex: 0x5B5FA3), Color(hex: 0x2D2F66)]
        case .afterPrayer: return [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)]
        case .sleepAndWaking: return [Color(hex: 0x58B0AC), Color(hex: 0x27727A)]
        case .mosque: return [Color(hex: 0xC39A72), Color(hex: 0x87592F)]
        case .variousDuas: return [Color(hex: 0xE0858A), Color(hex: 0xB04E63)]
        case .hajjUmrah: return [Color(hex: 0x7C8794), Color(hex: 0x3F4955)]
        case .ruqyah: return [Color(hex: 0x6E9BC9), Color(hex: 0x2F5E8E)]
        case .sickness: return [Color(hex: 0x8DB58A), Color(hex: 0x4E7D4B)]
        }
    }

    private func visibleItems(in section: WaqarAdhkarSection) -> [AdhkarItem] {
        let entries = catalog?.releasedItems(in: section, verifiedQuranCorpus: library.isAvailable) ?? []
        guard section == .afterPrayer else { return entries }
        guard let prayer = selectedPrayerContext else { return [] }
        return entries.filter { WaqarDhikrPresentation.isSuitableAfterPrayer($0, prayer: prayer) }
    }

    /// The timetable chooses by default; users can manually switch to a different prayer.
    private var afterPrayerPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(WaqarAfterPrayerContext.allCases) { prayer in
                    let selectedPrayer = prayer == selectedPrayerContext
                    Button {
                        prayerSelectionIsManual = true
                        selectedPrayerContext = prayer
                    } label: {
                        Text(prayer.title)
                            .font(.caption.weight(selectedPrayer ? .semibold : .regular))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 37)
                            .foregroundStyle(selectedPrayer ? P.onAccent : P.ink)
                            .background(selectedPrayer ? P.accent : P.card, in: Capsule())
                            .overlay(Capsule().stroke(selectedPrayer ? .clear : P.track))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("adhkar.afterPrayer.\(prayer.rawValue)")
                    .accessibilityAddTraits(selectedPrayer ? .isSelected : [])
                }
            }
        }
        .accessibilityIdentifier("adhkar.afterPrayerPicker")
    }

    private var afterPrayerStatus: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let prayer = selectedPrayerContext {
                Text(prayerSelectionIsManual
                     ? tr("اخترت أذكار ما بعد صلاة {}", prayer.title)
                     : tr("أذكار آخر صلاة دخل وقتها: {}", prayer.title))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(P.accent)
                    .accessibilityIdentifier("adhkar.automaticPrayer")
                if prayerSelectionIsManual {
                    Button(tr("العودة للاختيار التلقائي")) {
                        refreshAfterPrayerSuggestion(force: true)
                    }
                    .font(.caption)
                    .accessibilityIdentifier("adhkar.restoreAutomaticPrayer")
                } else if let time = suggestedPrayerTime {
                    Text(tr("بحسب مواقيت {} · {}{} — دخول الوقت لا يعني تأكيد أداء الصلاة", session.city ?? tr("الموقع المختار"), WaqarDates.time(time, timeZone: session.currentTimeZone), WaqarDayKey.make(time, timeZone: session.currentTimeZone) != session.todayKey ? tr(" (أمس)") : ""))
                        .font(.caption2)
                        .foregroundStyle(P.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(tr("المواقيت غير متاحة؛ اختر الصلاة يدويًا"))
                    .font(.footnote)
                    .foregroundStyle(P.muted)
                    .accessibilityIdentifier("adhkar.automaticPrayerUnavailable")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var afterPrayerPrompt: some View {
        VStack(spacing: 12) {
            Image(systemName: "hands.sparkles.fill")
                .font(.largeTitle)
                .foregroundStyle(P.accent)
            Text(tr("بعد أي صلاة؟"))
                .font(.title3.weight(.bold))
            Text(tr("لم تتوفر مواقيت صلاة موثوقة لهذا الموقع. اختر الصلاة من الأعلى لعرض أذكارها، أو حدّد مدينتك من إعدادات المواقيت."))
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(P.muted)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .waqarHorizonCard()
        .padding(16)
        .accessibilityIdentifier("adhkar.afterPrayerPrompt")
    }

    // MARK: - Pages

    private func pager(_ items: [AdhkarItem]) -> some View {
        GeometryReader { geometry in
            let height = geometry.size.height
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            page(item, index: index, total: items.count, height: height)
                                .id(item.id)
                        }
                        endPage(items, height: height).id(Self.endID)
                    }
                    .scrollTargetLayout()
                }
                // Each outer page takes exactly one viewport. View-aligned snapping
                // and explicit top anchors prevent landing between two dhikr pages.
                .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
                .scrollPosition(id: $currentID, anchor: .top)
                .id("\(selected.rawValue)|\(selectedPrayerContext?.rawValue ?? "none")")
                .overlay(alignment: .bottom) {
                    dock(items) { target in move(to: target, using: proxy) }
                }
            }
        }
    }

    private func move(to id: String, using proxy: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
            currentID = id
            proxy.scrollTo(id, anchor: .top)
        }
    }

    private func page(_ item: AdhkarItem, index: Int, total: Int, height: CGFloat) -> some View {
        let available = max(height - clearance(for: item), 120)
        let chosen = WaqarDhikrTextSize.scale(forLevel: textSizeLevel)
        let meaning = self.meaning(of: item)
        return Group {
            if WaqarDhikrTextSize.clamped(textSizeLevel) == WaqarDhikrTextSize.fitLevel {
                // D182, not enlarged: the largest of these sizes at which the WHOLE dhikr fits the page, so
                // nothing is cut off and nothing needs scrolling; a short dhikr keeps the normal size.
                // Only a dhikr too long even at the smallest size scrolls (at that size).
                // D282: with a meaning, both whole while the Arabic stays near its size; else the Arabic as without it,
                // and the first lines of the meaning, which open the whole of it.
                ViewThatFits(in: .vertical) {
                    if meaning != nil {
                        ForEach(WaqarDhikrTextSize.meaningScales, id: \.self) { scale in
                            pageContent(item, index: index, meaning: meaning)
                                .environment(\.waqarDhikrScale, scale)
                        }
                    }
                    ForEach(WaqarDhikrTextSize.fitScales, id: \.self) { scale in
                        pageContent(item, index: index, meaning: meaning, room: .lines)
                            .environment(\.waqarDhikrScale, scale)
                    }
                    if meaning != nil {
                        ForEach(WaqarDhikrTextSize.fitScales.suffix(3), id: \.self) { scale in
                            pageContent(item, index: index, meaning: meaning, room: .button)
                                .environment(\.waqarDhikrScale, scale)
                        }
                    }
                    ScrollView(.vertical, showsIndicators: false) {
                        pageContent(item, index: index, meaning: meaning)
                            .environment(\.waqarDhikrScale, WaqarDhikrTextSize.minimumScale)
                            .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // D182 «أ+»: the reader's larger size, the same on every dhikr; a long one scrolls.
                ScrollView(.vertical, showsIndicators: false) {
                    pageContent(item, index: index, meaning: meaning)
                        .environment(\.waqarDhikrScale, chosen)
                        .frame(maxWidth: .infinity, minHeight: available)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        // D180: the dhikr's own height at the chosen size (not the page's, nor the fitted one) decides
        // between the circle and the bar, so neither the page growing for the bar nor the fitting
        // feeds back into the choice. Measured on a hidden copy.
        .background(alignment: .top) {
            pageContent(item, index: index, meaning: meaning)
                .environment(\.waqarDhikrScale, chosen)
                .fixedSize(horizontal: false, vertical: true)
                .hidden()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .onGeometryChange(for: Bool.self) { proxy in
                    WaqarAdhkarCounterLayout.usesBar(contentHeight: proxy.size.height, pageHeight: height)
                } action: { long in
                    guard long != longItems.contains(item.id) else { return }
                    withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.86)) {
                        if long { longItems.insert(item.id) } else { longItems.remove(item.id) }
                    }
                }
        }
        .frame(height: available)
        .frame(height: height, alignment: .top)
    }

    /// Its published meaning in the app's language (D282); nil in Arabic, when there is none, and when it is switched off.
    private func meaning(of item: AdhkarItem) -> WaqarDhikrMeanings.Shown? {
        showsMeaning ? ownLanguage.adhkar?.shown(item.id, quran: meaningsShown.current) : nil
    }

    /// One dhikr's words, notes and controls, drawn at the `waqarDhikrScale` in the environment.
    private func pageContent(_ item: AdhkarItem, index: Int, meaning: WaqarDhikrMeanings.Shown? = nil,
                             room: WaqarMeaningRoom = .whole) -> some View {
        WaqarDhikrScaled { dhikrScale in
            VStack(spacing: 16 * dhikrScale) {
                // D230: this dhikr came in a link someone sent.
                if item.id == received {
                    Text(tr("وصلك هذا الذكر"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(P.accent)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 5)
                        .background(Color(light: 0xE3ECDD, dark: 0x22301F), in: Capsule())
                        .accessibilityIdentifier("adhkar.received")
                }
                // Only a Quran passage gets a caption (its surah or «آية الكرسي»): other titles are
                // the dhikr's first words, and the position is already in «الذكر n/m» above.
                if item.segments?.contains(where: { $0.quran != nil }) == true || item.quranRef != nil {
                    Text(WaqarDhikrPresentation.title(for: item, in: selected))
                        .dhikrFont(.footnote, 13)
                        .foregroundStyle(P.muted)
                }
                if index == 0, selected == .morning || selected == .evening {
                    Text("الحمد لله وحده، والصلاة والسلام على من لا نبي بعده")
                        .dhikrFont(.subheadline, 15)
                        .foregroundStyle(P.muted)
                }
                if item.id == "AFTER_PRAYER_H66" {
                    let step = WaqarDhikrPresentation.afterPrayerIstighfarStep(at: count(of: item))
                    VStack(spacing: 10) {
                        Text(step.text)
                            .dhikrFont(.title2, 22)
                            .lineSpacing(9 * dhikrScale)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(step.label): \(WaqarArabic.digits(step.step))/\(WaqarArabic.digits(step.target))")
                            .dhikrFont(.subheadline, 15, weight: .semibold)
                            .foregroundStyle(P.accent)
                            .accessibilityIdentifier("adhkar.istighfarPhase")
                    }
                } else {
                    WaqarDhikrText(item: item, section: selected)
                }
                if WaqarDhikrPresentation.permitsOneWhenTired(id: item.id) {
                    VStack(spacing: 7) {
                        Text(tr("الأصل عشر مرات، وأجاز المصدر مرة واحدة عند الكسل."))
                            .dhikrFont(.footnote, 13)
                            .foregroundStyle(P.muted)
                        if !usesOneWhenTired(item) && count(of: item) <= 1 {
                            Button(tr("الاكتفاء بمرة عند الكسل")) {
                                chooseOneWhenTired(for: item)
                            }
                            .buttonStyle(.bordered)
                            .tint(P.accent)
                            .accessibilityIdentifier("adhkar.oneWhenTired")
                        } else if usesOneWhenTired(item) {
                            Text(tr("اخترت مرة واحدة لهذا اليوم"))
                                .dhikrFont(.caption, 12)
                                .foregroundStyle(P.accent)
                        }
                    }
                }
                if item.id == "AFTER_PRAYER_H70", let prayer = selectedPrayerContext {
                    Text(prayer.isDawnOrSunset ?
                         tr("سورة الإخلاص والفلق والناس: كل مجموعة ثلاث مرات بعد {}.", prayer.title) :
                         tr("سورة الإخلاص والفلق والناس: كل مجموعة مرة واحدة بعد {}.", prayer.title))
                        .dhikrFont(.footnote, 13)
                        .foregroundStyle(P.muted)
                        .accessibilityIdentifier("adhkar.afterPrayerSurahs")
                }
                if let context = WaqarDhikrPresentation.sourceUsageNote(itemID: item.id) {
                    Text(context)
                        .dhikrFont(.footnote, 13)
                        .foregroundStyle(P.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("adhkar.usageNote")
                }
                if let meaning {
                    WaqarDhikrMeaningText(meaning: meaning, room: room) { wholeMeaning = WaqarWholeMeaning(id: item.id, meaning: meaning) }
                }
                // No «ثلاث مرات» line: the counter below already shows «من n» (owner, 2026-11-19).
            }
            .foregroundStyle(P.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
    }

    /// Closing page (owner, 2026-11-04, option «E2»): the section's result, then «أذكارك اليوم» — a
    /// board of every released section with its progress — and a button to the next unfinished list.
    /// No source here: rights live only in «الحقوق والتراخيص».
    private func endPage(_ items: [AdhkarItem], height: CGFloat) -> some View {
        let allDone = items.allSatisfy { count(of: $0) >= targetCount(for: $0) }
        let available = max(height - Self.dockClearance, 120)
        return VStack(spacing: 0) {
            // Pinned header — always visible regardless of inner scroll position
            VStack(spacing: 16) {
                Image(systemName: allDone ? "checkmark.seal.fill" : "flag.checkered")
                    .font(.system(size: WaqarLook.text(38, .adhkar)))
                    .foregroundStyle(P.accent)
                    .accessibilityHidden(true)
                Text(allDone ? tr("أتممت {}، تقبّل الله منك.", selected.shownTitle) : tr("وصلت إلى آخر {}.", selected.shownTitle))
                    .font(.title3.weight(.bold))
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("adhkar.endNote")
            }
            .foregroundStyle(P.ink)
            .padding(.horizontal, 22)
            .padding(.top, 24)
            // Scrollable area for the board and next-list button
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 16) {
                    dailyBoard
                    if let next = nextIncompleteSection {
                        Button {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.85)) { selected = next }
                        } label: {
                            HStack(spacing: 6) {
                                Text(tr("تابع: {}", next.shownTitle))
                                Image(systemName: "arrow.forward")
                            }
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(P.onAccent)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 46)
                            .background(P.accent, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("adhkar.nextList")
                    }
                }
                .foregroundStyle(P.ink)
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(height: available)
        .frame(height: height, alignment: .top)
    }

    /// «أذكارك اليوم»: every released section with a status dot and its progress.
    private var dailyBoard: some View {
        let sections = dailySections
        return VStack(alignment: .leading, spacing: 0) {
            Text(tr("أذكارك اليوم"))
                .font(.subheadline.weight(.bold))
                .padding(.bottom, 10)
            ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                if index > 0 { Divider().padding(.vertical, 9) }
                let progress = sectionProgress(section)
                HStack(spacing: 10) {
                    Circle().fill(statusColor(progress)).frame(width: 8, height: 8)
                    Text(section.shownTitle)
                        .font(.subheadline)
                        .foregroundStyle(progress.done == 0 ? P.muted : P.ink)
                    Spacer(minLength: 8)
                    Text(statusText(progress))
                        .font(.caption)
                        .foregroundStyle(P.muted)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .waqarHorizonCard(radius: 20)
        .accessibilityIdentifier("adhkar.dailyBoard")
    }

    // MARK: - Daily board helpers

    private var dailySections: [WaqarAdhkarSection] {
        shownSections.filter { sectionProgress($0).total > 0 }
    }

    private func periodFor(_ section: WaqarAdhkarSection) -> WaqarAdhkarPeriod? {
        switch section {
        case .morning: return .morning
        case .evening: return .evening
        default: return nil
        }
    }

    private func sectionProgress(_ section: WaqarAdhkarSection) -> (done: Int, total: Int) {
        let items = visibleItems(in: section)
        let done = items.filter { item in
            count(of: item, in: section) >= targetCount(for: item)
        }.count
        return (done, items.count)
    }

    /// The next released section (after the current one, then wrapping) that is not yet complete.
    private var nextIncompleteSection: WaqarAdhkarSection? {
        let ordered = dailySections
        func incomplete(_ s: WaqarAdhkarSection) -> Bool {
            let p = sectionProgress(s); return p.done < p.total
        }
        let after = ordered.drop(while: { $0 != selected }).dropFirst()
        return after.first(where: incomplete) ?? ordered.first(where: { $0 != selected && incomplete($0) })
    }

    private func statusText(_ progress: (done: Int, total: Int)) -> String {
        if progress.total == 0 { return tr("غير متاحة") }
        if progress.done >= progress.total { return tr("اكتملت ✓") }
        if progress.done == 0 { return tr("لم تبدأ") }
        return tr("{} من {}", WaqarArabic.digits(progress.done), WaqarArabic.digits(progress.total))
    }

    private func statusColor(_ progress: (done: Int, total: Int)) -> Color {
        if progress.total > 0 && progress.done >= progress.total { return P.accent }
        if progress.done > 0 { return P.gold }
        return P.track
    }

    // MARK: - Counter dock

    @ViewBuilder private func dock(_ items: [AdhkarItem], scrollTo: @escaping (String) -> Void) -> some View {
        let shownID = currentID ?? items.first?.id
        if let index = items.firstIndex(where: { $0.id == shownID }) {
            let item = items[index]
            let count = count(of: item)
            let done = count >= targetCount(for: item)
            let bar = longItems.contains(item.id)
            let ring = bar ? WaqarAdhkarCounterLayout.barRing : WaqarAdhkarCounterLayout.fullRing
            // D180: one layout for both forms, so the circle shrinks and the nav row slides up beside it.
            // Full: the circle on top, the nav row under it. Bar: both centred on one line.
            ZStack(alignment: bar ? .center : .bottom) {
                HStack {
                    Button {
                        if index > 0 { scrollTo(items[index - 1].id) }
                    } label: {
                        Label(tr("السابق"), systemImage: "chevron.backward")
                            .frame(minHeight: 44)
                    }
                    .disabled(index == 0)
                    .accessibilityIdentifier("adhkar.previous")
                    Spacer(minLength: 8)
                    Text(done ? tr("اكتمل، اضغط للتالي") : tr("اضغط الدائرة للعدّ"))
                        .foregroundStyle(P.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .opacity(bar ? 0 : 1)
                        .accessibilityHidden(true)
                    Spacer(minLength: 8)
                    Button {
                        scrollTo(index + 1 < items.count ? items[index + 1].id : Self.endID)
                    } label: {
                        HStack(spacing: 5) {
                            Text(tr("التالي"))
                            Image(systemName: "chevron.forward").accessibilityHidden(true)
                        }
                        .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("adhkar.next")
                }
                .font(.footnote.weight(.semibold))
                .buttonStyle(.plain)
                .foregroundStyle(P.accent)
                .padding(.horizontal, 18)
                Button { tap(item, items: items, scrollTo: scrollTo) } label: {
                    counterFace(item, count: count, done: done, ring: ring)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.impact(weight: .light), trigger: count)
                .sensoryFeedback(.success, trigger: celebration)
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(tr("عدّاد {}", WaqarDhikrPresentation.title(for: item, in: selected)))
                .accessibilityValue(tr("{} من {}", WaqarArabic.digits(count), WaqarArabic.digits(targetCount(for: item))))
                .accessibilityHint(done ? tr("اكتمل، اضغط للذكر التالي") : tr("اضغط الدائرة للعدّ"))
                .accessibilityIdentifier("adhkar.counter.\(item.id)")
                .padding(.bottom, bar ? 0 : WaqarAdhkarCounterLayout.fullHeight - WaqarAdhkarCounterLayout.fullRing)
            }
            .frame(height: bar ? WaqarAdhkarCounterLayout.barRing : WaqarAdhkarCounterLayout.fullHeight)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity)
            .background(P.page)
        }
    }

    private func counterFace(_ item: AdhkarItem, count: Int, done: Bool, ring: CGFloat) -> some View {
        WaqarCounterFace(count: count, target: targetCount(for: item), done: done, ring: ring, celebration: celebration)
    }

    // MARK: - Counting

    private var period: WaqarAdhkarPeriod? {
        switch selected {
        case .morning: return .morning
        case .evening: return .evening
        default: return nil
        }
    }

    private var oneWhenTiredIDs: Set<String> {
        let parts = oneWhenTiredState.split(separator: "|", maxSplits: 1,
                                            omittingEmptySubsequences: false)
        guard parts.count == 2, String(parts[0]) == session.todayKey else { return [] }
        return Set(parts[1].split(separator: ",").map(String.init))
    }

    private func usesOneWhenTired(_ item: AdhkarItem) -> Bool {
        WaqarDhikrPresentation.permitsOneWhenTired(id: item.id)
            && oneWhenTiredIDs.contains(item.id)
    }

    private func chooseOneWhenTired(for item: AdhkarItem) {
        guard WaqarDhikrPresentation.permitsOneWhenTired(id: item.id),
              count(of: item) <= 1 else { return }
        let chosen = oneWhenTiredIDs.union([item.id]).sorted().joined(separator: ",")
        oneWhenTiredState = "\(session.todayKey)|\(chosen)"
    }

    private func targetCount(for item: AdhkarItem) -> Int {
        switch item.id {
        case "AFTER_PRAYER_H66": return WaqarDhikrPresentation.afterPrayerIstighfarTarget
        case "AFTER_PRAYER_H70":
            return selectedPrayerContext.map { WaqarDhikrPresentation.afterPrayerRepetitionTarget(item, prayer: $0) }
                ?? item.repeatCount
        default:
            return usesOneWhenTired(item) ? 1 : item.repeatCount
        }
    }

    private func localCountKey(for item: AdhkarItem, in section: WaqarAdhkarSection) -> String {
        guard section == .afterPrayer else { return item.id }
        // Separate recitations for the five prayers even within the same app session.
        return "afterPrayer.\(selectedPrayerContext?.rawValue ?? "unspecified").\(item.id)"
    }

    private func count(of item: AdhkarItem, in section: WaqarAdhkarSection) -> Int {
        if WaqarDhikrPresentation.isSharedDailyIstighfar(id: item.id) {
            return WaqarDhikrPresentation.sharedDailyIstighfarCount(
                morning: session.adhkarCount(id: "MORNING_H96", period: .morning),
                evening: session.adhkarCount(id: "EVENING_H96", period: .evening)
            )
        }
        if let bucket = periodFor(section) {
            return session.adhkarCount(id: item.id, period: bucket)
        }
        return localCounts[localCountKey(for: item, in: section), default: 0]
    }

    private func count(of item: AdhkarItem) -> Int { count(of: item, in: selected) }

    /// One tap = one count, capped at the approved repetitions. The last one celebrates and, after a
    /// short beat, moves to the next dhikr; tapping a completed dhikr moves on right away.
    private func tap(_ item: AdhkarItem, items: [AdhkarItem],
                     scrollTo: @escaping (String) -> Void) {
        let before = count(of: item)
        guard before < targetCount(for: item) else {
            advance(from: item, items: items, scrollTo: scrollTo)
            return
        }
        if let period {
            Task { await session.incrementAdhkar(id: item.id, period: period, target: item.repeatCount) }
        } else {
            localCounts[localCountKey(for: item, in: selected)] = before + 1
        }
        // The shared words follow the step shown (D134).
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { publishShareItem() }
        guard before + 1 >= targetCount(for: item) else { return }
        celebration += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + WaqarLook.number(.adhkarNextSeconds)) {
            if (currentID ?? items.first?.id) == item.id {
                advance(from: item, items: items, scrollTo: scrollTo)
            }
        }
    }

    private func advance(from item: AdhkarItem, items: [AdhkarItem],
                         scrollTo: (String) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        let next = index + 1 < items.count ? items[index + 1].id : Self.endID
        scrollTo(next)
    }

    // MARK: - Texts

    /// Shown only if a section has nothing that passes the gate (e.g. the Quran text is missing).
    private var gateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label(selected.shownTitle, systemImage: symbol(selected))
                    .font(.title3.weight(.bold))
                Spacer(minLength: 8)
                WaqarStatusBadge(text: tr("غير متاحة"))
            }
            Text(tr("تعذّر عرض أذكار هذا القسم الآن. الأذكار التي فيها آيات تُعرض من نص المصحف الرسمي، فإن لم يكن متاحًا لا تُعرض."))
                .font(.subheadline).foregroundStyle(P.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(P.ink)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .waqarHorizonCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("adhkar.gate")
    }

    private func symbol(_ section: WaqarAdhkarSection) -> String {
        switch section {
        case .morning: return "sun.max.fill"
        case .evening: return "moon.stars.fill"
        case .afterPrayer: return "hands.sparkles.fill"
        case .sleepAndWaking: return "bed.double.fill"
        case .mosque: return "building.columns.fill"
        case .variousDuas: return "heart.text.square.fill"
        case .hajjUmrah: return "tent.fill"
        case .ruqyah: return "book.closed.fill"
        case .sickness: return "cross.case.fill"
        }
    }
}

/// How much of a dhikr's meaning its page has room for: all of it, its first lines, or only the button that opens it.
private enum WaqarMeaningRoom { case whole, lines, button }

/// D282: a dhikr's published meaning, small under the Arabic, with the book it is from.
private struct WaqarDhikrMeaningText: View {
    let meaning: WaqarDhikrMeanings.Shown
    let room: WaqarMeaningRoom
    let onWhole: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            if room != .button {
                Text(verbatim: meaning.text)
                    .dhikrFont(.footnote, 14)
                    .lineSpacing(2)
                    .foregroundStyle(WaqarHorizonPalette.muted)
                    .lineLimit(room == .lines ? 2 : nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("adhkar.meaning")
                Text(verbatim: meaning.credit)
                    .font(.caption2)
                    .foregroundStyle(WaqarHorizonPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if room != .whole {
                Button(action: onWhole) {
                    Text(tr("المعنى كاملًا"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WaqarHorizonPalette.accent)
                        .frame(minHeight: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("adhkar.meaning.whole")
            }
        }
        .environment(\.layoutDirection, meaning.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}

/// The dhikr whose whole meaning is open.
private struct WaqarWholeMeaning: Identifiable {
    let id: String
    let meaning: WaqarDhikrMeanings.Shown
}

private struct WaqarWholeMeaningSheet: View {
    let meaning: WaqarDhikrMeanings.Shown

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(tr("المعنى"))
                    .font(.title3.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                    .environment(\.layoutDirection, .waqar)
                Text(verbatim: meaning.text)
                    .font(.body)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                if let link = meaning.link {
                    Link(destination: link) { Text(verbatim: meaning.credit).font(.footnote).underline() }
                        .foregroundStyle(WaqarHorizonPalette.accent)
                } else {
                    Text(verbatim: meaning.credit).font(.footnote).foregroundStyle(WaqarHorizonPalette.muted)
                }
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(WaqarHorizonPalette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            .environment(\.layoutDirection, meaning.isRightToLeft ? .rightToLeft : .leftToRight)
        }
        .background(WaqarHorizonPalette.page.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// The words of one approved dhikr: the source's own text, and Quran passages from the official text.
struct WaqarDhikrText: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    /// D182: 1 normally; smaller when the page fits a long dhikr, larger after «أ+».
    @Environment(\.waqarDhikrScale) private var scale
    let item: AdhkarItem
    let section: WaqarAdhkarSection

    var body: some View {
        VStack(spacing: 14 * scale) {
            if item.id == "SLEEP_H99" {
                // The source's «يجمع كفيه ثم ينفث...» is a method, not spoken text.
                // Show the method separately and read the THREE surahs from the verified Mushaf.
                Text(tr("كيفية الأداء: اجمع كفيك، وانفث فيهما، واقرأ السور الثلاث، ثم امسح بهما ما استطعت من جسدك، بدءًا بالرأس والوجه. كرّر ذلك ثلاث مرات."))
                    .dhikrFont(.footnote, 13)
                    .foregroundStyle(WaqarHorizonPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("adhkar.sleepMethod")
                let surahs = item.segments?.compactMap(\.quran) ?? []
                ForEach(Array(surahs.enumerated()), id: \.offset) { _, passage in
                    Text("بسم الله الرحمن الرحيم")
                        .dhikrFont(.subheadline, 15)
                    quran(passage)
                }
            } else if let segments = item.segments {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    if let text = segment.text {
                        words(WaqarDhikrPresentation.recitation(from: text, itemID: item.id, section: section))
                    } else if let ref = segment.quran {
                        quran(ref)
                    }
                }
            } else if let text = item.bodyAr {
                words(WaqarDhikrPresentation.recitation(from: text, itemID: item.id, section: section))
            } else if let ref = item.quranRef {
                quran(ref)
            }
        }
    }

    @ViewBuilder private func words(_ text: String) -> some View {
        if !text.isEmpty {
            Text(text)
                .arabicContent()
                .dhikrFont(.title2, 22)
                .lineSpacing(10 * scale)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The passage from the official text, joined into one paragraph; a passage that starts mid-verse
    /// (e.g. the travel dhikr from «سُبۡحَٰنَ ٱلَّذِي سَخَّرَ») drops the verse's earlier words.
    private func quran(_ ref: QuranPassage) -> some View {
        let verses = (ref.fromAyah...ref.toAyah).compactMap { library.verse(WaqarVerseKey(surah: ref.surah, ayah: $0)) }
        let text = verses.enumerated().map { index, verse -> String in
            let shown = WaqarQuranLibrary.displayText(verse.uthmaniText)
            guard index == 0, let from = ref.fromWord, from > 1 else { return shown }
            // Words are counted without a leading rub' al-hizb mark (۞), as in the dataset (D193: Al-Anbiya 83).
            var words = shown.split(separator: " ", omittingEmptySubsequences: false)
            if words.first == "\u{06DE}" { words.removeFirst() }
            return words.dropFirst(from - 1).joined(separator: " ")
        }.joined(separator: " ")
        return Text(text)
            .arabicContent()
            .dhikrFont(.title2, 26, custom: WaqarQuranLibrary.fontName)
            .lineSpacing(12 * scale)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - D182 text size

private struct WaqarDhikrScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    /// D182: the factor a dhikr's text is drawn at (1 = the normal size for the reader's Dynamic Type).
    var waqarDhikrScale: CGFloat {
        get { self[WaqarDhikrScaleKey.self] }
        set { self[WaqarDhikrScaleKey.self] = newValue }
    }
}

/// Hands the environment's dhikr scale to content that sizes spacing with it.
struct WaqarDhikrScaled<Content: View>: View {
    @Environment(\.waqarDhikrScale) private var scale
    @ViewBuilder let content: (CGFloat) -> Content
    var body: some View { content(scale) }
}

/// A text style's size (following Dynamic Type, as `.font(style)` does) times the dhikr scale.
/// `base` is the style's size at the default text size: footnote 13, subheadline 15, title2 22.
private struct WaqarDhikrFont: ViewModifier {
    @Environment(\.waqarDhikrScale) private var scale
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let custom: String?

    init(style: Font.TextStyle, base: CGFloat, weight: Font.Weight, custom: String?) {
        _size = ScaledMetric(wrappedValue: base, relativeTo: style)
        self.weight = weight
        self.custom = custom
    }

    @ViewBuilder func body(content: Content) -> some View {
        if let custom {
            content.font(.custom(custom, fixedSize: size * scale))
        } else {
            content.font(.system(size: size * scale, weight: weight))
        }
    }
}

extension View {
    func dhikrFont(_ style: Font.TextStyle, _ base: CGFloat, weight: Font.Weight = .regular,
                   custom: String? = nil) -> some View {
        modifier(WaqarDhikrFont(style: style, base: base, weight: weight, custom: custom))
    }
}

/// A short burst of gold and green dots around the counter when a dhikr is complete.
struct WaqarBurst: View {
    let trigger: Int

    private struct Frame {
        var distance: CGFloat = 0
        var opacity: Double = 0
        var scale: CGFloat = 1
    }

    var body: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { index in
                let angle = Double(index) / 12 * 2 * .pi
                Circle()
                    .fill(index % 3 == 0 ? WaqarHorizonPalette.accent : WaqarHorizonPalette.gold)
                    .frame(width: 7, height: 7)
                    .keyframeAnimator(initialValue: Frame(), trigger: trigger) { view, frame in
                        view
                            .scaleEffect(frame.scale)
                            .offset(x: CGFloat(cos(angle)) * frame.distance, y: CGFloat(sin(angle)) * frame.distance)
                            .opacity(frame.opacity)
                    } keyframes: { _ in
                        KeyframeTrack(\.distance) {
                            LinearKeyframe(0, duration: 0.01)
                            CubicKeyframe(CGFloat(52 + (index % 4) * 6), duration: 0.6)
                        }
                        KeyframeTrack(\.opacity) {
                            LinearKeyframe(1, duration: 0.01)
                            LinearKeyframe(1, duration: 0.25)
                            LinearKeyframe(0, duration: 0.35)
                        }
                        KeyframeTrack(\.scale) {
                            LinearKeyframe(1, duration: 0.01)
                            CubicKeyframe(0.4, duration: 0.6)
                        }
                    }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The counting circle of the adhkar page and of «التسبيح» (D272): the gold ring, the number and «من».
struct WaqarCounterFace: View {
    let count: Int
    let target: Int
    let done: Bool
    let ring: CGFloat
    /// Bumped when the count is complete: the burst.
    let celebration: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private typealias P = WaqarHorizonPalette

    var body: some View {
        let k = WaqarAdhkarCounterLayout.scale(for: ring)
        let line = max(6, 10 * k)
        return ZStack {
            Circle().stroke(P.track, lineWidth: line)
            Circle()
                .trim(from: 0, to: min(CGFloat(count) / CGFloat(max(target, 1)), 1))
                .stroke(P.gold, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: count)
            Circle()
                .fill(LinearGradient(colors: [P.heroTop, P.heroBottom],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .padding(line + 1)
            Group {
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 40 * k, weight: .bold))
                        .transition(.scale.combined(with: .opacity))
                } else {
                    VStack(spacing: 0) {
                        Text(verbatim: WaqarArabic.digits(count))
                            .font(WaqarBrandFont.time(size: 40 * k, relativeTo: .largeTitle, weight: .medium,
                                                      fallback: .largeTitle.weight(.semibold)))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(count)))
                        Text(verbatim: tr("من {}", WaqarArabic.digits(target)))
                            .font(k < 1 ? .system(size: WaqarLook.text(10, .adhkar), weight: .semibold) : .caption.weight(.semibold))
                            .foregroundStyle(Color(hex: 0xE3C995))
                    }
                }
            }
            .foregroundStyle(P.onHero)
            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.6), value: done)
            if !reduceMotion { WaqarBurst(trigger: celebration).allowsHitTesting(false) }
        }
        .frame(width: ring, height: ring)
        .shadow(color: P.shadow.opacity(0.22), radius: 12 * k, y: 7 * k)
        // The value is captured here, on the main actor: the content closure is Sendable.
        .keyframeAnimator(initialValue: 1.0, trigger: count) { [reduceMotion] view, scale in
            view.scaleEffect(reduceMotion ? 1 : scale)
        } keyframes: { _ in
            CubicKeyframe(0.9, duration: 0.08)
            SpringKeyframe(1.0, duration: 0.3, spring: .bouncy)
        }
    }
}
