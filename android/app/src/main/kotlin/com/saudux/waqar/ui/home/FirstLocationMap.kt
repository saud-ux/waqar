package com.saudux.waqar.ui.home

import android.provider.Settings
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
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.withFrameMillis
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.FirstLocationMoment
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.rememberAssetImage
import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin

/** D237: Android's «إزالة الرسوم المتحركة»: the end state at once, with no radar and no fade. */
@Composable
internal fun rememberReducedMotion(): Boolean {
    val resolver = LocalContext.current.contentResolver
    return remember { Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f }
}

/**
 * D237: the first time the app finds the user's place, Home's photo gives way to the Kingdom's terrain
 * (design 86, without seas) while a radar turns over it (design 87 «١»). When the place comes, the beam
 * slows down onto it, the map comes closer, the gold pin drops, and the map fades from its edges toward
 * the pin, the pin last, with Home underneath (design 89 «٤»). The iPhone's `WaqarFirstLocationMap`.
 */
@Composable
internal fun FirstLocationMap(moment: FirstLocationMoment, mapTop: Dp, mapHeight: Dp, onEnd: () -> Unit, modifier: Modifier = Modifier) {
    val now by produceState(System.currentTimeMillis()) { while (true) withFrameMillis { value = System.currentTimeMillis() } }
    LaunchedEffect(moment) {
        val end = FirstLocationScene.endMillis(moment) ?: return@LaunchedEffect
        kotlinx.coroutines.delay((end - System.currentTimeMillis()).coerceAtLeast(0))
        onEnd()
    }
    FirstLocationFrameView(FirstLocationScene(moment, now), mapTop, mapHeight, modifier)
}

/** One frame of the map; tests draw chosen moments with it. */
@Composable
internal fun FirstLocationFrameView(scene: FirstLocationScene, mapTop: Dp, mapHeight: Dp, modifier: Modifier = Modifier) {
    val terrain = rememberAssetImage("Map/waqar_saudi_terrain.webp")
    val measurer = rememberTextMeasurer()
    val page = Horizon.page
    val top = adaptive(0xECE5D6, 0x1E1B17)
    val middle = adaptive(0xF3EDE2, 0x1A1815)
    val rightToLeft = LocalLayoutDirection.current == LayoutDirection.Rtl
    // The map is never mirrored; the words are placed by hand.
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        BoxWithConstraints(modifier.fillMaxSize().clearAndSetSemantics {}) {
            val density = LocalDensity.current
            val frame = FirstLocationFrame(constraints.maxWidth.toFloat(), constraints.maxHeight.toFloat(), with(density) { mapTop.toPx() },
                with(density) { mapHeight.toPx() }, density.density)
            Box(
                Modifier.fillMaxSize()
                    .graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen; alpha = scene.outsideOpacity.toFloat() }
                    .drawWithContent {
                        drawContent()
                        edgeMask(scene, frame)?.let { drawRect(it, blendMode = BlendMode.DstIn) }
                    },
            ) {
                Box(Modifier.fillMaxSize().background(Brush.verticalGradient(0f to top, 0.7f to middle, 1f to page)))
                Canvas(Modifier.fillMaxSize()) { drawScene(scene, frame, terrain, measurer, page) }
                // The status bar and the city in the corner stay readable over the map.
                Box(Modifier.fillMaxWidth().height(mapTop + 10.dp).background(Brush.verticalGradient(0f to page, 0.62f to page, 1f to page.copy(alpha = 0f))))
                Label(scene, page, Modifier.align(if (rightToLeft) Alignment.TopEnd else Alignment.TopStart).padding(top = mapTop + 14.dp, start = 16.dp, end = 16.dp),
                    if (rightToLeft) Alignment.End else Alignment.Start)
            }
        }
    }
}

/** «نحدد موقعك…», then «لقيناك», then the city: each new line rises into the place of the last. */
@Composable
private fun Label(scene: FirstLocationScene, page: Color, modifier: Modifier, side: Alignment.Horizontal) {
    val glow = Shadow(page, Offset.Zero, 8f)
    AnimatedContent(
        scene.labelStep, modifier, label = "first-location-label",
        transitionSpec = {
            (fadeIn(tween(450)) + slideInVertically(tween(450)) { it / 2 }) togetherWith (fadeOut(tween(300)) + slideOutVertically(tween(450)) { -it / 2 })
        },
    ) { step ->
        Column(horizontalAlignment = side) {
            // The map's box is laid out left to right; the words keep their own direction.
            Text(
                when (step) { 0 -> tr("نحدد موقعك…"); 1 -> tr("لقيناك"); else -> scene.placeName },
                style = TextStyle(fontSize = 12.5.sp, fontWeight = FontWeight.Bold, shadow = glow, textDirection = TextDirection.Content), color = Horizon.goldInk,
            )
            if (step == 2) Text(tr("حسب موقعك الحين"), style = TextStyle(fontSize = 10.sp, fontWeight = FontWeight.Medium, shadow = glow, textDirection = TextDirection.Content),
                color = Horizon.muted)
        }
    }
}

