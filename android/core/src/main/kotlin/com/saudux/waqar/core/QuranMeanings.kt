package com.saudux.waqar.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/** A verse's meaning: the translation, and its footnotes («[1] …») when it has any. */
data class Meaning(val text: String, val notes: String)

/**
 * D234: the meanings of the Quran in one language, from QuranEnc.com exactly as published: no word changed,
 * added or left out. They are shown with the Quran, never in its place; the Arabic text stays the Complex's own.
 * The file is `Meanings/quran_meanings_<code>.json`, the same one the iPhone reads.
 */
class QuranMeanings private constructor(
    val language: String, val version: String, val publisher: String, val source: String, val url: String,
    /** QuranEnc's last update, in seconds since 1970. */
    val lastUpdate: Long,
    private val suras: List<List<Meaning>>,
) {
    val count: Int get() = suras.sumOf { it.size }

    fun meaning(key: VerseKey): Meaning? = suras.getOrNull(key.surah - 1)?.getOrNull(key.ayah - 1)

    /** The line under a meaning: who translated it, where it is from, and which version. */
    val credit: String get() = "$publisher · $source · v$version"

    companion object {
        fun asset(language: Language) = "Meanings/quran_meanings_${language.code}.json"

        fun parse(json: String): QuranMeanings {
            val root = Json.parseToJsonElement(json).jsonObject
            fun text(name: String) = root.getValue(name).jsonPrimitive.content
            val suras = root.getValue("suras").jsonArray.map { sura ->
                sura.jsonArray.map { verse ->
                    val parts = verse.jsonArray.map { it.jsonPrimitive.content }
                    Meaning(parts[0], parts.getOrElse(1) { "" })
                }
            }
            return QuranMeanings(text("language"), text("version"), text("publisher"), text("source"), text("url"),
                root.getValue("lastUpdate").jsonPrimitive.content.toLong(), suras)
        }
    }
}
