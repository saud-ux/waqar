package com.saudux.waqar.ui.qibla

import androidx.compose.animation.core.EaseOut
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.GenericShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * The dial (D47). Its top is where the phone points, marked by a notch. The Kaaba rides the rim at the
 * Qibla's angle from there, the centre says how far to turn, and the letters turn with true north.
 * Without a live [heading] the Kaaba is dimmed, at its [bearing] from a north drawn at the top.
 */
@Composable
internal fun QiblaDial(deviation: Double?, heading: Double?, bearing: Double?, aligned: Boolean, modifier: Modifier = Modifier) =
    // Real directions: never mirrored by the right-to-left layout.
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        BoxWithConstraints(
            modifier.aspectRatio(1f).clearAndSetSemantics {
                contentDescription = tr("بوصلة اتجاه القبلة")
                stateDescription = when {
                    bearing == null -> tr("الاتجاه غير متاح قبل تحديد الموقع")
                    deviation == null -> tr("تم حساب الاتجاه، في انتظار قراءة الشمال الحقيقي")
                    aligned -> tr("الهاتف بمحاذاة القبلة تقريبًا")
                    else -> tr("استدر حتى تصل الكعبة إلى أعلى الحلقة")
                }
            },
            Alignment.Center,
        ) {
            val s = maxWidth
            Box(Modifier.fillMaxSize().padding(s * 0.065f).shadow(10.dp, CircleShape, ambientColor = Horizon.shadow, spotColor = Horizon.shadow)
                .background(Horizon.card, CircleShape))
            Rim(aligned)
            if (heading != null) {
                val turn by animateFloatAsState(unwrapped(-heading), tween(250, easing = EaseOut), label = "north")
                Letters(s, Modifier.graphicsLayer { rotationZ = turn })
            }
            if (bearing != null) {
                val turn by animateFloatAsState(unwrapped(deviation ?: QiblaMath.turn(bearing, 0.0)), spring(0.72f, 195f), label = "kaaba")
                Marker(s, Modifier.graphicsLayer { rotationZ = turn }.alpha(if (deviation == null) 0.45f else 1f))
            }
            CompositionLocalProvider(LocalLayoutDirection provides if (Words.language.isRtl) LayoutDirection.Rtl else LayoutDirection.Ltr) { Centre(s, deviation, bearing, aligned) }
        }
    }

/** The same angle, counted on from the last one, so an animation from 359° to 1° moves two degrees and not a whole turn. */
@Composable
private fun unwrapped(degrees: Double): Float {
    val last = remember { doubleArrayOf(degrees) }
    last[0] += QiblaMath.turn(degrees, last[0])
    return last[0].toFloat()
}

/** Rim, fine degree ticks, the target zone at the top and the notch above it. */
@Composable
private fun Rim(aligned: Boolean) {
    val rim = if (aligned) Horizon.accent else Horizon.track
    val tick = Horizon.muted
    Canvas(Modifier.fillMaxSize()) {
        val s = size.minDimension
        val line = s * 0.045f
        val r = (s - line) / 2 - s * 0.02f
        fun at(radius: Float, degrees: Double): Offset {
            val a = Math.toRadians(degrees)
            return center + Offset(radius * sin(a).toFloat(), -radius * cos(a).toFloat())
        }
        drawCircle(rim, r, style = Stroke(line))
        val top = r - line * 0.5f - s * 0.012f
        for (i in 0 until 60) {
            val major = i % 5 == 0
            drawLine(tick.copy(alpha = if (major) 0.5f else 0.25f), at(top, i * 6.0), at(top - s * (if (major) 0.032f else 0.018f), i * 6.0),
                (if (major) 1.6f else 1f).dp.toPx())
        }
        // Where the Kaaba should land.
        val zone = QiblaMath.TOLERANCE.toFloat() * 2
        drawArc(hex(0x3F8A63), -90 - zone, zone * 2, false, center - Offset(r, r), Size(r * 2, r * 2), style = Stroke(line, cap = StrokeCap.Round))
        drawPath(polygon(listOf(at(r + line * 0.5f + s * 0.02f, -4.0), at(r + line * 0.5f + s * 0.02f, 4.0), at(r - line * 0.2f, 0.0))), hex(0x254D32))
    }
}

private fun polygon(points: List<Offset>) = Path().apply {
    points.forEachIndexed { i, p -> if (i == 0) moveTo(p.x, p.y) else lineTo(p.x, p.y) }
    close()
}

