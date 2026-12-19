package com.saudux.waqar.ui.home

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.shadow.Shadow
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.PrayerMoment
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.hex
import java.time.Duration
import java.time.Instant
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlinx.coroutines.delay

/** `WaqarApprovedHomeColors`: tones used on Home only. */
internal object HomeColors {
    val ivory = hex(0xFFF9EE)
    val ink @Composable @ReadOnlyComposable get() = adaptive(0x25372B, 0xF2EBDF)
    val muted @Composable @ReadOnlyComposable get() = adaptive(0x766E63, 0xC2B8A8)
    val forest @Composable @ReadOnlyComposable get() = adaptive(0x254D32, 0x9FC2A3)
    val forestDeep = hex(0x183F29)
    val gold = hex(0xCEAA62)
    val verseIvory = hex(0xF8F0DF)
    /** D190: cream over the photo by day, evening blue (or olive) with cream text in the dark looks. */
    val heroVeil @Composable @ReadOnlyComposable get() = adaptive(0xF5E5D8, 0x0E1526)
    val heroInk @Composable @ReadOnlyComposable get() = adaptive(0x25372B, 0xF6EEDF)
    val heroForest @Composable @ReadOnlyComposable get() = adaptive(0x254D32, 0xD9E8D0)
    /** The bell sits on its own cream circle in every look. */
    val bellInk = hex(0x254D32)
    val bellCircle = hex(0xFFFAF3)
    val alert = hex(0xB5451F)
    val green = corner(0x3F8A63, 0x1F4A35)
    val amber = corner(0xD6A954, 0xA5742C)
}

/** From the top left to the bottom right, also in the right-to-left layout, as on the iPhone. */
internal fun corner(top: Long, bottom: Long) = Brush.linearGradient(listOf(hex(top), hex(bottom)))

/** The iPhone's fixed-size interface text, with its line height, so the blocks keep their heights. */
internal fun text(size: Double, weight: FontWeight = FontWeight.Medium): TextStyle =
    Type.body.copy(fontSize = size.sp, fontWeight = weight).tight()

internal fun TextStyle.tight() = copy(lineHeight = fontSize * 1.22f, lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.None))

/** The iPhone's accessibility text sizes: six columns become two, and rows become columns. */
internal val hasLargeText: Boolean @Composable @ReadOnlyComposable get() = LocalDensity.current.fontScale > 1.4f

/** SwiftUI's `.shadow(color:radius:y:)`. */
internal fun Modifier.softShadow(shape: Shape, color: Color, radius: Dp, y: Dp) =
    dropShadow(shape, Shadow(radius * 1.7f, color, offset = DpOffset(0.dp, y)))

/** The time now, read again at each whole [step] of milliseconds, and at once when [restart] changes. */
@Composable
internal fun ticking(now: () -> Instant, step: Long, restart: Any?): Instant {
    var at by remember(restart) { mutableStateOf(now()) }
    LaunchedEffect(restart) {
        while (true) {
            delay(step - Math.floorMod(now().toEpochMilli(), step))
            at = now()
        }
    }
    return at
}

/** How the photo is tinted: from the next prayer, never from a guessed time. */
internal enum class SkyPhase(val tint: Color) {
    /** After Isha until Fajr. */
    NIGHT(hex(0x122344).copy(alpha = 0.22f)),
    /** Fajr until an hour before Maghrib. */
    DAY(hex(0xFFF6DB).copy(alpha = 0.10f)),
    SUNSET(Color.Transparent),
    /** Maghrib until Isha, and whenever no times are known. */
    DUSK(hex(0x31432E).copy(alpha = 0.14f));

    companion object {
        fun of(next: PrayerMoment?, now: Instant): SkyPhase = when (next?.prayer) {
            null, Prayer.ISHA -> DUSK
            Prayer.FAJR -> NIGHT
            Prayer.DHUHR, Prayer.ASR -> DAY
            Prayer.MAGHRIB -> if (Duration.between(now, next.time) <= Duration.ofHours(1)) SUNSET else DAY
        }
    }
}

/** One cell of the strip: the five prayers and sunrise. */
internal data class DayTime(val id: String, val name: String, val time: Instant?, val isNext: Boolean)

internal fun dayTimes(day: PrayerDay?, next: Prayer?): List<DayTime> =
    Prayer.entries.map { DayTime(it.id, it.arabicName, day?.time(it), it == next) }.toMutableList()
        .apply { add(1, DayTime("sunrise", "الشروق", day?.sunrise, false)) }

