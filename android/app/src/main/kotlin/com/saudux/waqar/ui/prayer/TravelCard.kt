package com.saudux.waqar.ui.prayer

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.EaseInOut
import androidx.compose.animation.core.Easing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex

/**
 * The card that is a sky (D222). Off, the plane waits on its runway in the sand; on, it takes off and stays up
 * among the clouds. Off again, it flies out of the card and comes in to land behind the words.
 */
@Composable
internal fun TravelCard(on: Boolean, night: Boolean, title: String, detail: (Boolean) -> String, onClick: () -> Unit) {
    // [flying] is the state the plane is moving to; the page opens with it already there.
    var flying by remember { mutableStateOf(on) }
    val flight = remember { Animatable(1f) }
    LaunchedEffect(on) {
        if (flying == on) return@LaunchedEffect
        flight.snapTo(0f)
        flying = on
        flight.animateTo(1f, tween(if (on) TAKE_OFF else LANDING, easing = LinearEasing))
    }
    val up = if (on) 1f else 0f
    val sky by animateFloatAsState(up, tween(600), label = "sky")
    val sun by animateFloatAsState(up, tween(1000, easing = CubicBezierEasing(0.25f, 1.2f, 0.4f, 1f)), label = "sun")
    val clouds by animateFloatAsState(up, tween(1200, easing = CubicBezierEasing(0.2f, 0.7f, 0.2f, 1f)), label = "clouds")
    val runway by animateFloatAsState(1 - up, tween(600, easing = CubicBezierEasing(0.5f, 0f, 0.3f, 1f)), label = "runway")
    val wheels by animateFloatAsState(1 - up, tween(400, if (on) 550 else 950), label = "wheels")
    val drift by animateFloatAsState(up, tween(if (on) 600 else 100, if (on) 1200 else 0), label = "drift")
    val bob by rememberInfiniteTransition(label = "bob").animateFloat(0f, 1f, infiniteRepeatable(tween(1700, easing = EaseInOut), RepeatMode.Reverse), label = "bob")
    val words by animateColorAsState(if (on) hex(0x12384F) else LocationSky.ink(night), tween(400), label = "words")
    val small by animateColorAsState(if (on) hex(0x12384F) else LocationSky.muted(night), tween(400), label = "small")
    // The card itself gives a little under the finger, so no grey spreads over the sky.
    val touches = remember { MutableInteractionSource() }
    val held by touches.collectIsPressedAsState()
    val pressed by animateFloatAsState(if (held) 0.985f else 1f, tween(180), label = "pressed")
    val mirrored = LocalLayoutDirection.current == LayoutDirection.Ltr
    Column(
        Modifier.fillMaxWidth().graphicsLayer { scaleX = pressed; scaleY = pressed }.clip(RoundedCornerShape(20.dp)).drawBehind {
            // The scene is drawn with the words on its right; in English they are on the left.
            scale(if (mirrored) -1f else 1f, 1f) {
                drawRect(Brush.verticalGradient(if (night) listOf(hex(0x4A4F46), hex(0x3A3F37)) else listOf(hex(0xEFE0C2), hex(0xE6D2AA))))
                drawRect(Brush.horizontalGradient(0f to hex(0x63B0DA), 0.55f to hex(0xB5DDEB), 1f to hex(0xE6F4F4)), alpha = sky)
                val unit = 1.dp.toPx()
                val width = size.width / unit
                // Everything stands on the bottom edge, so the scene stays whole when large words make the card taller.
                withTransform({ translate(0f, size.height - SCENE * unit); scale(unit, unit, Offset.Zero) }) {
                    sun(sun)
                    cloud(104f, 62f, 40f, 0.95f, clouds)
                    cloud(44f, 74f, 30f, 0.7f, clouds)
                    cloud(width - 66, 78f, 34f, 0.8f, clouds)
                    runway(runway, width)
                    plane(pose(flying, flight.value), bob * drift, wheels)
                }
            }
        }.selectable(on, touches, indication = null, role = Role.RadioButton, onClick = onClick).heightIn(min = SCENE.dp)
            // The plane's own side stays free of words.
            .padding(start = 14.dp, end = 118.dp, top = 14.dp, bottom = 14.dp),
        Arrangement.spacedBy(1.dp, Alignment.CenterVertically),
    ) {
        Text(title, style = Type.subheadline.bold(), color = words)
        AnimatedContent(on, transitionSpec = {
            val way = if (targetState) 1 else -1
            (fadeIn(tween(280)) + slideInVertically { way * it / 3 }) togetherWith (fadeOut(tween(280)) + slideOutVertically { -way * it / 3 })
        }, label = "detail") { Text(detail(it), style = Type.footnote, color = small) }
    }
}

private const val TAKE_OFF = 1_250
private const val LANDING = 1_600
private const val SCENE = 96f

/** Where the plane is, from its place on the runway. */
private class Pose(val x: Float, val y: Float, val turn: Float)

/** [easing] leads from this stop to the next; null stays here until then. */
private class Stop(val at: Float, val pose: Pose, val easing: Easing? = LinearEasing)

private val airborne = Pose(-54f, -23f, 0f)
private val grounded = Pose(0f, 0f, 0f)
private val lift = CubicBezierEasing(0.45f, 0.05f, 0.3f, 1f)
private val takeOff = listOf(
    Stop(0f, grounded, lift), Stop(0.34f, Pose(-17f, 0f, 0f), lift), Stop(0.5f, Pose(-30f, -6f, 13f), lift),
    Stop(0.76f, Pose(-50f, -29f, 9f), lift), Stop(1f, airborne),
)
private val landing = listOf(
    Stop(0f, airborne, CubicBezierEasing(0.42f, 0f, 1f, 1f)), Stop(0.26f, Pose(-160f, -34f, 7f), null),
    Stop(0.27f, Pose(300f, -52f, -8f), CubicBezierEasing(0.3f, 0.3f, 0.5f, 1f)),
    Stop(0.78f, Pose(22f, -2f, 5f)), Stop(0.86f, Pose(12f, 0f, 0f)), Stop(1f, grounded),
)

