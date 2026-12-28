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
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.AppConfig
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.ownHex
import com.saudux.waqar.ui.more.motionAllowed
import com.saudux.waqar.waqar
import kotlinx.coroutines.delay
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull

/**
 * The tajweed button, file 104 option ٣ (owner, 2026-12-23): a small button of coloured dots beside the bookmark
 * in the reader's bar. One tap turns the tajweed colours on, one more turns them off; the first time, a green ring
 * fills round it while the colours are made ready. The page under it follows the look (D256).
 *
 * The colours' source is not chosen yet (it must be checked by a specialist before it ships), so the colours
 * plugged in now, [NoTajweedColours], draw nothing: the mushaf is exactly as it is. The button is hidden unless the
 * control panel's own key `tajweed_button` is a JSON true. The iPhone's `WaqarTajweed.swift` is the same.
 */
internal object Tajweed {
    /** A row of its own in `app_config` (not inside `features`, where missing means on): only `true` shows it. */
    const val PANEL_KEY = "tajweed_button"

    fun isOffered(config: AppConfig): Boolean =
        (config.raw[PANEL_KEY] as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull == true

    /** HOOK: where the colours come from. Put the real source here once it is chosen. */
    @Volatile var colours: TajweedColours = NoTajweedColours
}

/** HOOK: what the colour layer has to give the reader. */
internal interface TajweedColours {
    /** The colours are on the phone: turning them on needs no ring. */
    fun isReady(context: Context): Boolean

    /** Makes the colours ready (the download), saying how far it has come, 0 to 1. False when it failed; they stay off. */
    suspend fun prepare(context: Context, progress: (Float) -> Unit): Boolean
}

/** No colours yet: a short pretend download the first time, so the ring is seen, and then nothing is drawn. */
private object NoTajweedColours : TajweedColours {
    private const val STEPS = 12

    override fun isReady(context: Context) = context.waqar.prefs.tajweedPlaceholderReady.value

    override suspend fun prepare(context: Context, progress: (Float) -> Unit): Boolean {
        for (step in 1..STEPS) {
            delay(110)
            progress(step / STEPS.toFloat())
        }
        context.waqar.prefs.tajweedPlaceholderReady.value = true
        return true
    }
}

/**
 * HOOK: drawn over one screenful of the mushaf while the colours are on. Empty for now, so the page is exactly as
 * it is. The real layer may draw here, or the printer may read [Tajweed.colours] instead; either way the Quran's
 * text itself never changes.
 */
@Suppress("UNUSED_PARAMETER")
@Composable
internal fun TajweedLayer(leaf: Leaf) = Unit

private val dots = listOf(ownHex(0xD7262C), ownHex(0x14964A), ownHex(0x1B9AD8), ownHex(0xEB7A12))
private val green = ownHex(0x2F8F5B)
private val onFill = ownHex(0xE2EEE5)

/** The 38 dp circle of four dots, green-filled while the colours are on, with the ring round it while they are made ready. */
@Composable
internal fun TajweedButton(isOn: Boolean, progress: Float?, onClick: () -> Unit) {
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
            .semantics {
                contentDescription = tr("ألوان التجويد")
                if (progress != null) stateDescription = tr("جارٍ التحميل…")
            },
        Alignment.Center,
    ) {
        Box(
            Modifier.size(38.dp).graphicsLayer { scaleX = scale; scaleY = scale }.background(fill, CircleShape)
                .then(if (isOn) Modifier.border(1.6.dp, green, CircleShape) else Modifier)
                .drawWithContent {
                    drawContent()
                    if (progress != null) {
                        val width = 2.3.dp.toPx()
                        val inset = 1.4.dp.toPx() + width / 2
                        drawArc(green, -90f, 360f * progress, useCenter = false,
                            topLeft = Offset(inset, inset),
                            size = Size(size.width - 2 * inset, size.height - 2 * inset),
                            style = Stroke(width, cap = StrokeCap.Round))
                    }
                },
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
