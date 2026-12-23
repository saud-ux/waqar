package com.saudux.waqar.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/**
 * A language of the app's own words (D215). Quran text and adhkar are Arabic in every language.
 * To add one: add it to [OWN] and add its file, `lang/<code>.json`. D243: or on the panel (key `languages`),
 * whose file the app downloads ([file] is its path in `panel-files`). Two are the same language when their codes are.
 */
class Language(val code: String, val ownName: String, private val arabicName: String?, val isRtl: Boolean = false, val file: String? = null) {
    /** Its name in the language on screen now; a panel language has only its own name. */
    val title: String get() = arabicName?.let { tr(it) } ?: ownName

    override fun equals(other: Any?): Boolean = other is Language && other.code == code
    override fun hashCode(): Int = code.hashCode()
    override fun toString(): String = code

    companion object {
        val ARABIC = Language("ar", "العربية", "العربية", isRtl = true)
        val ENGLISH = Language("en", "English", "الإنجليزية")

        /** Built into the app. */
        val OWN = listOf(ARABIC, ENGLISH)

        /** D243: the panel's languages whose file is on the phone, in the panel's order; the app sets it. */
        @Volatile var downloaded: List<Language> = emptyList()

        /** D243: called on every list and every word, so a screen draws again when a language file arrives or goes. */
        @Volatile var watch: () -> Unit = {}

        val entries: List<Language> get() {
            watch()
            return OWN + downloaded.filter { it !in OWN }
        }

        fun of(code: String?): Language? = entries.firstOrNull { it.code == code }
    }
}

/**
 * The words on screen. The Arabic in the source is the key, so Arabic needs no file, and a word that a
 * language lacks shows in Arabic rather than as a code.
 */
object Words {
    private class Chosen(val language: Language, val table: Map<String, String>)

    @Volatile private var chosen = Chosen(Language.ARABIC, emptyMap())

    val language: Language get() = chosen.language
    val isArabic: Boolean get() = language == Language.ARABIC

    fun use(language: Language, table: Map<String, String> = emptyMap()) { chosen = Chosen(language, table) }

    /** The owner's words from the control panel (D240), by language code; they come before the file's. */
    @Volatile private var overrides: Map<String, Map<String, String>> = emptyMap()

    /** Only words that [AppConfig.acceptsWord] lets through; anything else is dropped here too. */
    fun usePanelWords(words: Map<String, Map<String, String>>) {
        overrides = words.mapValues { (_, table) -> table.filter { (key, word) -> AppConfig.acceptsWord(key, word) } }
    }

    /**
     * D242: called on every word. The app hands in a read of its own screen state here, so a screen showing a
     * word draws it again when the panel changes it while the app is open, without closing any page.
     */
    @Volatile var watch: () -> Unit = {}

    fun parse(json: String): Map<String, String> =
        Json.parseToJsonElement(json).jsonObject.mapValues { it.value.jsonPrimitive.content }

    /** A word that means two things says which after a bar: «ساعة|عدّاد» is an hour on the countdown. */
    internal fun of(arabic: String): String {
        watch()
        Language.watch()
        val now = chosen
        return overrides[now.language.code]?.get(arabic) ?: now.table[arabic] ?: arabic.substringBefore('|')
    }

    /** The surah's name in the language on screen; null in Arabic, which has the mushaf's own. */
    internal fun surah(number: Int): String? = chosen.table["surah.$number"]

    /** Each `{}` takes the next argument; a translation that needs another order writes `{1}`, `{2}`. */
    internal fun fill(pattern: String, args: Array<out Any?>): String {
        if (args.isEmpty()) return pattern
        var next = 0
        return slot.replace(pattern) { match ->
            val place = match.groupValues[1].toIntOrNull()?.minus(1) ?: next++
            args.getOrNull(place).toString()
        }
    }

    /** How many `{}` places a word has. */
    internal fun slotCount(pattern: String): Int = slot.findAll(pattern).count()

    private val slot = Regex("""\{(\d*)\}""")
}

/** [arabic] in the language on screen, with [args] in place of its `{}`. */
fun tr(arabic: String, vararg args: Any?): String = Words.fill(Words.of(arabic), args)
