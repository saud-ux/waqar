import SwiftUI
import WaqarWords

/// The first thing a new user sees (D215): the phone's own language first, then Arabic and English.
struct WaqarLanguageWelcome: View {
    let languages: [WaqarLanguage]
    let choose: (WaqarLanguage) -> Void
    @State private var showsAll = false

    var body: some View {
        if showsAll {
            WaqarLanguageSheet(current: languages[0], choose: choose)
        } else {
            welcome
        }
    }

    private var welcome: some View {
        ScrollView {
            VStack(spacing: 12) {
                WaqarAppIconImage(size: 64)
                    .accessibilityHidden(true)
                Text(tr("أهلًا بك في وقار"))
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 6)
                    .accessibilityAddTraits(.isHeader)
                ForEach(languages) { language in
                    button(language, isFirst: language == languages.first)
                }
                if WaqarLanguage.allCases.count > languages.count {
                    WaqarOtherLanguagesButton { showsAll = true }
                }
                Text(tr("يمكنك تغييرها لاحقًا من «المزيد»"))
                    .font(.footnote)
                    .foregroundStyle(WaqarPalette.muted)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .tint(WaqarPalette.forest)
            .padding(25)
        }
        .presentationDetents([.medium, .large])
        .environment(\.layoutDirection, .waqar)
    }

    @ViewBuilder private func button(_ language: WaqarLanguage, isFirst: Bool) -> some View {
        let label = Button { choose(language) } label: {
            Text(verbatim: language.ownName)
                .foregroundStyle(isFirst ? Color.white : WaqarPalette.forest)
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .accessibilityIdentifier("welcome.language." + language.code)
        if isFirst { label.buttonStyle(.borderedProminent) } else { label.buttonStyle(.bordered) }
    }
}