/** Design «٤»: solid around the pin, fading outward, the circle closing on the pin. Null: the whole map. */
private fun edgeMask(scene: FirstLocationScene, frame: FirstLocationFrame): Brush? {
    val progress = scene.edgeProgress.toFloat()
    if (progress <= 0f) return null
    val pin = frame.point(scene.pinX, scene.pinY, scene.camera(frame))
    val far = maxOf(hypot(pin.x, pin.y), hypot(frame.width - pin.x, pin.y), hypot(pin.x, frame.height - pin.y), hypot(frame.width - pin.x, frame.height - pin.y))
    val density = frame.px
    val solid = ((far + 30 * density) * (1 - progress) - 40 * density)
    val outer = solid + 90 * density
    if (outer <= 0f) return Brush.radialGradient(listOf(Color.Transparent, Color.Transparent), pin, 1f)
    return if (solid >= 0f) Brush.radialGradient(0f to Color.Black, solid / outer to Color.Black, 1f to Color.Transparent, center = pin, radius = outer)
    else Brush.radialGradient(0f to Color.Black.copy(alpha = (1 + solid / (90 * density)).coerceIn(0f, 1f)), 1f to Color.Transparent, center = pin, radius = outer)
}

/** Where the map's units land: the design's 240 × 210 box, centred at the top of the map's box, moved by the camera. */
internal class FirstLocationFrame(val width: Float, val height: Float, val mapTop: Float, val mapHeight: Float, val px: Float = 1f) {
    val unit = min(width / 240f, mapHeight / 210f)
    val left = (width - 240f * unit) / 2f

    class Camera(val x: Float, val y: Float, val zoom: Float)

    fun shift(x: Double, y: Double, zoom: Double): Offset =
        Offset((width / 2 - (left + x.toFloat() * unit) * zoom.toFloat()), (mapHeight / 2 - y.toFloat() * unit * zoom.toFloat()))

    fun point(x: Double, y: Double, camera: Camera): Offset =
        Offset(camera.x + (left + x.toFloat() * unit) * camera.zoom, mapTop + camera.y + y.toFloat() * unit * camera.zoom)
}

/** One moment of the first-location map, a pure function of the time. The same numbers as the iPhone's. */
internal class FirstLocationScene(moment: FirstLocationMoment, nowMillis: Long) {
    class Place(val name: String, val latitude: Double, val longitude: Double, val dy: Double, val dx: Double)

