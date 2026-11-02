import SwiftUI
import WaqarAdhkarCore
import WaqarLocalStateCore
import WaqarPresentationCore

/// Adhkar tab (approved reference 03: category chips above the content). Shows Hisn al-Muslim as
/// approved by the owner (D16), and still only entries that pass `AdhkarItem.mayPublish`.
/// Quran passages inside a dhikr are shown from the bundled KFGQPC text, never typed text.
struct AdhkarScreen: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var session: WaqarSession
    @State private var selected: WaqarAdhkarSection = .morning
    private var catalog: AdhkarCatalog? { WaqarContentCatalogs.sharedAdhkar }

    var body: some View {
        WaqarPage {
            WaqarHeaderBanner(title: "الأذكار والأدعية")
            chips
            let released = catalog?.releasedItems(in: selected, verifiedQuranCorpus: library.isAvailable) ?? []
            if released.isEmpty {
                gateCard
            } else {
                if let period = WaqarDhikrCard.period(for: selected) { progressCard(released, period: period) }
                ForEach(released) { item in WaqarDhikrCard(item: item, section: selected) }
                sourceNote
            }
        }
    }

    /// «أنجزت ٥ من ٢٣» for morning and evening; counters reset at the local day boundary.
    private func progressCard(_ items: [AdhkarItem], period: WaqarAdhkarPeriod) -> some View {
        let done = items.filter { session.adhkarCount(id: $0.id, period: period) >= $0.repeatCount }.count
        return WaqarSurface {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(WaqarPalette.sageSoft, lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: items.isEmpty ? 0 : CGFloat(done) / CGFloat(items.count))
                        .stroke(WaqarPalette.forest, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: symbol(selected)).foregroundStyle(WaqarPalette.forest)
                }
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(selected.titleArabic).font(.headline)
                    Text(done == items.count ? "أتممت أذكار اليوم، تقبّل الله منك."
                         : "أنجزت \(WaqarArabic.digits(done)) من \(WaqarArabic.digits(items.count))")
                        .font(.subheadline).foregroundStyle(WaqarPalette.muted)
                        .accessibilityIdentifier("adhkar.progress")
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(WaqarPalette.ink)
        }
        .accessibilityElement(children: .combine)
    }

    private var sourceNote: some View {
        Text("المصدر: «حصن المسلم من أذكار الكتاب والسنة» للشيخ سعيد بن علي بن وهف القحطاني، عن موقع hisnmuslim.com. الآيات من مصحف مجمع الملك فهد.")
            .font(.caption)
            .foregroundStyle(WaqarPalette.muted)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .accessibilityIdentifier("adhkar.source")
    }

    /// Shown only if a section has nothing that passes the gate (e.g. the Quran text is missing).
    private var gateCard: some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Label(selected.titleArabic, systemImage: symbol(selected))
                        .font(.title3.weight(.bold))
                    Spacer(minLength: 8)
                    WaqarStatusBadge(text: "غير متاحة")
                }
                Text("تعذّر عرض أذكار هذا القسم الآن. الأذكار التي فيها آيات تُعرض من نص المصحف الرسمي، فإن لم يكن متاحًا لا تُعرض.")
                    .font(.subheadline).foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(WaqarPalette.ink)
        }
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
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(WaqarAdhkarSection.allCases) { section in
                    let isSelected = section == selected
                    Button { selected = section } label: {
                        VStack(spacing: 6) {
                            Image(systemName: symbol(section)).font(.title3)
                                .accessibilityHidden(true)
                            Text(section.titleArabic).font(.caption.weight(isSelected ? .bold : .regular))
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(isSelected ? WaqarPalette.forest : WaqarPalette.ink)
                        .frame(minWidth: 92, minHeight: 72)
                        .padding(.horizontal, 6)
                        .background(isSelected ? WaqarPalette.sageSoft : WaqarPalette.cream,
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16)
                            .stroke(isSelected ? WaqarPalette.forest : WaqarPalette.sage.opacity(0.15),
                                    lineWidth: isSelected ? 1.5 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(section.titleArabic)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
    }
}

/// One approved dhikr: the source's words, Quran passages from the official text, the repetition
/// count and a counter. Morning and evening counters persist per local day (history kept by
/// WaqarLocalStateCore); other sections show the count without a stored counter.
struct WaqarDhikrCard: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    let item: AdhkarItem
    let section: WaqarAdhkarSection

    static func period(for section: WaqarAdhkarSection) -> WaqarAdhkarPeriod? {
        switch section {
        case .morning: return .morning
        case .evening: return .evening
        default: return nil
        }
    }

    private var period: WaqarAdhkarPeriod? { Self.period(for: section) }

    var body: some View {
        let count = period.map { session.adhkarCount(id: item.id, period: $0) } ?? 0
        let done = count >= item.repeatCount
        WaqarSurface {
            VStack(alignment: .leading, spacing: 12) {
                Text(item.titleAr).font(.headline).foregroundStyle(WaqarPalette.forest)
                content
                HStack {
                    Text(repeatText).font(.subheadline.weight(.semibold))
                    Spacer()
                    if let period {
                        Button {
                            Task { await session.incrementAdhkar(id: item.id, period: period, target: item.repeatCount) }
                        } label: {
                            Label(done ? "اكتمل" : "\(WaqarArabic.digits(count)) / \(WaqarArabic.digits(item.repeatCount))",
                                  systemImage: done ? "checkmark.circle.fill" : "plus.circle")
                                .font(.headline)
                                .frame(minWidth: 96, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(done ? WaqarPalette.sage : WaqarPalette.forest)
                        .disabled(done)
                        .accessibilityLabel("عدّاد \(item.titleAr)")
                        .accessibilityValue("\(WaqarArabic.digits(count)) من \(WaqarArabic.digits(item.repeatCount))")
                        .accessibilityIdentifier("adhkar.counter.\(item.id)")
                    }
                }
            }
            .foregroundStyle(WaqarPalette.ink)
            .opacity(done ? 0.7 : 1)
        }
    }

    private var repeatText: String {
        switch item.repeatCount {
        case 1: return "مرة واحدة"
        case 2: return "مرتان"
        case 3...10: return "\(WaqarArabic.digits(item.repeatCount)) مرات"
        default: return "\(WaqarArabic.digits(item.repeatCount)) مرة"
        }
    }

    @ViewBuilder private var content: some View {
        if let segments = item.segments {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                if let text = segment.text {
                    Text(text).font(.title3).lineSpacing(8)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let ref = segment.quran {
                    quran(ref)
                }
            }
        } else if let text = item.bodyAr {
            Text(text).font(.title3).lineSpacing(8)
        } else if let ref = item.quranRef {
            quran(ref)
        }
    }

    /// The passage from the official text, joined into one paragraph; a passage that starts mid-verse
    /// (e.g. the travel dhikr from «سُبۡحَٰنَ ٱلَّذِي سَخَّرَ») drops the verse's earlier words.
    private func quran(_ ref: QuranPassage) -> some View {
        let verses = (ref.fromAyah...ref.toAyah).compactMap { library.verse(WaqarVerseKey(surah: ref.surah, ayah: $0)) }
        let text = verses.enumerated().map { index, verse -> String in
            let shown = WaqarQuranLibrary.displayText(verse.uthmaniText)
            guard index == 0, let from = ref.fromWord, from > 1 else { return shown }
            return shown.split(separator: " ", omittingEmptySubsequences: false).dropFirst(from - 1).joined(separator: " ")
        }.joined(separator: " ")
        return Text(text)
            .font(.custom(WaqarQuranLibrary.fontName, size: 24, relativeTo: .title3))
            .lineSpacing(10)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
