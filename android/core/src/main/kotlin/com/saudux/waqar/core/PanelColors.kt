package com.saudux.waqar.core

import kotlin.math.pow
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * D243 `colors`: the four central tokens of the light and the dark look, as 0xRRGGBB. A token missing here keeps
 * the app's own. The olive look never changes.
 */
data class PanelColors(val light: Map<String, Long> = emptyMap(), val dark: Map<String, Long> = emptyMap()) {
    fun of(dark: Boolean): Map<String, Long> = if (dark) this.dark else light
    val isEmpty: Boolean get() = light.isEmpty() && dark.isEmpty()

    companion object {
        const val KEY = "colors"
        const val ACCENT = "accent"
        const val GOLD = "gold"
        const val PAGE = "page"
        const val INK = "ink"
        val TOKENS = listOf(ACCENT, GOLD, PAGE, INK)
        val NONE = PanelColors()

        /** The app's own page and ink, for the contrast check when the panel gives only one of them. */
        val OWN_LIGHT = mapOf(ACCENT to 0x254D32L, GOLD to 0xB5873FL, PAGE to 0xF5F0E8L, INK to 0x25372BL)
        val OWN_DARK = mapOf(ACCENT to 0xD9B56EL, GOLD to 0xD9B56EL, PAGE to 0x121110L, INK to 0xEEE8DFL)

        const val MIN_CONTRAST = 4.5
        private val hex = Regex("#([0-9A-Fa-f]{6})")

        /** Each look alone: when its ink on its page is under 4.5:1, that look keeps all the app's own colours. */
        fun parse(value: JsonElement?): PanelColors {
            val f = value as? JsonObject ?: return NONE
            return PanelColors(look(f["light"], OWN_LIGHT), look(f["dark"], OWN_DARK))
        }

        private fun look(value: JsonElement?, own: Map<String, Long>): Map<String, Long> {
            val f = value as? JsonObject ?: return emptyMap()
            val colors = TOKENS.mapNotNull { name ->
                (f[name] as? JsonPrimitive)?.takeIf { it.isString }?.content?.let(hex::matchEntire)?.let { name to it.groupValues[1].toLong(16) }
            }.toMap()
            val page = colors[PAGE] ?: own.getValue(PAGE)
            val ink = colors[INK] ?: own.getValue(INK)
            return if (contrast(ink, page) < MIN_CONTRAST) emptyMap() else colors
        }

        /** WCAG's contrast ratio of two 0xRRGGBB colours. */
        fun contrast(a: Long, b: Long): Double {
            val (x, y) = luminance(a) to luminance(b)
            return (maxOf(x, y) + 0.05) / (minOf(x, y) + 0.05)
        }

        private fun luminance(rgb: Long): Double {
            fun channel(shift: Int): Double {
                val c = ((rgb shr shift) and 0xFF) / 255.0
                return if (c <= 0.03928) c / 12.92 else ((c + 0.055) / 1.055).pow(2.4)
            }
            return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
        }
    }
}
