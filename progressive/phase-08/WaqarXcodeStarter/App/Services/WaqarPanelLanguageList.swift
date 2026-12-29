import Foundation
import WaqarWords

/// D243: the panel's key `languages`: `[{"code":"fr","name":"Français","rtl":false,"file":"<path>.json"}]`. Each file
/// is `{"Arabic key": "word"}` like the English one (at most 2 MB). A language shows in the picker once its file is
/// on the phone; its missing words show in English; words that lose or add a `{}` are left out (D240). The languages
/// inside the app (D282) are never the panel's. A missing or bad key adds nothing.
enum WaqarPanelLanguageList {
    struct Entry: Equatable {
        let code: String
        let name: String
        let rtl: Bool
        let file: String
    }

    static let limit = 20
    static let maxBytes = 2 * 1024 * 1024

    static func decode(_ value: Any?) -> [Entry] {
        guard let list = value as? [Any] else { return [] }
        var result: [Entry] = []
        for item in list where result.count < limit {
            guard let fields = item as? [String: Any], let raw = fields["code"] as? String else { continue }
            let code = raw.lowercased()
            guard code.range(of: "^[a-z]{2,3}(-[a-z0-9]{2,8})?$", options: .regularExpression) != nil,
                  !WaqarLanguage.builtIn.contains(where: { $0.code == code }),
                  !result.contains(where: { $0.code == code }),
                  let name = WaqarPanelContent.text(fields["name"], limit: 40),
                  let file = fields["file"] as? String, WaqarPanelContent.isSafePath(file), file.hasSuffix(".json")
            else { continue }
            result.append(Entry(code: code, name: name, rtl: WaqarRemoteConfig.flag(fields["rtl"]) == true, file: file))
        }
        return result
    }
}
