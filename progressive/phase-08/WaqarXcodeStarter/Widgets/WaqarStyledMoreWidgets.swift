import AppIntents
import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D260 phase 2 (owner, 2026-12-26, «كمل صفحات الويدجت كلها»): the other thirteen widgets of «الويدجت» drawn in the
// look saved there (SPEC-ALL §3 items 9–21 and §4.9), with the pieces of WaqarStyledWidgets.swift and the app's own
// data only: the reading place and the khatma, today's verse and dua, the adhkar of the moment and the widget's own
// count, the recitation, the Hijri date, the Qibla's bearing and the panel's widget. Their buttons stay what they are
// today: the counter's App Intents, the recitation's play and reciter and surah buttons, and the links that open
// the app. In the editor's preview a tap on any part hides it instead. Compiled in the widget extension and the app.

extension WaqarStyledLayout {
    /// The thirteen, by the page's id.
    @ViewBuilder var more: some View {
        switch card.id {
        case "resume": resume
        case "khatma": khatma
        case WaqarWidgetCatalog.verseOfDay: verse
        case WaqarWidgetCatalog.hadithOfDay: hadith
        case "wird": wird
        case "adhkar": adhkar
        case "acount", "acountm": counter
        case "dua": dua
        case "listen": listen
        case "listens": listenSmall
        case "hijri": hijriLeaf
        case "qibla": qibla
        case "panel": panel
        default: EmptyView()
        }
    }

    // MARK: Pieces

    func part(_ id: String, contains: Set<String> = []) -> WaqarStyledPart {
        WaqarStyledPart(id: id, label: label(id), contains: contains)
    }

    /// `text` in the chosen digits («123» or «١٢٣»).
    func n(_ text: String) -> String { WaqarWidgetNumbers.shown(text, digits: style.dig) }

    /// The title on the reading side; the city and a widget's own word (SPEC `H()`) across from it.
    func titled<V: View>(_ title: String, @ViewBuilder extra: () -> V) -> some View {
        HStack(spacing: 6) {
            if on("title") {
                text(title, ink.heading(11.5)).lineLimit(1).minimumScaleFactor(0.7).modifier(part("title"))
            }
            Spacer(minLength: 4)
            if on("city"), let city = facts.city {
                HStack(spacing: 2) {
                    Image(systemName: "location.fill").font(.system(size: 8 * ink.k)).foregroundStyle(ink.t2)
                    text(city, ink.body(10.5), ink.t2).lineLimit(1)
                }
                .modifier(part("city"))
            }
            extra()
        }
    }

    func titled(_ title: String) -> some View { titled(title) { EmptyView() } }

    /// A widget's own word across from its title.
    func aside(_ value: String) -> some View {
        text(value, ink.body(10.5), ink.t2).lineLimit(1).minimumScaleFactor(0.7)
    }

    /// A line of words under the big one (SPEC `.t2`).
    func note(_ value: String) -> some View {
        text(value, ink.body(11), ink.t2).lineLimit(1).minimumScaleFactor(0.7)
    }

    /// Quran text, always in the mushaf's own font («آيات القرآن تبقى بخط المصحف دايم»), never cut.
    func ayah(_ value: String, _ size: CGFloat) -> some View {
        Text(value)
            .arabicContent()
            .font(.custom(ResumeQuranSmallView.mushafFont, size: size * ink.k))
            .foregroundStyle(ink.t)
            .shadow(color: ink.shadow ? ink.shadowColor : .clear, radius: 1.5, y: 1)
            .lineSpacing(3)
            .minimumScaleFactor(0.4)
    }

    /// Runs `intent` in a real widget, as the widget does today; in the editor a tap hides the part instead.
    @ViewBuilder func acting<I: AppIntent, V: View>(_ intent: I, _ content: V) -> some View {
        if tap == nil {
            Button(intent: intent) { content }.buttonStyle(.plain)
        } else {
            content
        }
    }

    /// A round accent button (SPEC `.play`, `.acc-fill`): filled, an accent ring, or bare.
    func disc<V: View>(_ content: V, size: CGFloat) -> some View {
        ZStack {
            if style.parts == .fill { Circle().fill(ink.acc) }
            if style.parts == .line { Circle().strokeBorder(ink.acc, lineWidth: 2) }
            content
        }
        .frame(width: size * ink.k, height: size * ink.k)
    }