    companion object {
        fun mapX(longitude: Double) = (longitude - 34.3) * 10.9
        fun mapY(latitude: Double) = (32.4 - latitude) * 12.1
        const val CENTER_X = 120.0
        const val CENTER_Y = 99.0
        const val REACH = 98.0
        /** Degrees a second while it looks; at least this long before it may slow down; then this long to stop. */
        const val SPIN = 560.0 / 2.6
        const val FIRST_LOOK = 2.6
        const val SETTLE = 1.7
        const val CLOSE_ZOOM = 2.5
        /** After the beam stops: it fades, the map comes closer, the pin drops, the edges fade. */
        const val FINISH = 0.5
        const val ZOOM_AT = 0.8
        const val ZOOM_FOR = 1.3
        const val DROP_AT = 2.0
        const val EDGE_AT = 3.3
        const val EDGE_FOR = 1.0

        val places = listOf(
            Place("الرياض", 24.71, 46.68, 9.0, 0.0), Place("مكة", 21.39, 39.86, 9.0, 2.0), Place("المدينة", 24.47, 39.61, 9.0, 0.0),
            Place("جدة", 21.49, 39.19, -4.0, -8.0), Place("الدمام", 26.42, 50.09, -4.0, -9.0), Place("بريدة", 26.33, 43.97, 2.5, -11.0),
            Place("أبها", 18.22, 42.5, 2.5, -10.0), Place("تبوك", 28.38, 36.57, 9.0, 0.0), Place("حائل", 27.52, 41.69, 9.0, 0.0),
            Place("جازان", 16.89, 42.55, 7.0, -7.0), Place("نجران", 17.49, 44.13, 2.5, 11.0), Place("الأحساء", 25.38, 49.59, 9.0, 0.0),
            Place("الزلفي", 26.3, 44.8, -4.5, 4.0),
        )

        /** Far outside the Kingdom's map (a traveller's first launch abroad): the map only fades away. */
        fun isOutside(latitude: Double, longitude: Double) = longitude !in 34.0..56.5 || latitude !in 15.5..32.6

        /** When Home has the screen back; null while still looking. */
        fun endMillis(moment: FirstLocationMoment): Long? {
            if (moment !is FirstLocationMoment.Found) return null
            val start = max((moment.atMillis - moment.sinceMillis) / 1000.0, FIRST_LOOK)
            val seconds = if (isOutside(moment.latitude, moment.longitude)) start + 0.6 else start + SETTLE + EDGE_AT + EDGE_FOR
            return moment.sinceMillis + (seconds * 1000).roundToInt()
        }

        fun angle(x: Double, y: Double): Double {
            val degrees = atan2(y - CENTER_Y, x - CENTER_X) * 180 / PI
            return if (degrees < 0) degrees + 360 else degrees
        }

        private fun clamp(value: Double) = value.coerceIn(0.0, 1.0)
        private fun curve(a: Float, b: Float, c: Float, d: Float) = CubicBezierEasing(a, b, c, d)
        private val cameraCurve = curve(0.6f, 0f, 0.2f, 1f)
        private val cssEase = curve(0.25f, 0.1f, 0.25f, 1f)
        private val drop = curve(0.3f, 1.7f, 0.5f, 1f)
        private val easeOut = curve(0f, 0f, 0.58f, 1f)
        private fun CubicBezierEasing.at(value: Double) = transform(clamp(value).toFloat()).toDouble()
    }

    /** Seconds since the search began. */
    val elapsed = max(0.0, (nowMillis - moment.sinceMillis) / 1000.0)
    /** When the beam begins to slow down; null while still looking. */
    val settleStart: Double? = (moment as? FirstLocationMoment.Found)?.let { max((it.atMillis - it.sinceMillis) / 1000.0, FIRST_LOOK) }
    val pinX = (moment as? FirstLocationMoment.Found)?.let { mapX(it.longitude) } ?: CENTER_X
    val pinY = (moment as? FirstLocationMoment.Found)?.let { mapY(it.latitude) } ?: CENTER_Y
    val placeName = (moment as? FirstLocationMoment.Found)?.name.orEmpty()
    val outside = (moment as? FirstLocationMoment.Found)?.let { isOutside(it.latitude, it.longitude) } ?: false
    private val stopAngle: Double = settleStart?.let { start ->
        var target = angle(pinX, pinY)
        while (target < SPIN * start + 220) target += 360
        target
    } ?: 0.0

    /** Seconds since the beam stopped; negative before. */
    val afterStop: Double get() = settleStart?.let { elapsed - it - SETTLE } ?: -1.0
    val stopped: Boolean get() = settleStart != null && afterStop >= 0 && !outside

    fun beamAngle(time: Double): Double {
        val start = settleStart
        if (start == null || time <= start) return SPIN * time
        val from = SPIN * start
        val part = clamp((time - start) / SETTLE)
        return from + (stopAngle - from) * (1 - (1 - part).pow(3))
    }

    val outsideOpacity: Double get() = if (!outside || settleStart == null) 1.0 else 1 - clamp((elapsed - settleStart) / 0.6)

    /** 0 «نحدد موقعك…», 1 «لقيناك», 2 the city. */
    val labelStep: Int get() = when {
        outside -> 0
        afterStop < FINISH -> 0
        afterStop < DROP_AT -> 1
        else -> 2
    }

    val edgeProgress: Double get() {
        if (outside || settleStart == null) return 0.0
        val part = clamp((afterStop - EDGE_AT) / EDGE_FOR)
        return if (part < 0.5) 2 * part * part else 1 - (-2 * part + 2).pow(2) / 2
    }

