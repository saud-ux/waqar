import Foundation

/// D267: the panel's row `names_of_allah`, every field optional; the same rules as Android's `PanelNames`.
/// `{"file": "names/<…>.json", "visible": true, "home": true, "reminder": {"title","body","time": "HH:MM"},
/// "words": {"الشرح": "…"}, "show": {"strip": false}, "font": "amiri", "name_size": 1, "text_size": 1,
/// "card": {"texts": ["ayah", …], "first": "tafsir"}}`.
public struct WaqarPanelNames: Equatable, Sendable {
    public static let key = "names_of_allah"

    /// The parts of the pages the owner can take away.
    public enum Part: String, CaseIterable, Sendable {
        case strip, date, meaning, verse, tafsir, read, reminder, share, search, all, brand
    }

    /// A whole list in the shape of the bundled one, in the bucket `panel-files`.
    public var file: String?
    /// Decides for the App Store's builds in place of the file's own `reviewed`.
    public var visible: Bool?
    public var onHome = true
    public var reminderTitle: String?
    public var reminderBody: String?
    public var reminderHour = 8
    public var reminderMinute = 0
    /// Arabic words of the names' pages, joined to the panel's other words.
    public var words: [String: String] = [:]
    public var font: String?
    public var nameSize = 1.0
    public var textSize = 1.0
    public var firstCardText: WaqarNamesOfAllah.CardText?
    var off = Set<String>()
    var cardTexts: [WaqarNamesOfAllah.CardText] = []

    public init() {}

    public func shows(_ part: Part) -> Bool { !off.contains(part.rawValue) }

    /// What the share card of `name` offers: the owner's choices among those the name has, or all of these when none is left.
    public func cardTexts(for name: WaqarNamesOfAllah.Name) -> [WaqarNamesOfAllah.CardText] {
        let all = WaqarNamesOfAllah.CardText.choices(for: name)
        let chosen = all.filter(cardTexts.contains)
        return chosen.isEmpty ? all : chosen
    }

    /// 1–120 of A–Z a–z 0–9 . _ - /, with no `..`.
    static func isPath(_ text: String) -> Bool {
        text.range(of: "^[A-Za-z0-9._/-]{1,120}$", options: .regularExpression) != nil && !text.contains("..")
    }

    public init(json value: Any?) {
        guard let fields = value as? [String: Any] else { return }
        func words(_ value: Any?, _ limit: Int) -> String? {
            guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty, text.count <= limit else { return nil }
            return text
        }
        file = words(fields["file"], 120).flatMap { Self.isPath($0) ? $0 : nil }
        visible = Self.flag(fields["visible"])
        onHome = Self.flag(fields["home"]) ?? true
        if let reminder = fields["reminder"] as? [String: Any] {
            reminderTitle = words(reminder["title"], 60)
            reminderBody = words(reminder["body"], 400)
            if let time = words(reminder["time"], 5), time.range(of: "^([01][0-9]|2[0-3]):[0-5][0-9]$", options: .regularExpression) != nil {
                let parts = time.split(separator: ":").compactMap { Int($0) }
                (reminderHour, reminderMinute) = (parts[0], parts[1])
            }
        }
        for (key, word) in fields["words"] as? [String: Any] ?? [:] { self.words[key] = words(word, 300) }
        for (part, on) in fields["show"] as? [String: Any] ?? [:] where Self.flag(on) == false { off.insert(part) }
        font = words(fields["font"], 20)
        nameSize = Self.size(fields["name_size"])
        textSize = Self.size(fields["text_size"])
        if let card = fields["card"] as? [String: Any] {
            cardTexts = (card["texts"] as? [Any] ?? []).compactMap { ($0 as? String).flatMap(WaqarNamesOfAllah.CardText.init(rawValue:)) }
            firstCardText = (card["first"] as? String).flatMap(WaqarNamesOfAllah.CardText.init(rawValue:))
        }
    }

    /// A JSON true or false only: JSONSerialization also reads 1 and 0 as Bool.
    private static func isBool(_ number: NSNumber) -> Bool { String(cString: number.objCType) == "c" }

    private static func flag(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber, isBool(number) else { return nil }
        return number.boolValue
    }

    private static func size(_ value: Any?) -> Double {
        guard let number = value as? NSNumber, !isBool(number), (0.6...1.5).contains(number.doubleValue) else { return 1 }
        return number.doubleValue
    }
}