private fun pose(on: Boolean, progress: Float): Pose {
    val stops = if (on) takeOff else landing
    val next = stops.indexOfFirst { it.at > progress }
    if (next < 0) return stops.last().pose
    val from = stops[next - 1]
    val to = stops[next]
    val part = from.easing?.transform((progress - from.at) / (to.at - from.at)) ?: 0f
    fun between(a: Float, b: Float) = a + (b - a) * part
    return Pose(between(from.pose.x, to.pose.x), between(from.pose.y, to.pose.y), between(from.pose.turn, to.pose.turn))
}

// The scene, with one unit for each dp

private fun DrawScope.sun(up: Float) {
    val at = Offset(26f, 70f + 34 * (1 - up))
    val glow = hex(0xFFE296)
    drawCircle(Brush.radialGradient(0.4f to glow.copy(alpha = 0.7f), 1f to glow.copy(alpha = 0f), center = at, radius = 26f), 26f, at, alpha = up.coerceIn(0f, 1f))
    drawCircle(hex(0xFFE7A3), 10f, at, alpha = 0.9f)
}

private fun DrawScope.cloud(x: Float, y: Float, width: Float, strength: Float, shown: Float) {
    if (shown <= 0f) return
    val height = width * 0.34f
    val left = x - 54 * (1 - shown)
    fun puff(from: Float, size: Float, raised: Float) = Path().apply {
        val low = y + height * (1 - raised)
        addOval(Rect(from, low - size, from + size, low))
    }
    val base = Path().apply { addRoundRect(RoundRect(left, y, left + width, y + height, CornerRadius(height / 2))) }
    // One shape, so that the parts of a faint cloud do not show through each other.
    val whole = base + puff(left + width * 0.22f, width * 0.48f, 0.22f) + puff(left + width * 0.52f, width * 0.34f, 0.26f)
    drawPath(whole, Color.White, alpha = (strength * shown).coerceIn(0f, 1f))
}

private fun DrawScope.runway(shown: Float, width: Float) {
    if (shown <= 0f) return
    val top = SCENE - 15 * shown
    drawRect(hex(0xA89670), Offset(0f, top), Size(width, 16f))
    var x = 0f
    while (x < width) {
        drawRect(Color.White.copy(alpha = 0.9f), Offset(x, top + 6), Size(8f, 1.8f))
        x += 15
    }
}

private fun shape(data: String): Path = PathParser().parsePathString(data).toPath()

private val tail = shape("M44 12.500L53 2.500q1-1 2.500-1h3.500q1.200 0 .9 1.300L57 14z")
private val body = shape("M3 17.500C4 13 11 10.800 18 10.800h30c6 0 11.500 1.700 13 4 .7 1.300-.6 2.600-3 3.400-4 1.500-9 2.600-14 2.600H15c-7 0-12.500-.8-12-3.300z")
private val belly = shape("M3 17.700c2.500 1 7 1.300 12 1.300h31c4.600 0 9-.6 12.800-1.400-4 2-9.800 3.200-14.800 3.200H15c-7 0-12.400-.7-12-3.100z")
private val cockpit = shape("M8.500 13.600q2.300-1.300 5-1.700l-.5 2.600H7.600z")
private val wing = shape("M27 17.500h11.500L50 27.500q.7 1-.7 1h-4.200q-1.300 0-2.300-.8z")
private val backWing = shape("M51 14.200h6.500l4.500 4h-4z")
private val silhouette = tail + body + wing + backWing

private val green = hex(0x2F7A55)
private val grey = hex(0xD9E3EA)
private val glass = hex(0x55738A)

/** 62 by 31, standing on the runway at (78, 50). It flies to the left. */
private fun DrawScope.plane(pose: Pose, bob: Float, wheels: Float) = withTransform({
    translate(78 + pose.x, 50 + pose.y - 2.5f * bob)
    rotate(pose.turn + 1.5f * bob, Offset(31f, 15.5f))
    scale(62f / 64, 62f / 64, Offset.Zero)
}) {
    translate(0f, 3f) { drawPath(silhouette, hex(0x0A1928).copy(alpha = 0.13f)) }
    translate(0f, -8 * (1 - wheels)) {
        val leg = hex(0x4A5055)
        val tyre = hex(0x33383C)
        drawLine(leg, Offset(13f, 20f), Offset(13f, 26f), 1.3f)
        drawLine(leg, Offset(33f, 20f), Offset(33f, 26.5f), 1.3f)
        drawCircle(tyre, 2f, Offset(13f, 27.3f))
        drawCircle(tyre, 2.1f, Offset(31.6f, 27.8f))
        drawCircle(tyre, 2.1f, Offset(35.2f, 27.8f))
    }
    drawPath(tail, green)
    drawPath(body, Color.White)
    drawPath(belly, grey)
    drawPath(cockpit, glass)
    for (i in 0..6) drawRoundRect(glass, Offset(19f + 4 * i, 13.2f), Size(2f, 2.7f), CornerRadius(1f))
    drawPath(wing, grey)
    drawRoundRect(green, Offset(25.5f, 20.4f), Size(9.5f, 4.6f), CornerRadius(2.3f))
    drawPath(backWing, grey)
}
