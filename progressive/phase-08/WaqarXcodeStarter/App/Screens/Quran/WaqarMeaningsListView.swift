import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarWords

/// «لغة معاني القرآن» (D282), opened from the mushaf's tools and from the language card in «المزيد»: the published
/// translations of the Quran's meanings in every language, apart from the app's own. A tap on one that is not on the
/// phone downloads it, then shows it. Below them the tafsirs, and what the app's language has for the adhkar and the
/// names. Each can be deleted, and says when a newer version came.
struct WaqarMeaningsListView: View {
    @ObservedObject private var store = WaqarEncStore.shared
    @ObservedObject private var meanings = WaqarMeanings.shared
    @AppStorage(WaqarOwnLanguageTexts.showsKey) private var showsAdhkarMeaning = true
    @State private var query = ""

    private var language: String { WaqarWords.language.code }

    /// The list's, with what is on the phone when the list has not come: the app's language first, then by name.
    private var items: [WaqarEncItem] {
        var all = store.index?.items(.meanings) ?? []
        for item in WaqarMeaningChoice.onPhone(store.installed) where !all.contains(where: { $0.id == item.id }) { all.append(item) }
        return all.sorted { a, b in
            if (a.language == language) != (b.language == language) { return a.language == language }
            if a.english != b.english { return a.english.localizedStandardCompare(b.english) == .orderedAscending }
            if a.isDefault != b.isDefault { return a.isDefault }
            return a.title < b.title
        }
    }

