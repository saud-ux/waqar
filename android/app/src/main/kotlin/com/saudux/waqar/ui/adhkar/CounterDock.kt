package com.saudux.waqar.ui.adhkar

import android.os.Build
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.EaseInOut
import androidx.compose.animation.core.EaseOut
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.util.lerp
import com.saudux.waqar.core.AdhkarItem
import com.saudux.waqar.core.DhikrPresentation
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin
import kotlinx.coroutines.launch

/** The iPhone's success haptic. Android 10 and older have no such effect, so they get a long press's. */
internal fun HapticFeedback.success() =
    performHapticFeedback(if (Build.VERSION.SDK_INT >= 30) HapticFeedbackType.Confirm else HapticFeedbackType.LongPress)

/**
 * The counting circle with «السابق» and «التالي» (D180). Full: the circle on top, the row under it.
 * Bar: both on one line, so the circle shrinks and the row slides up beside it.
 */
@Composable
internal fun CounterDock(
    state: AdhkarState, item: AdhkarItem, bar: Boolean, modifier: Modifier,
    onPrevious: (() -> Unit)?, onNext: () -> Unit, onCompleted: () -> Unit,
) {
    val count = state.count(item)
    val target = state.target(item)
    val done = count >= target
    val small by animateFloatAsState(if (bar) 1f else 0f, spring(0.86f, 195f), label = "bar")
    val ring = lerp(CounterLayout.FULL_RING, CounterLayout.BAR_RING, small)
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val press = remember { Animatable(1f) }
    val burst = remember { Animatable(1f) }

    Box(
        modifier.fillMaxWidth().background(Horizon.page).padding(top = 8.dp, bottom = 4.dp)
            .height(lerp(CounterLayout.FULL_HEIGHT, CounterLayout.BAR_RING, small).dp),
    ) {
        Row(
            Modifier.offset(y = lerp(CounterLayout.FULL_HEIGHT - 44, (CounterLayout.BAR_RING - 44) / 2, small).dp)
                .fillMaxWidth().height(44.dp).padding(horizontal = 18.dp),
            Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
        ) {
            // The chevrons are real directions, as on the iPhone: never mirrored.
            Row(
                Modifier.height(44.dp).clickable(enabled = onPrevious != null, role = Role.Button) { onPrevious?.invoke() }.alpha(if (onPrevious == null) 0.35f else 1f),
                Arrangement.spacedBy(3.dp), Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.ChevronRight, null, Modifier.size(18.dp), tint = Horizon.accent)
                Text("السابق", style = Type.footnote.semibold(), color = Horizon.accent, maxLines = 1)
            }
            Text(
                if (done) "اكتمل، اضغط للتالي" else "اضغط الدائرة للعدّ",
                Modifier.weight(1f).alpha((1 - small).coerceIn(0f, 1f)).clearAndSetSemantics {}, style = Type.footnote.semibold(), color = Horizon.muted,
                textAlign = TextAlign.Center, maxLines = 1, autoSize = TextAutoSize.StepBased(10.sp, 13.sp, 0.5.sp),
            )
            Row(Modifier.height(44.dp).clickable(role = Role.Button, onClick = onNext), Arrangement.spacedBy(3.dp), Alignment.CenterVertically) {
                Text("التالي", style = Type.footnote.semibold(), color = Horizon.accent, maxLines = 1)
                Icon(Icons.Rounded.ChevronLeft, null, Modifier.size(18.dp), tint = Horizon.accent)
            }
        }
        val label = "عدّاد ${DhikrPresentation.title(item, state.section)}"
        Box(
            Modifier.align(Alignment.TopCenter).size(ring.dp).graphicsLayer { scaleX = press.value; scaleY = press.value }
                .semantics { contentDescription = label; stateDescription = "$count من $target" }
                .clickable(null, null, onClickLabel = if (done) "الذكر التالي" else "العدّ", role = Role.Button) {
                    if (state.isDone(item)) { onNext(); return@clickable }
                    state.tap(item)
                    scope.launch { press.animateTo(0.9f, tween(80)); press.animateTo(1f, spring(0.7f, 400f)) }
                    if (state.isDone(item)) {
                        haptics.success()
                        scope.launch { burst.snapTo(0f); burst.animateTo(1f, tween(600, easing = LinearEasing)) }
                        onCompleted()
                    } else haptics.performHapticFeedback(HapticFeedbackType.VirtualKey)
                },
            Alignment.Center,
        ) {
            CounterFace(count, target, ring / CounterLayout.FULL_RING)
            Burst(burst)
        }
    }
}

