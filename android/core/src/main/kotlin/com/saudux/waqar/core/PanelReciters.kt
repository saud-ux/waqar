package com.saudux.waqar.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * D243 key `reciters`: the order, names, hiding and photos of the reciters, and new ones the owner adds by
 * their mp3quran folder ("r-…" with `base`: surah n plays `<base><nnn>.mp3`). [shown] is never empty;
 * [all] also has the hidden ones, so a recitation already on the phone keeps its name. [NONE] is the app as it is.
 */
data class RecitersPanel(val shown: List<Reciter>, val all: List<Reciter>) {
    /** True when the panel changed nothing, so the widgets keep their own five. */
    val isOwn: Boolean get() = this == NONE

    companion object {
        val NONE = RecitersPanel(Reciter.OWN, Reciter.OWN)
        const val MAX_ADDED = 20
        const val MAX_NAME = 60

        private val value = PanelValue("reciters", ::parse, NONE)

        fun now(): RecitersPanel = value.now()

        /** The listed first, in the listed order, then the app's own not listed; minus the hidden. */
        fun parse(value: JsonElement): RecitersPanel? {
            val list = value as? JsonArray ?: return null
            // A null value is a hidden reciter: not shown, and the app's own is not added after.
            val listed = LinkedHashMap<String, Reciter?>()
            val hidden = ArrayList<Reciter>()
            var added = 0
            for (item in list) {
                val fields = item as? JsonObject ?: continue
                val id = fields.d243Text("id") ?: continue
                if (id in listed) continue
                val name = fields.d243Trimmed("name", MAX_NAME)
                val image = fields.d243Text("image")?.trim()?.takeIf { PanelFile.isPath(it) }
                val isHidden = fields.d243Flag("hidden") == true
                val own = Reciter.OWN.firstOrNull { it.key == id }
                val reciter = if (own != null) own.panelCopy(name, image)
                else {
                    val base = fields.d243Text("base")?.trim()?.takeIf(::isFolder) ?: continue
                    if (!PanelReader.ownId("r", id) || name == null || added >= MAX_ADDED) continue
                    added++
                    Reciter(id, arabic = null, panelName = name, base = base, image = image)
                }
                if (isHidden) { listed[id] = null; hidden += reciter } else listed[id] = reciter
            }
            val shown = listed.values.filterNotNull() + Reciter.OWN.filter { it.key !in listed }
            if (shown.isEmpty()) return NONE
            return RecitersPanel(shown, shown + hidden)
        }

        /** The same rule as the verified tracks: https, mp3quran.net or one of its own hosts, no query; a folder. */
        fun isFolder(base: String): Boolean = base.length <= 300 && base.endsWith("/") && AudioCatalog.isProviderAddress(base)
    }
}
