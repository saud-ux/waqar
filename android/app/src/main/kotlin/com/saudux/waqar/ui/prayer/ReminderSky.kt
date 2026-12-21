package com.saudux.waqar.ui.prayer

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Words
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex

/** Pieces every sky strip draws the same way. */
internal object ReminderSky {
    val cream = hex(0xFFF9EC)
    val pin @Composable get() = adaptive(0xFFF9EC, 0xD9B56E)
    private val onPin @Composable get() = adaptive(0x183F29, 0x1A1407)

    /** A place along a strip, as a part of its width from the left, written for Arabic where time runs from the right. */
    fun side(arabic: Float): Float = if (Words.language.isRtl) arabic else 1 - arabic

    /** Towards the middle from the side where time begins. */
    val inward: Int get() = if (Words.language.isRtl) -1 else 1

    private fun mix(a: Long, b: Long, t: Float): Color {
        fun part(shift: Int): Float {
            val from = (a shr shift and 0xFF) / 255f
            return from + ((b shr shift and 0xFF) / 255f - from) * t.coerceIn(0f, 1f)
        }
        return Color(part(16), part(8), part(0))
    }

    /** A four-stop sky between two palettes, top to horizon. */
    fun between(from: List<Long>, to: List<Long>, t: Float): Brush =
        Brush.verticalGradient(*listOf(0f, 0.4f, 0.74f, 1f).mapIndexed { i, at -> at to mix(from[i], to[i], t) }.toTypedArray())

    /**
     * The strip's frame. It lays out left to right and is one sentence for screen readers. It grows with the
     * text, so the time chip never covers the line above it; past 1.6 the names would run into each other.
     */
    @Composable
    fun Strip(spoken: String, content: @Composable BoxWithConstraintsScope.() -> Unit) =
        CompositionLocalProvider(
            LocalLayoutDirection provides LayoutDirection.Ltr,
            LocalDensity provides Density(LocalDensity.current.density, LocalDensity.current.fontScale.coerceAtMost(1.6f)),
        ) {
            BoxWithConstraints(
                Modifier.fillMaxWidth().height(124.dp + 36.dp * (LocalDensity.current.fontScale - 1).coerceAtLeast(0f)).clip(RoundedCornerShape(24.dp)).clearAndSetSemantics { contentDescription = spoken },
                content = content,
            )
        }

    @Composable
    fun Land() {
        val ground = adaptive(0x1F4A30, 0x1E1B17).copy(alpha = 0.92f)
        val deep = adaptive(0x183F29, 0x121110)
        Canvas(Modifier.fillMaxSize()) {
            val (w, h) = size
            fun y(value: Int) = h - (46 - value).dp.toPx()
            drawPath(Path().apply {
                moveTo(0f, y(14))
                cubicTo(w * 0.11f, y(8), w * 0.2f, y(18), w * 0.31f, y(13))
                cubicTo(w * 0.42f, y(8), w * 0.54f, y(6), w * 0.65f, y(12))
                cubicTo(w * 0.76f, y(18), w * 0.88f, y(16), w, y(10))
                lineTo(w, h); lineTo(0f, h); close()
            }, ground)
            drawPath(Path().apply {
                moveTo(0f, y(26))
                cubicTo(w * 0.17f, y(20), w * 0.34f, y(30), w * 0.51f, y(24))
                cubicTo(w * 0.68f, y(18), w * 0.82f, y(20), w, y(26))
                lineTo(w, h); lineTo(0f, h); close()
            }, deep)
        }
    }

    @Composable
    fun EndLabel(name: String, time: String, x: Dp, y: Dp) = Row(Modifier.centerAt(x, y), Arrangement.spacedBy(5.dp)) {
        Text(time, style = Type.caption, color = cream, maxLines = 1)
        Text(name, style = Type.caption, color = cream.copy(alpha = 0.85f), maxLines = 1)
    }

    /** The reminder's time with its bell. */
    @Composable
    fun Chip(time: String, x: Dp, y: Dp) = Row(
        Modifier.centerAt(x, y).shadow(5.dp, CircleShape).background(pin, CircleShape).padding(horizontal = 10.dp, vertical = 3.dp),
        Arrangement.spacedBy(5.dp), Alignment.CenterVertically,
    ) {
        Text(time, style = Type.footnote.bold(), color = onPin, maxLines = 1)
        Icon(Icons.Rounded.NotificationsNone, null, Modifier.size(13.dp), tint = onPin)
    }