/** North, east, south and west; north in the alert colour. */
@Composable
private fun Letters(s: Dp, modifier: Modifier) = Box(modifier.size(s), Alignment.Center) {
    listOf(tr("ش|جهة"), tr("ق|جهة"), tr("ج|جهة"), tr("غ|جهة")).forEachIndexed { i, letter ->
        Box(Modifier.size(s).graphicsLayer { rotationZ = i * 90f }, Alignment.Center) {
            Text(letter, Modifier.offset(y = s * -0.31f), style = dialText(s * 0.05f).bold(), color = if (i == 0) hex(0xB5451F) else Horizon.muted)
        }
    }
}

/** Text sized by the dial, not by the phone's text size, so it never outgrows it. */
@Composable
private fun dialText(size: Dp) = with(LocalDensity.current) { Type.body.copy(fontSize = size.toSp(), lineHeight = size.toSp() * 1.4f) }

@Composable
private fun dialNumber(size: Dp) = with(LocalDensity.current) { Type.time(40).copy(fontSize = size.toSp(), lineHeight = size.toSp() * 1.1f) }

/**
 * The Kaaba on the rim, with a soft gold beam from the centre towards it (drawn pointing up). The box is
 * larger than the dial, because dimming cuts what is outside it.
 */
@Composable
private fun Marker(s: Dp, modifier: Modifier) = Box(modifier.requiredSize(s * 1.1f), Alignment.Center) {
    Box(Modifier.offset(y = s * -0.29f).size(s * 0.018f, s * 0.17f)
        .background(Brush.verticalGradient(listOf(Horizon.gold, Horizon.gold.copy(alpha = 0f))), CircleShape))
    KaabaCube(Modifier.offset(y = s * -0.435f).size(s * 0.12f, s * 0.15f))
}

private val cube = listOf(-16f to -12f, 0f to -20f, 16f to -12f, 16f to 14f, 0f to 22f, -16f to 14f)

/** The cube's points in a picture of [size], from design units of x −16…16 and y −20…22. */
private fun place(size: Size, points: List<Pair<Float, Float>>): List<Offset> {
    val unit = min(size.width / 34, size.height / 44)
    return points.map { (x, y) -> Offset(size.width / 2 + x * unit, size.height / 2 + (y - 1) * unit) }
}

private val cubeShape = GenericShape { size, _ -> addPath(polygon(place(size, cube))) }

/** An original drawing of the Kaaba as a small cube with its gold band. */
@Composable
private fun KaabaCube(modifier: Modifier) = Canvas(modifier.shadow(3.dp, cubeShape, clip = false)) {
    val gold = hex(0xD8BD84)
    val outline = polygon(place(size, cube))
    drawPath(outline, hex(0x141A19))
    drawPath(outline, gold, style = Stroke(1.2.dp.toPx()))
    val (left, middle, right, foot) = place(size, listOf(-16f to -12f, 0f to -4f, 16f to -12f, 0f to 22f))
    for (end in listOf(left, right, foot)) drawLine(gold.copy(alpha = 0.7f), middle, end, 1.dp.toPx())
    drawPath(polygon(place(size, listOf(-16f to -6f, 0f to 2f, 16f to -6f, 16f to -2f, 0f to 6f, -16f to -2f))), hex(0xC9A45C))
}

/** How far to turn; a check when aligned; the bearing from north without a live heading. */
@Composable
private fun Centre(s: Dp, deviation: Double?, bearing: Double?, aligned: Boolean) =
    Column(Modifier.width(s * 0.5f), horizontalAlignment = Alignment.CenterHorizontally) {
        @Composable fun Number(degrees: Double, size: Dp, color: Color, caption: String) {
            Text("${degrees.roundToInt()}°", style = dialNumber(size), color = color, maxLines = 1)
            Text(caption, style = dialText(s * 0.045f), color = Horizon.muted)
        }
        if (aligned) Icon(Icons.Rounded.Check, null, Modifier.size(s * 0.23f), tint = Horizon.accent)
        else if (deviation != null) Number(abs(deviation), s * 0.19f, Horizon.accent, if (deviation > 0) tr("إلى يمينك") else tr("إلى يسارك"))
        else if (bearing != null) Number(bearing, s * 0.17f, Horizon.muted, tr("من الشمال"))
        else Text("—", style = dialText(s * 0.16f), color = Horizon.muted)
    }
