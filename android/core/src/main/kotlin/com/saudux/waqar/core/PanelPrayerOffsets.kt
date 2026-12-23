package com.saudux.waqar.core

import java.time.Instant
import kotlin.math.floor
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull

/**
 * D243 `prayer_offsets`: whole minutes, −3…3, the panel adds to each time after the calculation and its rounding
 * (Umm al-Qura's Ramadan Isha +30 stays). Shown times, notices, widgets and the lock screen all read the same day.
 */
data class PanelPrayerOffsets(val prayers: Map<Prayer, Int> = emptyMap(), val sunrise: Int = 0) {
    val isEmpty: Boolean get() = sunrise == 0 && prayers.values.all { it == 0 }

    fun prayer(prayer: Prayer, time: Instant): Instant = time.plusSeconds((prayers[prayer] ?: 0) * 60L)
    fun sunrise(time: Instant): Instant = time.plusSeconds(sunrise * 60L)

    companion object {
        const val KEY = "prayer_offsets"
        const val LIMIT = 3
        val NONE = PanelPrayerOffsets()

        /** A value that is not a whole number in −3…3 is 0; anything but an object is no change at all. */
        fun parse(value: JsonElement?): PanelPrayerOffsets {
            val f = value as? JsonObject ?: return NONE
            fun minutes(name: String): Int =
                (f[name] as? JsonPrimitive)?.takeIf { !it.isString }?.doubleOrNull?.takeIf { it == floor(it) && it in -LIMIT.toDouble()..LIMIT.toDouble() }?.toInt() ?: 0
            return PanelPrayerOffsets(Prayer.entries.associateWith { minutes(it.id) }.filterValues { it != 0 }, minutes("sunrise"))
        }
    }
}