@Composable
private fun CounterFace(count: Int, target: Int, scale: Float) {
    val line = maxOf(6f, 10 * scale)
    val filled by animateFloatAsState((count.toFloat() / target.coerceAtLeast(1)).coerceAtMost(1f), tween(300, easing = EaseOut), label = "ring")
    val track = Horizon.track
    val gold = Horizon.gold
    Box(
        Modifier.fillMaxSize().shadow((10 * scale).dp, CircleShape, clip = false, ambientColor = Horizon.shadow, spotColor = Horizon.shadow)
            .background(Horizon.page, CircleShape)
            .drawBehind {
                // Centred on the edge, as SwiftUI strokes a circle.
                drawCircle(track, style = Stroke(line.dp.toPx()))
                if (filled > 0) drawArc(gold, -90f, 360 * filled, false, style = Stroke(line.dp.toPx(), cap = StrokeCap.Round))
            }
            .padding((line + 1).dp).background(Brush.linearGradient(listOf(Horizon.heroTop, Horizon.heroBottom)), CircleShape)
            .clearAndSetSemantics {},
        Alignment.Center,
    ) {
        AnimatedContent(
            count >= target, contentAlignment = Alignment.Center, label = "done",
            transitionSpec = { (scaleIn(spring(0.6f, 320f)) + fadeIn()) togetherWith fadeOut(tween(120)) },
        ) { done ->
            if (done) Icon(Icons.Rounded.Check, null, Modifier.size((56 * scale).dp), tint = Horizon.onHero)
            else Column(horizontalAlignment = Alignment.CenterHorizontally) {
                // The circle keeps its size, so its letters do too, whatever the phone's text size is.
                val number = with(LocalDensity.current) { (40 * scale).dp.toSp() }
                AnimatedContent(count, label = "count", transitionSpec = {
                    (slideInVertically { it / 2 } + fadeIn()) togetherWith (slideOutVertically { -it / 2 } + fadeOut())
                }) { Text("$it", style = Type.time(40).copy(fontSize = number, lineHeight = number * 1.15f), color = Horizon.onHero, maxLines = 1) }
                val small = with(LocalDensity.current) { lerp(8.1f, 12f, scale).dp.toSp() }
                Text("من $target", style = Type.caption.semibold().copy(fontSize = small, lineHeight = small * 1.3f), color = hex(0xE3C995), maxLines = 1)
            }
        }
    }
}

/** Gold and green dots that fly out when a dhikr is complete. [progress] runs once from 0 to 1. */
@Composable
private fun Burst(progress: Animatable<Float, *>) {
    val colors = listOf(Horizon.accent, Horizon.gold, Horizon.gold)
    Canvas(Modifier.fillMaxSize()) {
        val t = progress.value
        if (t >= 1f) return@Canvas
        val eased = EaseInOut.transform(t)
        for (i in 0 until 12) {
            val angle = i / 12.0 * 2 * PI
            val distance = (52 + i % 4 * 6).dp.toPx() * eased
            // Full for the first 0.25 s of 0.6, then fading.
            drawCircle(colors[i % 3], 3.5.dp.toPx() * (1 - 0.6f * eased),
                center + Offset((cos(angle) * distance).toFloat(), (sin(angle) * distance).toFloat()), alpha = ((1 - t) * 0.6f / 0.35f).coerceIn(0f, 1f))
        }
    }
}
