package com.saudux.waqar.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/** A verse's meaning: the translation, and its footnotes («[1] …») when it has any. */
data class Meaning(val text: String, val notes: String)

/** The words, and the verses of the surah that they are about. */
data class Explained(val ayahs: IntRange, val meaning: Meaning)

/**
 * D234: the meanings of the Quran in one language, from QuranEnc.com exactly as published: no word changed,
 * added or left out. They are shown with the Quran, never in its place; the Arabic text stays the Complex's own.
 * The file is `Meanings/quran_meanings_<code>.json`, the same one the iPhone reads. D281: the downloaded languages and
 * the Arabic tafsirs have the same shape.
 */
class QuranMeanings private constructor(
    val key: String, val title: String, val language: String, val version: String, val publisher: String, val source: String, val url: String,
    /** QuranEnc's last update, in seconds since 1970. */
    val lastUpdate: Long,
    private val suras: List<List<Meaning>>,
    /** Only in a tafsir that goes by passages: the verses of each one, by surah. */
    private val passages: List<List<IntRange>>?,
) {
    val count: Int get() = suras.sumOf { it.size }

    /** Its direction, from its own letters: most of them are Arabic, Hebrew or Thaana ones in a language read from the right. */
    val isRtl: Boolean by lazy {
        val letters = suras.take(3).flatten().take(120).flatMap { v -> v.text.filter { it.isLetter() }.toList() }
        letters.count { it in '\u0590'..'\u08FF' || it in '\uFB1D'..'\uFEFC' } * 2 > letters.size
    }

    fun meaning(key: VerseKey): Meaning? = suras.getOrNull(key.surah - 1)?.getOrNull(key.ayah - 1)

    /** All the surahs, each with all its verses. */
    val isWhole: Boolean get() = suras.size == 114 && count == 6236

    /** D281: the line under a meaning, as QuranEnc asks: the translation's name, its version, and the source. */
    val credit: String get() = Enc.credit(title.ifBlank { publisher }, version, source)

    /**
     * What is said about a verse and the verses it is said about. A tafsir may explain several at once: either each of
     * them carries the very same words, or, in one that goes by passages, a verse with no words of its own has those of
     * its whole passage. Null when nothing is said about it.
     */
    fun explained(key: VerseKey): Explained? {
        val sura = suras.getOrNull(key.surah - 1) ?: return null
        if (key.ayah !in 1..sura.size) return null
        fun at(ayah: Int): Meaning? = sura.getOrNull(ayah - 1)
        fun isEmpty(ayah: Int) = at(ayah)?.text.isNullOrBlank()
        if (isEmpty(key.ayah)) {
            // Nothing stands at this verse alone: the whole passage it is in is about it.
            val passage = passages?.getOrNull(key.surah - 1)?.firstOrNull { key.ayah in it } ?: return null
            val said = passage.mapNotNull(::at).filter { it.text.isNotBlank() }.ifEmpty { return null }
            return Explained(passage, Meaning(said.joinToString("\n") { it.text }, said.map { it.notes }.filter { it.isNotBlank() }.joinToString("\n")))
        }
        val own = at(key.ayah)!!
        var (from, to) = key.ayah to key.ayah
        if (passages != null) {
            // The verses after it that have none are in its words.
            val last = passages.getOrNull(key.surah - 1)?.firstOrNull { key.ayah in it }?.last ?: key.ayah
            while (to < last && isEmpty(to + 1)) to++
            return Explained(from..to, own)
        }
        // Two verses of a translation may be worded alike, and are still two.
        if (language != "ar") return Explained(from..to, own)
        while (at(from - 1) == own) from--
        while (at(to + 1) == own) to++
        return Explained(from..to, own)
    }

    companion object {
        fun asset(language: Language) = "Meanings/quran_meanings_${language.code}.json"

        fun parse(json: String): QuranMeanings {
            val root = Json.parseToJsonElement(json).jsonObject
            fun text(name: String) = root.getValue(name).jsonPrimitive.content
            fun optional(name: String) = root[name]?.jsonPrimitive?.content.orEmpty()
            val suras = root.getValue("suras").jsonArray.map { sura ->
                sura.jsonArray.map { verse ->
                    val parts = verse.jsonArray.map { it.jsonPrimitive.content }
                    Meaning(parts[0], parts.getOrElse(1) { "" })
                }
            }
            return QuranMeanings(optional("key"), optional("title"), text("language"), text("version"), text("publisher"), text("source"), text("url"),
                optional("lastUpdate").toLongOrNull() ?: 0, suras,
                (root["passages"] as? JsonArray)?.map { sura -> sura.jsonArray.map { it.jsonArray.let { (from, to) -> from.jsonPrimitive.int..to.jsonPrimitive.int } } })
        }
    }
}
