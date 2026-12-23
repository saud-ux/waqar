import Foundation
import WaqarAdhkarCore
import WaqarPresentationCore
import WaqarWords

/// «بطاقات للمشاركة» (owner, 2026-11-21, D96–D101): what a story card can say. Every text is read
/// from approved content at run time, as on the review pages in
/// docs/design-proposals/2026-11-20-share-cards/: ayat from the official mushaf with their surah and
/// number, and Hisn al-Muslim texts only once they pass the release gate (D9), shown without
/// harakat or source, and no card has a heading (owner, 2026-11-21).
enum WaqarShareKind: String, CaseIterable, Identifiable {
    case ayah, dua, friday, dhikr

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ayah: return tr("آية اليوم")
        case .dua: return tr("دعاء")
        case .friday: return tr("يوم الجمعة")
        case .dhikr: return tr("ذكر")
        }
    }
}

struct WaqarShareItem: Hashable, Identifiable {
    let id: String
    let text: String
    /// Surah and ayah number, for Quran text only.
    let reference: String?
    let isQuran: Bool
}

enum WaqarShareContent {
    /// The approved «يوم الجمعة» reminder (config/WAQAR_NOTIFICATION_COPY_AR.json, id "friday").
    static let fridayNote = "اقرأ سورة الكهف، وأكثر من الصلاة على النبي ﷺ."

    /// Hisn al-Muslim duas chosen for the cards, after the Quran duas.
    static let duaIDs = ["WUDU_AFTER_H14", "MOSQUE_ENTRY_H20", "DISTRESS_H123", "DISTRESS_H124",
                         "DISTRESS_H125", "RAIN_H172", "IFTAR_H176", "IFTAR_H177"]

    static let dhikrIDs = ["WAKE_H1", "WAKE_H3", "AFTER_PRAYER_H69_4", "AFTER_PRAYER_H72", "AFTER_PRAYER_H73",
                           "MORNING_H78", "MORNING_H81", "MORNING_H83", "MORNING_H86", "MORNING_H87",
                           "MORNING_H88", "MORNING_H91", "MORNING_H92", "MORNING_H93", "MORNING_H94",
                           "MORNING_H95", "MORNING_H96", "MORNING_H98", "EVENING_H97", "SLEEP_H104",
                           "SLEEP_H105", "SLEEP_H108"]

    /// Friday (owner, 2026-11-21, D114, D115): only texts tied to the day. The command to send salawat
    /// (al-Ahzab 56) comes first, in place of the Hisn al-Muslim salawat; then al-Jumu'ah and al-Kahf.
    static let kahfDua = WaqarVerseKey(surah: 18, ayah: 10)
    static let fridayVerses: [WaqarVerseKey] = [
        WaqarVerseKey(surah: 33, ayah: 56),   // إن الله وملائكته يصلون على النبي
        WaqarVerseKey(surah: 62, ayah: 9),    // إذا نودي للصلاة من يوم الجمعة
        WaqarVerseKey(surah: 62, ayah: 10),   // فإذا قضيت الصلاة فانتشروا
        WaqarVerseKey(surah: 62, ayah: 1),    // يسبح لله ما في السماوات
        kahfDua,                              // ربنا آتنا من لدنك رحمة
        WaqarVerseKey(surah: 18, ayah: 46),   // والباقيات الصالحات خير
        WaqarVerseKey(surah: 18, ayah: 109),  // لو كان البحر مدادا
        WaqarVerseKey(surah: 18, ayah: 1),    // الحمد لله الذي أنزل على عبده الكتاب
        WaqarVerseKey(surah: 18, ayah: 107),  // جنات الفردوس نزلا
    ]

