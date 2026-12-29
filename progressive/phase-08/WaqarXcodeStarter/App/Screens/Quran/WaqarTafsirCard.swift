import SwiftUI
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// D282 (owner, 2026-12-29, design 1): the tafsir of a verse in a card beside it, opened with «التفسير» among the verse's
/// tools. Al-Muyassar, As-Sa'di and «بيان المعاني» in a switch whose last choice is remembered; when meanings of the
/// Quran are shown, they are its first choice. The text is as published, with its credit always in view; a long one
/// scrolls inside the card. Where it stands is `WaqarVerseCardPlace`. Android's `TafsirCard` is the same.
struct WaqarTafsirCard: View {
    let verse: WaqarVerse
    let surahName: String
    let place: WaqarVerseCardPlace
    let onClose: () -> Void
    @AppStorage(WaqarVerseCardChoice.storageKey) private var saved = ""
    @ObservedObject private var tafsirs = WaqarTafsirs.shared
    @ObservedObject private var meanings = WaqarMeanings.shared
    @ObservedObject private var store = WaqarEncStore.shared
    @Environment(\.waqarReaderInk) private var ink
    @State private var switchHeight: CGFloat = 50
    @State private var creditHeight: CGFloat = 16
    @State private var textHeight: CGFloat = 0

    private static let inside: CGFloat = 16
    private static let spacing: CGFloat = 10

    init(verse: WaqarVerse, surahName: String, place: WaqarVerseCardPlace, onClose: @escaping () -> Void) {
        self.verse = verse
        self.surahName = surahName
        self.place = place
        self.onClose = onClose
    }

    /// The meanings are offered while they have something to say of this verse.
    private var meaning: WaqarQuranMeanings.Meaning? { meanings.current?.meaning(surah: verse.surah, ayah: verse.ayah) }
    private var choice: WaqarVerseCardChoice {
        WaqarVerseCardChoice.shown(saved: saved, hasMeaning: meaning != nil, isArabic: WaqarWords.isArabic)
    }

