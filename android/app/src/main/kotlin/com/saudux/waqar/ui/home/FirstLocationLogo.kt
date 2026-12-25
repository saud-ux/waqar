package com.saudux.waqar.ui.home

import android.provider.Settings
import androidx.activity.compose.LocalActivity
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.withFrameMillis
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.FirstLocationMoment
import com.saudux.waqar.ui.hex
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/** D237: Android's «إزالة الرسوم المتحركة»: the end state at once, with no logo moment and no fade. */
@Composable
internal fun rememberReducedMotion(): Boolean {
    val resolver = LocalContext.current.contentResolver
    return remember { Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f }
}

/**
 * D252 (in place of D237's map and radar): the first time the app finds the user's place, Home's photo
 * gives way to an ivory sheet on which the Waqar logo draws itself, the outer arch and then the inner one.
 * If the search is still running the arches breathe. When the place comes, the sand base line fades in,
 * the gold pin drops into the inner arch, «لقيناك» and then the city are named, and the sheet fades away
 * with Home underneath.
 */
@Composable
internal fun FirstLocationLogo(moment: FirstLocationMoment, areaTop: Dp, areaHeight: Dp, onEnd: () -> Unit, modifier: Modifier = Modifier) {
    val now by produceState(System.currentTimeMillis()) { while (true) withFrameMillis { value = System.currentTimeMillis() } }
    LaunchedEffect(moment) {
        val end = FirstLocationScene.endMillis(moment) ?: return@LaunchedEffect
        kotlinx.coroutines.delay((end - System.currentTimeMillis()).coerceAtLeast(0))
        onEnd()
    }
    DarkStatusBarIcons()
    FirstLocationFrameView(FirstLocationScene(moment, now), areaTop, areaHeight, modifier)
}

/** The sheet is ivory in every look, so the phone's clock and battery are dark over it. */
@Composable
private fun DarkStatusBarIcons() {
    val window = LocalActivity.current?.window ?: return
    val view = LocalView.current
    DisposableEffect(window) {
        val bars = WindowCompat.getInsetsController(window, view)
        val before = bars.isAppearanceLightStatusBars
        bars.isAppearanceLightStatusBars = true
        onDispose { bars.isAppearanceLightStatusBars = before }
    }
}

/** One frame of the logo moment; tests draw chosen moments with it. It takes no touches, so the header stays usable. */
@Composable
internal fun FirstLocationFrameView(scene: FirstLocationScene, areaTop: Dp, areaHeight: Dp, modifier: Modifier = Modifier) {
    BoxWithConstraints(modifier.fillMaxSize().clearAndSetSemantics {}.graphicsLayer { alpha = scene.overlayOpacity.toFloat() }) {
        // Ivory behind the logo and the header; under the logo's space it melts into the strip where the prayer card begins.
        val solid = ((areaTop + areaHeight) / maxHeight).coerceIn(0f, 1f)
        Box(Modifier.fillMaxSize().background(Brush.verticalGradient(0f to IVORY, solid to IVORY, 1f to IVORY.copy(alpha = 0f))))
        val side = minOf(maxWidth * 0.57f, (areaHeight - LABEL_SPACE - LABEL_GAP) / LOGO_CROP).coerceAtLeast(0.dp)
        // The space has a fixed height, so the words stop growing.
        val density = LocalDensity.current
        CompositionLocalProvider(LocalDensity provides Density(density.density, density.fontScale.coerceAtMost(1.2f))) {
            Column(Modifier.fillMaxWidth().padding(top = areaTop).height(areaHeight), Arrangement.Center, Alignment.CenterHorizontally) {
                Canvas(Modifier.size(side, side * LOGO_CROP)) { drawLogo(scene) }
                Spacer(Modifier.height(LABEL_GAP))
                Box(Modifier.fillMaxWidth().height(LABEL_SPACE), Alignment.TopCenter) { Label(scene) }
            }
        }
    }
}

