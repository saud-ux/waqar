package com.saudux.waqar.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * D243 key `languages`: more languages for the picker, each with a file of {"Arabic key": "word"} in
 * `panel-files`, like the app's English one. A language shows once its file is on the phone; a word it lacks
 * shows in Arabic. Arabic and English stay built in, so the panel cannot list them.
 */
object LanguagesPanel {
    const val MAX_LANGUAGES = 20
    const val MAX_FILE_BYTES = 2 * 1024 * 1024
    const val MAX_NAME = 40
    private val codeShape = Regex("[a-z]{2,3}(-[A-Za-z0-9]{2,8})?")

    private val value = PanelValue("languages", ::parse, emptyList())

    /** What the panel lists now, in its order; files not checked yet. */
    fun now(): List<Language> = value.now()

    fun parse(value: JsonElement): List<Language>? {
        val list = value as? JsonArray ?: return null
        val seen = HashSet<String>()
        return list.mapNotNull { item ->
            val fields = item as? JsonObject ?: return@mapNotNull null
            val code = fields.d243Text("code")?.trim()?.takeIf { codeShape.matches(it) } ?: return@mapNotNull null
            if (Language.bundled.any { it.code == code } || !seen.add(code)) return@mapNotNull null
            val name = fields.d243Trimmed("name", MAX_NAME) ?: return@mapNotNull null
            val file = fields.d243Text("file")?.trim()?.takeIf { PanelFile.isPath(it) && it.endsWith(".json") } ?: return@mapNotNull null
            Language(code, name, arabicName = null, isRtl = fields.d243Flag("rtl") == true, file = file)
        }.take(MAX_LANGUAGES)
    }

    /**
     * A downloaded file's words, or null when it is not that shape. Only words with the same number of `{}` as
     * the Arabic key (D240's rule); "surah.<n>" names the surahs, as in the English file.
     */
    fun words(text: String): Map<String, String>? {
        val fields = runCatching { Json.parseToJsonElement(text) }.getOrNull() as? JsonObject ?: return null
        return fields.entries.mapNotNull { (key, word) ->
            val content = (word as? JsonPrimitive)?.takeIf { it.isString }?.content ?: return@mapNotNull null
            (key to content).takeIf { key.isNotBlank() && content.isNotBlank() && Words.slotCount(key) == Words.slotCount(content) }
        }.toMap()
    }
}
