import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

/// «جمعة مباركة» in Home's «يومك» on Fridays (owner, 2026-11-21, D113, design «ب٢»): a ready
/// Friday card on top of a small stack, «أرسلها» beside it, and a sideways swipe for the next card.
/// The cards use the «ثيم وقار» templates and the Friday texts, rotating with the day.
struct WaqarFridayHomeCard: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    @AppStorage(WaqarShareFont.storageKey) private var fontChoice = WaqarShareFont.system.rawValue
    @AppStorage("waqar.share.template") private var shareTemplateID = ""
    @AppStorage(WaqarRecentShares.storageKey) private var recentRaw = "[]"
    @AppStorage(WaqarShareBrand.logoKey) private var brandLogo = false
    @AppStorage(WaqarShareBrand.nameKey) private var brandName = false
    /// The size and the Friday line chosen on the share page (D224).
    @AppStorage(WaqarShareLook.sizeKey) private var textSize = WaqarShareLook.defaultSize
    @AppStorage(WaqarShareLook.fridayNoteKey) private var fridayNote = true
    /// The line's black or white on «سماء المدينة», chosen on the share page (2026-12-26).
    @AppStorage(WaqarShareNoteInk.storageKey) private var noteInkRaw = WaqarShareNoteInk.black.rawValue
    /// D243: «غيّر» opens the share cards page, which the panel can turn off.
    @ObservedObject private var panel = WaqarPanel.shared
    let dayIndex: Int
    @State private var shift = 0
    @State private var sheetImage: WaqarSheetImage?
    private typealias C = WaqarApprovedHomeColors

    private struct Choice: Identifiable {
        let template: WaqarShareTemplate
        let item: WaqarShareItem
        var id: String { template.id + "|" + item.id }
    }

    private var font: WaqarShareFont { WaqarShareFont(rawValue: fontChoice) ?? .system }
    /// The same «أضف للبطاقة» choice as the share page (D120).
    private var brand: WaqarShareBrand { WaqarShareBrand(logo: brandLogo, name: brandName) }
    private var noteInk: WaqarShareNoteInk { WaqarShareNoteInk(stored: noteInkRaw) }

    private var choices: [Choice] {
        let items = WaqarShareContent.items(for: .friday, library: library, adhkar: WaqarContentCatalogs.sharedAdhkar)
        let theme = WaqarShareTemplates.available.filter { $0.group == .waqar }
        let pool = theme.isEmpty ? WaqarShareTemplates.available : theme
        guard !items.isEmpty, !pool.isEmpty else { return [] }
        return (0..<4).map { i in Choice(template: pool[i % pool.count], item: items[(dayIndex + i) % items.count]) }
    }

    private func choice(_ offset: Int) -> Choice? {
        let list = choices
        guard !list.isEmpty else { return nil }
        return list[((shift + offset) % list.count + list.count) % list.count]
    }

    var body: some View {
        if let current = choice(0) {
            HStack(spacing: 18) {
                deck
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("جمعة مباركة"))
                        .font(.system(size: WaqarLook.text(20, .home), weight: .bold))
                        .foregroundStyle(C.ink)
                    Text(tr("بطاقة الجمعة جاهزة لأهلك وأصحابك"))
                        .font(.system(size: WaqarLook.text(12, .home)))
                        .foregroundStyle(C.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Button { send(current) } label: {
                        Label(tr("أرسلها"), systemImage: "square.and.arrow.up")
                            .font(.system(size: WaqarLook.text(15, .home), weight: .bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(Color.white)
                            .background(LinearGradient(colors: [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                                        in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.friday.send")
                    HStack(spacing: 8) {
                        if WaqarInstagramStories.isAvailable {
                            smallButton("camera", label: tr("ستوري إنستقرام")) {
                                if let image = render(current) {
                                    remember(current)
                                    _ = WaqarInstagramStories.share(image)
                                }
                            }
                        }
                        if panel.config.allows(WaqarPanelSwitches.shareCards) {
                            Button {
                                shareTemplateID = current.template.id
                                router.openShare(.friday, pinned: current.item)
                            } label: {
                                Label(tr("غيّر"), systemImage: "slider.horizontal.3")
                                    .font(.system(size: WaqarLook.text(13, .home), weight: .semibold))
                                    .foregroundStyle(C.ink)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 36)
                                    .background(C.page, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(tr("يفتح بطاقات للمشاركة لتغيير القالب أو النص"))
                        }
                        Spacer(minLength: 0)
                    }
                    Text(tr("‹ اسحب لبطاقة أخرى ›"))
                        .font(.system(size: WaqarLook.text(11, .home)))
                        .foregroundStyle(C.muted)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(C.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
            .shadow(color: C.shadow.opacity(0.10), radius: 10, y: 4)
            .sheet(item: $sheetImage) { WaqarActivitySheet(image: $0.image).ignoresSafeArea() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("home.friday")
        }
    }

    /// The card on top of two more, slightly turned; swipe sideways for the next one.
    private var deck: some View {
        ZStack(alignment: .bottom) {
            ForEach([2, 1, 0], id: \.self) { depth in
                if let entry = choice(depth) {
                    WaqarShareCard(template: entry.template, item: entry.item, kind: .friday, width: 96, textFont: font, brand: brand,
                                   size: WaqarShareLook.size(textSize), note: fridayNote, noteInk: noteInk)
                        .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(10), style: .continuous))
                        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
                        .scaleEffect(1 - CGFloat(depth) * 0.05, anchor: .bottom)
                        .rotationEffect(.degrees(Double(depth) * 4), anchor: .bottom)
                        .opacity(depth == 2 ? 0.85 : 1)
                }
            }
        }
        .frame(width: 104)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 20).onEnded { drag in
            withAnimation(.snappy) {
                if drag.translation.width < -30 { shift += 1 } else if drag.translation.width > 30 { shift -= 1 }
            }
        })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(choice(0)?.item.text ?? "")
        .accessibilityAction(named: tr("البطاقة التالية")) { shift += 1 }
    }

    private func smallButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: WaqarLook.text(14, .home), weight: .semibold))
                .foregroundStyle(C.ink)
                .frame(width: 36, height: 36)
                .background(C.page, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func render(_ entry: Choice) -> UIImage? {
        WaqarShareCard(template: entry.template, item: entry.item, kind: .friday, width: 360, textFont: font, brand: brand,
                       size: WaqarShareLook.size(textSize), note: fridayNote, noteInk: noteInk).storyImage()
    }

    private func send(_ entry: Choice) {
        guard let image = render(entry) else { return }
        remember(entry)
        sheetImage = WaqarSheetImage(image: image)
    }

    /// Adds the card to «الأخيرة» on the share page (D109).
    private func remember(_ entry: Choice) {
        let share = WaqarRecentShare(kind: WaqarShareKind.friday.rawValue, itemID: entry.item.id,
                                     templateID: entry.template.id, font: font.rawValue)
        recentRaw = WaqarRecentShares.encode(WaqarRecentShares.adding(share, to: WaqarRecentShares.decode(recentRaw)))
    }
}
