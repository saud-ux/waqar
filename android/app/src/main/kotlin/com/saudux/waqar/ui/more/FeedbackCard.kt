package com.saudux.waqar.ui.more

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.togetherWith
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Forum
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import com.saudux.waqar.data.FeedbackKind
import com.saudux.waqar.data.FeedbackStore
import com.saudux.waqar.data.FeedbackStore.Phase
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.semibold

/** How long the note takes to leave, in milliseconds. */
private const val FLIGHT = 600

/**
 * «شاركنا رأيك» (D92): written and sent from the page itself. There is no «جارٍ الإرسال»: the note rises
 * and fades as it is sent, then the thanks slides up in its place. A failed note comes back with its text.
 */
@Composable
fun FeedbackCard() {
    val context = LocalContext.current
    val store = remember { FeedbackStore.of(context) }
    LaunchedEffect(Unit) { store.refresh() }
    Column(Modifier.fillMaxWidth().horizonCard(22.dp).padding(horizontal = 14.dp, vertical = 12.dp), Arrangement.spacedBy(12.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            RowIcon(Icons.Rounded.Forum, 0x3F8A63, 0x1F4A35)
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text("شاركنا رأيك", style = Type.body.semibold(), color = Horizon.ink)
                Text("وقار في نسخته التجريبية، ورأيك يساعدنا نحسّنه", style = Type.caption, color = Horizon.muted)
            }
        }
        val rise = with(LocalDensity.current) { 24.dp.roundToPx() }
        AnimatedContent(
            store.phase == Phase.SENT, label = "feedback",
            transitionSpec = {
                val quick = if (motionAllowed) tween<Float>(250) else snap()
                val enter = if (targetState) slideInVertically(iosSpring(0.5, 0.72)) { rise } + fadeIn(iosSpring(0.5, 0.72)) else fadeIn(quick)
                (enter togetherWith fadeOut(quick)).using(SizeTransform(clip = false) { _, _ -> iosSpring(0.5, 0.72) })
            },
        ) { sent -> if (sent) Thanks(store) else Form(store) }
        if (store.notes.isNotEmpty()) {
            HorizontalDivider(color = Horizon.track)
            MyFeedbackRow(store.hasUpdate)
        }
    }
}

@Composable
private fun Form(store: FeedbackStore) = Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
    val focus = LocalFocusManager.current
    SegmentedChoice("نوع الملاحظة", FeedbackKind.entries.map { it to it.title }, store.kind) { store.kind = it }
    // SENT counts as away too, so the note does not come back while the form fades out.
    val away = store.phase == Phase.SENDING || store.phase == Phase.SENT
    val lift by animateFloatAsState(
        if (away) 1f else 0f,
        if (!motionAllowed) snap() else if (away) tween(FLIGHT, easing = CubicBezierEasing(0.5f, 0f, 0.75f, 0f)) else iosSpring(0.4, 0.7), label = "note",
    )
    BasicTextField(
        store.message, store::write,
        Modifier.zIndex(1f).graphicsLayer {
            scaleX = 1 - 0.15f * lift
            scaleY = scaleX
            translationY = -90.dp.toPx() * lift
            alpha = (1 - lift).coerceIn(0f, 1f)
        }.fillMaxWidth().background(Horizon.chip, RoundedCornerShape(14.dp)).heightIn(min = 120.dp, max = 180.dp).padding(horizontal = 8.dp, vertical = 10.dp)
            .semantics { contentDescription = store.kind.placeholder },
        // Always on the right, whatever the keyboard's language.
        textStyle = Type.body.copy(color = Horizon.ink, textAlign = TextAlign.Right),
        cursorBrush = SolidColor(Horizon.accent),
        decorationBox = { field ->
            Box {
                if (store.message.isEmpty()) Text(store.kind.placeholder, Modifier.clearAndSetSemantics {}, style = Type.body, color = Horizon.muted)
                field()
            }
        },
    )
    if (store.phase == Phase.FAILED) Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        val color = adaptive(0xB04E2F, 0xF0A07A)
        Icon(Icons.Rounded.WarningAmber, null, Modifier.size(16.dp), tint = color)
        Text("لم تُرسل، تأكد من الإنترنت وجرّب مرة أخرى", style = Type.footnote, color = color)
    }
    Box(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Horizon.accent.copy(alpha = if (store.canSend) 1f else 0.4f))
            .clickable(store.canSend, role = Role.Button) {
                // The keyboard closes so the result is visible.
                focus.clearFocus()
                store.send(if (motionAllowed) FLIGHT.toLong() else 0)
            }
            .heightIn(min = 46.dp).padding(8.dp),
        Alignment.Center,
    ) { Text("إرسال", style = Type.body.semibold(), color = Horizon.onAccent) }
}

@Composable
private fun Thanks(store: FeedbackStore) =
    Column(Modifier.fillMaxWidth().padding(vertical = 8.dp), Arrangement.spacedBy(10.dp), Alignment.CenterHorizontally) {
        Icon(Icons.Rounded.CheckCircle, null, Modifier.size(40.dp), tint = Horizon.accent)
        Text("وصلتنا ملاحظتك، جزاك الله خيرًا", style = Type.body.semibold(), color = Horizon.ink, textAlign = TextAlign.Center)
        Text("نقرأ كل ملاحظة بأنفسنا", style = Type.footnote, color = Horizon.muted)
        TextButton(store::writeAnother) { Text("إرسال ملاحظة أخرى", style = Type.subheadline.semibold(), color = Horizon.accent) }
    }

/** D183: outside, only «جديد» when something changed since the last look. */
@Composable
private fun MyFeedbackRow(hasUpdate: Boolean) {
    val router = LocalRouter.current
    Row(
        Modifier.fillMaxWidth().clickable(role = Role.Button) { router.push(Screen.MyFeedback) }.heightIn(min = 36.dp)
            .semantics { contentDescription = if (hasUpdate) "ملاحظاتي، فيها جديد" else "ملاحظاتي" },
        Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
    ) {
        Text("ملاحظاتي", Modifier.clearAndSetSemantics {}, style = Type.body.semibold(), color = Horizon.ink)
        if (hasUpdate) Text("جديد", Modifier.background(adaptive(0xD94B3D, 0xC9473A), CircleShape).padding(horizontal = 8.dp, vertical = 1.dp).clearAndSetSemantics {},
            style = Type.caption.bold(), color = Color.White)
        Spacer(Modifier.weight(1f))
        Chevron()
    }
}
