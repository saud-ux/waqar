import Foundation
import WaqarQuranCore
import WaqarWords

/// A verse key used for navigation, anchors and bookmarks.
struct WaqarVerseKey: Hashable, Codable {
    let surah: Int
    let ayah: Int
    var anchorID: String { "verse-\(surah)-\(ayah)" }
}

extension WaqarVerse {
    var key: WaqarVerseKey { WaqarVerseKey(surah: surah, ayah: ayah) }
}

/// Read-only access to the bundled KFGQPC Hafs v15.0 database (owner-approved, see
/// progressive/phase-05/data/RIGHTS_APPROVAL_KFGQPC_HAFS_v15.json). `WaqarQuranStore` refuses any
/// database whose provenance is not VERIFIED_IMPORT_RIGHTS_REVIEWED or whose counts are not
/// 6,236 / 114 / 604 / 30, so a missing or unapproved file keeps the reader gated.
@MainActor
final class WaqarQuranLibrary: ObservableObject {
    enum Availability: Equatable {
        case available
        case missing
        case blocked
    }

    /// PostScript name of the official kfgqpc_hafs_v30.ttf (registered through UIAppFonts).
    nonisolated static let fontName = "kfgqpchafsv3"
    static var datasetLabel: String { tr("مجمع الملك فهد لطباعة المصحف الشريف — الخط الحاسوبي يونيكود (رواية حفص) الإصدار 15.0") }

    let availability: Availability
    let surahs: [WaqarSurahInfo]
    let juzStarts: [WaqarJuzStart]
    /// The Basmala exactly as published in verse 1:1, without that verse's end-of-ayah mark;
    /// shown as the heading of every surah except al-Fātiḥah (where it is verse 1) and at-Tawbah.
    let basmalaHeading: String?
    private let store: WaqarQuranStore?

    init(bundle: Bundle = .main) {
        guard let url = bundle.url(forResource: "waqar_hafs", withExtension: "sqlite") else {
            (availability, store, surahs, juzStarts, basmalaHeading) = (.missing, nil, [], [], nil)
            return
        }
        do {
            let opened = try WaqarQuranStore(url: url)
            let index = try opened.surahIndex()
            let juz = try opened.juzStarts()
            let first = try opened.verse(surah: 1, ayah: 1)?.uthmaniText
            guard index.count == 114, juz.count == 30, let first else { throw WaqarQuranError.incompatibleSchema }
            // Cut at the U+06DD scalar: it fuses with the verse number into one Character,
            // so Character-based splitting (components(separatedBy:) included) never finds it.
            let heading = String(String.UnicodeScalarView(first.unicodeScalars.prefix { $0 != "\u{06DD}" }))
                .trimmingCharacters(in: .whitespaces)
            (availability, store, surahs, juzStarts, basmalaHeading) = (.available, opened, index, juz, heading)
        } catch {
            (availability, store, surahs, juzStarts, basmalaHeading) = (.blocked, nil, [], [], nil)
        }
    }

    var isAvailable: Bool { availability == .available }

    func page(_ number: Int) -> [WaqarVerse] {
        (try? store?.page(number)) ?? []
    }

    func verse(_ key: WaqarVerseKey) -> WaqarVerse? {
        (try? store?.verse(surah: key.surah, ayah: key.ayah)) ?? nil
    }

    /// Searches the separate normalized index; results carry the untouched display text.
    func search(_ text: String, limit: Int = 50) -> [WaqarVerse] {
        (try? store?.search(text, limit: limit)) ?? []
    }

    func surah(_ number: Int) -> WaqarSurahInfo? {
        surahs.indices.contains(number - 1) ? surahs[number - 1] : nil
    }

    /// "سُورَةُ" + the official surah name string, as the mushaf writes it.
    func mushafTitle(_ number: Int) -> String {
        surah(number).map { "سُورَةُ \($0.nameArabic)" } ?? ""
    }

    /// The surah's name in a label: the mushaf's own in Arabic, «Surah Al-Kahf» in English.
    func surahTitle(_ number: Int) -> String {
        WaqarWords.surah(number).map { tr("سورة {}", $0) } ?? mushafTitle(number)
    }

    func juz(forPage page: Int) -> Int {
        juzStarts.last(where: { $0.page <= page })?.juz ?? 1
    }

    /// Display-only line-breaking aid (Phase 05 screenshot 11): a WORD JOINER (U+2060) after the
    /// space that precedes the end-of-ayah mark, so "۝ + number" never wraps onto a line of its own
    /// (UAX #14 rule LB11 forbids a break on either side of U+2060). Every official scalar is kept,
    /// in order; removing U+2060 returns the stored text exactly. The data and font are untouched.
    nonisolated static func displayText(_ uthmani: String) -> String {
        var scalars = Array(uthmani.unicodeScalars)
        guard let mark = scalars.lastIndex(of: "\u{06DD}"), mark > 0, scalars[mark - 1] == " " else { return uthmani }
        scalars.insert("\u{2060}", at: mark)
        return String(String.UnicodeScalarView(scalars))
    }

    func shouldShowBasmalaHeading(beforeSurah surah: Int) -> Bool {
        surah != 1 && surah != 9 && basmalaHeading != nil
    }
}
