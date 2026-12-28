package com.saudux.waqar.ui.more

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.keyframes
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Forum
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.FeedbackKind
import com.saudux.waqar.data.FeedbackStore
import com.saudux.waqar.data.FeedbackStore.Phase
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.readingSide
import com.saudux.waqar.ui.semibold
import kotlin.math.PI
import kotlin.math.sin

// D227, «الشعار ينرسم» (48-send-all number 7), in milliseconds.
/** The send button shrinks into the sand ground line. */
private const val SQUEEZE = 380
/** The line rises to where the logo stands. */
private const val RISE = 380
/** Both arches grow from their feet and meet at the top; the inner one starts 0.35 later. */
private const val GROW = 1000
private const val HOLD = 260
/** The whole drawing; the thanks waits for it. */
internal const val SEND_DRAWING = SQUEEZE + RISE + GROW + HOLD
/** The logo shrinks and moves up to become the sign above the thanks, */
private const val FLY = 560
/** then a check draws inside it. */
private const val TICK = 460
private const val LANDED = FLY + TICK
/** The thanks' words come in a little after the logo leaves. */
private const val WORDS_AT = 420
private const val WORDS_FOR = 400
/** A note that did not go: the drawing runs back, faster. */
private const val UNGROW = 650
private const val UNRISE = 260
private const val UNSQUEEZE = 260

/** Logo units to dp while it is drawn, and as the sign. */
private const val DRAW_SCALE = 0.2f
private const val SIGN_SCALE = 0.112f

/**
 * «شاركنا رأيك» (D92): written and sent from the page itself. D227: the send button becomes the sand
 * ground line, the logo's two arches grow from it, and the logo lands as the sign above the thanks with
 * a check drawn inside. A failed note runs the drawing back, keeps its text and shows the error line.
 * With the phone's animations off, the thanks comes at once.
 */
@Composable
fun FeedbackCard(title: String? = null, subtitle: String? = null) {
    val context = LocalContext.current
    val store = remember { FeedbackStore.of(context) }
    LaunchedEffect(Unit) { store.refresh() }
    Column(Modifier.fillMaxWidth().horizonCard(22.dp).padding(horizontal = 14.dp, vertical = 12.dp), Arrangement.spacedBy(12.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            RowIcon(Icons.Rounded.Forum, 0x3F8A63, 0x1F4A35)
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(title ?: tr("شاركنا رأيك"), style = Type.body.semibold(), color = Horizon.ink)
                Text(subtitle ?: tr("وقار في نسخته التجريبية، ورأيك يساعدنا على تحسينه"), style = Type.caption, color = Horizon.muted)
            }
        }
        SendArea(store)
        if (store.notes.isNotEmpty()) {
            HorizontalDivider(color = Horizon.track)
            MyFeedbackRow(store.hasUpdate)
        }
    }
}

/** Where the drawing starts and ends; read while drawing, so changing them redraws nothing. */
private class Spots {
    var area: LayoutCoordinates? = null
    var button: LayoutCoordinates? = null
    var lastButton = Rect.Zero
    var sign: LayoutCoordinates? = null
}

