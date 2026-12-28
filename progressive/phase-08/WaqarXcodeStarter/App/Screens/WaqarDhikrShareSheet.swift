import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

/// What «مشاركة» on the adhkar page shares (D230): the dhikr on screen, its words as the page shows them,
/// its count and section, and its card text (nil when the dhikr has no card, e.g. a passage from mid-verse).
struct WaqarDhikrShareSubject: Identifiable {
    let id: String
    let words: [WaqarMessageWords]
    let count: Int
    let sectionTitle: String
    let source: String?
    let card: WaqarShareItem?
}

/// The colours of designs 51 and 52 (owner, 2026-12-21, D230) in light, with dark counterparts.
private enum DhikrShareColors {
    static let bubble = Color(light: 0xDCEFD2, dark: 0x1F3326)
    static let bubbleInk = Color(light: 0x1E2B20, dark: 0xEEE8DF)
    static let noteInk = Color(light: 0x3C5A44, dark: 0xBFD8C4)
    static let linkInk = Color(light: 0x1F6F52, dark: 0x9FD3B5)
    static let slide = Color(light: 0xEDE4D4, dark: 0x24211D)
    static let preview = Color(light: 0xEFE7DA, dark: 0x1C1A17)
    static let soft = Color(light: 0xE9E1D3, dark: 0x2A2620)
    static let dots = Color(light: 0xCFC4B0, dark: 0x3A352E)
    static let edge = Color(light: 0xDED4C2, dark: 0x3A352E)
    static let check = Color(light: 0xB9AF9D, dark: 0x5A544B)
    static let warning = Color(light: 0x9A5B2E, dark: 0xE0A878)
    static let toast = Color(hex: 0x1B2A20)
}

/// «شارك الذكر», design 51 «ب اسحب واختر» (D230): the words first, a swipe away the WAQAR card. Under the
/// words «خصّص النص» opens the full page of design 52 (way 3); under the card «خصّص البطاقة» opens the share
/// cards page with this dhikr first in its strip.
struct WaqarDhikrShareSheet: View {
    let subject: WaqarDhikrShareSubject
    /// The sheet closes, then the adhkar page opens the cards page over itself.
    let customizeCard: (WaqarShareItem) -> Void

    init(subject: WaqarDhikrShareSubject, customizeCard: @escaping (WaqarShareItem) -> Void) {
        self.subject = subject
        self.customizeCard = customizeCard
    }

    @Environment(\.dismiss) private var dismiss
    @AppStorage(WaqarMessageChoices.storageKey) private var choicesRaw = ""
    @AppStorage("waqar.share.template") private var templateID = WaqarShareTemplates.available.first?.id ?? ""
    @AppStorage(WaqarShareFont.storageKey) private var fontChoice = WaqarShareFont.system.rawValue
    @AppStorage(WaqarShareBrand.logoKey) private var brandLogo = false
    @AppStorage(WaqarShareBrand.nameKey) private var brandName = false
    @AppStorage(WaqarShareLook.sizeKey) private var textSize = WaqarShareLook.defaultSize
    /// D243: «خصّص البطاقة» opens the share cards page, which the panel can turn off.
    @ObservedObject private var panel = WaqarPanel.shared

    private enum Slide: Int, Hashable { case text, card }
    @State private var slide: Slide? = .text
    @State private var showsTextPage = false
    @State private var notice: String?

    private typealias P = WaqarHorizonPalette
    private static let slideWidth: CGFloat = 246
    private static let slideHeight: CGFloat = 437

    private var shown: Slide { cardCard == nil ? .text : (slide ?? .text) }
    private var choices: WaqarMessageChoices { WaqarMessageChoices.decode(choicesRaw) }
    private var message: WaqarDhikrMessageText {
        WaqarDhikrMessage.compose(id: subject.id, words: subject.words, choices: choices, count: subject.count,
                                  sectionTitle: subject.sectionTitle, source: subject.source)
    }

