package com.saudux.waqar.core

import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * D243 key `daily`: the verses «آية اليوم» and «دعاء اليوم» pick from, "surah:ayah" only, by the same day rule
 * (dayIndex % count). The widgets use the same lists. A list that is missing or empty keeps the app's own.
 */
data class DailyPanel(val verses: List<VerseKey>? = null, val duas: List<VerseKey>? = null) {
    companion object {
        val NONE = DailyPanel()
        const val MAX_ITEMS = 400

        private val value = PanelValue("daily", ::parse, NONE)

        fun now(): DailyPanel = value.now()

        fun parse(value: JsonElement): DailyPanel? {
            val fields = value as? JsonObject ?: return null
            fun list(name: String) = runCatching { fields[name]?.d243Strings() }.getOrNull()
                ?.mapNotNull(PanelReader::verseKey)?.distinct()?.take(MAX_ITEMS)?.ifEmpty { null }
            return DailyPanel(list("verses"), list("duas"))
        }
    }
}