    /** The camera now: at rest on the radar's middle, then closing in on the pin. */
    fun camera(frame: FirstLocationFrame): FirstLocationFrame.Camera {
        val rest = frame.shift(CENTER_X, CENTER_Y, 1.0)
        val close = frame.shift(pinX, pinY, CLOSE_ZOOM)
        val part = if (outside) 0f else cameraCurve.at((afterStop - ZOOM_AT) / ZOOM_FOR).toFloat()
        return FirstLocationFrame.Camera(rest.x + (close.x - rest.x) * part, rest.y + (close.y - rest.y) * part, 1 + (CLOSE_ZOOM.toFloat() - 1) * part)
    }

    /** How brightly a city glows after the beam went over it: held 0.42 s, then fading for 0.9 s. */
    fun glow(angle: Double): Double {
        val last = settleStart?.let { min(elapsed, it + SETTLE) } ?: elapsed
        var back = elapsed - last
        while (back <= 1.32) {
            val time = elapsed - back
            if (time < 0) break
            var behind = (beamAngle(time) - angle) % 360
            if (behind < 0) behind += 360
            if (behind < 9) return if (back <= 0.42) 1.0 else max(0.0, 1 - (back - 0.42) / 0.9)
            back += 1.0 / 60
        }
        return 0.0
    }

    fun ringsCollapse() = if (stopped) cameraCurve.at(afterStop / 0.8) else 0.0
    fun beamFade() = if (stopped) cssEase.at((afterStop - FINISH) / 0.5) else 0.0
    fun ripple(delay: Double): Double? {
        val local = afterStop - DROP_AT - delay
        if (!stopped || local < 0 || local >= 2.6) return null
        return easeOut.at((local % 1.3) / 1.3)
    }
    fun pinDrop(): Pair<Double, Double>? {
        val time = afterStop - DROP_AT
        if (!stopped || time < 0) return null
        return clamp(time / 0.2) to -26 * (1 - drop.at(time / 0.6))
    }
}

private val GOLD = hex(0xB5873F)
private val BEAM_GOLD = hex(0xD9B56E)

