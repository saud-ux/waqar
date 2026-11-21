import SwiftUI
import UIKit
import WaqarPresentationCore

/// «بطاقات للمشاركة» in More (owner, 2026-11-21, D90): choose what to share, flip through the
/// approved photo templates, then send the 1080×1920 story image.
struct WaqarShareScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @State private var kind: WaqarShareKind = .ayah
    @AppStorage(WaqarShareFont.storageKey) private var fontChoice = WaqarShareFont.system.rawValue
    @State private var offset = 0
    @State private var group: WaqarShareTemplate.Group = .waqar
    @State private var templateID = WaqarShareTemplates.available.first?.id
    @State private var sheetImage: WaqarSheetImage?
    @State private var notice: String?
    private typealias P = WaqarHorizonPalette

    private var templates: [WaqarShareTemplate] { WaqarShareTemplates.available }
    private var shareFont: WaqarShareFont { WaqarShareFont(rawValue: fontChoice) ?? .system }
    private var template: WaqarShareTemplate? { templates.first { $0.id == templateID } ?? templates.first }
    private var items: [WaqarShareItem] {
        WaqarShareContent.items(for: kind, library: library, adhkar: WaqarContentCatalogs.sharedAdhkar)
    }
    private var item: WaqarShareItem? {
        let list = items
        guard !list.isEmpty else { return nil }
        let start = WaqarShareContent.todayIndex(count: list.count, now: .now, timeZone: session.currentTimeZone)
        let index = ((start + offset) % list.count + list.count) % list.count
        return list[index]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Picker("نوع البطاقة", selection: $kind) {
                    ForEach(WaqarShareKind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("share.kind")

                if let template, let item {
                    preview(template: template, item: item)
                    fontStrip(isQuran: item.isQuran)
                    templateStrip(item: item)
                    actions(template: template, item: item)
                } else {
                    Text(templates.isEmpty ? "القوالب تحت المراجعة، وبتتوفر قريبًا." : "المحتوى غير متاح الآن.")
                        .font(.subheadline)
                        .foregroundStyle(P.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle("بطاقات للمشاركة")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: kind) { offset = 0 }
        .onChange(of: group) {
            if let first = templates.first(where: { $0.group == group }) { templateID = first.id }
        }
        .sheet(item: $sheetImage) { WaqarActivitySheet(image: $0.image).ignoresSafeArea() }
        .overlay(alignment: .bottom) {
            if let notice {
                Text(notice)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(P.onAccent)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(P.accent, in: Capsule())
                    .padding(.bottom, 20)
                    .transition(.opacity)
                    .accessibilityIdentifier("share.notice")
            }
        }
    }

    // MARK: - Parts

    private func preview(template: WaqarShareTemplate, item: WaqarShareItem) -> some View {
        HStack(spacing: 10) {
            stepButton("chevron.right", label: "النص السابق") { offset -= 1 }
            WaqarShareCard(template: template, item: item, kind: kind, width: 220, textFont: shareFont)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: P.shadow.opacity(0.22), radius: 14, y: 8)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(item.text)
                .accessibilityIdentifier("share.preview")
            stepButton("chevron.left", label: "النص التالي") { offset += 1 }
        }
        .frame(maxWidth: .infinity)
    }

    private func stepButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 40, height: 40)
                .background(P.chip, in: Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(P.ink)
        .accessibilityLabel(label)
    }

    /// The groups this build has templates for.
    private var groups: [WaqarShareTemplate.Group] {
        WaqarShareTemplate.Group.allCases.filter { g in templates.contains { $0.group == g } }
    }

    /// D92: «ثيم وقار» (the owner's designs) and «صور عامة» (photos), one strip at a time.
    private func templateStrip(item: WaqarShareItem) -> some View {
        let shown = groups.contains(group) ? group : (groups.first ?? .photos)
        return VStack(spacing: 8) {
            if groups.count > 1 {
                Picker("القوالب", selection: $group) {
                    ForEach(groups) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("share.group")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(templates.filter { $0.group == shown }) { option in
                        Button { templateID = option.id } label: {
                            WaqarShareCard(template: option, item: item, kind: kind, width: 58, textFont: shareFont)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(P.accent, lineWidth: option.id == template?.id ? 2.5 : 0)
                                        .padding(-3)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(option.name)
                        .accessibilityAddTraits(option.id == template?.id ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 6)
            }
            .accessibilityIdentifier("share.templates")
        }
    }

    /// D91: the typeface for duas and adhkar, each name written in its own font.
    /// Always shown under the card so it is easy to find; with an ayah it is dimmed, since ayat
    /// keep the mushaf font.
    private func fontStrip(isQuran: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(isQuran ? "الخط: الآيات بخط المصحف، والخط يتغيّر للأدعية والأذكار" : "الخط")
                .font(.caption.weight(.semibold))
                .foregroundStyle(P.muted)
                .padding(.horizontal, 6)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(WaqarShareFont.allCases) { option in
                        let selected = option == shareFont
                        Button { fontChoice = option.rawValue } label: {
                            Text(option.title)
                                .font(option.font(size: 17))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .foregroundStyle(selected ? P.onAccent : P.ink)
                                .background(selected ? P.accent : P.card, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("share.font." + option.rawValue)
                    }
                }
                .padding(.horizontal, 4)
            }
            .disabled(isQuran)
            .opacity(isQuran ? 0.45 : 1)
            .accessibilityIdentifier("share.fonts")
        }
    }

    private func actions(template: WaqarShareTemplate, item: WaqarShareItem) -> some View {
        let card = WaqarShareCard(template: template, item: item, kind: kind, width: 360, textFont: shareFont)
        return VStack(spacing: 10) {
            if WaqarInstagramStories.isAvailable {
                actionButton("ستوري إنستقرام", symbol: "camera.circle.fill", prominent: true, id: "share.instagram") {
                    guard let image = card.storyImage() else { return }
                    if WaqarInstagramStories.share(image), WaqarShareLinks.appStoreURL != nil {
                        show("الرابط منسوخ، أضفه بملصق الرابط")
                    }
                }
            }
            actionButton("مشاركة", symbol: "square.and.arrow.up", prominent: !WaqarInstagramStories.isAvailable,
                         id: "share.sheet") {
                if let image = card.storyImage() { sheetImage = WaqarSheetImage(image: image) }
            }
            HStack(spacing: 10) {
                actionButton("حفظ الصورة", symbol: "square.and.arrow.down", prominent: false, id: "share.save") {
                    guard let image = card.storyImage() else { return }
                    Task {
                        switch await WaqarPhotoSaver.save(image) {
                        case .saved: show("انحفظت في الصور")
                        case .denied: show("اسمح بإضافة الصور من الإعدادات")
                        case .failed: show("ما انحفظت، حاول مرة ثانية")
                        }
                    }
                }
                actionButton("نسخ النص", symbol: "doc.on.doc", prominent: false, id: "share.copy") {
                    UIPasteboard.general.string = [item.text, item.reference].compactMap { $0 }.joined(separator: "\n")
                    show("انتسخ النص")
                }
            }
        }
    }

    private func actionButton(_ title: String, symbol: String, prominent: Bool, id: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .foregroundStyle(prominent ? P.onAccent : P.ink)
                .background(prominent ? P.accent : P.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func show(_ message: String) {
        withAnimation { notice = message }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { if notice == message { notice = nil } }
        }
    }
}

/// Identifies one rendered image for `.sheet(item:)`.
struct WaqarSheetImage: Identifiable {
    let id = UUID()
    let image: UIImage
}