    var body: some View {
        let found = WaqarEncIndex.search(items, query)
        List {
            if query.isEmpty {
                Section {
                    WaqarChoiceRow(title: tr("مثل لغة التطبيق"), isChosen: meanings.saved == nil, id: "meanings.follow") { meanings.choose(nil) }
                    WaqarChoiceRow(title: tr("بدون ترجمة"), isChosen: meanings.saved == WaqarMeaningChoice.none, id: "meanings.none") {
                        meanings.choose(WaqarMeaningChoice.none)
                    }
                }
            }
            Section {
                ForEach(found) { item in
                    let ref = WaqarEncRef(.meanings, item.id)
                    WaqarEncRow(ref: ref, item: item, title: item.native.isEmpty ? item.english : item.native, detail: detail(item),
                                isChosen: meanings.saved == item.id && isHere(ref)) { meanings.choose(item) }
                }
                if found.isEmpty, !query.isEmpty {
                    Text(tr("لا توجد لغة بهذا البحث")).foregroundStyle(WaqarPalette.muted)
                }
                listing
            } header: {
                Text(tr("كل اللغات"))
            } footer: {
                Text(tr("ترجمات معاني القرآن الكريم كما ينشرها موقع QuranEnc.com، بلا أي تعديل أو إضافة أو حذف. هي ترجمة لمعانيه، وليست القرآن نفسه."))
            }
            if query.isEmpty {
                Section {
                    ForEach(WaqarTafsirKey.allCases) { key in
                        let ref = WaqarTafsirs.ref(key)
                        WaqarEncRow(ref: ref, item: store.installed.item(ref) ?? store.index?.item(.tafsirs, id: key.rawValue),
                                    title: key.credit, detail: "", isChosen: false) { if !isHere(ref) { store.download(ref) } }
                    }
                } header: {
                    Text(tr("التفاسير"))
                }
                if !WaqarWords.isArabic {
                    Section {
                        own(.adhkar, tr("معاني الأذكار"))
                        own(.names, tr("معاني أسماء الله الحسنى"))
                        Toggle(tr("إظهار المعنى"), isOn: $showsAdhkarMeaning)
                            .tint(WaqarPalette.forest)
                            .accessibilityIdentifier("meanings.showsAdhkar")
                    } header: {
                        Text(tr("المعاني بلغة التطبيق"))
                    }
                }
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(tr("ابحث عن لغة")))
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle(tr("لغة معاني القرآن"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { await store.refresh() }
        .accessibilityIdentifier("meanings.list")
    }

    private func isHere(_ ref: WaqarEncRef) -> Bool { store.isOnPhone(ref) || WaqarEncBundled.version(ref) != nil }

    /// The language's English name and the translation's own.
    private func detail(_ item: WaqarEncItem) -> String {
        item.title.localizedCaseInsensitiveContains(item.english) ? item.title : [item.english, item.title].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder private func own(_ kind: WaqarEncKind, _ title: String) -> some View {
        if let item = WaqarMeaningChoice.own(kind, language: language, in: store.installed.items(kind))
            ?? WaqarMeaningChoice.own(kind, language: language, in: store.index?.items(kind) ?? []) {
            let ref = WaqarEncRef(kind, item.id)
            WaqarEncRow(ref: ref, item: item, title: title, detail: "", isChosen: false) { if !isHere(ref) { store.download(ref) } }
        }
    }

    @ViewBuilder private var listing: some View {
        if store.index == nil {
            switch store.listing {
            case .loading:
                HStack(spacing: 10) {
                    ProgressView()
                    Text(tr("جارٍ تحميل القائمة…")).foregroundStyle(WaqarPalette.muted)
                }
            case .failed:
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("تعذّر عرض القائمة. تحقّق من الاتصال ثم أعد المحاولة.")).foregroundStyle(WaqarPalette.muted)
                    Button(tr("إعادة المحاولة")) { Task { await store.refresh(force: true) } }
                        .foregroundStyle(WaqarPalette.forest)
                        .accessibilityIdentifier("meanings.retry")
                }
                .font(.subheadline)
            case .idle:
                EmptyView()
            }
        }
    }
}

private struct WaqarChoiceRow: View {
    let title: String
    let isChosen: Bool
    let id: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(WaqarPalette.ink)
                Spacer(minLength: 8)
                if isChosen { WaqarChosenMark() }
            }
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

private struct WaqarChosenMark: View {
    var body: some View {
        Image(systemName: "checkmark")
            .font(.body.weight(.semibold))
            .foregroundStyle(WaqarPalette.forest)
            .accessibilityHidden(true)
    }
}

/// One file: its name, its size or «على الجوال», its download, and its newer version when there is one.
private struct WaqarEncRow: View {
    let ref: WaqarEncRef
    /// Nil while the list has not come.
    let item: WaqarEncItem?
    let title: String
    let detail: String
    let isChosen: Bool
    let action: () -> Void
    @ObservedObject private var store = WaqarEncStore.shared

    init(ref: WaqarEncRef, item: WaqarEncItem?, title: String, detail: String, isChosen: Bool, action: @escaping () -> Void) {
        self.ref = ref
        self.item = item
        self.title = title
        self.detail = detail
        self.isChosen = isChosen
        self.action = action
    }

    private var isHere: Bool { store.isOnPhone(ref) || WaqarEncBundled.version(ref) != nil }

    private var state: String {
        if isHere { return tr("على الجوال") }
        return item.map { tr("{} م.ب", WaqarEncItem.megabytes($0.bytes)) } ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Button(action: action) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: title).font(.body.weight(.semibold)).foregroundStyle(WaqarPalette.ink)
                            if !detail.isEmpty { Text(verbatim: detail).font(.caption).foregroundStyle(WaqarPalette.muted) }
                            if !state.isEmpty { Text(verbatim: state).font(.caption).foregroundStyle(WaqarPalette.muted) }
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        if isChosen {
                            WaqarChosenMark()
                        } else if !isHere, store.work[ref] == nil {
                            Image(systemName: "arrow.down.circle")
                                .foregroundStyle(WaqarPalette.forest)
                                .accessibilityLabel(tr("تنزيل"))
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
                .accessibilityIdentifier("enc.\(ref.kind.rawValue).\(ref.id)")
            }
            work
        }
        .padding(.vertical, 2)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if store.isOnPhone(ref) {
                Button(role: .destructive) { store.delete(ref) } label: { Label(tr("حذف"), systemImage: "trash") }
            }
        }
        .contextMenu {
            if store.isOnPhone(ref) {
                Button(role: .destructive) { store.delete(ref) } label: { Label(tr("حذف"), systemImage: "trash") }
            }
        }
    }

    @ViewBuilder private var work: some View {
        switch store.work[ref] {
        case .downloading(let part)?:
            HStack(spacing: 10) {
                ProgressView(value: part).tint(WaqarPalette.forest)
                Button(tr("إلغاء")) { if ref.kind == .meanings { WaqarMeanings.shared.cancel(ref.id) } else { store.cancel(ref) } }
                    .buttonStyle(.borderless)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(WaqarPalette.forest)
                    .accessibilityIdentifier("enc.cancel.\(ref.id)")
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(tr("جارٍ التنزيل… {}", WaqarArabic.percent(part)))
        case .failed(let failure)?:
            HStack(spacing: 10) {
                Text(failure == .noSpace ? tr("لا توجد مساحة كافية على الجوال.") : tr("تعذّر التنزيل")).font(.footnote).foregroundStyle(WaqarPalette.muted)
                Spacer(minLength: 8)
                Button(tr("إعادة المحاولة")) { retry() }
                    .buttonStyle(.borderless)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(WaqarPalette.forest)
                    .accessibilityIdentifier("enc.retry.\(ref.id)")
            }
        case nil:
            if store.damaged.contains(ref) {
                Text(tr("الملف تالف. نزّله مرة أخرى.")).font(.footnote).foregroundStyle(WaqarPalette.muted)
            } else if isHere, let newer = store.update(ref) {
                HStack(spacing: 10) {
                    Text(tr("يتوفر إصدار أحدث") + " · " + newer.version).font(.footnote).foregroundStyle(WaqarPalette.muted)
                    Spacer(minLength: 8)
                    Button(tr("تحديث")) { store.download(ref.kind, newer) }
                        .buttonStyle(.borderless)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(WaqarPalette.forest)
                        .accessibilityIdentifier("enc.update.\(ref.id)")
                }
            }
        }
    }

    /// The row's own action when the file was never here, so that a language asked for is still shown when it comes.
    private func retry() {
        if isHere { store.download(ref) } else { action() }
    }
}

