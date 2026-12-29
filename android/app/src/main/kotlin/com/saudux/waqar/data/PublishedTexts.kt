package com.saudux.waqar.data

import android.content.Context
import com.saudux.waqar.core.AdhkarMeanings
import com.saudux.waqar.core.Enc
import com.saudux.waqar.core.EncItem
import com.saudux.waqar.core.EncKind
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.NamesMeanings
import com.saudux.waqar.core.QuranMeanings
import com.saudux.waqar.core.Tafsir
import com.saudux.waqar.core.Words

/**
 * D281: which published text each page shows now, from what is in the app or downloaded by [store]. The reading itself
 * is slow, so [meanings], [tafsir], [adhkar] and [names] are not for the main thread.
 */
class PublishedTexts(private val context: Context, private val prefs: Prefs, private val store: EncStore) {
    /** The translation on screen, a [EncItem.id]; null in Arabic until one is chosen, and after «بدون ترجمة». */
    val meaningId: String?
        get() = when (val chosen = prefs.quranMeaning.value) {
            "" -> defaultMeaning(Words.language)
            NONE -> null
            // One that QuranEnc took off its list, and that is not on the phone, gives way to the language's own.
            else -> if (isReady(EncKind.MEANINGS, chosen) || store.index.let { it == null || it.item(EncKind.MEANINGS, chosen) != null }) chosen else defaultMeaning(Words.language)
        }

    /** The one that [language] starts with; it may still have to be downloaded. */
    fun defaultMeaning(language: Language): String? = when (language) {
        Language.ARABIC -> null
        Language.ENGLISH -> ENGLISH
        else -> (store.installedOf(EncKind.MEANINGS, language.code) ?: store.index?.ofLanguage(EncKind.MEANINGS, language.code))?.id
    }

    /** English and al-Muyassar are in the app; a newer edition from the list goes before them. */
    fun isBundled(kind: EncKind, id: String): Boolean = asset(kind, id) != null
    fun isReady(kind: EncKind, id: String): Boolean = store.installed(kind, id) != null || isBundled(kind, id)

    private val assets by lazy {
        val tafsirs = context.assets.list("Tafsirs").orEmpty().toSet()
        buildMap {
            put(EncKind.MEANINGS to ENGLISH, QuranMeanings.asset(Language.ENGLISH))
            for (tafsir in Tafsir.entries) if ("${tafsir.key}.json" in tafsirs) put(EncKind.TAFSIRS to tafsir.key, "Tafsirs/${tafsir.key}.json")
        }
    }
    private val versions = HashMap<String, String?>()
    /** The edition inside the app, from the head of its file: the verses come after it. */
    fun bundledVersion(kind: EncKind, id: String): String? = synchronized(versions) {
        val path = asset(kind, id) ?: return null
        versions.getOrPut(path) { runCatching { context.assets.open(path).bufferedReader().use { r -> CharArray(2000).let { String(it, 0, r.read(it)) } } }.getOrNull()?.let { head.find(it)?.groupValues?.get(1) } }
    }

    /** Downloaded, and not older than the app's own: an update of the app may bring a newer one. */
    private fun downloaded(kind: EncKind, id: String): EncItem? =
        store.installed(kind, id)?.takeIf { item -> bundledVersion(kind, id).let { it == null || !Enc.isNewer(it, item.version) } }

    /** The version shown now. */
    fun version(kind: EncKind, id: String): String? = downloaded(kind, id)?.version ?: bundledVersion(kind, id)

    private fun asset(kind: EncKind, id: String): String? = assets[kind to id]

    /** What is shown now of [id]; it changes when another edition arrives or the file goes. Null when there is none. */
    fun stamp(kind: EncKind, id: String?): String? = id?.let { downloaded(kind, it)?.version ?: if (isBundled(kind, it)) APP else null }

    fun meanings(id: String): QuranMeanings? = read(EncKind.MEANINGS, id, QuranMeanings::parse)
    fun tafsir(tafsir: Tafsir): QuranMeanings? = read(EncKind.TAFSIRS, tafsir.key, QuranMeanings::parse)
    /** In the language on screen; null in Arabic. */
    fun adhkarItem(): EncItem? = own(EncKind.ADHKAR)
    /** Where nobody published them in the app's language, the English ones, marked as such on the page (French, Spanish, German). */
    fun namesItem(): EncItem? = own(EncKind.NAMES) ?: ENGLISH_CODE.takeIf { Words.language != Language.ARABIC }?.let { store.installedOf(EncKind.NAMES, it) }
    /** The list's file of [kind] for [language]. */
    fun listed(kind: EncKind, language: Language): EncItem? =
        store.index?.let { index -> index.ofLanguage(kind, language.code) ?: if (kind == EncKind.NAMES) index.ofLanguage(kind, ENGLISH_CODE) else null }
    fun adhkar(id: String): AdhkarMeanings? = read(EncKind.ADHKAR, id, AdhkarMeanings::parse)
    fun names(id: String): NamesMeanings? = read(EncKind.NAMES, id, NamesMeanings::parse)

    private fun own(kind: EncKind): EncItem? = Words.language.takeIf { it != Language.ARABIC }?.let { store.installedOf(kind, it.code) }

    /** What the list has in the language on screen that is not on the phone: the one question's files. */
    fun missing(): List<Pair<EncKind, EncItem>> {
        val index = store.index
        val language = Words.language
        if (language == Language.ARABIC || index == null) return emptyList()
        return listOf(EncKind.MEANINGS, EncKind.ADHKAR, EncKind.NAMES).mapNotNull { kind ->
            val id = if (kind == EncKind.MEANINGS) meaningId else listed(kind, language)?.id
            id?.takeIf { !isReady(kind, it) && store.installedOf(kind, index.item(kind, it)?.language ?: language.code) == null }?.let { index.item(kind, it) }?.let { kind to it }
        }
    }

    /** The last few that were read: each is some megabytes. */
    private val cache = object : LinkedHashMap<String, Any>(8, 0.75f, true) {
        override fun removeEldestEntry(eldest: Map.Entry<String, Any>) = size > 5
    }

    @Suppress("UNCHECKED_CAST")
    private fun <T : Any> read(kind: EncKind, id: String, parse: (String) -> T): T? = synchronized(cache) {
        val stamp = stamp(kind, id) ?: return null
        val key = "${kind.id}/$id/$stamp"
        cache[key]?.let { return it as T }
        // A downloaded file that cannot be read gives way to the one in the app.
        val read = (if (stamp == APP) null else runCatching { store.text(kind, id)?.let(parse) }.getOrNull())
        if (read == null && stamp != APP) store.forgetBroken(kind, id)
        val own = read ?: runCatching { asset(kind, id)?.let { path -> parse(context.assets.open(path).bufferedReader().use { it.readText() }) } }.getOrNull()
        own?.also { cache[key] = it }
    }

    companion object {
        private const val APP = "app"
        private val head = Regex("\"version\"\\s*:\\s*\"([^\"]+)\"")
        /** The value of the setting for «بدون ترجمة». */
        const val NONE = "none"
        const val ENGLISH = "english_rwwad"
        private const val ENGLISH_CODE = "en"
    }
}
