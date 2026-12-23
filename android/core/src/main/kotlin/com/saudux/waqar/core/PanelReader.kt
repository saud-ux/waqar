package com.saudux.waqar.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.doubleOrNull

/**
 * D243: where the core reads one key of the control panel (docs/backend/app-config/D243-apps.md, part B).
 * The app points [read] at the settings on screen now, so a screen that reads a key draws again when it
 * changes. With nothing set (tests, or before the app starts) every key is missing: the app as it is.
 */
object PanelReader {
    @Volatile var read: (key: String) -> JsonElement? = { null }

    /** "2:255" when that surah and ayah can exist; the mushaf itself says at use whether it does. */
    fun verseKey(text: String): VerseKey? {
        val parts = text.trim().split(':')
        if (parts.size != 2) return null
        val surah = parts[0].toIntOrNull() ?: return null
        val ayah = parts[1].toIntOrNull() ?: return null
        return VerseKey(surah, ayah).takeIf { surah in 1..114 && ayah in 1..286 }
    }

    /** "x-…", "o-…", "r-…": the owner's own ids. */
    fun ownId(prefix: String, id: String): Boolean = Regex("$prefix-[a-z0-9-]{1,40}").matches(id)
}

// D243: the small readers every panel key uses.
internal fun JsonObject.d243Text(name: String): String? = (this[name] as? JsonPrimitive)?.takeIf { it.isString }?.content
internal fun JsonObject.d243Number(name: String): Double? = (this[name] as? JsonPrimitive)?.takeIf { !it.isString }?.doubleOrNull
internal fun JsonObject.d243Flag(name: String): Boolean? = (this[name] as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull
/** A whole number in [range], or null. */
internal fun JsonObject.d243Whole(name: String, range: IntRange): Int? =
    d243Number(name)?.takeIf { it == Math.floor(it) && it in range.first.toDouble()..range.last.toDouble() }?.toInt()
internal fun JsonObject.d243Trimmed(name: String, max: Int): String? = d243Text(name)?.trim()?.takeIf { it.isNotEmpty() && it.length <= max }
internal fun JsonElement.d243Strings(): List<String> =
    (this as? JsonArray)?.mapNotNull { (it as? JsonPrimitive)?.takeIf { p -> p.isString }?.content }.orEmpty()

/**
 * One key, parsed once for each answer from the panel: the parse runs again only when the value is another
 * object. A value that is missing or fails to parse gives [missing].
 */
class PanelValue<T>(private val key: String, private val parse: (JsonElement) -> T?, private val missing: T) {
    private class Last<T>(val value: JsonElement?, val parsed: T)

    @Volatile private var last: Last<T>? = null

    fun now(): T {
        val value = PanelReader.read(key)
        last?.let { if (it.value === value) return it.parsed }
        val parsed = value?.let { runCatching { parse(it) }.getOrNull() } ?: missing
        last = Last(value, parsed)
        return parsed
    }
}
