package com.saudux.waqar.core

import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * D243 key `share_texts`: the duas, adhkar and Friday texts the share page offers. Each list, when it is there
 * and not empty, takes the place of the app's own, in its order. An item is "surah:ayah" (its words always from
 * the mushaf) or the id of a dhikr, the file's or the owner's. A null list keeps the app's own.
 */
data class ShareTextsPanel(val dua: List<String>? = null, val dhikr: List<String>? = null, val friday: List<String>? = null) {
    fun of(kind: ShareKind): List<String>? = when (kind) {
        ShareKind.DUA -> dua
        ShareKind.DHIKR -> dhikr
        ShareKind.FRIDAY -> friday
        ShareKind.AYAH -> null
    }

    companion object {
        val NONE = ShareTextsPanel()
        const val MAX_ITEMS = 60
        private val dhikrId = Regex("[A-Za-z0-9_-]{1,64}")

        private val value = PanelValue("share_texts", ::parse, NONE)

        fun now(): ShareTextsPanel = value.now()

        fun parse(value: JsonElement): ShareTextsPanel? {
            val fields = value as? JsonObject ?: return null
            fun list(name: String) = runCatching { fields[name]?.d243Strings() }.getOrNull()
                ?.map { it.trim() }?.filter { PanelReader.verseKey(it) != null || dhikrId.matches(it) }
                ?.distinct()?.take(MAX_ITEMS)?.ifEmpty { null }
            return ShareTextsPanel(list("dua"), list("dhikr"), list("friday"))
        }
    }
}
