import SwiftUI
import WaqarWords

/// D215: the current language and the last one used before it, then the list of them all.
struct WaqarLanguageCard<Icon: View>: View {
    private let icon: Icon
    private let title: String?
    @EnvironmentObject private var languages: WaqarLanguages
    @ObservedObject private var meanings = WaqarMeanings.shared
    @State private var showsAll = false
    @State private var picked: WaqarLanguage?
    private typealias P = WaqarHorizonPalette

    init(title: String? = nil, @ViewBuilder icon: () -> Icon) {
        self.title = title
        self.icon = icon()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                icon
                // In two languages, so whoever cannot read the first finds the way back.
                Text(verbatim: title ?? tr("اللغة") + " · " + (languages.current == .english ? "اللغة" : "Language"))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(P.ink)
            }
            Picker(tr("اللغة"), selection: Binding(get: { languages.current }, set: { languages.choose($0) })) {
                ForEach(languages.pair) { Text(verbatim: $0.ownName).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("more.language")
            WaqarOtherLanguagesButton { showsAll = true }
                .accessibilityIdentifier("more.language.others")
            Divider()
            // D282: the Quran's meanings have their own language.
            NavigationLink { WaqarMeaningsListView() } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("لغة معاني القرآن")).font(.subheadline.weight(.semibold)).foregroundStyle(P.ink)
                        Text(verbatim: meanings.item.map { $0.native.isEmpty ? $0.english : $0.native } ?? tr("بدون ترجمة"))
                            .font(.caption)
                            .foregroundStyle(P.muted)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(P.muted)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("more.language.meanings")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .waqarHorizonCard(radius: 22)
        // The whole app is rebuilt in the new language, so the sheet closes first.
        .sheet(isPresented: $showsAll, onDismiss: {
            if let picked { languages.choose(picked) }
            picked = nil
        }) {
            WaqarLanguageSheet(current: languages.current) { picked = $0; showsAll = false }
        }
    }
}

struct WaqarOtherLanguagesButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(tr("لغات أخرى"), systemImage: "globe")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WaqarHorizonPalette.accent)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Every language by its own name, with its name in the language on screen under it.
struct WaqarLanguageSheet: View {
    let current: WaqarLanguage
    let choose: (WaqarLanguage) -> Void
    private typealias P = WaqarHorizonPalette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("اللغة"))
                    .font(.title2.weight(.bold))
                    .padding(.horizontal, 4)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(WaqarLanguage.allCases) { language in
                        if language != WaqarLanguage.allCases.first { Divider().padding(.horizontal, 16) }
                        row(language)
                    }
                }
                .waqarHorizonCard(radius: 18)
            }
            .foregroundStyle(P.ink)
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
        }
        .background(P.page.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .environment(\.layoutDirection, .waqar)
    }

    private func row(_ language: WaqarLanguage) -> some View {
        Button { choose(language) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: language.ownName).font(.body.weight(.semibold))
                    Text(verbatim: language.title).font(.caption).foregroundStyle(P.muted)
                }
                Spacer(minLength: 8)
                if language == current {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(P.accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(language == current ? .isSelected : [])
        .accessibilityIdentifier("language." + language.code)
    }
}