@Composable
private fun SendArea(store: FeedbackStore) {
    // Milliseconds along the drawing (0 to SEND_DRAWING) and along the landing (0 to LANDED).
    val drawing = remember { Animatable(0f) }
    val landing = remember { Animatable(if (store.phase == Phase.SENT) LANDED.toFloat() else 0f) }
    val shake = remember { Animatable(0f) }
    val appear = remember { Animatable(1f) }
    // Set at the tap, so a note that fails at once still draws and runs back.
    var drawn by remember { mutableStateOf(false) }
    val idle by remember { derivedStateOf { drawing.value == 0f && !drawn } }
    val spots = remember { Spots() }
    var formHeight by remember { mutableIntStateOf(0) }

    LaunchedEffect(store.phase) {
        suspend fun forward() = drawing.animateTo(SEND_DRAWING.toFloat(), tween((SEND_DRAWING - drawing.value).toInt(), easing = LinearEasing))
        suspend fun back(to: Int, millis: Int) {
            if (drawing.value > to) drawing.animateTo(to.toFloat(), tween(millis, easing = LinearEasing))
        }
        when (store.phase) {
            Phase.SENDING -> if (drawn) forward()
            Phase.SENT -> if (drawn) {
                forward()
                landing.snapTo(0f)
                landing.animateTo(LANDED.toFloat(), tween(LANDED, easing = LinearEasing))
            } else landing.snapTo(LANDED.toFloat())
            // As in the design, the logo finishes, then goes back into the button.
            Phase.FAILED -> if (drawn) {
                forward()
                drawing.snapTo((SEND_DRAWING - HOLD).toFloat())
                back(SQUEEZE + RISE, UNGROW)
                back(SQUEEZE, UNRISE)
                back(0, UNSQUEEZE)
                drawn = false
                shake.animateTo(0f, keyframes { durationMillis = 360; -7f at 90; 6f at 180; -4f at 270 })
            }
            Phase.EDITING -> {
                drawn = false
                val fromThanks = landing.value > 0f
                drawing.snapTo(0f)
                landing.snapTo(0f)
                if (fromThanks && motionAllowed) {
                    appear.snapTo(0f)
                    appear.animateTo(1f, tween(250))
                }
            }
        }
    }

    val sent = store.phase == Phase.SENT
    val dark = LocalLook.current.isDark
    val colors = if (dark) MarkColors.dark else MarkColors.light
    val accent = Horizon.accent
    val onAccent = Horizon.onAccent
    val measurer = rememberTextMeasurer()
    val label = tr("إرسال")
    val labelStyle = Type.body.semibold()
    val labelLayout = remember(label, labelStyle) { measurer.measure(label, labelStyle) }
    val minHeight = if (!sent) 0.dp else if (formHeight > 0) with(LocalDensity.current) { formHeight.toDp() } else 240.dp

    Box(Modifier.fillMaxWidth().heightIn(min = minHeight).onPlaced { spots.area = it }, Alignment.Center) {
        if (sent) Thanks(store, { ((landing.value - WORDS_AT) / WORDS_FOR).coerceIn(0f, 1f) }) { spots.sign = it }
        else Form(
            store, Modifier.onSizeChanged { formHeight = it.height }.graphicsLayer {
                alpha = appear.value * (1 - inOut((drawing.value / SQUEEZE).coerceIn(0f, 1f)))
            },
            idle, { shake.value }, { spots.button = it }, { drawn = motionAllowed },
        )
        Canvas(Modifier.matchParentSize()) {
            val area = spots.area?.takeIf { it.isAttached } ?: return@Canvas
            val dp = 1.dp.toPx()
            val t = drawing.value
            if (sent && (t <= 0f || t >= SEND_DRAWING)) {
                val slot = spots.sign?.takeIf { it.isAttached } ?: return@Canvas
                val sign = area.localPositionOf(slot, Offset(slot.size.width / 2f, slot.size.height / 2f)) - Offset(0f, 5 * dp)
                val ms = landing.value
                if (ms < FLY) {
                    val m = inOut(ms / FLY)
                    drawSendMark(androidx.compose.ui.geometry.lerp(center, sign, m), mix(DRAW_SCALE, SIGN_SCALE, m) * dp, 1f, 1f, 0f, colors)
                } else {
                    val u = easeOut(((ms - FLY) / TICK).coerceIn(0f, 1f))
                    drawSendMark(sign, SIGN_SCALE * dp * (1 + 0.1f * sin(PI.toFloat() * u)), 1f, 1f, u, colors)
                }
                return@Canvas
            }
            if (t <= 0f) return@Canvas
            val button = spots.button?.takeIf { it.isAttached }?.let { area.localBoundingBoxOf(it, false) }
                ?.also { spots.lastButton = it } ?: spots.lastButton
            when {
                t < SQUEEZE -> {
                    val q = inOut(t / SQUEEZE)
                    val size = Size(mix(button.width, 90 * dp, q), mix(button.height, 4 * dp, q))
                    drawRoundRect(lerp(accent, SendMark.sand, q), button.center - Offset(size.width / 2, size.height / 2), size, CornerRadius(mix(14f, 2f, q) * dp))
                    val word = (1 - q * 2.5f).coerceIn(0f, 1f)
                    if (word > 0f) drawText(labelLayout, onAccent, button.center - Offset(labelLayout.size.width / 2f, labelLayout.size.height / 2f), word)
                }
                t < SQUEEZE + RISE -> {
                    val q = inOut((t - SQUEEZE) / RISE)
                    val x = button.center.x
                    val y = mix(button.center.y, center.y + SendMark.GROUND * DRAW_SCALE * dp, q)
                    val line = Path().apply { moveTo(x - 42 * dp, y); quadraticTo(x, y - 6 * dp * q, x + 42 * dp, y) }
                    drawPath(line, SendMark.sand, style = Stroke(3.6f * dp, cap = StrokeCap.Round))
                }
                else -> {
                    val p = ((t - SQUEEZE - RISE) / GROW).coerceIn(0f, 1f)
                    drawSendMark(center, DRAW_SCALE * dp, (p * 1.35f).coerceIn(0f, 1f), (p * 1.35f - 0.35f).coerceIn(0f, 1f), 0f, colors)
                }
            }
        }
    }
}

