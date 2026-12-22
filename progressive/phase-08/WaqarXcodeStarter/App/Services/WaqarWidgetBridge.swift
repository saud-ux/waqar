import Foundation

/// D238: hands the intents that run in the app (`WaqarListeningIntent`, `WaqarUmrahAnswerIntent`) the one
/// player and the one Umrah. Installed as the app launches, before any intent is performed.
@MainActor
enum WaqarWidgetBridge {
    static func install() {
        WaqarWidgetCommands.listening = { command in
            await WaqarListening.shared.widgetCommand(command)
        }
        WaqarWidgetCommands.umrah = { answer in
            WaqarUmrahLive.shared.answer(answer)
        }
    }
}