/** «قبل 13 ساعة»، «بعد 34 د»: rounded hours beyond an hour, minutes under it (D131). */
internal fun shortRelative(from: Instant, to: Instant): String {
    val seconds = Duration.between(from, to).toMillis() / 1000.0
    val minutes = (abs(seconds) / 60).roundToInt()
    if (minutes < 1) return "الحين"
    val prefix = if (seconds >= 0) "بعد" else "قبل"
    if (minutes < 60) return "$prefix $minutes د"
    return when (val hours = (minutes / 60.0).roundToInt()) {
        1 -> "$prefix ساعة"
        2 -> "$prefix ساعتين"
        in 3..10 -> "$prefix $hours ساعات"
        else -> "$prefix $hours ساعة"
    }
}

/** A thin bar that fills from the right, the way Arabic reads. */
@Composable
internal fun ThinBar(fraction: Double, track: Color, fill: Brush, modifier: Modifier = Modifier) =
    Box(modifier.height(4.dp).background(track, CircleShape)) {
        Box(Modifier.fillMaxWidth(fraction.coerceIn(0.0, 1.0).toFloat()).height(4.dp).background(fill, CircleShape))
    }

/** The two-line arch of the WAQAR logo. */
@Composable
internal fun LogoArch(color: Color, modifier: Modifier) = Canvas(modifier) {
    val x = size.width / 2
    val top = 2.dp.toPx()
    val bottom = size.height - 1.dp.toPx()
    val half = size.width * 0.42f
    fun arch(half: Float, shoulder: Dp, tip: Dp) = Path().apply {
        moveTo(x - half, bottom)
        lineTo(x - half, top + shoulder.toPx())
        lineTo(x, top + tip.toPx())
        lineTo(x + half, top + shoulder.toPx())
        lineTo(x + half, bottom)
    }
    drawPath(arch(half, 12.dp, 0.dp), color, style = Stroke(2.dp.toPx()))
    drawPath(arch(half * 0.65f, 17.dp, 8.dp), color, style = Stroke(2.dp.toPx()))
}

/** Prayer beads with their tassel, for the adhkar shortcut. */
@Composable
internal fun BeadsGlyph(modifier: Modifier) = Canvas(modifier) {
    val side = min(size.width, size.height)
    val middle = Offset(size.width / 2, size.height / 2 - side * 0.06f)
    val radius = side * 0.34f
    val bead = side * 0.075f
    repeat(10) {
        val angle = it / 10.0 * 2 * PI - PI / 2
        drawCircle(Color.White, bead, middle + Offset((radius * cos(angle)).toFloat(), (radius * sin(angle)).toFloat()))
    }
    drawLine(Color.White.copy(alpha = 0.85f), middle + Offset(0f, radius + bead), middle + Offset(0f, radius + side * 0.26f), side * 0.06f, StrokeCap.Round)
}

/** A cube in a ring, for the qibla shortcut. */
@Composable
internal fun KaabaGlyph(modifier: Modifier) = Canvas(modifier) {
    drawCircle(Color.White.copy(alpha = 0.6f), size.minDimension / 2, style = Stroke(2.5.dp.toPx()))
    val edge = 8.5.dp.toPx()
    val gap = 0.6.dp.toPx()
    fun point(degrees: Int) = Math.toRadians(degrees.toDouble()).let { Offset((edge * cos(it)).toFloat(), (edge * sin(it)).toFloat()) }
    // Three faces meeting at the middle, each moved outwards a little so the edges show.
    for (face in listOf(-90, 30, 150)) {
        val middle = center + point(face) * (gap / edge)
        drawPath(Path().apply {
            moveTo(middle.x, middle.y)
            for (degrees in listOf(face - 60, face, face + 60)) (middle + point(degrees)).let { lineTo(it.x, it.y) }
            close()
        }, Color.White)
    }
}

/** The quiet dunes of the verse card. */
@Composable
internal fun Dunes(modifier: Modifier) = Canvas(modifier) {
    fun dune(start: Float, bendX: Float, bendY: Float, end: Float) = Path().apply {
        moveTo(0f, size.height * start)
        quadraticTo(size.width * bendX, size.height * bendY, size.width, size.height * end)
        lineTo(size.width, size.height)
        lineTo(0f, size.height)
        close()
    }
    drawPath(dune(0.78f, 0.42f, 0.53f, 0.78f), Color.White.copy(alpha = 0.06f))
    drawPath(dune(0.92f, 0.60f, 0.75f, 0.85f), hex(0x092719).copy(alpha = 0.35f))
}