    /// The card in the last background, font, size and additions chosen on the cards page.
    private var cardCard: WaqarShareCard? {
        let templates = WaqarShareTemplates.available
        guard let item = subject.card, let template = templates.first(where: { $0.id == templateID }) ?? templates.first else { return nil }
        return WaqarShareCard(template: template, item: item, kind: .dhikr, width: Self.slideWidth,
                              textFont: WaqarShareFont(rawValue: fontChoice) ?? .system,
                              brand: WaqarShareBrand(logo: brandLogo, name: brandName),
                              size: WaqarShareLook.size(textSize))
    }

    private var slides: [Slide] { cardCard == nil ? [.text] : [.text, .card] }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(tr("شارك الذكر"))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(P.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(P.muted)
                        .frame(width: 44, height: 44)
                        .background(P.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("إغلاق"))
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 8)

            carousel
            Text(shown == .card ? tr("بطاقة وقار") : tr("نص"))
                .font(.headline.weight(.bold))
                .foregroundStyle(P.ink)
                .padding(.bottom, 8)
            if slides.count > 1 { dots }

            Group {
                if shown == .card, let item = subject.card {
                    if panel.config.allows(WaqarPanelSwitches.shareCards) {
                        WaqarDhikrShareRow(title: tr("خصّص البطاقة"), symbol: "paintbrush.pointed") {
                            customizeCard(item)
                        }
                        .accessibilityIdentifier("dhikrShare.customizeCard")
                    }
                } else {
                    WaqarDhikrShareRow(title: tr("خصّص النص"), symbol: "text.bubble") { showsTextPage = true }
                        .accessibilityIdentifier("dhikrShare.customizeText")
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)

            Spacer(minLength: 0)
            WaqarDhikrShareBar(
                isCard: shown == .card,
                text: { shown == .card ? WaqarDhikrMessage.cardText(id: subject.id) : message.text },
                image: { cardCard?.storyImage() },
                onNotice: show)
        }
        .background(P.page.ignoresSafeArea())
        .overlay(alignment: .top) { WaqarDhikrShareNotice(text: notice) }
        .environment(\.layoutDirection, .waqar)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .fullScreenCover(isPresented: $showsTextPage) {
            WaqarDhikrTextPage(subject: subject)
        }
    }

    /// The words, then the card, each in the middle with the other peeking at the side (design 51 «ب»).
    private var carousel: some View {
        GeometryReader { geometry in
            let margin = max((geometry.size.width - Self.slideWidth) / 2, 16)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(slides, id: \.self) { item in
                        slideView(item)
                            .frame(width: Self.slideWidth, height: Self.slideHeight)
                            .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(24), style: .continuous))
                            .shadow(color: P.shadow.opacity(0.22), radius: 13, y: 10)
                            .scaleEffect(item == shown ? 1 : 0.94)
                            .animation(.easeOut(duration: 0.3), value: shown)
                            .id(item)
                            .onTapGesture { withAnimation(.easeInOut(duration: 0.3)) { slide = item } }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, margin, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $slide)
            .accessibilityHint(tr("اسحب واختر"))
        }
        .frame(height: Self.slideHeight + 18)
    }

    @ViewBuilder private func slideView(_ item: Slide) -> some View {
        switch item {
        case .text:
            ZStack {
                DhikrShareColors.slide
                ViewThatFits(in: .vertical) {
                    WaqarMessageBubble(message: message).padding(16)
                    ScrollView(.vertical, showsIndicators: false) {
                        WaqarMessageBubble(message: message).padding(16)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        case .card:
            if let card = cardCard {
                card.accessibilityLabel(tr("بطاقة وقار"))
            }
        }
    }

    private var dots: some View {
        HStack(spacing: 6) {
            ForEach(slides, id: \.self) { item in
                Capsule()
                    .fill(item == shown ? P.accent : DhikrShareColors.dots)
                    .frame(width: item == shown ? 20 : 7, height: 7)
            }
        }
        .frame(height: 8)
        .animation(.easeOut(duration: 0.25), value: shown)
        .accessibilityHidden(true)
    }

    private func show(_ text: String) {
        withAnimation { notice = text }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { if notice == text { notice = nil } }
        }
    }
}

/// «خصّص النص» (design 52, way 3): a full page over the sheet, like the cards page. The message on top
/// changes as the choices do; the choices are kept for the next share. Back returns to the sheet.
struct WaqarDhikrTextPage: View {
    let subject: WaqarDhikrShareSubject

    init(subject: WaqarDhikrShareSubject) { self.subject = subject }

    @Environment(\.dismiss) private var dismiss
    @AppStorage(WaqarMessageChoices.storageKey) private var choicesRaw = ""
    @FocusState private var writing: Bool
    @State private var notice: String?

    private typealias P = WaqarHorizonPalette

    private var choices: WaqarMessageChoices {
        get { WaqarMessageChoices.decode(choicesRaw) }
        nonmutating set { choicesRaw = newValue.encoded }
    }

    private var message: WaqarDhikrMessageText {
        WaqarDhikrMessage.compose(id: subject.id, words: subject.words, choices: choices, count: subject.count,
                                  sectionTitle: subject.sectionTitle, source: subject.source)
    }

    private func change(_ edit: (inout WaqarMessageChoices) -> Void) {
        var next = choices
        edit(&next)
        choices = next
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.backward")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(P.ink)
                        .frame(width: 44, height: 44)
                        .background(P.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("رجوع"))
                Spacer(minLength: 8)
                Text(tr("خصّص النص"))
                    .font(.headline.weight(.bold))
                    .foregroundStyle(P.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 16)
            .frame(height: 50)

            ScrollView(.vertical, showsIndicators: false) {
                WaqarMessageBubble(message: message)
                    .frame(maxWidth: 300, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
            .frame(minHeight: 150, maxHeight: 270)
            .fixedSize(horizontal: false, vertical: true)
            .background(DhikrShareColors.preview, in: RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .animation(.easeOut(duration: 0.2), value: message)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    heading(tr("ماذا في الرسالة"))
                    parts
                    heading(tr("سطر منك"))
                    notes
                    heading(tr("زخرفة"))
                    WaqarChipFlow(spacing: 8) {
                        chip(tr("بدون"), on: choices.decoration.isEmpty, wide: true) { change { $0.decoration = "" } }
                        ForEach(WaqarDhikrMessage.decorations, id: \.self) { mark in
                            chip(mark, on: choices.decoration == mark, wide: true) { change { $0.decoration = mark } }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
            }
            .scrollDismissesKeyboard(.interactively)

            WaqarDhikrShareBar(isCard: false, text: { message.text }, image: { nil }, onNotice: show)
        }
        .background(P.page.ignoresSafeArea())
        .overlay(alignment: .top) { WaqarDhikrShareNotice(text: notice) }
        .environment(\.layoutDirection, .waqar)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(P.muted)
            .padding(.top, 14)
            .padding(.bottom, 8)
            .padding(.horizontal, 2)
            .accessibilityAddTraits(.isHeader)
    }

    /// «التشكيل، عدد المرات، اسم الورد، المصدر، الرابط والعدّاد»; without the link a short warning.
    private var parts: some View {
        VStack(alignment: .leading, spacing: 8) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                toggle(tr("التشكيل"), \.tashkeel)
                toggle(tr("عدد المرات"), \.count)
                toggle(tr("اسم الورد"), \.section)
                toggle(tr("المصدر"), \.source)
            }
            toggle(tr("الرابط والعدّاد"), \.link)
            if !choices.link {
                Text(tr("بدون الرابط لا يصله العدّاد، ولا يُفتح الذكر"))
                    .font(.footnote)
                    .foregroundStyle(DhikrShareColors.warning)
                    .padding(.horizontal, 2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func toggle(_ title: String, _ key: WritableKeyPath<WaqarMessageChoices, Bool>) -> some View {
        let on = choices[keyPath: key]
        return Button { change { $0[keyPath: key].toggle() } } label: {
            HStack(spacing: 8) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(P.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                WaqarDhikrCheck(on: on)
            }
            .padding(.horizontal, 13)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(16), style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// «بدون», the three ready lines and «✎ اكتب سطرك», which shows a field of at most 60 letters.
    private var notes: some View {
        VStack(alignment: .leading, spacing: 9) {
            WaqarChipFlow(spacing: 8) {
                chip(tr("بدون"), on: !choices.ownNote && choices.note.isEmpty) {
                    writing = false
                    change { $0.note = ""; $0.ownNote = false }
                }
                ForEach(WaqarDhikrMessage.notes, id: \.self) { line in
                    chip(line, on: !choices.ownNote && choices.note == line) {
                        writing = false
                        change { $0.note = line; $0.ownNote = false }
                    }
                }
                chip("✎ " + tr("اكتب سطرك"), on: choices.ownNote) {
                    change {
                        if !$0.ownNote { $0.note = "" }
                        $0.ownNote = true
                    }
                    writing = true
                }
            }
            if choices.ownNote {
                TextField(tr("اكتب سطرك هنا"), text: Binding(
                    get: { choices.note },
                    set: { value in
                        let line = String(value.replacingOccurrences(of: "\n", with: " ").prefix(WaqarDhikrMessage.noteLimit))
                        change { $0.note = line; $0.ownNote = true }
                    }))
                    .focused($writing)
                    .submitLabel(.done)
                    .onSubmit { writing = false }
                    .font(.subheadline)
                    .foregroundStyle(P.ink)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 46)
                    .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(15), style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: WaqarLook.corner(15), style: .continuous).strokeBorder(DhikrShareColors.check, lineWidth: 1.5)
                    }
                    .accessibilityLabel(tr("سطر منك"))
            }
        }
    }

    private func chip(_ title: String, on: Bool, wide: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(on ? P.onAccent : P.ink)
                .padding(.horizontal, 15)
                .frame(minWidth: wide ? 62 : nil, minHeight: 44)
                .background(on ? P.accent : P.card, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func show(_ text: String) {
        withAnimation { notice = text }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { if notice == text { notice = nil } }
        }
    }
}

// MARK: - Pieces

/// The message as a chat bubble: the user's line, the words, their count and section, the source, and the
/// link that opens the dhikr and its counter (left to right).
struct WaqarMessageBubble: View {
    let message: WaqarDhikrMessageText

    var body: some View {
        let long = message.words.count > 80
        VStack(alignment: .leading, spacing: 6) {
            if let note = message.note {
                Text(note)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DhikrShareColors.noteInk)
            }
            Text(message.words)
                .font(.system(size: long ? 15.5 : 18, weight: .semibold))
                .lineSpacing(long ? 5 : 7)
                .arabicContent()
            if let details = message.details { Text(details) }
            if let source = message.source { Text(source) }
            if let link = message.link {
                VStack(alignment: .leading, spacing: 2) {
                    Text(message.linkLine)
                    Text(link)
                        .underline()
                        .foregroundStyle(DhikrShareColors.linkInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .environment(\.layoutDirection, .leftToRight)
                }
            }
        }
        .font(.subheadline)
        .foregroundStyle(DhikrShareColors.bubbleInk)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .background(DhikrShareColors.bubble, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
        .shadow(color: P.shadow.opacity(0.18), radius: 1, y: 1)
        .accessibilityElement(children: .combine)
    }

    private typealias P = WaqarHorizonPalette
}

/// «خصّص النص» / «خصّص البطاقة»: a wide row with its icon and an arrow onward.
private struct WaqarDhikrShareRow: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(WaqarHorizonPalette.accent)
                    .frame(width: 38, height: 38)
                    .background(DhikrShareColors.soft, in: RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous))
                Text(title)
                    .font(.callout.weight(.bold))
                    .foregroundStyle(WaqarHorizonPalette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WaqarHorizonPalette.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: 58)
            .background(WaqarHorizonPalette.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// «شارك النص» / «شارك البطاقة», and the round button beside it: copy the words, or save the card to Photos.
private struct WaqarDhikrShareBar: View {
    let isCard: Bool
    let text: () -> String
    let image: () -> UIImage?
    let onNotice: (String) -> Void

    @State private var activity: WaqarDhikrActivity?
    private typealias P = WaqarHorizonPalette

    var body: some View {
        HStack(spacing: 10) {
            Button {
                if isCard {
                    guard let picture = image() else { onNotice(tr("لم تُحفظ، حاول مرة أخرى")); return }
                    activity = WaqarDhikrActivity(items: [picture, text()])
                } else {
                    activity = WaqarDhikrActivity(items: [text()])
                }
            } label: {
                Label(isCard ? tr("شارك البطاقة") : tr("شارك النص"), systemImage: "square.and.arrow.up")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(P.onAccent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(P.accent, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("dhikrShare.send")
            Button {
                if isCard {
                    guard let picture = image() else { onNotice(tr("لم تُحفظ، حاول مرة أخرى")); return }
                    Task {
                        switch await WaqarPhotoSaver.save(picture) {
                        case .saved: onNotice(tr("حُفظت البطاقة"))
                        case .denied: onNotice(tr("اسمح بإضافة الصور من الإعدادات"))
                        case .failed: onNotice(tr("لم تُحفظ، حاول مرة أخرى"))
                        }
                    }
                } else {
                    UIPasteboard.general.string = text()
                    onNotice(tr("نُسخ النص"))
                }
            } label: {
                Image(systemName: isCard ? "square.and.arrow.down" : "doc.on.doc")
                    .font(.system(size: WaqarLook.text(20, .adhkar), weight: .semibold))
                    .foregroundStyle(P.ink)
                    .frame(width: 56, height: 56)
                    .background(P.card, in: Circle())
                    .overlay { Circle().strokeBorder(DhikrShareColors.edge, lineWidth: 1) }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isCard ? tr("احفظ البطاقة") : tr("انسخ النص"))
            .accessibilityIdentifier("dhikrShare.keep")
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 12)
        .sheet(item: $activity) { WaqarDhikrActivitySheet(items: $0.items).ignoresSafeArea() }
    }
}

/// A round check: filled when on, a ring when off.
private struct WaqarDhikrCheck: View {
    let on: Bool

    var body: some View {
        ZStack {
            if on {
                Circle().fill(WaqarHorizonPalette.accent)
                Image(systemName: "checkmark")
                    .font(.system(size: WaqarLook.text(11, .adhkar), weight: .bold))
                    .foregroundStyle(WaqarHorizonPalette.onAccent)
            } else {
                Circle().strokeBorder(DhikrShareColors.check, lineWidth: 2)
            }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

/// A short word at the top of the page («نُسخ النص», «حُفظت البطاقة»).
private struct WaqarDhikrShareNotice: View {
    let text: String?

    var body: some View {
        if let text {
            Text(text)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color(hex: 0xFFF9EC))
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(DhikrShareColors.toast, in: RoundedRectangle(cornerRadius: WaqarLook.corner(18), style: .continuous))
                .padding(.top, 60)
                .transition(.move(edge: .top).combined(with: .opacity))
                .accessibilityAddTraits(.isStaticText)
                .allowsHitTesting(false)
        }
    }
}

/// Chips that wrap onto the next line, from the leading side.
private struct WaqarChipFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { y += row + spacing; x = 0; row = 0 }
            x += size.width + spacing
            row = max(row, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > bounds.width { y += row + spacing; x = 0; row = 0 }
            // SwiftUI mirrors a custom layout in right-to-left, so the first chip sits on the right there.
            view.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}

/// Identifies one share for `.sheet(item:)`.
struct WaqarDhikrActivity: Identifiable {
    let id = UUID()
    let items: [Any]
}

/// The system share sheet with the words, or the card picture and its link line.
struct WaqarDhikrActivitySheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