    /// Words on a round accent button.
    var onDisc: Color { style.parts == .fill ? ink.goT : ink.t }

    private func message(_ value: String) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            text(value, ink.body(11), ink.t2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: «متابعة القرآن»

    private var resume: some View {
        let snapshot = facts.snapshot
        return VStack(alignment: .leading, spacing: 3) {
            titled(tr("متابعة القرآن"))
            Spacer(minLength: 0)
            if let page = snapshot?.quranPage {
                if on("surah") {
                    text(snapshot?.quranSurahPlain ?? tr("الصفحة {}", n(String(page))), ink.heading(24))
                        .lineLimit(1).minimumScaleFactor(0.5).modifier(part("surah"))
                }
                if on("page") {
                    note(n(tr("الصفحة {} · الجزء {}", String(page), String(KhatmaView.juz(of: page))))).modifier(part("page"))
                }
                if on("bar") { bar(snapshot?.confirmedKhatmaFraction ?? 0).padding(.top, 3).modifier(part("bar")) }
                if on("btn") { go(tr("تابع ←")).padding(.top, 4).modifier(part("btn")) }
            } else {
                if on("surah") { text(tr("لم تبدأ القراءة بعد"), ink.heading(15)).lineLimit(2).modifier(part("surah")) }
                if on("page") {
                    text(tr("افتح القرآن في وقار لتبدأ."), ink.body(11), ink.t2).fixedSize(horizontal: false, vertical: true)
                        .modifier(part("page"))
                }
                if on("btn") { go(tr("ابدأ ←")).padding(.top, 4).modifier(part("btn")) }
            }
        }
    }

    // MARK: «تقدّم الختمة»

    private var khatma: some View {
        let pages = min(604, max(0, facts.snapshot?.khatmaPagesConfirmed ?? 0))
        let done = (0..<30).filter { pages >= juzEnd($0) }.count
        let left = 30 - done
        return VStack(alignment: .leading, spacing: 3) {
            titled(tr("تقدّم الختمة"))
            if on("pct") {
                text(n(WaqarArabic.progressPercent(Double(pages) / 604)), ink.heading(30)).lineLimit(1).minimumScaleFactor(0.5)
                    .modifier(part("pct"))
            }
            Spacer(minLength: 2)
            if on("juz") {
                VStack(spacing: 3 * ink.k) {
                    ForEach(0..<3, id: \.self) { row in
                        HStack(spacing: 3 * ink.k) {
                            ForEach(0..<10, id: \.self) { column in juzDot(row * 10 + column, pages: pages) }
                        }
                    }
                }
                .accessibilityHidden(true)
                .modifier(part("juz"))
            }
            if on("left") {
                note(left == 0 ? tr("اكتملت الختمة")
                     : n(tr("بقي {}", WaqarArabic.count(left, singular: "جزء", dual: "جزءان", plural: "أجزاء", one: "جزء واحد"))))
                    .padding(.top, 2)
                    .modifier(part("left"))
            }
        }
    }

    private func juzEnd(_ index: Int) -> Int {
        (index + 1 < KhatmaView.juzStarts.count ? KhatmaView.juzStarts[index + 1] : 605) - 1
    }

    /// One juz: read through (the accent), being read (the accent up to the page), or still ahead.
    private func juzDot(_ index: Int, pages: Int) -> some View {
        let start = KhatmaView.juzStarts[index], end = juzEnd(index)
        let read = pages >= end
        let share = read ? 1 : (pages >= start ? Double(pages - start + 1) / Double(end - start + 1) : 0)
        let shape = RoundedRectangle(cornerRadius: 3 * ink.k, style: .continuous)
        return shape
            .fill(read ? ink.acc : (style.parts == .fill ? ink.cell : Color.clear))
            .overlay { if style.parts == .line && !read { shape.strokeBorder(ink.ln, lineWidth: 1) } }
            .overlay {
                if !read && share > 0 {
                    GeometryReader { g in
                        Rectangle().fill(ink.acc).frame(width: g.size.width * share).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .clipShape(shape)
                }
            }
            .frame(height: 8 * ink.k)
    }

    // MARK: «آية اليوم»

    private var verse: some View {
        let daily = facts.dailyText
        let size: CGFloat = family == .systemLarge ? 28 : family == .systemMedium ? 21 : 18
        return said(tr("آية اليوم"), source: daily?.verseReference.map { n(tr("سورة {}", WaqarPlainName.of($0))) }, share: on("share")) { words, shadow in
            if let verse = daily?.verse {
                if on("text") {
                    Text(verse)
                        .arabicContent()
                        .font(.custom(ResumeQuranSmallView.mushafFont, size: size * ink.k))
                        .foregroundStyle(words)
                        .shadow(color: shadow, radius: 2.5, y: 1)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .minimumScaleFactor(0.4)
                        .modifier(part("text"))
                }
            } else {
                hint(tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."), words, shadow)
            }
        }
    }

    // MARK: «حديث اليوم»

    /// D293: its words alone, whole. One too long to be read here says so, and its page has all of it.
    @ViewBuilder private var hadith: some View {
        if let hadith = extras.hadith {
            said(tr("حديث اليوم"), source: nil, share: false) { words, shadow in
                let largest: CGFloat = family == .systemLarge ? 29 : family == .systemMedium ? 23 : 19
                ViewThatFits(in: .vertical) {
                    ForEach(Array(stride(from: largest, through: 13, by: -1.5)), id: \.self) { size in
                        Text(hadith)
                            .arabicContent()
                            .font(.custom(WaqarStyledFonts.amiri, fixedSize: size * ink.k))
                            .lineSpacing(1)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(words)
                            .shadow(color: shadow, radius: 2.5, y: 1)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    hint(tr("حديث طويل، اضغط لقراءته كاملًا مع شرحه"), words, shadow)
                }
            }
        } else if extras.waits {
            said(tr("حديث اليوم"), source: nil, share: false) { words, shadow in hint(tr("افتح وقار ليظهر حديث اليوم."), words, shadow) }
        } else {
            verse
        }
    }

    private func hint(_ value: String, _ words: Color, _ shadow: Color) -> some View {
        Text(value).font(ink.body(family == .systemLarge ? 17 : 14)).foregroundStyle(words).shadow(color: shadow, radius: 2.5, y: 1)
            .multilineTextAlignment(.center).minimumScaleFactor(0.7)
    }

    /// What the verse and the hadith share: the title, the words in the middle, and `source` where there is room for it.
    private func said<V: View>(_ title: String, source: String?, share: Bool, @ViewBuilder words: (Color, Color) -> V) -> some View {
        let photo = on("photo"), framed = !photo && style.bg == .frame, large = family == .systemLarge
        // «تلقائي» over a photo is the approved cream with its shadow.
        let colour = photo && style.txt == .auto ? styledRGB(0xFFF9EC) : ink.t
        let shadow = photo && style.tsh == .auto ? (style.txt == .d ? Color.white : .black).opacity(0.55) : ink.shadow ? ink.shadowColor : .clear
        let quiet = framed && style.txt == .auto ? WidgetHero.goldInk : colour
        return VStack(spacing: 3) {
            if on("title") {
                Text(title).font(ink.body(large ? 14 : 12, bold: true)).foregroundStyle(quiet).shadow(color: shadow, radius: 2.5, y: 1)
                    .padding(.horizontal, framed ? 13 : 0)
                    .background { if framed { Capsule().fill(WidgetHero.goldSoft).overlay(Capsule().stroke(WidgetColors.sand, lineWidth: 1)) } }
                    .modifier(part("title"))
                    .frame(maxWidth: .infinity, alignment: framed ? .center : .leading)
            }
            words(colour, shadow).frame(maxWidth: .infinity, maxHeight: .infinity)
            // The small size has room for the verse alone.
            if share || (source != nil && on("ref") && family != .systemSmall) {
                HStack(spacing: 6) {
                    if let source, on("ref"), family != .systemSmall {
                        Text(source).font(ink.body(large ? 12.5 : 11)).foregroundStyle(quiet).opacity(framed ? 1 : 0.9).shadow(color: shadow, radius: 2.5, y: 1)
                            .lineLimit(1).minimumScaleFactor(0.7).modifier(part("ref"))
                    }
                    if share {
                        if !framed { Spacer(minLength: 4) }
                        // The app's daily verse, with its share action, is on «الرئيسية» (what the widget opens).
                        linked(WaqarDeepLink.tab(.home).url, go(tr("شارك"))).modifier(part("share"))
                    }
                }
                .frame(maxWidth: .infinity, alignment: framed ? .center : .leading)
            }
        }
    }

    // MARK: «ورد اليوم»

    private var wird: some View {
        VStack(alignment: .leading, spacing: 6) {
            titled(tr("ورد اليوم")) {
                if on("date"), let hijri { aside(n(hijri)).modifier(part("date")) }
            }
            if on("quran") || on("adhkar") {
                HStack(spacing: 6) {
                    if on("quran") {
                        linked(WaqarDeepLink.quranResume.url, wirdQuran).modifier(part("quran", contains: ["check"]))
                    }
                    if on("adhkar") {
                        linked(WaqarDeepLink.tab(.adhkar).url, wirdAdhkar).modifier(part("adhkar", contains: ["btn"]))
                    }
                }
                .frame(maxHeight: .infinity)
            } else {
                Spacer(minLength: 0)
            }
        }
    }

    private var wirdQuran: some View {
        let snapshot = facts.snapshot
        let place = snapshot?.quranPage.map { page in (snapshot?.quranSurahPlain.map { $0 + " · " } ?? "") + n(String(page)) }
        return cell(VStack(alignment: .leading, spacing: 3) {
            text(tr("القرآن"), ink.body(10.5), ink.t2)
            text(place ?? tr("افتح القرآن لتبدأ وردك."), place == nil ? ink.body(11) : ink.heading(15))
                .lineLimit(2).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            // The app keeps no «done today» for the Quran: the mark carries the khatma's share, as the widget's header does today.
            if on("check") {
                pill(text(n(tr("الختمة {}", WaqarArabic.progressPercent(snapshot?.confirmedKhatmaFraction ?? 0))),
                          ink.body(10.5, bold: true)).lineLimit(1).minimumScaleFactor(0.7))
                    .modifier(part("check"))
            }
        }
        .padding(10 * ink.k)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading))
    }

    private var wirdAdhkar: some View {
        let moment = WaqarAdhkarMoment(date: facts.entry.date, zone: facts.zone)
        return cell(VStack(alignment: .leading, spacing: 3) {
            text(tr("الأذكار"), ink.body(10.5), ink.t2)
            text(moment.title, ink.heading(15)).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            if on("btn") { go(tr("ابدأ")).modifier(part("btn")) }
        }
        .padding(10 * ink.k)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading))
    }

    // MARK: «أذكار اليوم»

    private var adhkar: some View {
        let moment = WaqarAdhkarMoment(date: facts.entry.date, zone: facts.zone)
        let when: String
        switch moment.kind {
        case .morning: when = tr("قبل الظهر")
        case .evening: when = tr("بعد العصر")
        case .midday: when = tr("الصباح والمساء وبعد الصلاة")
        }
        return VStack(alignment: .leading, spacing: 3) {
            titled(tr("أذكار اليوم"))
            Spacer(minLength: 0)
            if on("name") { text(moment.title, ink.heading(22)).lineLimit(1).minimumScaleFactor(0.6).modifier(part("name")) }
            if on("time") { note(when).modifier(part("time")) }
            if on("btn") { go(tr("ابدأ ←")).padding(.top, 4).modifier(part("btn")) }
        }
    }

    // MARK: «عدّاد الأذكار» (large) and «عدّاد الأذكار — متوسط»

    @ViewBuilder private var counter: some View {
        let moment = WaqarWidgetAdhkarCount.section(at: facts.entry.date, snapshot: facts.snapshot)
        if let list = facts.snapshot?.countedAdhkar(moment.section), !list.items.isEmpty {
            let count = WaqarWidgetAdhkarCount.current(stored: extras.count, period: moment.period, list: list)
            let items = list.items.count
            let at = min(max(count.at, 0), items - 1)
            let dhikr = list.items[at]
            let left = count.left.indices.contains(at) ? count.left[at] : dhikr.count
            let step = n(tr("{} من {}", String(count.done ? items : min(count.at + 1, items)), String(items)))
            if card.id == "acount" {
                VStack(spacing: 8) {
                    titled(moment.section.title) { if on("step") { aside(step).modifier(part("step")) } }
                    if count.done {
                        counted(moment.section, rest: list.rest).frame(maxHeight: .infinity)
                    } else {
                        if on("text") {
                            text(dhikr.text, ink.heading(24)).arabicContent().multilineTextAlignment(.center).lineSpacing(4).minimumScaleFactor(0.35)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .modifier(part("text"))
                        } else {
                            Spacer(minLength: 0)
                        }
                        HStack(spacing: 16) {
                            if on("arrows") { arrow(-1).modifier(part("arrows")) }
                            if on("count") { countButton(left: left, total: dhikr.count, size: 110).modifier(part("count", contains: ["goal"])) }
                            if on("arrows") { arrow(1).modifier(part("arrows")) }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    titled(moment.section.title) { if on("step") { aside(step).modifier(part("step")) } }
                    if count.done {
                        counted(moment.section, rest: list.rest).frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        HStack(spacing: 12) {
                            if on("text") {
                                text(dhikr.text, ink.heading(19)).arabicContent().lineSpacing(3).minimumScaleFactor(0.35)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                                    .modifier(part("text"))
                            } else {
                                Spacer(minLength: 0)
                            }
                            if on("count") { countButton(left: left, total: dhikr.count, size: 84).modifier(part("count", contains: ["goal"])) }
                        }
                        .frame(maxHeight: .infinity)
                    }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                titled(moment.section.title)
                message(tr("افتح وقار لتظهر الأذكار هنا."))
            }
        }
    }

    /// The big button: how many were said of this dhikr, and of how many. A tap counts one, as today.
    private func countButton(left: Int, total: Int, size: CGFloat) -> some View {
        let said = max(0, total - left)
        return acting(WaqarAdhkarCountIntent(step: 0), disc(VStack(spacing: 0) {
            text(n(String(said)), ink.body(size * 0.3, bold: true), onDisc, shadow: style.parts == .fill ? false : nil)
                .lineLimit(1).minimumScaleFactor(0.5)
            if on("goal") {
                text(n(tr("من {}", String(total))), ink.body(size * 0.1), onDisc, shadow: style.parts == .fill ? false : nil)
                    .lineLimit(1).modifier(part("goal"))
            }
        }
        .padding(.horizontal, size * 0.14 * ink.k), size: size))
        .accessibilityLabel(tr("عدّ"))
        .accessibilityValue(tr("بقي {}", WaqarArabic.digits(left)))
    }

    /// The dhikr before or after (-1, 1), as the arrows of today.
    private func arrow(_ step: Int) -> some View {
        acting(WaqarAdhkarCountIntent(step: step),
               pill(Image(systemName: step < 0 ? "chevron.backward" : "chevron.forward")
                   .font(.system(size: 16 * ink.k, weight: .bold))
                   .foregroundStyle(ink.t)
                   .frame(width: 26 * ink.k, height: 26 * ink.k)))
            .accessibilityLabel(step < 0 ? tr("السابق") : tr("التالي"))
    }

    /// All of this section said: «تقبّل الله», and the rest in the app.
    private func counted(_ section: WaqarWidgetAdhkarSection, rest: Int) -> some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)
            text(tr("تقبّل الله"), ink.heading(card.id == "acount" ? 24 : 19))
            text(rest > 0 ? n(tr("أنهيت ما هنا، وبقي {} في التطبيق", String(rest))) : tr("أنهيتها كلها"), ink.body(12), ink.t2)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75)
            linked(WaqarDeepLink.adhkarSection(section.lockSection).url, go(tr("أكملها في وقار")))
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: «دعاء اليوم» (small and medium)

    private var dua: some View {
        let daily = facts.dailyText
        let wide = family == .systemMedium
        return VStack(alignment: .leading, spacing: 4) {
            titled(tr("دعاء اليوم"))
            if let words = daily?.dua {
                if on("text") {
                    Group {
                        if daily?.duaIsQuran == true {
                            ayah(words, wide ? 19 : 16)
                        } else {
                            text(words, ink.heading(wide ? 16 : 13.5)).arabicContent().lineSpacing(3).minimumScaleFactor(0.4)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .modifier(part("text"))
                } else {
                    Spacer(minLength: 0)
                }
                if on("src"), let source = daily?.duaReference.map(WaqarPlainName.of) { note(source).modifier(part("src")) }
            } else {
                message(tr("افتح وقار ليظهر دعاء اليوم."))
            }
        }
    }

    // MARK: «الاستماع» (large) and «الاستماع — صغير»

    /// Before anything was played: the first reciter's Al-Kahf, as the widget shows it today.
    private var recitation: WaqarWidgetListening {
        extras.listening ?? WaqarWidgetListening(reciterKey: WaqarWidgetListening.reciters[0], reciterName: tr("ياسر الدوسري"),
                                                 surah: 18, surahName: "", playing: false, started: false, position: 0,
                                                 duration: 0, measuredAt: facts.entry.date,
                                                 favorites: WaqarWidgetListening.defaultFavorites.map {
                                                     WaqarWidgetListening.Surah(number: $0, name: "")
                                                 },
                                                 reciterNames: [:])
    }

    private func surahName(_ number: Int, _ name: String) -> String {
        if !name.isEmpty { return WaqarPlainName.of(name) }
        return WaqarWords.surah(number) ?? [18: "الكهف", 36: "يس", 67: "الملك"][number] ?? WaqarArabic.digits(number)
    }

    private func playButton(_ size: CGFloat) -> some View {
        let playing = recitation.playing
        return acting(WaqarListeningIntent(command: "toggle"),
                      disc(Image(systemName: playing ? "pause.fill" : "play.fill")
                          .font(.system(size: size * 0.38 * ink.k, weight: .bold))
                          .foregroundStyle(onDisc), size: size))
            .accessibilityLabel(playing ? tr("إيقاف") : tr("تشغيل"))
    }

    /// The reciter before or after in the widget's order (the reciters' row of today).
    private func reciterButton(_ step: Int) -> some View {
        let s = recitation
        let order = s.order ?? WaqarWidgetListening.reciters
        let index = order.firstIndex(of: s.reciterKey) ?? 0
        let key = order.isEmpty ? s.reciterKey : order[((index + step) % order.count + order.count) % order.count]
        return acting(WaqarListeningIntent(command: "reciter:" + key),
                      Image(systemName: step > 0 ? "forward.fill" : "backward.fill")
                          .font(.system(size: 18 * ink.k, weight: .bold))
                          .foregroundStyle(ink.t)
                          .frame(width: 40, height: 40)
                          .contentShape(Rectangle()))
            .accessibilityLabel(step > 0 ? tr("القارئ التالي") : tr("القارئ السابق"))
            .accessibilityValue(s.reciterNames[key] ?? "")
    }

    private var listen: some View {
        let s = recitation
        let status = s.playing ? tr("يتلو الآن") : (s.started ? tr("أكمل الاستماع") : tr("ابدأ الاستماع"))
        return VStack(alignment: .leading, spacing: 6) {
            titled(tr("الاستماع")) { if on("status") { aside(status).modifier(part("status")) } }
            HStack(spacing: 10) {
                if on("photo") { ReciterPhoto(key: s.reciterKey, size: 64 * ink.k, radius: 32 * ink.k).modifier(part("photo")) }
                VStack(alignment: .leading, spacing: 2) {
                    if on("surah") {
                        text(tr("سورة {}", surahName(s.surah, s.surahName)), ink.heading(22)).lineLimit(1).minimumScaleFactor(0.6)
                            .modifier(part("surah"))
                    }
                    if on("reciter") { note(s.reciterName).modifier(part("reciter")) }
                }
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            if on("bar") { bar(s.fraction(at: facts.entry.date)).modifier(part("bar")) }
            if on("times"), s.duration > 0 { minutes(s).modifier(part("times")) }
            if on("controls") {
                HStack(spacing: 22) {
                    reciterButton(1)
                    playButton(54)
                    reciterButton(-1)
                }
                .frame(maxWidth: .infinity)
                .modifier(part("controls"))
            }
            if on("fav") {
                HStack(spacing: 5) {
                    ForEach(s.favorites, id: \.number) { favorite in favoriteChip(favorite, current: favorite.number == s.surah) }
                }
                .padding(.top, 2)
                .modifier(part("fav"))
            }
        }
    }

    /// Where the surah is and how long it is; while it plays the system moves the minutes on.
    @ViewBuilder private func minutes(_ s: WaqarWidgetListening) -> some View {
        let total = n(WaqarArabic.countdownClock(Int(s.duration)))
        HStack {
            if s.playing, let end = s.endsAt, end > facts.entry.date {
                Text(timerInterval: end.addingTimeInterval(-s.duration)...end, countsDown: false)
                    .font(ink.body(11))
                    .monospacedDigit()
                    .foregroundStyle(ink.t2)
                    .environment(\.locale, Locale(identifier: WaqarWidgetNumbers.countdownLocaleIdentifier(style.dig,
                                                                                                     appLocale: WaqarArabic.locale.identifier)))
                    .frame(maxWidth: 80, alignment: .leading)
            } else {
                note(n(WaqarArabic.countdownClock(Int(s.position(at: facts.entry.date)))))
            }
            Spacer(minLength: 4)
            note(total)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func favoriteChip(_ favorite: WaqarWidgetListening.Surah, current: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: ink.cellRadius, style: .continuous)
        return acting(WaqarListeningIntent(command: "surah:" + String(favorite.number)),
                      cell(text(surahName(favorite.number, favorite.name), ink.heading(10.5), current && style.parts == .none ? ink.acc : ink.t)
                          .lineLimit(1).minimumScaleFactor(0.6)
                          .padding(.vertical, 6 * ink.k)
                          .frame(maxWidth: .infinity))
                          .overlay { if current && style.parts != .none { shape.strokeBorder(ink.acc, lineWidth: 2) } })
            .accessibilityLabel(tr("سورة {}", surahName(favorite.number, favorite.name)))
    }

    private var listenSmall: some View {
        let s = recitation
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top, spacing: 4) {
                if on("photo") { ReciterPhoto(key: s.reciterKey, size: 46 * ink.k, radius: 23 * ink.k).modifier(part("photo")) }
                Spacer(minLength: 0)
                if on("play") { playButton(38).modifier(part("play")) }
            }
            Spacer(minLength: 0)
            if on("surah") {
                text(tr("سورة {}", surahName(s.surah, s.surahName)), ink.heading(19)).lineLimit(1).minimumScaleFactor(0.6)
                    .modifier(part("surah"))
            }
            if on("reciter") { note(s.reciterName).modifier(part("reciter")) }
            if on("bar") { bar(s.fraction(at: facts.entry.date)).padding(.top, 4).modifier(part("bar")) }
        }
    }

    // MARK: «التقويم الهجري»

    private var hijriLeaf: some View {
        let zone = facts.zone ?? .current
        let offset = facts.snapshot?.hijriDayOffset ?? 0
        let h = WidgetHijriDate(date: facts.entry.date, zone: zone, offset: offset)
        let coming = WidgetHijriDate.nearestOccasion(date: facts.entry.date, zone: zone, offset: offset)
        let gregorian: String = {
            let format = DateFormatter()
            format.calendar = Calendar(identifier: .gregorian)
            format.locale = WaqarArabic.locale
            format.timeZone = zone
            format.setLocalizedDateFormatFromTemplate("dMMMM")
            return format.string(from: facts.entry.date)
        }()
        return VStack(spacing: 2) {
            if on("band") { band(month: h.month, year: n(h.year)).modifier(part("band")) }
            Spacer(minLength: 0)
            if on("day") {
                text(n(h.day), ink.heading(44)).lineLimit(1).minimumScaleFactor(0.6).modifier(part("day"))
            }
            if on("weekday") || on("greg") {
                HStack(spacing: 0) {
                    if on("weekday") { note(h.weekday).modifier(part("weekday")) }
                    if on("weekday") && on("greg") { note(" · ") }
                    if on("greg") { note(n(gregorian)).modifier(part("greg")) }
                }
            }
            Spacer(minLength: 0)
            if on("occ"), !coming.isEmpty {
                pill(text(n(coming), ink.body(10.5, bold: true)).lineLimit(1).minimumScaleFactor(0.6)).modifier(part("occ"))
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The month and the year across the top (SPEC `.leafh`), out to the widget's edges: the accent, a line, or words
    /// in the accent. The widget's margins are bled by a little more than the system's own, and the words kept in.
    private func band(month: String, year: String) -> some View {
        let bleed: CGFloat = 20
        let colour = style.parts == .fill ? ink.goT : (style.parts == .none ? ink.acc : ink.t)
        let shadow: Bool? = style.parts == .fill ? false : nil
        return HStack {
            text(month, ink.heading(12), colour, shadow: shadow).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            text(year, ink.heading(12), colour, shadow: shadow).lineLimit(1)
        }
        .padding(.horizontal, bleed)
        .padding(.top, bleed + 6)
        .padding(.bottom, 6)
        .background { if style.parts == .fill { ink.acc } }
        .overlay(alignment: .bottom) { if style.parts == .line { ink.ln.frame(height: 1) } }
        .padding(.horizontal, -bleed)
        .padding(.top, -bleed)
        .padding(.bottom, 4)
    }

    // MARK: «القبلة»

    private var qibla: some View {
        let bearing = extras.qibla
        return VStack(spacing: 4) {
            titled(tr("القبلة"))
            Spacer(minLength: 0)
            if on("compass") { compass(bearing).modifier(part("compass")) }
            Spacer(minLength: 0)
            if on("label") {
                text(bearing == nil ? tr("افتح وقار لتحديد القبلة") : tr("اتجاه مكة"), ink.body(11), ink.t2)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                    .modifier(part("label"))
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The Qibla's bearing from true north, north at the top (a widget cannot know which way the phone faces).
    private func compass(_ bearing: Double?) -> some View {
        let size = 84 * ink.k
        return ZStack {
            if style.parts != .none { Circle().strokeBorder(ink.ln, lineWidth: 2) }
            text(tr("ش"), ink.body(9, bold: true), ink.t2)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 5 * ink.k)
            if let bearing {
                WaqarStyledNeedle()
                    .fill(ink.acc)
                    .frame(width: 18 * ink.k, height: 30 * ink.k)
                    .offset(y: -15 * ink.k)
                    .frame(width: size, height: size)
                    .rotationEffect(.degrees(bearing))
            } else {
                KaabaGlyph().frame(width: 24 * ink.k, height: 26 * ink.k)
            }
        }
        .frame(width: size, height: size)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("القبلة"))
        .accessibilityValue(bearing.map { tr("{} درجة من الشمال الحقيقي", Int($0.rounded())) } ?? "")
    }

    // MARK: «من وقار» (small and medium)

    private var panel: some View {
        let content = extras.panel
        return VStack(alignment: .leading, spacing: 4) {
            titled(tr("من وقار")) {
                if on("logo") {
                    RoundedRectangle(cornerRadius: 6 * ink.k, style: .continuous).fill(ink.acc)
                        .frame(width: 18 * ink.k, height: 18 * ink.k)
                        .accessibilityHidden(true)
                        .modifier(part("logo"))
                }
            }
            if on("text") {
                panelMessage(content)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .modifier(part("text"))
            } else {
                Spacer(minLength: 0)
            }
            if on("btn") { linked(content?.url ?? WaqarDeepLink.tab(.home).url, go(tr("افتح"))).modifier(part("btn")) }
        }
    }

    /// What the panel's widget says (its picture belongs to its own look), or today's verse without it.
    @ViewBuilder private func panelMessage(_ content: WaqarPanelWidgetContent?) -> some View {
        let wide = family == .systemMedium
        if let content {
            VStack(alignment: .leading, spacing: 2) {
                if content.style == .numberTitle, let number = content.number {
                    text(number, ink.heading(wide ? 40 : 34)).lineLimit(1).minimumScaleFactor(0.4)
                }
                if content.style == .bigText {
                    if !content.title.isEmpty && !content.body.isEmpty { note(content.title) }
                    text(content.body.isEmpty ? content.title : content.body, ink.heading(wide ? 17 : 15)).minimumScaleFactor(0.5)
                } else {
                    if !content.title.isEmpty { text(content.title, ink.heading(wide ? 16 : 14)).lineLimit(2).minimumScaleFactor(0.6) }
                    if !content.body.isEmpty {
                        text(content.body, ink.body(wide ? 12.5 : 11.5), ink.t2).lineLimit(wide ? 3 : 2).minimumScaleFactor(0.7)
                    }
                }
            }
        } else if let words = facts.dailyText?.verse {
            ayah(words, wide ? 18 : 15)
        } else {
            message(tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."))
        }
    }
}

/// The compass needle: a triangle pointing up from the middle of its frame's bottom edge.
private struct WaqarStyledNeedle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