    @MainActor
    static func items(for kind: WaqarShareKind, library: WaqarQuranLibrary, adhkar: AdhkarCatalog?) -> [WaqarShareItem] {
        let byID = Dictionary((adhkar?.entries ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        func hisn(_ ids: [String]) -> [WaqarShareItem] {
            ids.compactMap { id in
                byID[id].flatMap(spokenText).map { WaqarShareItem(id: id, text: $0, reference: nil, isQuran: false) }
            }
        }
        func quran(_ keys: [WaqarVerseKey]) -> [WaqarShareItem] {
            keys.compactMap { key in
                guard let verse = library.verse(key) else { return nil }
                return WaqarShareItem(id: "\(key.surah):\(key.ayah)",
                                      text: WaqarQuranLibrary.displayText(verse.uthmaniText),
                                      reference: "\(library.mushafTitle(key.surah)) · \(WaqarArabic.digits(key.ayah))",
                                      isQuran: true)
            }
        }
        // D243: the panel's list for this kind (`share_texts`), in its order: verses from the mushaf, adhkar by id.
        if kind != .ayah, let panel = WaqarPanelShareTexts.list(kind.rawValue) {
            let shown = panel.compactMap { text -> WaqarShareItem? in
                switch text {
                case .verse(let key): return quran([key]).first
                case .dhikr(let id):
                    guard let entry = byID[id] else { return nil }
                    if let plain = hisn([id]).first { return plain }
                    return WaqarAdhkarSection.section(forSourceCategory: entry.categoryId)
                        .flatMap { WaqarShareContent.item(for: entry, section: $0, library: library) }
                }
            }
            if !shown.isEmpty { return shown }
        }
        switch kind {
        case .ayah: return quran(WaqarDailyContent.verses)
        case .dua: return quran(WaqarDailyContent.quranDuas) + hisn(duaIDs)
        case .friday: return quran(fridayVerses)
        case .dhikr: return hisn(dhikrIDs)
        }
    }

    /// The dhikr shown on the adhkar page, as a card (D112): the same words the page shows for
    /// `section` (evening wording included), without harakat. Nil for entries with Quran passages;
    /// those go through `item(for:section:library:)` (D133).
    static func item(for entry: AdhkarItem, section: WaqarAdhkarSection) -> WaqarShareItem? {
        guard entry.mayPublish(verifiedQuranCorpus: false) else { return nil }
        let parts: [String]
        if let body = entry.bodyAr {
            parts = [body]
        } else if let segments = entry.segments, segments.allSatisfy({ $0.text != nil }) {
            parts = segments.compactMap(\.text)
        } else {
            return nil
        }
        let spoken = parts.map { WaqarDhikrPresentation.recitation(from: $0, itemID: entry.id, section: section) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard let text = cleaned(spoken) else { return nil }
        return WaqarShareItem(id: entry.id, text: text, reference: nil, isQuran: false)
    }

    /// D133 (owner, 2026-11-26): a dhikr with Quran passages (آية الكرسي, the three Quls…) is shared
    /// too, as only its words: the text before and between the passages (the isti'adha, a basmala)
    /// and the verses from the official mushaf, exactly as printed. Nothing else: no caption, no
    /// opening line, no source note after the passage, no surah or ayah reference.
    @MainActor
    static func item(for entry: AdhkarItem, section: WaqarAdhkarSection, library: WaqarQuranLibrary) -> WaqarShareItem? {
        if let plain = item(for: entry, section: section) { return plain }
        guard library.isAvailable, entry.mayPublish(verifiedQuranCorpus: true),
              let segments = entry.segments,
              let last = segments.lastIndex(where: { $0.quran != nil }) else { return nil }
        var lines: [String] = []
        for segment in segments[...last] {
            if let passage = segment.quran {
                // A passage that starts mid-verse is not shared rather than shared wrongly.
                guard passage.fromWord == nil, passage.fromAyah <= passage.toAyah else { return nil }
                var verses: [String] = []
                for ayah in passage.fromAyah...passage.toAyah {
                    guard let verse = library.verse(WaqarVerseKey(surah: passage.surah, ayah: ayah)) else { return nil }
                    verses.append(WaqarQuranLibrary.displayText(verse.uthmaniText))
                }
                lines.append(verses.joined(separator: " "))
            } else if let text = segment.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                      text.contains(where: \.isLetter) {
                lines.append(text)
            }
        }
        guard !lines.isEmpty else { return nil }
        return WaqarShareItem(id: entry.id, text: lines.joined(separator: "\n"), reference: nil, isQuran: true)
    }

    /// D134: one step of a staged dhikr, as shown on the page, cleaned like every dhikr card.
    static func stepItem(id: String, text: String) -> WaqarShareItem? {
        cleaned(text).map { WaqarShareItem(id: id, text: $0, reference: nil, isQuran: false) }
    }

    /// The words to say, without harakat, or nil when the entry may not be shown.
    /// Keeps only what is inside the source's (( )) markers, so notes on how many times stay out.
    static func spokenText(_ item: AdhkarItem) -> String? {
        guard item.mayPublish(verifiedQuranCorpus: false) else { return nil }
        let raw: String
        if let body = item.bodyAr {
            raw = body
        } else if let segments = item.segments, segments.allSatisfy({ $0.text != nil }) {
            raw = segments.compactMap(\.text).joined(separator: " ")
        } else {
            return nil
        }
        return cleaned(raw)
    }

    /// Keeps what is inside (( )), drops wrapping brackets and stray spaces, and removes harakat.
    private static func cleaned(_ raw: String) -> String? {
        var text = raw
        if let open = raw.range(of: "(("),
           let close = raw.range(of: "))", range: open.upperBound..<raw.endIndex) {
            text = String(raw[open.upperBound..<close.lowerBound])
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("("), text.hasSuffix(")") {
            text = String(text.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        text = text.replacingOccurrences(of: #"\s+،"#, with: "،", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        return text.isEmpty ? nil : withoutHarakat(text)
    }

    /// Removes the harakat, tanween, sukun and dagger alif (U+064B–U+0652, U+0670).
    static func withoutHarakat(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter {
            !(0x064B...0x0652).contains($0.value) && $0.value != 0x0670
        }))
    }

    /// The text size as a share of the card width: shorter texts are larger, Quran text is larger
    /// because the mushaf font is small. Counts UTF-16 units like the review pages did.
    static func textSize(for item: WaqarShareItem, base: Double) -> Double {
        let fit = max(0.6, min(1.4, (42.0 / Double(max(item.text.utf16.count, 1))).squareRoot()))
        return base * 1.15 * fit * (item.isQuran ? 1.45 : 1) / 100
    }

    /// Where the list starts today: the same day rotation as «آية اليوم».
    @MainActor
    static func todayIndex(count: Int, now: Date, timeZone: TimeZone) -> Int {
        guard count > 0 else { return 0 }
        return WaqarDailyContent.dayIndex(now, timeZone: timeZone) % count
    }
}

/// One card the user shared (D109, «آخر ما شاركت»): enough to rebuild it exactly.
struct WaqarRecentShare: Codable, Equatable, Identifiable {
    let kind: String
    let itemID: String
    let templateID: String
    let font: String
    /// The card's text when it came from the adhkar page and is not in the share lists (D112).
    var text: String? = nil

    var id: String { [kind, itemID, templateID, font].joined(separator: "|") }
}

/// The recent list, newest first, kept on the device as JSON in `UserDefaults`.
enum WaqarRecentShares {
    static let storageKey = "waqar.share.recent"
    static let limit = 8

    static func decode(_ raw: String) -> [WaqarRecentShare] {
        guard let data = raw.data(using: .utf8),
              let list = try? JSONDecoder().decode([WaqarRecentShare].self, from: data) else { return [] }
        return list
    }

    static func encode(_ list: [WaqarRecentShare]) -> String {
        guard let data = try? JSONEncoder().encode(list) else { return "[]" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Puts `share` first, drops an identical older entry, and keeps at most `limit`.
    static func adding(_ share: WaqarRecentShare, to list: [WaqarRecentShare]) -> [WaqarRecentShare] {
        Array(([share] + list.filter { $0 != share }).prefix(limit))
    }
}
