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
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.shadow.Shadow
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.PanelColors
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.PrayerMoment
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.panelToken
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
    // D243: by day these are the central ink and accent, so the panel's colours reach them.
    val ink @Composable @ReadOnlyComposable get() = panelToken(PanelColors.INK, 0x25372B, 0xF2EBDF, lightOnly = true)
    val muted @Composable @ReadOnlyComposable get() = adaptive(0x766E63, 0xC2B8A8)
    val forest @Composable @ReadOnlyComposable get() = panelToken(PanelColors.ACCENT, 0x254D32, 0x9FC2A3, lightOnly = true)
    val forestDeep = hex(0x183F29)
    /** The top of «آية اليوم»: green in the dark looks too, so its cream words stay readable (D266). */
    val verseTop @Composable @ReadOnlyComposable get() = if (LocalLook.current.isDark) hex(0x2B5A3C) else forest
    val gold = hex(0xCEAA62)
    val verseIvory = hex(0xF8F0DF)
    /** D190: cream over the photo by day, evening blue (or olive) with cream text in the dark looks. */
    val heroVeil @Composable @ReadOnlyComposable get() = adaptive(0xF5E5D8, 0x0E1526)
    val heroInk @Composable @ReadOnlyComposable get() = adaptive(0x25372B, 0xF6EEDF)
    val heroForest @Composable @ReadOnlyComposable get() = adaptive(0x254D32, 0xD9E8D0)
    /** D219: the bell sits on clear glass, so the sky shows through it. */
    val bellGlass @Composable @ReadOnlyComposable get() = Color.White.copy(alpha = if (LocalLook.current == Look.LIGHT) 0.2f else 0.1f)
    val bellEdge @Composable @ReadOnlyComposable get() = Color.White.copy(alpha = if (LocalLook.current == Look.LIGHT) 0.42f else 0.2f)
    val bellGold @Composable @ReadOnlyComposable get() = adaptive(0xB5873F, 0xE6C684)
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
    Prayer.entries.map { DayTime(it.id, it.title, day?.time(it), it == next) }.toMutableList()
        .apply { if (PanelSettings.shows(PanelLook.Part.HOME_SUNRISE)) add(1, DayTime("sunrise", tr("الشروق"), day?.sunrise, false)) }

/** «قبل 13 ساعة»، «بعد 34 د»: rounded hours beyond an hour, minutes under it (D131). */
internal fun shortRelative(from: Instant, to: Instant): String {
    val seconds = Duration.between(from, to).toMillis() / 1000.0
    val minutes = (abs(seconds) / 60).roundToInt()
    if (minutes < 1) return tr("الآن|نسبي")
    fun at(span: String) = if (seconds >= 0) tr("بعد {}", span) else tr("قبل {}", span)
    if (minutes < 60) return at(tr("{} د", minutes))
    return at(Arabic.count((minutes / 60.0).roundToInt(), "ساعة", "ساعتين", "ساعات", one = "ساعة"))
}

/** A thin bar that fills from the right, the way Arabic reads. */
@Composable
internal fun ThinBar(fraction: Double, track: Color, fill: Brush, modifier: Modifier = Modifier) =
    Box(modifier.height(4.dp).background(track, CircleShape)) {
        Box(Modifier.fillMaxWidth(fraction.coerceIn(0.0, 1.0).toFloat()).height(4.dp).background(fill, CircleShape))
    }

/** The bell of the notifications button, on a 24-point square (D219). */
@Composable
internal fun BellGlyph(modifier: Modifier) {
    val ink = HomeColors.heroForest
    val gold = HomeColors.bellGold
    Canvas(modifier) {
        val unit = size.minDimension / 24
        val bell = Path().apply {
            moveTo(12f, 3.1f)
            cubicTo(8.5f, 3.1f, 6.1f, 5.7f, 6.1f, 9.2f)
            cubicTo(6.1f, 12.7f, 5.2f, 14.2f, 4.2f, 15.4f)
            cubicTo(3.6f, 16.1f, 4.1f, 17.1f, 5f, 17.1f)
            lineTo(19f, 17.1f)
            cubicTo(19.9f, 17.1f, 20.4f, 16.1f, 19.8f, 15.4f)
            cubicTo(18.8f, 14.2f, 17.9f, 12.7f, 17.9f, 9.2f)
            cubicTo(17.9f, 5.7f, 15.5f, 3.1f, 12f, 3.1f)
            close()
        }
        val clapper = Path().apply { moveTo(14.3f, 19.7f); cubicTo(13.6f, 21.84f, 10.4f, 21.84f, 9.7f, 19.7f); close() }
        scale(unit, unit, Offset.Zero) {
            drawPath(bell, ink, style = Stroke(1.8f, join = StrokeJoin.Round))
            drawPath(clapper, gold)
        }
    }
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
