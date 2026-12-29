import Foundation
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// The words of a name's card, ready to draw. A card is Arabic whatever the app's language is.
struct WaqarNameCardWords: Equatable {
    var ayah: String?
    var place: String?
    var tafsir: String?
    var source: String?

    var length: Int { (ayah?.count ?? 0) + (tafsir?.count ?? 0) }

    /// With a verse on the card, the short meaning is used only when it is about that verse.
    @MainActor
    init(name: WaqarNamesOfAllah.Name, verseIndex: Int, choice: WaqarNamesOfAllah.CardText, tafsirName: String, library: WaqarQuranLibrary) {
        // D282: the name's published explanation, with the site it is from.
        if choice == .meaning {
            tafsir = name.explanation
            source = name.source.map { "المصدر: " + $0 }
            return
        }
        guard let entry = name.verses.indices.contains(verseIndex) ? name.verses[verseIndex] : name.verses.first else {
            // A name from the Sunnah: its hadith whole, with its attribution and source.
            if choice.hasTafsir { (tafsir, source) = (name.hadith, name.hadithSource) }
            return
        }
        func surahName(_ number: Int) -> String { WaqarSurahNames.plain(library.surah(number)?.nameArabic ?? "") }
        if choice.hasAyah, let words = library.verse(WaqarVerseKey(surah: entry.surah, ayah: entry.ayah)) {
            ayah = WaqarQuranLibrary.displayText(words.uthmaniText)
            place = "سورة \(surahName(entry.surah))، الآية \(entry.ayah)"
        }
        if choice.hasTafsir {
            let own = name.meaningSurah == entry.surah && name.meaningAyah == entry.ayah
            if let meaning = name.meaning, own || !choice.hasAyah {
                tafsir = meaning
                source = name.meaningSurah.map { "\(tafsirName)، \(surahName($0)) \(name.meaningAyah ?? 1)" } ?? name.meaningSource ?? tafsirName
            } else {
                tafsir = entry.tafsir
                source = "\(tafsirName)، \(surahName(entry.surah)) \(entry.ayah)"
            }
            if choice.hasAyah { source = tafsirName }
        }
    }
}
