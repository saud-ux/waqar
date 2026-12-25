import Foundation
import WaqarAdhkarCore
import WaqarPresentationCore
import WaqarWords

/// D230: the dhikr shared as words (design 51 «ب», design 52 way 3), the same as Android's `DhikrMessage`.
/// The words are the ones the adhkar page shows: the source's own text through
/// `WaqarDhikrPresentation.recitation`, and Quran passages from the official mushaf. Taking the harakat
/// off touches only the source's text, never a verse.

/// A piece of the words: the source's own text, or verses exactly as the mushaf prints them.
struct WaqarMessageWords: Equatable {
    let text: String
    var isQuran = false
}

/// «وش يكون في الرسالة», «سطر منك» and «زخرفة». Kept as one JSON value under `storageKey`, with the same
/// field names as on Android, so the last choices come back.
struct WaqarMessageChoices: Codable, Equatable {
    var tashkeel = true
    var count = true
    var section = true
    var source = false
    var link = true
    var note = ""
    var decoration = ""
    /// The note was written by the user, not one of the ready lines.
    var ownNote = false

    static let storageKey = "waqar.dhikr.message.v1"

    init() {}

    /// A missing field takes its default, so an older or newer saved value still reads.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tashkeel = try c.decodeIfPresent(Bool.self, forKey: .tashkeel) ?? true
        count = try c.decodeIfPresent(Bool.self, forKey: .count) ?? true
        section = try c.decodeIfPresent(Bool.self, forKey: .section) ?? true
        source = try c.decodeIfPresent(Bool.self, forKey: .source) ?? false
        link = try c.decodeIfPresent(Bool.self, forKey: .link) ?? true
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        decoration = try c.decodeIfPresent(String.self, forKey: .decoration) ?? ""
        ownNote = try c.decodeIfPresent(Bool.self, forKey: .ownNote) ?? false
    }

    static func decode(_ raw: String) -> WaqarMessageChoices {
        guard let data = raw.data(using: .utf8),
              let choices = try? JSONDecoder().decode(WaqarMessageChoices.self, from: data) else { return WaqarMessageChoices() }
        return choices
    }

    var encoded: String {
        guard let data = try? JSONEncoder().encode(self) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }
}

/// The message as the friend gets it. A nil part is left out; `text` is what is sent.
struct WaqarDhikrMessageText: Equatable {
    let note: String?
    let words: String
    /// «3 مرات · أذكار الصباح»
    let details: String?
    /// «من حصن المسلم»
    let source: String?
    /// The dhikr's own link; nil when «الرابط والعدّاد» is off.
    let link: String?

    var linkLine: String { tr("افتح الذكر وعدّاده:") }

    var text: String {
        [note, words, details, source, link.map { "\(linkLine)\n\($0)" }].compactMap { $0 }.joined(separator: "\n\n")
    }
}

enum WaqarDhikrMessage {
    static let noteLimit = 60
    static let decorations = ["✦", "🌿", "🤍"]
    /// The three ready lines of «سطر منك».
    static var notes: [String] { [tr("لا تنساني من دعائك"), tr("تذكير لي ولك"), tr("أجر لي ولك بإذن الله")] }

    static func link(_ id: String) -> String { WaqarDeepLink.dhikr(id: id).url.absoluteString }

    static func times(_ count: Int) -> String {
        switch count {
        case 1: return tr("مرة واحدة")
        case 2: return tr("مرتين")
        case 3...10: return tr("{} مرات", count)
        default: return tr("{} مرة", count)
        }
    }

