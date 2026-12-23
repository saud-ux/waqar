package com.saudux.waqar.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/** D243: one wallet card as the panel shows it. A null field keeps the app's own. [color] is 0xRRGGBB. */
data class WalletCardChange(val id: String, val name: String? = null, val whenSaid: String? = null, val color: Long? = null)

/**
 * D243, `wallet_cards` (docs/backend/app-config/D243-apps.md): names, «متى», colours, order and hiding of the
 * list in the app. The pass a person adds is still the signed file from waqarapp.com.
 */
object PanelWallet {
    const val KEY = "wallet_cards"
    /** The app's own cards in its own order. */
    val OWN = listOf("kursi", "morning", "evening", "travel", "sleep", "home", "qadr")
    private val color = Regex("#([0-9A-Fa-f]{6})")

    private val memo = PanelKeyMemo(::parse)

    /** The cards to show now, in order; null keeps the app's own list. */
    fun of(raw: Map<String, JsonElement>): List<WalletCardChange>? = memo.of(raw[KEY])

    /** The listed first, in order, then the others in the app's order; minus the hidden. Nothing left is a mistake: null. */
    fun parse(value: JsonElement?): List<WalletCardChange>? {
        val list = value as? JsonArray ?: return null
        val listed = LinkedHashMap<String, WalletCardChange?>()
        for (item in list) {
            val fields = item as? JsonObject ?: continue
            val id = PanelRead.text(fields, "id")?.takeIf { it in OWN } ?: continue
            if (id in listed) continue
            listed[id] = if (PanelRead.flag(fields, "hidden") == true) null else WalletCardChange(
                id,
                PanelRead.words(fields, "name", 60),
                PanelRead.words(fields, "when", 80),
                PanelRead.text(fields, "color")?.trim()?.let(color::matchEntire)?.groupValues?.get(1)?.toLong(16),
            )
        }
        val cards = listed.values.filterNotNull() + OWN.filter { it !in listed }.map { WalletCardChange(it) }
        return cards.ifEmpty { null }
    }
}