    var body: some View {
        let shape = WaqarVerseCardShape(pointerX: place.pointerX, pointsDown: place.isAbove)
        VStack(alignment: .leading, spacing: Self.spacing) {
            choices
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { switchHeight = $0 }
            content
        }
        .padding(Self.inside)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ink[\.card], in: shape)
        .overlay(shape.stroke(ink[\.edge], lineWidth: 1).allowsHitTesting(false))
        .shadow(color: Color(hex: 0x3B2A0E).opacity(0.28), radius: 18, y: 8)
        // A tap on the card stays on it rather than choosing the verse under it.
        .contentShape(Rectangle())
        .onTapGesture { }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tr("التفسير · {} {}", surahName, WaqarArabic.digits(verse.ayah)))
        .accessibilityAction(.escape) { onClose() }
        .accessibilityIdentifier("reader.tafsir")
        .task(id: loading) {
            if case .tafsir(let key) = choice { await tafsirs.load(key) }
        }
    }

    /// Changes with the tafsir chosen and with its file, so that a file just downloaded is read.
    private var loading: String {
        guard case .tafsir(let key) = choice else { return "meaning" }
        return key.rawValue + " " + tafsirs.stamp(key)
    }

    // MARK: - The switch

    private var choices: some View {
        HStack(spacing: 2) {
            ForEach(WaqarVerseCardChoice.choices(hasMeaning: meaning != nil), id: \.self) { option in
                let on = option == choice
                Button {
                    // The text that is already there is not measured again: its height stays.
                    if option != choice { textHeight = 0 }
                    saved = option.saved
                } label: {
                    Text(verbatim: title(option))
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(on ? ink[\.onGold] : ink[\.muted])
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(on ? ink[\.accent] : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("reader.tafsir.\(option.saved)")
            }
        }
        .padding(3)
        .background(ink[\.track], in: Capsule())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func title(_ option: WaqarVerseCardChoice) -> String {
        switch option {
        case .meaning:
            let native = meanings.item?.native ?? ""
            return native.isEmpty ? tr("المعنى") : native
        case .tafsir(.moyassar): return tr("الميسر")
        case .tafsir(.saadi): return tr("السعدي")
        case .tafsir(.yaseer): return tr("بيان المعاني")
        }
    }

    // MARK: - The text

    @ViewBuilder private var content: some View {
        switch choice {
        case .meaning:
            if let meaning, let file = meanings.current {
                words(meaning.text, notes: meaning.notes, range: nil, credit: file.credit, right: file.isRightToLeft)
            }
        case .tafsir(let key):
            switch tafsirs.state(key) {
            case .ready(let file):
                if let said = file.explained(surah: verse.surah, ayah: verse.ayah) {
                    words(said.text, notes: said.notes, range: range(said.ayat), credit: key.credit, right: true)
                } else {
                    words(tr("لا يوجد شرح لهذه الآية في هذا التفسير."), notes: "", range: nil, credit: key.credit, right: WaqarWords.isRightToLeft)
                }
            case .reading:
                HStack(spacing: 10) {
                    ProgressView()
                    Text(tr("جارٍ فتح النص…")).font(.footnote).foregroundStyle(ink[\.muted])
                }
                .frame(maxWidth: .infinity, minHeight: 60)
            case .missing:
                missing(key)
            }
        }
    }

    /// Several verses explained together say so above the text.
    private func range(_ ayat: ClosedRange<Int>) -> String? {
        switch ayat.count {
        case 1: return nil
        case 2: return tr("الآيتان {}-{}", WaqarArabic.digits(ayat.lowerBound), WaqarArabic.digits(ayat.upperBound))
        default: return tr("الآيات {}-{}", WaqarArabic.digits(ayat.lowerBound), WaqarArabic.digits(ayat.upperBound))
        }
    }

    @ViewBuilder private func words(_ text: String, notes: String, range: String?, credit: String, right: Bool) -> some View {
        let direction: LayoutDirection = right ? .rightToLeft : .leftToRight
        let others = switchHeight + creditHeight + 2 * Self.inside + 2 * Self.spacing
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let range {
                    Text(range)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(ink[\.mark])
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("reader.tafsir.range")
                }
                Text(verbatim: text)
                    .font(.callout)
                    .lineSpacing(right ? 7 : 3)
                    .foregroundStyle(ink[\.title])
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("reader.tafsir.text")
                if !notes.isEmpty {
                    Text(verbatim: notes)
                        .font(.caption)
                        .foregroundStyle(ink[\.muted])
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, direction)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { textHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: place.textHeight(wanted: textHeight, others: others))
        // Another verse or another tafsir starts at its top.
        .id("\(verse.key.anchorID) \(choice.saved)")
        Text(verbatim: credit)
            .font(.caption2)
            .foregroundStyle(ink[\.muted])
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, direction)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { creditHeight = $0 }
            .accessibilityIdentifier("reader.tafsir.credit")
    }

    // MARK: - A tafsir that is not on the phone

    private func missing(_ key: WaqarTafsirKey) -> some View {
        let ref = WaqarTafsirs.ref(key)
        return VStack(alignment: .leading, spacing: 10) {
            switch store.work[ref] {
            case .downloading(let part)?:
                ProgressView(value: part).tint(ink[\.gold])
                HStack {
                    Text(tr("جارٍ التنزيل… {}", WaqarArabic.percent(part)))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(ink[\.muted])
                        .accessibilityIdentifier("reader.tafsir.progress")
                    Spacer(minLength: 8)
                    plainButton(tr("إلغاء"), id: "reader.tafsir.cancel") { store.cancel(ref) }
                }
            case .failed(let failure)?:
                Text(failure == .noSpace ? tr("لا توجد مساحة كافية على الجوال.") : tr("تعذّر التنزيل"))
                    .font(.footnote)
                    .foregroundStyle(ink[\.title])
                mainButton(tr("إعادة المحاولة"), id: "reader.tafsir.retry") { store.download(ref) }
            case nil:
                Text(store.damaged.contains(ref) ? tr("الملف تالف. نزّله مرة أخرى.") : tr("يُنزّل مرة واحدة، ثم يعمل دون اتصال."))
                    .font(.footnote)
                    .foregroundStyle(ink[\.muted])
                    .fixedSize(horizontal: false, vertical: true)
                mainButton(downloadTitle(key), id: "reader.tafsir.download") { store.download(ref) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task { await store.refresh() }
    }

    /// «تنزيل التفسير · 1.4 م.ب», once the list has said its size.
    private func downloadTitle(_ key: WaqarTafsirKey) -> String {
        let name = tr("تنزيل التفسير")
        guard let item = store.index?.item(.tafsirs, id: key.rawValue) else { return name }
        return name + " · " + tr("{} م.ب", WaqarEncItem.megabytes(item.bytes))
    }

    private func mainButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ink[\.onGold])
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(ink[\.accent], in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func plainButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ink[\.accent])
                .padding(.horizontal, 10)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// The card with the small pointer on the side toward the verse; the pointer stands outside the card's own frame.
struct WaqarVerseCardShape: Shape {
    let pointerX: CGFloat?
    let pointsDown: Bool
    /// The pointer is where the verse is on the screen, whatever the language.
    var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

    func path(in rect: CGRect) -> Path {
        let corner = min(WaqarVerseCardPlace.corner, rect.height / 2, rect.width / 2)
        let half = WaqarVerseCardPlace.pointer.width, tall = WaqarVerseCardPlace.pointer.height
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + corner, y: rect.minY))
        if let x = pointerX, !pointsDown {
            path.addLine(to: CGPoint(x: rect.minX + x - half, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX + x, y: rect.minY - tall))
            path.addLine(to: CGPoint(x: rect.minX + x + half, y: rect.minY))
        }
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: corner)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: corner)
        if let x = pointerX, pointsDown {
            path.addLine(to: CGPoint(x: rect.minX + x + half, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + x, y: rect.maxY + tall))
            path.addLine(to: CGPoint(x: rect.minX + x - half, y: rect.maxY))
        }
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.minY), radius: corner)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY), radius: corner)
        path.closeSubpath()
        return path
    }
}