private fun mix(a: Float, b: Float, t: Float) = a + (b - a) * t

@Composable
private fun Form(store: FeedbackStore, modifier: Modifier, idle: Boolean, shake: () -> Float, button: (LayoutCoordinates) -> Unit, sending: () -> Unit) =
    Column(modifier, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        val focus = LocalFocusManager.current
        SegmentedChoice(tr("نوع الملاحظة"), FeedbackKind.entries.map { it to it.title }, store.kind) { store.kind = it }
        BasicTextField(
            store.message, store::write,
            Modifier.fillMaxWidth().background(Horizon.chip, corners(14.dp)).heightIn(min = 120.dp, max = 180.dp).padding(horizontal = 8.dp, vertical = 10.dp)
                .semantics { contentDescription = store.kind.placeholder },
            // Always on the reading side, whatever the keyboard's language.
            textStyle = Type.body.copy(color = Horizon.ink, textAlign = readingSide),
            cursorBrush = SolidColor(Horizon.accent),
            decorationBox = { field ->
                Box {
                    if (store.message.isEmpty()) Text(store.kind.placeholder, Modifier.clearAndSetSemantics {}, style = Type.body, color = Horizon.muted)
                    field()
                }
            },
        )
        // Once the drawing has run back.
        if (store.phase == Phase.FAILED && idle) Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            val color = adaptive(0xB04E2F, 0xF0A07A)
            Icon(Icons.Rounded.WarningAmber, null, Modifier.size(16.dp), tint = color)
            Text(tr("لم تُرسل، تأكد من الإنترنت وجرّب مرة أخرى"), style = Type.footnote, color = color)
        }
        Box(
            Modifier.onGloballyPositioned(button)
                // While it is drawn as the ground line, the real button is not there.
                .graphicsLayer { alpha = if (idle) 1f else 0f; translationX = shake() * density }
                .fillMaxWidth().clip(corners(14.dp)).background(Horizon.accent.copy(alpha = if (store.canSend) 1f else 0.4f))
                .clickable(store.canSend && idle, role = Role.Button) {
                    // The keyboard closes so the result is visible.
                    focus.clearFocus()
                    sending()
                    store.send(if (motionAllowed) SEND_DRAWING.toLong() else 0)
                }
                .heightIn(min = 46.dp).padding(8.dp),
            Alignment.Center,
        ) { Text(tr("إرسال"), style = Type.body.semibold(), color = Horizon.onAccent) }
    }

/** The logo, drawn by [SendArea], lands in the empty place at the top and is the sign above the thanks. */
@Composable
private fun Thanks(store: FeedbackStore, words: () -> Float, sign: (LayoutCoordinates) -> Unit) =
    Column(Modifier.fillMaxWidth().padding(vertical = 8.dp), Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) {
        Spacer(Modifier.padding(bottom = 4.dp).size(56.dp).onGloballyPositioned(sign))
        Text(tr("وصلتنا ملاحظتك، جزاك الله خيرًا"), Modifier.graphicsLayer { alpha = words() }, style = Type.body.semibold(), color = Horizon.ink, textAlign = TextAlign.Center)
        TextButton(store::writeAnother, Modifier.graphicsLayer { alpha = words() }) {
            Text(tr("إرسال ملاحظة أخرى"), style = Type.subheadline.semibold(), color = Horizon.accent)
        }
    }

/** D183: outside, only «جديد» when something changed since the last look. */
@Composable
private fun MyFeedbackRow(hasUpdate: Boolean) {
    val router = LocalRouter.current
    Row(
        Modifier.fillMaxWidth().clickable(role = Role.Button) { router.push(Screen.MyFeedback) }.heightIn(min = 36.dp)
            .semantics { contentDescription = if (hasUpdate) tr("ملاحظاتي، فيها جديد") else tr("ملاحظاتي") },
        Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
    ) {
        Text(tr("ملاحظاتي"), Modifier.clearAndSetSemantics {}, style = Type.body.semibold(), color = Horizon.ink)
        if (hasUpdate) Text(tr("جديد"), Modifier.background(adaptive(0xD94B3D, 0xC9473A), CircleShape).padding(horizontal = 8.dp, vertical = 1.dp).clearAndSetSemantics {},
            style = Type.caption.bold(), color = Color.White)
        Spacer(Modifier.weight(1f))
        Chevron()
    }
}
