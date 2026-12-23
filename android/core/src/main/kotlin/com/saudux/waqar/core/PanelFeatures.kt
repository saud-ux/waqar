package com.saudux.waqar.core

import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * D243: the new switches of `features` (D240 reads its own three). Missing = on; only false turns one off.
 * Read from [AppConfig.raw], so the D240 reader stays as it is.
 */
object PanelFeatures {
    const val KEY = "features"
    /** The More row. */
    const val UMRAH = "umrah"
    /** The More row and the Home card. */
    const val RAMADAN = "ramadan"
    /** Every way into the share page: the More row, the verse share, the Friday card's «غيّر», «خصّص البطاقة». */
    const val SHARE_CARDS = "share_cards"
    /** The More row. */
    const val WALLET_CARDS = "wallet_cards"
    /** «شارك هذا الذكر» on the adhkar page. */
    const val DHIKR_SHARE = "dhikr_share"
    /** The feedback card in More. */
    const val FEEDBACK = "feedback"
    /** The listening side of the Quran tab; the mushaf stays. */
    const val RECITATIONS = "recitations"
    val NAMES = setOf(UMRAH, RAMADAN, SHARE_CARDS, WALLET_CARDS, DHIKR_SHARE, FEEDBACK, RECITATIONS)

    private val memo = PanelKeyMemo(::parse)

    /** The new switches that are off. */
    fun off(raw: Map<String, JsonElement>): Set<String> = memo.of(raw[KEY])

    fun parse(value: JsonElement?): Set<String> {
        val fields = value as? JsonObject ?: return emptySet()
        return NAMES.filter { PanelRead.flag(fields, it) == false }.toSet()
    }
}

/**
 * D243: a D240 switch or a new one. A D240 switch is also off when the new switch that covers it is off
 * (the Ramadan Home card under "ramadan", the verse share and the More share row under "share_cards").
 */
fun AppConfig.allows(feature: String): Boolean {
    val off = PanelFeatures.off(raw)
    if (feature in off || !isOn(feature)) return false
    return when (feature) {
        AppConfig.RAMADAN_HOME_CARD -> PanelFeatures.RAMADAN !in off
        AppConfig.VERSE_SHARE, AppConfig.MORE_SHARE_CARDS -> PanelFeatures.SHARE_CARDS !in off
        else -> true
    }
}