    /** The reminder's place on the rail: a stem, a dot and the chip above. */
    @Composable
    fun Pin(x: Dp, railY: Dp, width: Dp, time: String) {
        val color = pin
        Canvas(Modifier.fillMaxSize()) {
            val at = Offset(x.toPx(), railY.toPx())
            drawRect(color, at - Offset(1.dp.toPx(), 28.dp.toPx()), Size(2.dp.toPx(), 22.dp.toPx()))
            drawCircle(cream.copy(alpha = 0.25f), 10.dp.toPx(), at)
            drawCircle(color, 6.dp.toPx(), at)
        }
        // Near either end the chip leans inward so it stays inside the strip.
        val lean = if (x > width * 0.8f) -28.dp else if (x < width * 0.2f) 28.dp else 0.dp
        Chip(time, x + lean, railY - 42.dp)
    }
}

/** Centres the content on a point of the strip, moved inward when a side would cut it off. */
internal fun Modifier.centerAt(x: Dp, y: Dp) = layout { measurable, box ->
    val item = measurable.measure(Constraints())
    val edge = 6.dp.roundToPx()
    layout(box.maxWidth, box.maxHeight) {
        val left = (x.roundToPx() - item.width / 2).coerceAtMost(box.maxWidth - item.width - edge).coerceAtLeast(edge)
        item.place(left, y.roundToPx() - item.height / 2)
    }
}

internal fun DrawScope.stars(alpha: Float, count: Int = 22) {
    if (alpha <= 0) return
    for (i in 0 until count) {
        val x = (i * 37 + 11) % 100 / 100f * size.width
        val y = (i * 53 + 7) % 70 / 100f * (size.height - 40.dp.toPx())
        val radius = (if (i % 7 == 0) 1.5f else 1f).dp.toPx()
        drawCircle(ReminderSky.cream.copy(alpha = (0.35f + i * 29 % 60 / 100f) * alpha.coerceAtMost(1f)), radius, Offset(x + radius, y + radius))
    }
}

internal fun DrawScope.sun(center: Offset, near: Color = hex(0xFFD696), far: Color = hex(0xF2B36E), radius: Float = 60.dp.toPx()) = drawCircle(
    Brush.radialGradient(0.11f to hex(0xFFF0C8), 0.22f to near.copy(alpha = 0.85f), 0.42f to far.copy(alpha = 0.42f), 0.68f to far.copy(alpha = 0f),
        center = center, radius = radius),
    radius, center,
)

/** A crescent: a lit disc with a bite out of it, and a soft glow. */
internal fun DrawScope.moon(center: Offset) {
    val lit = hex(0xF3EAD6)
    val r = 11.dp.toPx()
    drawCircle(Brush.radialGradient(0f to lit.copy(alpha = 0.4f), 1f to lit.copy(alpha = 0f), center = center, radius = r * 2), r * 2, center)
    val disc = Path().apply { addOval(Rect(center, r)) }
    val bite = Path().apply { addOval(Rect(center + Offset(-r * 0.64f, -r * 0.28f), r)) }
    drawPath(Path.combine(PathOperation.Difference, disc, bite), lit)
}

/** Dashed from [from] to [to], lit from [litFrom] to [litTo]. */
internal fun DrawScope.rail(from: Dp, to: Dp, litFrom: Dp, litTo: Dp, y: Dp) {
    fun line(color: Color, a: Dp, b: Dp, width: Dp, cap: StrokeCap = StrokeCap.Round, dash: PathEffect? = null) =
        drawLine(color, Offset(a.toPx(), y.toPx()), Offset(b.toPx(), y.toPx()), width.toPx(), cap, dash)
    line(ReminderSky.cream.copy(alpha = 0.45f), from, to, 2.dp, StrokeCap.Butt, PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 4.dp.toPx())))
    if (litFrom == litTo) return
    line(hex(0xFFF1CF).copy(alpha = 0.25f), litFrom, litTo, 6.dp)
    line(hex(0xFFF1CF), litFrom, litTo, 2.dp)
}

internal fun DrawScope.ring(x: Dp, y: Dp, color: Color = ReminderSky.cream, filled: Boolean = false) {
    val at = Offset(x.toPx(), y.toPx())
    if (filled) drawCircle(color, 5.dp.toPx(), at) else drawCircle(color, 4.dp.toPx(), at, style = Stroke(2.dp.toPx()))
}

/** A small capsule centred on ([x], [y]). */
internal fun DrawScope.bar(x: Dp, y: Dp, width: Dp, height: Dp, color: Color) = drawRoundRect(
    color, Offset((x - width / 2).toPx(), (y - height / 2).toPx()), Size(width.toPx(), height.toPx()), CornerRadius(minOf(width, height).toPx() / 2),
)
