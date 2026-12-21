import Foundation
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// The surah names without the mushaf's marks, to show and to look up.
enum WaqarSurahNames {
    /// Letters only, without harakat and Quranic marks: «الأَنۡعَامِ» is «الأنعام».
    static func plain(_ text: String) -> String {
        var letters: [Unicode.Scalar] = []
        var before: Unicode.Scalar?
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x0653 where before == "\u{0627}": letters[letters.count - 1] = "\u{0622}"
            case 0x064B...0x065F, 0x0670, 0x06D6...0x06ED, 0x0640: break
            case 0x0671: letters.append("\u{0627}")
            default: letters.append(scalar)
            }
            before = scalar
        }
        return String(String.UnicodeScalarView(letters))
    }

    /// For looking a name up: however its hamza, its «ة» and its «ى» are typed, «الانعام» finds «الأنعام».
    static func searchable(_ text: String) -> String {
        let letters = plain(text.trimmingCharacters(in: .whitespaces)).lowercased().unicodeScalars.map { scalar -> Unicode.Scalar in
            switch scalar.value {
            case 0x0622, 0x0623, 0x0625: return "\u{0627}"
            case 0x0629: return "\u{0647}"
            case 0x0649: return "\u{064A}"
            default: return scalar
            }
        }
        return String(String.UnicodeScalarView(letters))
    }
}

extension WaqarQuranLibrary {
    /// «الكهف», without the word before it and without harakat. The official names follow «سورة», so «سبإ» is «سبأ»
    /// when it stands alone.
    func surahShortName(_ number: Int) -> String {
        if let shown = WaqarWords.surah(number) { return shown }
        let name = WaqarSurahNames.plain(surah(number)?.nameArabic ?? "")
        return name.hasSuffix("إ") ? String(name.dropLast()) + "أ" : name
    }

    /// «سورة الكهف», or its number before the names have loaded.
    func surahLabel(_ number: Int) -> String {
        let name = surahShortName(number)
        return name.isEmpty ? tr("السورة {}", WaqarArabic.digits(number)) : tr("سورة {}", name)
    }
}
