package com.saudux.waqar.ui.more

import android.view.HapticFeedbackConstants
import android.view.View
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.absoluteOffset
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.path
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.WidgetLook
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.home.ticking
import com.saudux.waqar.waqar
import com.saudux.waqar.widget.Align
import com.saudux.waqar.widget.LiveTime
import com.saudux.waqar.widget.WidgetExtras
import com.saudux.waqar.widget.WidgetKind
import com.saudux.waqar.widget.WidgetPicture
import com.saudux.waqar.widget.drawWidget
import java.time.Duration
import java.time.Instant
import kotlin.math.abs
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

// D260: what «الويدجت» and its editor share. The tokens are the design's, light and dark (olive through `adaptive`).

internal object WidgetEditorColors {
    val tabs @Composable @ReadOnlyComposable get() = adaptive(0xE9E2D4, 0x2A2620)
    val segment @Composable @ReadOnlyComposable get() = adaptive(0xEFE9DD, 0x2A2620)
    val track @Composable @ReadOnlyComposable get() = adaptive(0xEAE3D5, 0x2F2A23)
    val undo @Composable @ReadOnlyComposable get() = adaptive(0xE6DECF, 0x2F2A23)
    val tile @Composable @ReadOnlyComposable get() = adaptive(0xF1ECE2, 0x2A2620)
    val restore @Composable @ReadOnlyComposable get() = adaptive(0xEEF1EC, 0x2A2620)
    val switchOff @Composable @ReadOnlyComposable get() = adaptive(0xD2CBBE, 0x494237)
}

/** The soft dusk behind a widget's picture; the person's own wallpaper cannot be read. */
internal val WidgetBackdrop = Brush.verticalGradient(
    0f to hex(0x22406F), 0.38f to hex(0x355B8C), 0.62f to hex(0x6C86AE), 0.82f to hex(0xC79BAE), 1f to hex(0xE2B5B9),
)

/** The iPhone's size of a widget kind, in points: the sheet its picture is drawn on. */
internal val WidgetKind.sheet: Pair<Float, Float> get() = base

/**
 * The widget's real picture (the very code the Home Screen draws), [scale] times its sheet, drawn away from the
 * main thread. [look] null draws the kind as it is today. It keeps the last picture while the next is drawn.
 */
@Composable
internal fun rememberWidgetPicture(kind: WidgetKind, look: WidgetLook?, scale: Float, now: Instant): WidgetPicture? {
    val context = LocalContext.current
    val app = context.waqar
    val stored = app.prefs.widgetSnapshot.value
    val snapshot = remember(stored) { WidgetSnapshot.parse(stored) }
    val theme = LocalLook.current
    val density = LocalDensity.current.density
    val extras = remember(kind, now) { WidgetExtras.read(context, kind) }
    val picture by produceState<WidgetPicture?>(null, kind, look, snapshot, now, theme, scale, density, extras) {
        val sheet = kind.sheet
        value = withContext(Dispatchers.Default) {
            runCatching {
                drawWidget(context, kind, snapshot, now, DpSize(sheet.first.dp, sheet.second.dp), theme.isDark, density * scale,
                    extras = extras, olive = theme == Look.OLIVE, look = look)
            }.getOrNull()
        } ?: value
    }
    return picture
}

/** The minute now, for pictures that change with the prayers. */
@Composable
internal fun rememberMinute(): Instant = ticking({ Instant.now() }, 60_000, Unit)

/** The second now, for the running digits over a picture. */
@Composable
internal fun rememberSecond(): Instant {
    val now by produceState(Instant.now()) {
        while (true) {
            delay(1_000 - System.currentTimeMillis() % 1_000)
            value = Instant.now()
        }
    }
    return now
}

/**
 * [picture] at [scale], with the digits Android runs on the Home Screen drawn over it at the same places.
 * [grey] is a part turned off in «المحتوى». [content] sits on top, in the picture's own coordinates.
 */
@Composable
internal fun WidgetImage(
    picture: WidgetPicture?, sheet: Pair<Float, Float>, scale: Float, modifier: Modifier = Modifier, now: Instant? = null, grey: Boolean = false,
    content: @Composable BoxScope.() -> Unit = {},
) {
    Box(modifier.size((sheet.first * scale).dp, (sheet.second * scale).dp)) {
        if (picture != null) {
            val filter = if (grey) ColorFilter.colorMatrix(ColorMatrix().apply { setToSaturation(0f) }) else null
            Image(picture.bitmap.asImageBitmap(), null, Modifier.fillMaxSize(), contentScale = ContentScale.FillBounds, colorFilter = filter)
            if (now != null) for (time in picture.times) LiveDigits(time, scale, now)
        }
        content()
    }
}

