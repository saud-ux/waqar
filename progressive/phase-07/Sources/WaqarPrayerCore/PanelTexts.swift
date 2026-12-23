import Foundation
import WaqarWords

/// D243: the control panel's own title and body for one kind of notice, shown as written (no tr()).
/// Each is used only where it has as many `{}` places as the app's own text; otherwise the app's text stays.
public struct WaqarReminderText: Equatable, Sendable {
    public var title: String?
    public var body: String?

    public init(title: String? = nil, body: String? = nil) {
        self.title = title
        self.body = body
    }

    /// `panel` filled with `arguments` when its places match them, else the app's own `key` in the language on screen.
    public static func say(_ panel: String?, _ key: String, _ arguments: [String]) -> String {
        if let panel, slots(panel) == arguments.count { return fill(panel, arguments) }
        switch arguments.count {
        case 0: return tr(key)
        case 1: return tr(key, arguments[0])
        case 2: return tr(key, arguments[0], arguments[1])
        default: return tr(key, arguments[0], arguments[1], arguments[2])
        }
    }

    /// How many places a text has, `{}` or `{2}`, counted as WaqarWords counts them.
    public static func slots(_ pattern: String) -> Int {
        var count = 0
        var rest = Substring(pattern)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            let inside = rest[rest.index(after: open)..<close]
            if inside.isEmpty || Int(inside) != nil { count += 1 }
            rest = rest[rest.index(after: close)...]
        }
        return count
    }

    /// Each `{}` takes the next argument, `{2}` the second, as WaqarWords fills the app's words.
    public static func fill(_ pattern: String, _ arguments: [String]) -> String {
        guard !arguments.isEmpty else { return pattern }
        var result = ""
        var next = 0
        var rest = Substring(pattern)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            let inside = rest[rest.index(after: open)..<close]
            result += rest[..<open]
            if inside.isEmpty || Int(inside) != nil {
                let place: Int
                if let number = Int(inside) { place = number - 1 } else { place = next; next += 1 }
                if arguments.indices.contains(place) { result += arguments[place] }
            } else {
                result += rest[open...close]
            }
            rest = rest[rest.index(after: close)...]
        }
        return result + rest
    }
}
