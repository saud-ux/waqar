package com.saudux.waqar.ui.quran

import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.graphics.Color
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.hex

/**
 * D256: the colours of the mushaf being read, which follows the app's look (it replaces D31's cream paper for the
 * reader only). [Paper] is the cream page exactly as it was; the small pages drawn as books on the shelf, on Home and
 * in the khatma keep it in every look. These are the reader's own values: the panel's colours (D243) never change them.
 */
data class ReaderInk(
    /** The page itself. */
    val page: Color,
    /** The verses and the basmala. */
    val ink: Color,
    /** The ayah marks; also a meaning's title and the circle of the tool just used. */
    val mark: Color,
    val plaque: Color,
    /** A surah's name on its plaque and the thin line inside it. */
    val plaqueInk: Color,
    /** The plaque's border and ornaments, the arrows, the page number's border and the slider. Never carries text. */
    val gold: Color,
    /** The bar's icons, the bookmark and the surah's name above the page. */
    val accent: Color,
    val title: Color,
    val muted: Color,
    /** The number under the page. */
    val pillInk: Color,
    /** The capsule, its menu, the verse's circles, the slider, the meaning and the page number's fill. */
    val card: Color,
    /** The «⋯» circle and the slider's empty track. */
    val track: Color,
    val edge: Color,
    /** Over the chosen verse. */
    val highlight: Color,
    /** Text on a gold fill. */
    val onGold: Color,
    val toast: Color,
    val onToast: Color,
) {
    companion object {
        val Paper = ReaderInk(
            page = hex(0xFBF6E9), ink = hex(0x1C2924), mark = hex(0x9A6F26), plaque = hex(0xF3EAD0), plaqueInk = hex(0x254D32),
            gold = hex(0xB5873F), accent = hex(0x254D32), title = hex(0x25372B), muted = hex(0x6B6459), pillInk = hex(0x4E4637),
            card = hex(0xFFFAF3), track = hex(0xEFE6D3), edge = hex(0xE3D2A6), highlight = hex(0xC4923A).copy(alpha = 0.27f),
            onGold = Color.White, toast = hex(0x1C2924), onToast = hex(0xFAF6EC),
        )
        val Charcoal = ReaderInk(
            page = hex(0x121110), ink = hex(0xEEE8DF), mark = hex(0xD9B56E), plaque = hex(0x24211D), plaqueInk = hex(0xE3C995),
            gold = hex(0xD9B56E), accent = hex(0xD9B56E), title = hex(0xEEE8DF), muted = hex(0xABA294), pillInk = hex(0xEEE8DF),
            card = hex(0x1C1A17), track = hex(0x2B2722), edge = hex(0x494237), highlight = hex(0xD9B56E).copy(alpha = 0.2f),
            onGold = hex(0x1A1407), toast = hex(0x2B2722), onToast = hex(0xEEE8DF),
        )
        val Olive = ReaderInk(
            page = hex(0x1C2620), ink = hex(0xF1EBDD), mark = hex(0xD9B56E), plaque = hex(0x29332B), plaqueInk = hex(0xE3C995),
            gold = hex(0xD9B56E), accent = hex(0xD9B56E), title = hex(0xF1EBDD), muted = hex(0xB3AE9C), pillInk = hex(0xF1EBDD),
            card = hex(0x252F28), track = hex(0x2E382F), edge = hex(0x3F4A3A), highlight = hex(0xD9B56E).copy(alpha = 0.2f),
            onGold = hex(0x1C2620), toast = hex(0x2E382F), onToast = hex(0xF1EBDD),
        )

        fun of(look: Look): ReaderInk = when (look) {
            Look.LIGHT -> Paper
            Look.CHARCOAL -> Charcoal
            Look.OLIVE -> Olive
        }

        /** The colours of the look on screen. */
        val current @Composable @ReadOnlyComposable get() = of(LocalLook.current)
    }
}