@Composable
private fun BoxScope.LiveDigits(time: LiveTime, scale: Float, now: Instant) {
    val seconds = (if (time.countsDown) Duration.between(now, time.at) else Duration.between(time.at, now)).seconds
    val fontScale = LocalDensity.current.fontScale
    Text(
        Arabic.countdownClock(seconds.coerceAtLeast(0)),
        Modifier.align(AbsoluteAlignment.TopLeft).absoluteOffset((time.box.left * scale).dp, (time.box.top * scale).dp)
            .size((time.box.width() * scale).dp, (time.box.height() * scale).dp).wrapContentHeight(Alignment.CenterVertically),
        style = TextStyle(
            fontWeight = FontWeight.Bold, fontSize = (time.size * scale / fontScale).sp, color = Color(time.color), textDirection = TextDirection.Ltr,
            textAlign = when (time.align) { Align.LEFT -> TextAlign.Left; Align.CENTER -> TextAlign.Center; Align.RIGHT -> TextAlign.Right },
        ),
        maxLines = 1, softWrap = false,
    )
}

/** «جديد» beside a new row's name. */
@Composable
internal fun NewBadge(text: String) = Text(
    text, Modifier.background(hex(0xD94B3D), RoundedCornerShape(9.dp)).padding(horizontal = 7.dp, vertical = 1.dp),
    style = Type.caption2.bold().copy(fontSize = 10.5.sp), color = Color.White, maxLines = 1,
)

/** The «widgets» symbol: two small squares, the far one fainter, over a wide bar. */
internal val WidgetsGlyph: ImageVector by lazy {
    fun ImageVector.Builder.box(left: Float, top: Float, right: Float, bottom: Float, alpha: Float) = path(fill = SolidColor(Color.White), fillAlpha = alpha) {
        val r = 2f
        moveTo(left + r, top); lineTo(right - r, top); quadTo(right, top, right, top + r)
        lineTo(right, bottom - r); quadTo(right, bottom, right - r, bottom)
        lineTo(left + r, bottom); quadTo(left, bottom, left, bottom - r)
        lineTo(left, top + r); quadTo(left, top, left + r, top); close()
    }
    ImageVector.Builder("widgets", 24.dp, 24.dp, 24f, 24f).apply {
        box(3f, 3f, 11f, 11f, 1f)
        box(13f, 3f, 21f, 11f, 0.6f)
        box(3f, 13f, 21f, 21f, 1f)
    }.build()
}

/** The short message at the bottom of the editor, gone after 1.7 seconds. */
@Stable
internal class EditorToast {
    var text by mutableStateOf<String?>(null)
    var serial by mutableIntStateOf(0)
    fun show(words: String) { text = words; serial++ }
}

@Composable
internal fun BoxScope.EditorToastHost(toast: EditorToast) {
    // The words stay while they fade out.
    val last = remember { arrayOf("") }
    val words = toast.text
    if (words != null) last[0] = words
    LaunchedEffect(toast.serial) {
        if (toast.text != null) { delay(1_700); toast.text = null }
    }
    AnimatedVisibility(
        words != null, Modifier.align(Alignment.BottomCenter).padding(bottom = 30.dp),
        enter = if (motionAllowed) fadeIn(tween(250)) + slideInVertically(tween(250)) { it / 2 } else EnterTransition.None,
        exit = if (motionAllowed) fadeOut(tween(250)) else ExitTransition.None,
    ) {
        Text(words ?: last[0], Modifier.background(Horizon.accent, RoundedCornerShape(14.dp)).padding(horizontal = 15.dp, vertical = 8.dp),
            style = Type.footnote, color = Horizon.onAccent, maxLines = 1)
    }
}

/** A light tick at a slider's default, ends and on each new choice while scrubbing. */
internal fun View.tick() { performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK) }

/**
 * A sideways drag that leaves up and down to the page (the direction is fixed once, at its start). [onMove] gets
 * the finger's x and how far it went; a plain tap goes to [onTap].
 */
internal fun Modifier.sideways(
    key: Any?, onMove: (x: Float, dx: Float) -> Unit, onEnd: () -> Unit = {}, onTap: ((x: Float) -> Unit)? = null,
): Modifier = pointerInput(key) {
    awaitEachGesture {
        val down = awaitFirstDown(requireUnconsumed = false)
        var moved = Offset.Zero
        var mine = false
        var lifted = false
        do {
            val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
            if (!mine && change.isConsumed) break
            moved += change.positionChange()
            if (!mine && maxOf(abs(moved.x), abs(moved.y)) >= viewConfiguration.touchSlop) {
                if (abs(moved.y) > abs(moved.x)) break
                mine = true
            }
            if (mine) { onMove(change.position.x, moved.x); change.consume() }
            if (!change.pressed) lifted = true
        } while (change.pressed)
        if (mine) onEnd() else if (lifted) onTap?.invoke(down.position.x)
    }
}

/** A control that phase 1 does not let change yet («قريبًا»). */
internal fun Modifier.dimmed(enabled: Boolean) = if (enabled) this else alpha(0.45f)