// MARK: - The one question

/// D282: once for a language, when nothing else is being asked: the published meanings of the Quran, the adhkar and the
/// names in the app's language, with their size. Nothing is downloaded without this tap. It never comes at the very first
/// opening, which has its own questions, nor over a sheet; then it waits, or comes at the next opening.
struct WaqarMeaningOffer: ViewModifier {
    /// The root's own sheets and questions are closed.
    let isQuiet: Bool
    @State private var offered: [WaqarEncInstalled.Entry] = []
    @State private var asks = false
    /// Read when the app opens, before the first questions are answered.
    private static let openedBefore = UserDefaults.standard.bool(forKey: "waqar.didShowLocationChoice")

    init(isQuiet: Bool) {
        self.isQuiet = isQuiet
        _ = Self.openedBefore
    }

    func body(content: Content) -> some View {
        content
            .task(id: isQuiet) { await consider() }
            .alert(tr("تنزيل المعاني بلغتك؟"), isPresented: $asks) {
                Button(tr("تنزيل")) {
                    WaqarEncStore.shared.markAsked(WaqarWords.language.code)
                    for entry in offered { WaqarEncStore.shared.download(entry.kind, entry.item) }
                }
                Button(tr("ليس الآن"), role: .cancel) { WaqarEncStore.shared.markAsked(WaqarWords.language.code) }
            } message: {
                Text(tr("{}. تظهر بجانب النص العربي كما نشرتها مصادرها، وتعمل بعد التنزيل دون اتصال. الحجم {} م.ب.",
                        offered.map { Self.name($0.kind) }.joined(separator: tr("، ")),
                        WaqarEncItem.megabytes(offered.reduce(0) { $0 + $1.item.bytes })))
            }
    }

    private static func name(_ kind: WaqarEncKind) -> String {
        switch kind {
        case .meanings: return tr("معاني القرآن")
        case .tafsirs: return tr("التفاسير")
        case .adhkar: return tr("معاني الأذكار")
        case .names: return tr("معاني أسماء الله الحسنى")
        }
    }

    /// The app is in front, with no question of the phone over it, and no page, sheet or alert is presented anywhere.
    private static var isClear: Bool {
        guard UIApplication.shared.applicationState == .active else { return false }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                if let root = window.rootViewController, presents(root) { return false }
            }
        }
        return true
    }

    private static func presents(_ page: UIViewController) -> Bool {
        if page.presentedViewController != nil { return true }
        for child in page.children where presents(child) { return true }
        return false
    }

    private func consider() async {
        let store = WaqarEncStore.shared
        let language = WaqarWords.language.code
        guard isQuiet, Self.openedBefore, language != "ar", !store.asked.contains(language) else { return }
        await store.refresh()
        guard let index = store.index else { return }
        // Two minutes at most; after that the next opening asks.
        for _ in 0..<40 {
            try? await Task.sleep(for: .seconds(3))
            // A sheet of the root that opens now makes `isQuiet` false and stops this.
            guard !Task.isCancelled else { return }
            guard Self.isClear else { continue }
            let missing = WaqarMeaningChoice.offer(language: language, index: index, installed: store.installed)
                .filter { store.work[WaqarEncRef($0.kind, $0.item.id)] == nil }
            guard !missing.isEmpty else { return }
            offered = missing
            asks = true
            return
        }
    }
}
