package com.saudux.waqar.ui.quran

import android.content.Context
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.AppConfig
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.ownHex
import com.saudux.waqar.ui.more.motionAllowed
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull

/**
 * The tajweed button, file 104 option ٣ (owner, 2026-12-23): a small button of coloured dots beside the bookmark
 * in the reader's bar. One tap turns the tajweed colours on, one more turns them off. The page under it follows the
 * look (D256). It is hidden unless the control panel's own key `tajweed_button` is a JSON true.
 *
 * D273 (2026-12-29): the colours are the King Fahd Complex's «QPC Hafs Tajweed», laid letter by letter over the app's own
 * mushaf text by `progressive/phase-08/tools/build_tajweed.py`; no colour is decided here. The 1421H print has one glyph for
 * a whole word, so while the colours are on the page is the Hafs one. The iPhone's `WaqarTajweed.swift` is the same.
 */
internal object Tajweed {
    /** A row of its own in `app_config` (not inside `features`, where missing means on): only `true` shows it. */
    const val PANEL_KEY = "tajweed_button"
    private const val FILE = "Quran/waqar_tajweed.txt"

    fun isOffered(config: AppConfig): Boolean =
        (config.raw[PANEL_KEY] as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull == true

    /** A word's colours: a code for each letter, and for each glyph from left to right. [apart] has the Name of Allah in it. */
    class Word(val letters: String, val glyphs: String, val apart: Boolean)

    /** A line for each coloured ayah, read once; its words are read when their page is drawn. */
    @Volatile private var lines: Map<String, String>? = null

    fun load(context: Context) {
        if (lines == null) lines = context.assets.open(FILE).bufferedReader().useLines { all -> all.associate { it.substringBefore(' ') to it.substringAfter(' ') } }
    }

    /** The coloured words of an ayah, by their place among the reader's parts of it. */
    fun words(key: VerseKey): Map<Int, Word> {
        val line = lines?.get("${key.surah}:${key.ayah}") ?: return emptyMap()
        return line.split(' ').associate {
            val (word, letters, glyphs) = it.split(':')
            word.toInt() to Word(letters, glyphs.removeSuffix("!"), glyphs.endsWith('!'))
        }
    }

    /** The colours of the Complex's tajweed mushaf, as on the review page; lighter ones of the same hues on the two dark pages. */
    fun color(code: Char, ink: ReaderInk): Color = (if (ink == ReaderInk.Paper) onPaper else onDark)[code] ?: ink.ink

    private fun palette(necessary: Long, obligatory: Long, permissible: Long, nasal: Long, echo: Long, silent: Long) = buildMap {
        put('L', ownHex(necessary)); put('W', ownHex(obligatory)); put('J', ownHex(permissible)); put('q', ownHex(echo))
        for (code in "nkdbmS") put(code, ownHex(nasal))
        for (code in "xg") put(code, ownHex(silent))
    }
    private val onPaper = palette(0x8E1616, 0xD7262C, 0xEB7A12, 0x14964A, 0x1B9AD8, 0xA2A6AA)
    private val onDark = palette(0xD9534F, 0xFF7B73, 0xFFAE57, 0x55C985, 0x62C1F0, 0x7D8288)
}

private val dots = listOf(ownHex(0xD7262C), ownHex(0x14964A), ownHex(0x1B9AD8), ownHex(0xEB7A12))
private val green = ownHex(0x2F8F5B)
private val onFill = ownHex(0xE2EEE5)

/** The 38 dp circle of four dots, green-filled while the colours are on. */
@Composable
internal fun TajweedButton(isOn: Boolean, onClick: () -> Unit) {
    val touch = remember { MutableInteractionSource() }
    val pressed by touch.collectIsPressedAsState()
    // The button itself goes in a little under the finger.
    val scale by animateFloatAsState(if (pressed && motionAllowed) 0.9f else 1f, spring(dampingRatio = 0.6f, stiffness = Spring.StiffnessMedium), label = "tajweed press")
    // D256: the pale green fill is for the cream page; on a dark page the «⋯» circle's tone carries the dots.
    val look = LocalLook.current
    val on = if (look.isDark) ReaderInk.of(look).track else onFill
    val fill by animateColorAsState(if (isOn) on else on.copy(alpha = 0f), tween(300), label = "tajweed fill")
    Box(
        Modifier.size(48.dp)
            .toggleable(isOn, touch, ripple(bounded = false, radius = 22.dp), role = Role.Switch) { onClick() }
            .semantics { contentDescription = tr("ألوان التجويد") },
        Alignment.Center,
    ) {
        Box(
            Modifier.size(38.dp).graphicsLayer { scaleX = scale; scaleY = scale }.background(fill, CircleShape)
                .then(if (isOn) Modifier.border(1.6.dp, green, CircleShape) else Modifier),
            Alignment.Center,
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) { Dot(dots[0]); Dot(dots[1]) }
                Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) { Dot(dots[2]); Dot(dots[3]) }
            }
        }
    }
}

@Composable
private fun Dot(color: Color) = Box(Modifier.size(7.dp).background(color, CircleShape))

/** «ألوان التجويد مفعّلة» / «عاد المصحف العادي» for a moment above the capsule: dark ink on the cream page, a raised tone on a dark one (D256). */
@Composable
internal fun TajweedToast(text: String, modifier: Modifier = Modifier) {
    val colours = ReaderInk.current
    Text(
        text,
        modifier.shadow(10.dp, CircleShape, ambientColor = ownHex(0x4B3620).copy(alpha = 0.2f), spotColor = ownHex(0x4B3620).copy(alpha = 0.2f))
            .background(colours.toast, CircleShape).padding(horizontal = 16.dp, vertical = 9.dp)
            .semantics { liveRegion = LiveRegionMode.Polite },
        style = Type.footnote.copy(fontSize = 13.sp, fontWeight = FontWeight.SemiBold),
        color = colours.onToast, maxLines = 1, overflow = TextOverflow.Ellipsis,
    )
}
