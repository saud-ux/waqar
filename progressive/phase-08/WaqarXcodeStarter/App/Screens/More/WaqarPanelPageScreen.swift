import SwiftUI
import WaqarAdhkarCore
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// D243: a page the owner writes on the panel (`pages`), opened by `opens: "page:<id>"`. A plain scrolling page in
/// the app's style with the back button. It follows the panel while open; a page hidden or removed meanwhile says
/// so instead of closing under the person. The owner's words show as written; a verse or dhikr comes from the
/// bundled mushaf and adhkar file.
struct WaqarPanelPageScreen: View {
    let id: String
    @EnvironmentObject private var library: WaqarQuranLibrary
    @ObservedObject private var panel = WaqarPanel.shared
    private typealias P = WaqarHorizonPalette

    var body: some View {
        let page = panel.config.panelPages.first { $0.id == id }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let page {
                    ForEach(Array(page.blocks.enumerated()), id: \.offset) { _, block in
                        blockView(block)
                    }
                } else {
                    Text(tr("هذه الصفحة غير متاحة الآن"))
                        .font(.subheadline)
                        .foregroundStyle(P.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
            }
            .foregroundStyle(P.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle(Text(verbatim: page.map { tr($0.title) } ?? ""))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("panel.page.\(id)")
    }

    @ViewBuilder private func blockView(_ block: WaqarPageBlock) -> some View {
        switch block {
        case .heading(let text):
            Text(verbatim: tr(text))
                .font(.title3.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let text):
            Text(verbatim: tr(text))
                .font(.body)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        case .image(let path):
            WaqarPanelPicture(path: path, radius: 18)
        case .button(let label, let opens):
            WaqarOpensButton(opens) { open in
                if open {
                    Text(verbatim: tr(label))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(P.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(P.accent, in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
                        .contentShape(Rectangle())
                }
            }
        case .verse(let surah, let ayah):
            if library.isAvailable, let verse = library.verse(WaqarVerseKey(surah: surah, ayah: ayah)) {
                VStack(spacing: 10) {
                    Text(WaqarQuranLibrary.displayText(verse.uthmaniText)).arabicContent()
                        .font(.custom(WaqarQuranLibrary.fontName, size: 24, relativeTo: .title3))
                        .lineSpacing(10)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: tr("{} • الآية {}", library.surahTitle(verse.surah), verse.ayah))
                        .font(.caption)
                        .foregroundStyle(P.muted)
                }
                .padding(18)
                .waqarHorizonCard(radius: 22)
            }
        case .dhikr(let id):
            dhikrCard(id)
        }
    }

    /// A dhikr exactly as the adhkar page shows its words (its verses from the mushaf), with its source line.
    @ViewBuilder private func dhikrCard(_ id: String) -> some View {
        if let entry = WaqarContentCatalogs.sharedAdhkar?.entries.first(where: { $0.id == id }),
           let words = WaqarDhikrMessage.words(for: entry, section: Self.section(of: entry), library: library) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(words.enumerated()), id: \.offset) { _, part in
                    if part.isQuran {
                        Text(part.text).arabicContent()
                            .font(.custom(WaqarQuranLibrary.fontName, size: 22, relativeTo: .title3))
                            .lineSpacing(9)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text(verbatim: part.text).arabicContent()
                            .font(.system(size: WaqarLook.text(19, .more), weight: .medium))
                            .lineSpacing(7)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let source = WaqarDhikrMessage.sourceLine(entry) {
                    Text(source)
                        .font(.caption)
                        .foregroundStyle(P.muted)
                }
            }
            .padding(18)
            .waqarHorizonCard(radius: 22)
        }
    }

    private static func section(of entry: AdhkarItem) -> WaqarAdhkarSection {
        WaqarAdhkarSection.allCases.first { $0.sourceCategoryIDs.contains(entry.categoryId) } ?? .variousDuas
    }
}
