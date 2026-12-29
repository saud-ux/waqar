package com.saudux.waqar.data

import android.app.LocaleManager
import android.content.Context
import android.content.res.Resources
import android.os.Build
import android.os.LocaleList
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.Words

/**
 * Which language the app speaks (D215): the one chosen here or in the phone's own app settings, and before
 * any choice the phone's language on a new install. Who used the app before it had languages stays in Arabic.
 */
class Languages(private val context: Context, private val prefs: Prefs) {
    init {
        // D281: a language is offered once its file of words is in the app.
        val files = context.assets.list("lang").orEmpty().toSet()
        Language.bundled = Language.OWN.filter { it == Language.ARABIC || "${it.code}.json" in files }
        // D243: the panel's languages already on the phone, before the chosen one is looked up.
        PanelLanguageFiles.load(context)
    }

    /** Empty until the user chooses, so the first launch asks. */
    val isChosen: Boolean get() = prefs.language.value.isNotEmpty()

    /** The language on screen; a screen that reads it redraws when it changes. */
    val current: Language get() = Language.of(prefs.language.value) ?: beforeChoosing()

    /** The two on the card: the current one and the one used before it. */
    val pair: List<Language>
        get() {
            val other = Language.of(prefs.otherLanguage.value).takeIf { it != current }
                ?: if (current == Language.ARABIC) Language.ENGLISH else Language.ARABIC
            val order = Language.entries
            return listOf(current, other).sortedBy { order.indexOf(it) }
        }

    /** The phone's first language that the app has; null when it has none of them. */
    fun ofPhone(): Language? {
        val phone = if (Build.VERSION.SDK_INT >= 33) context.getSystemService(LocaleManager::class.java).systemLocales
            else Resources.getSystem().configuration.locales
        return phone.languages().firstNotNullOfOrNull(Language::of)
    }

    private fun beforeChoosing(): Language = if (prefs.didShowLocationChoice.value) Language.ARABIC else ofPhone() ?: Language.ENGLISH

    /** At launch and whenever the phone's settings change. True when the words on screen are now others. */
    fun follow(): Boolean {
        if (Build.VERSION.SDK_INT >= 33) {
            val inSettings = context.getSystemService(LocaleManager::class.java).applicationLocales
            inSettings.languages().firstNotNullOfOrNull(Language::of)?.let { if (it != Language.of(prefs.language.value)) remember(it) }
        }
        return use(current)
    }

    fun choose(language: Language) {
        remember(language)
        use(language)
        if (Build.VERSION.SDK_INT >= 33) {
            context.getSystemService(LocaleManager::class.java).applicationLocales = LocaleList.forLanguageTags(language.code)
        }
    }

    private fun remember(language: Language) {
        if (language != current) prefs.otherLanguage.value = current.code
        prefs.language.value = language.code
    }

    /** D243: the words of the language on screen again, after the panel sent a new file of them. */
    fun reload() {
        Words.use(Words.language, table(Words.language), english(Words.language))
    }

    private fun use(language: Language): Boolean {
        if (Words.language == language) return false
        Words.use(language, table(language), english(language))
        return true
    }

    /** Arabic is written in the app itself. */
    private fun table(language: Language): Map<String, String> = when {
        language == Language.ARABIC -> emptyMap()
        // D243: a language the panel added, from its downloaded file.
        language.file != null -> PanelLanguageFiles.words(context, language)
        else -> bundled(language)
    }

    /** D281: what a language lacks is said in English. */
    private fun english(language: Language) = if (language == Language.ARABIC || language == Language.ENGLISH) emptyMap() else bundled(Language.ENGLISH)

    private fun bundled(language: Language) = context.assets.open("lang/${language.code}.json").bufferedReader().use { Words.parse(it.readText()) }

    /** Older phones still say «in» for Indonesian. */
    private fun LocaleList.languages(): List<String> = (0 until size()).map { get(it).language.let { code -> if (code == "in") "id" else code } }
}
