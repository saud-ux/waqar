package com.saudux.waqar.core

import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/** D243: the announcement's `opens` (it wins over `link`); null when the field is not there. */
object PanelAnnouncement {
    const val KEY = "announcement"

    fun opens(raw: Map<String, JsonElement>): PanelOpens? = parse(raw[KEY])

    fun parse(value: JsonElement?): PanelOpens? {
        val fields = value as? JsonObject ?: return null
        if ("opens" !in fields) return null
        return PanelOpens.of(fields["opens"])
    }
}