    /// Harakat, tanween, shadda, sukun and the small alif off (U+064B…U+065F, U+0670); the letters stay.
    static func bare(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter {
            !(0x064B...0x065F).contains($0.value) && $0.value != 0x0670
        }))
    }

    /// One line, at most `noteLimit` letters.
    static func cleanNote(_ text: String) -> String {
        let oneLine = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String(oneLine.prefix(noteLimit)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// «من حصن المسلم» and the other approved books; nil for a source with no short name.
    static func sourceLine(_ entry: AdhkarItem) -> String? {
        // D243: the panel's source line, as written.
        if let panel = WaqarPanelAdhkar.current.sourceLine(entry.id) { return panel }
        let work = entry.source.work
        if work.hasPrefix("حصن المسلم") { return tr("من حصن المسلم") }
        if work.hasPrefix("القرآن الكريم") { return tr("من القرآن الكريم") }
        if work.hasPrefix("رياض الصالحين") { return tr("من رياض الصالحين") }
        // D255: the two official Saudi pages.
        if work.hasPrefix("بوابة القاصد") { return tr("من بوابة القاصد") }
        if work.hasPrefix("نسك") { return tr("من منصة نسك") }
        return nil
    }

    /// The words of `entry` as its page shows them; nil when it may not be shown, or when it has verses and
    /// the mushaf is not available. `step` replaces them for a staged dhikr (D134).
    @MainActor
    static func words(for entry: AdhkarItem, section: WaqarAdhkarSection, library: WaqarQuranLibrary,
                      step: String? = nil) -> [WaqarMessageWords]? {
        let quranReady = library.isAvailable
        guard entry.mayPublish(verifiedQuranCorpus: quranReady) else { return nil }
        if let step { return [WaqarMessageWords(text: step)] }
        func said(_ raw: String) -> WaqarMessageWords? {
            let text = WaqarDhikrPresentation.recitation(from: raw, itemID: entry.id, section: section)
            return text.isEmpty ? nil : WaqarMessageWords(text: text)
        }
        func verses(_ ref: QuranPassage) -> WaqarMessageWords? {
            guard quranReady, let text = passage(ref, library: library) else { return nil }
            return WaqarMessageWords(text: text, isQuran: true)
        }
        var parts: [WaqarMessageWords] = []
        let segments = entry.segments ?? []
        if entry.id == "SLEEP_H99" {
            // The source's words here describe the method; the page shows the surahs, each after the basmala.
            for ref in segments.compactMap(\.quran) {
                guard let shown = verses(ref) else { return nil }
                parts.append(WaqarMessageWords(text: "بسم الله الرحمن الرحيم"))
                parts.append(shown)
            }
        } else {
            for segment in segments {
                if let text = segment.text, let words = said(text) { parts.append(words) }
                if let ref = segment.quran {
                    guard let shown = verses(ref) else { return nil }
                    parts.append(shown)
                }
            }
            if let body = entry.bodyAr, let words = said(body) { parts.append(words) }
            if let ref = entry.quranRef {
                guard let shown = verses(ref) else { return nil }
                parts.append(shown)
            }
        }
        return parts.isEmpty ? nil : parts
    }

    /// As the page shows a passage (`WaqarDhikrText`): one paragraph, dropping the words before `fromWord`
    /// (counted without a leading rub' al-hizb mark, D193). Nil when a verse is missing.
    @MainActor
    static func passage(_ ref: QuranPassage, library: WaqarQuranLibrary) -> String? {
        guard ref.fromAyah <= ref.toAyah else { return nil }
        var shown: [String] = []
        for (index, ayah) in (ref.fromAyah...ref.toAyah).enumerated() {
            guard let verse = library.verse(WaqarVerseKey(surah: ref.surah, ayah: ayah)) else { return nil }
            let text = WaqarQuranLibrary.displayText(verse.uthmaniText)
            guard index == 0, let from = ref.fromWord, from > 1 else { shown.append(text); continue }
            var words = text.split(separator: " ", omittingEmptySubsequences: false)
            if words.first == "\u{06DE}" { words.removeFirst() }
            shown.append(words.dropFirst(from - 1).joined(separator: " "))
        }
        return shown.joined(separator: " ")
    }

    static func compose(id: String, words: [WaqarMessageWords], choices: WaqarMessageChoices, count: Int,
                        sectionTitle: String, source: String?) -> WaqarDhikrMessageText {
        let said = words.map { choices.tashkeel || $0.isQuran ? $0.text : bare($0.text) }.joined(separator: "\n")
        let decoration = choices.decoration.trimmingCharacters(in: .whitespaces)
        let body = decorations.contains(decoration) ? "\(decoration) \(said) \(decoration)" : said
        let details = [choices.count ? times(count) : nil, choices.section ? sectionTitle : nil]
            .compactMap { $0 }.joined(separator: " · ")
        let note = cleanNote(choices.note)
        return WaqarDhikrMessageText(
            note: note.isEmpty ? nil : note,
            words: body,
            details: details.isEmpty ? nil : details,
            source: choices.source ? source : nil,
            link: choices.link ? link(id) : nil)
    }

    /// Beside the card picture: the link only, so the friend can open the dhikr and its counter.
    static func cardText(id: String) -> String { "\(tr("افتح الذكر وعدّاده:"))\n\(link(id))" }
}