/** «نحدد موقعك…», then «لقيناك», then the city: each new line rises into the place of the last. */
@Composable
private fun Label(scene: FirstLocationScene) {
    AnimatedContent(
        scene.labelStep, label = "first-location-label", contentAlignment = Alignment.TopCenter,
        transitionSpec = {
            (fadeIn(tween(450)) + slideInVertically(tween(450)) { it / 2 }) togetherWith (fadeOut(tween(300)) + slideOutVertically(tween(450)) { -it / 2 })
        },
    ) { step ->
        Column(Modifier.padding(horizontal = 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(
                when (step) { 0 -> tr("نحدد موقعك…"); 1 -> tr("لقيناك"); else -> scene.placeName },
                style = TextStyle(fontSize = 15.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center, textDirection = TextDirection.Content),
                color = FOREST, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            if (step == 2) Text(
                tr("حسب موقعك الحين"),
                style = TextStyle(fontSize = 11.sp, fontWeight = FontWeight.Medium, textAlign = TextAlign.Center, textDirection = TextDirection.Content),
                color = SAGE, maxLines = 1,
            )
        }
    }
}

/** One moment of the logo, a pure function of the time. */
internal class FirstLocationScene(moment: FirstLocationMoment, nowMillis: Long) {
    companion object {
        /** The outer arch draws itself from the start for this long. */
        const val OUTER_FOR = 2.4
        /** The inner arch starts here and takes this long, so the logo is whole at [DRAWN]. */
        const val INNER_AT = 0.8
        const val INNER_FOR = 2.2
        /** The place is never shown before the logo is whole. */
        const val DRAWN = 3.0
        /** While it still looks, one breath of the whole logo: 1 → 0.75 → 1. */
        const val BREATH = 3.2
        /** After the place is shown: the base line fades in, the pin drops, the city is named, the sheet fades. */
        const val BASE_FOR = 0.5
        const val DROP_AT = 0.3
        const val DROP_FOR = 0.6
        const val NAME_AT = 1.5
        const val FADE_AT = 2.8
        const val FADE_FOR = 0.6

        /** When Home has the screen back; null while still looking. */
        fun endMillis(moment: FirstLocationMoment): Long? {
            if (moment !is FirstLocationMoment.Found) return null
            val start = max((moment.atMillis - moment.sinceMillis) / 1000.0, DRAWN)
            return moment.sinceMillis + ((start + FADE_AT + FADE_FOR) * 1000).roundToInt()
        }

        /** When the sheet is half gone, so the header may take back the colours it has over the photo. */
        fun halfFadedMillis(moment: FirstLocationMoment): Long? = endMillis(moment)?.let { it - (FADE_FOR * 500).roundToInt() }

        private fun clamp(value: Double) = value.coerceIn(0.0, 1.0)
        private val drawing = CubicBezierEasing(0.42f, 0f, 0.58f, 1f)
        private val drop = CubicBezierEasing(0.3f, 1.7f, 0.5f, 1f)
        private fun CubicBezierEasing.at(value: Double) = transform(clamp(value).toFloat()).toDouble()
        private fun breath(sinceDrawn: Double) = if (sinceDrawn <= 0) 1.0 else 0.875 + 0.125 * cos(2 * PI * sinceDrawn / BREATH)
    }

    /** Seconds since the search began. */
    val elapsed = max(0.0, (nowMillis - moment.sinceMillis) / 1000.0)
    /** When the place begins to show; null while still looking. */
    val foundStart: Double? = (moment as? FirstLocationMoment.Found)?.let { max((it.atMillis - it.sinceMillis) / 1000.0, DRAWN) }
    val placeName = (moment as? FirstLocationMoment.Found)?.name.orEmpty()

    /** Seconds since the place began to show; negative before. */
    val afterFound: Double get() = foundStart?.let { elapsed - it } ?: -1.0
    val found: Boolean get() = afterFound >= 0

    /** How much of each arch is drawn, from its first point. */
    val outerDrawn: Double get() = drawing.at(elapsed / OUTER_FOR)
    val innerDrawn: Double get() = drawing.at((elapsed - INNER_AT) / INNER_FOR)

    /** The whole logo breathes while it still looks, and comes back to full once the place is here. */
    val archOpacity: Double get() {
        val start = foundStart
        if (start == null || elapsed < start) return breath(elapsed - DRAWN)
        val last = breath(start - DRAWN)
        return last + (1 - last) * clamp(afterFound / 0.4)
    }

    val baseOpacity: Double get() = if (found) 0.9 * clamp(afterFound / BASE_FOR) else 0.0

    /** The pin's opacity and how far above its place it still is, in the logo's units; it passes its place a little and comes back. */
    fun pinDrop(): Pair<Double, Double>? {
        val time = afterFound - DROP_AT
        if (time < 0) return null
        return clamp(time / 0.2) to -90 * (1 - drop.at(time / DROP_FOR))
    }

    /** 0 «نحدد موقعك…», 1 «لقيناك», 2 the city. */
    val labelStep: Int get() = when {
        !found -> 0
        afterFound < NAME_AT -> 1
        else -> 2
    }

    /** The whole sheet: 1 until the place has been named long enough, then down to 0. */
    val overlayOpacity: Double get() = if (found) 1 - clamp((afterFound - FADE_AT) / FADE_FOR) else 1.0
}

private val IVORY = hex(0xF8F6EF)
private val FOREST = hex(0x234F40)
private val SAGE = hex(0x748D7B)
private val SAND = hex(0xD7C49E)
private val PIN_GOLD = hex(0xC9A24D)

/** The logo's square is 1024 units; only the rows from [LOGO_TOP] that hold the arches and the base line are laid out. */
private const val LOGO_TOP = 130f
private const val LOGO_CROP = 730f / 1024f
private val LABEL_SPACE = 44.dp
private val LABEL_GAP = 6.dp

private val OUTER_ARCH = Path().apply {
    moveTo(218f, 812f); lineTo(218f, 520f); quadraticTo(218f, 336f, 512f, 165f); quadraticTo(806f, 336f, 806f, 520f); lineTo(806f, 812f)
}
private val INNER_ARCH = Path().apply {
    moveTo(327f, 813f); lineTo(327f, 558f); quadraticTo(327f, 433f, 512f, 328f); quadraticTo(697f, 433f, 697f, 558f); lineTo(697f, 813f)
}
private val BASE_LINE = Path().apply { moveTo(300f, 840f); quadraticTo(512f, 810f, 723f, 840f) }

/** The pin: a head of radius 62 around (512, 552) and a tail down to its tip at (512, 670). */
private val LOGO_PIN = Path().apply {
    moveTo(512f, 670f)
    cubicTo(466f, 610f, 450f, 582f, 450f, 552f)
    arcTo(Rect(450f, 490f, 574f, 614f), 180f, 180f, false)
    cubicTo(574f, 582f, 558f, 610f, 512f, 670f)
    close()
}

private fun DrawScope.drawLogo(scene: FirstLocationScene) {
    val unit = size.width / 1024f
    val arches = scene.archOpacity.toFloat()
    withTransform({
        translate(0f, -LOGO_TOP * unit)
        scale(unit, unit, Offset.Zero)
    }) {
        drawPart(OUTER_ARCH, scene.outerDrawn.toFloat(), FOREST.copy(alpha = arches), 40f)
        drawPart(INNER_ARCH, scene.innerDrawn.toFloat(), SAGE.copy(alpha = arches), 31f)
        val base = scene.baseOpacity.toFloat()
        if (base > 0f) drawPath(BASE_LINE, SAND.copy(alpha = base), style = Stroke(17f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        scene.pinDrop()?.let { (opacity, above) ->
            withTransform({ translate(0f, above.toFloat()) }) {
                drawPath(LOGO_PIN, PIN_GOLD.copy(alpha = opacity.toFloat()))
                drawCircle(IVORY.copy(alpha = opacity.toFloat()), 24f, Offset(512f, 552f))
            }
        }
    }
}

/** The first [part] of a line, from where it starts. */
private fun DrawScope.drawPart(line: Path, part: Float, color: Color, width: Float) {
    if (part <= 0f) return
    val stroke = Stroke(width, cap = StrokeCap.Round, join = StrokeJoin.Round)
    if (part >= 1f) { drawPath(line, color, style = stroke); return }
    val measure = PathMeasure().apply { setPath(line, false) }
    val shown = Path()
    if (measure.getSegment(0f, measure.length * part, shown, true)) drawPath(shown, color, style = stroke)
}

private val GOLD = hex(0xB5873F)
private val BEAM_GOLD = hex(0xD9B56E)

/** The small radar beside the city name while the place is being found (D237), and on «موقعي الحالي». */
@Composable
internal fun RadarGlyph(modifier: Modifier) {
    val forest = hex(0x254D32)
    Canvas(modifier) {
        val k = min(size.width, size.height) / 20f
        val c = Offset(10 * k, 10 * k)
        drawCircle(GOLD, 8.2f * k, c, style = Stroke(1.3f * k))
        drawCircle(GOLD.copy(alpha = 0.5f), 4f * k, c, style = Stroke(0.8f * k))
        withTransform({ translate(c.x, c.y); rotate(40f, Offset.Zero) }) {
            val wedge = Path().apply {
                moveTo(0f, 0f)
                for (step in 0..6) {
                    val radians = (-90.0 + step * 10) * PI / 180
                    lineTo(8.2f * k * cos(radians).toFloat(), 8.2f * k * sin(radians).toFloat())
                }
                close()
            }
            drawPath(wedge, BEAM_GOLD.copy(alpha = 0.65f))
            drawLine(GOLD, Offset.Zero, Offset(0f, -8.2f * k), 1.2f * k)
        }
        drawCircle(forest, 1.6f * k, c)
    }
}