private fun DrawScope.drawScene(scene: FirstLocationScene, frame: FirstLocationFrame, terrain: ImageBitmap, measurer: TextMeasurer, page: Color) {
    val camera = scene.camera(frame)
    val scale = frame.unit * camera.zoom
    fun at(x: Double, y: Double) = frame.point(x, y, camera)

    val corner = at(-8.0, -8.0)
    drawImage(terrain, IntOffset.Zero, IntSize(terrain.width, terrain.height), IntOffset(corner.x.roundToInt(), corner.y.roundToInt()),
        IntSize((256 * scale).roundToInt(), (226 * scale).roundToInt()))

    val pin = at(scene.pinX, scene.pinY)
    // The radar's rings and cross, which close in on the place once the beam stops.
    val collapse = scene.ringsCollapse().toFloat()
    if (collapse < 1f) {
        val shrink = 1 - 0.96f * collapse
        fun ring(x: Double, y: Double): Offset { val p = at(x, y); return Offset(pin.x + (p.x - pin.x) * shrink, pin.y + (p.y - pin.y) * shrink) }
        val middle = ring(FirstLocationScene.CENTER_X, FirstLocationScene.CENTER_Y)
        val size = scale * shrink
        val fade = 1 - collapse
        for (radius in listOf(24f, 48f, 72f, 96f)) {
            drawCircle(GOLD.copy(alpha = 0.3f * fade), radius * size, middle,
                style = Stroke(0.6f * size, pathEffect = PathEffect.dashPathEffect(floatArrayOf(1.4f * size, 2.4f * size))))
        }
        val reach = FirstLocationScene.REACH
        drawLine(GOLD.copy(alpha = 0.22f * fade), ring(FirstLocationScene.CENTER_X - reach, FirstLocationScene.CENTER_Y), ring(FirstLocationScene.CENTER_X + reach, FirstLocationScene.CENTER_Y), 0.5f * size)
        drawLine(GOLD.copy(alpha = 0.22f * fade), ring(FirstLocationScene.CENTER_X, FirstLocationScene.CENTER_Y - reach), ring(FirstLocationScene.CENTER_X, FirstLocationScene.CENTER_Y + reach), 0.5f * size)
    }

    // The beam and the fading trail behind it.
    val beamFade = scene.beamFade().toFloat()
    if (beamFade < 1f) {
        val shown = 1 - beamFade
        val middle = at(FirstLocationScene.CENTER_X, FirstLocationScene.CENTER_Y)
        val reach = (FirstLocationScene.REACH * scale).toFloat()
        val heading = scene.beamAngle(scene.elapsed)
        fun onEdge(degrees: Double): Offset {
            val radians = degrees * PI / 180
            return Offset(middle.x + reach * cos(radians).toFloat(), middle.y + reach * sin(radians).toFloat())
        }
        for (slice in 0 until 16) {
            val wedge = Path().apply {
                moveTo(middle.x, middle.y)
                for (step in 0..3) onEdge(heading - (slice + 1) * 3 + step).let { lineTo(it.x, it.y) }
                close()
            }
            drawPath(wedge, BEAM_GOLD.copy(alpha = 0.4f * (1 - slice / 16f) * shown))
        }
        drawLine(GOLD.copy(alpha = shown), middle, onEdge(heading), 1.3f * scale)
        drawCircle(GOLD.copy(alpha = shown), 2 * scale, middle)
    }

    // The cities: they glow as the beam passes; once found, all but yours step back.
    val found = scene.beamFade().toFloat()
    val mine = if (scene.stopped) FirstLocationScene.places.indexOfFirst {
        hypot(FirstLocationScene.mapX(it.longitude) - scene.pinX, FirstLocationScene.mapY(it.latitude) - scene.pinY) < 4
    } else -1
    FirstLocationScene.places.forEachIndexed { index, place ->
        val x = FirstLocationScene.mapX(place.longitude)
        val y = FirstLocationScene.mapY(place.latitude)
        val isMine = index == mine
        val shine = if (isMine) 0f else scene.glow(FirstLocationScene.angle(x, y)).toFloat()
        val alpha = if (isMine) 1f else 1 - 0.82f * found
        val dot = at(x, y)
        val radius = (if (isMine) 3.4f else 2.2f + 1.6f * shine) * scale
        drawCircle((if (isMine) hex(0x254D32) else if (shine > 0.5f) hex(0xF3D28C) else hex(0xFFF8EC)).copy(alpha = alpha), radius, dot)
        drawCircle((if (isMine) Color.White else hex(0x3A2D20)).copy(alpha = alpha), radius, dot, style = Stroke((if (isMine) 0.8f else 0.6f) * scale))
        val bold = isMine || shine > 0.5f
        val ink = if (isMine) hex(0x183F29) else if (shine > 0.5f) Color.Black else hex(0x3A2D20)
        val style = TextStyle(color = ink.copy(alpha = alpha), fontSize = (6.6f * scale / (density * fontScale)).sp, fontWeight = if (bold) FontWeight.Bold else FontWeight.Medium,
            shadow = Shadow(page.copy(alpha = 0.95f * alpha), Offset.Zero, 3f * density))
        val words = measurer.measure(tr(place.name), style)
        val anchor = at(x + place.dx, y + place.dy)
        // As in the design's SVG: centred, with the baseline on the point.
        val topLeft = Offset(anchor.x - words.size.width / 2f, anchor.y - words.firstBaseline)
        drawText(words, topLeft = topLeft)
        drawText(words, topLeft = topLeft)
    }

    if (!scene.stopped) return

    // Two rings spread from the pin as it lands.
    for (delay in listOf(0.0, 0.4)) {
        val part = scene.ripple(delay)?.toFloat() ?: continue
        val size = 0.6f + 6.4f * part
        drawCircle(GOLD.copy(alpha = 0.95f * (1 - part)), 4 * size * scale, pin, style = Stroke(0.8f * size * scale))
    }

    // The gold pin drops onto the place.
    scene.pinDrop()?.let { (opacity, fall) ->
        withTransform({
            translate(pin.x, pin.y + fall.toFloat() * scale)
            scale(0.62f * scale, 0.62f * scale, Offset.Zero)
            translate(-12f, -22f)
        }) {
            drawPath(PIN, GOLD.copy(alpha = opacity.toFloat()))
            drawPath(PIN, Color.White.copy(alpha = opacity.toFloat()), style = Stroke(1f))
        }
    }
}

/** The design's pin on a 24-point square, its tip at (12, 22), with the round hole. */
private val PIN = Path().apply {
    val k = 3.866f
    moveTo(5f, 9f)
    cubicTo(5f, 14f, 12f, 22f, 12f, 22f)
    cubicTo(12f, 22f, 19f, 14f, 19f, 9f)
    cubicTo(19f, 9f - k, 12f + k, 2f, 12f, 2f)
    cubicTo(12f - k, 2f, 5f, 9f - k, 5f, 9f)
    close()
    addOval(androidx.compose.ui.geometry.Rect(9.5f, 6.5f, 14.5f, 11.5f))
    fillType = PathFillType.EvenOdd
}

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
