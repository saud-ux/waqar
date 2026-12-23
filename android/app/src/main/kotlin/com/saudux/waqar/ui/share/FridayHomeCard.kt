package com.saudux.waqar.ui.share

import androidx.compose.animation.Crossfade
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.PhotoCamera
import androidx.compose.material.icons.rounded.IosShare
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.AdhkarPanel
import com.saudux.waqar.core.DailyContent
import com.saudux.waqar.core.PanelColors
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.ShareContent
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.ShareTextsPanel
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.RemoteBackgrounds
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.panelToken
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlinx.coroutines.launch

/**
 * «جمعة مباركة» on Home on Fridays (D113): a ready card on top of a small stack, «أرسلها» beside it, and a
 * sideways swipe for the next one. Templates and texts rotate with the day. Home decides that it is Friday.
 */
@Composable
fun FridayHomeCard() {
    val context = LocalContext.current
    val app = context.waqar
    val prefs = app.prefs
    val router = LocalRouter.current
    val scope = rememberCoroutineScope()
    val ink = panelToken(PanelColors.INK, 0x25372B, 0xF2EBDF, lightOnly = true)
    val muted = adaptive(0x766E63, 0xC2B8A8)

    val items = remember(ShareTextsPanel.now(), AdhkarPanel.now()) { app.library.quran?.let { ShareContent.items(ShareKind.FRIDAY, it, app.library.adhkar) }.orEmpty() }
    if (items.isEmpty()) return
    val templates = remember(RemoteBackgrounds.revision) { ShareTemplates.available(context).filter { it.group == TemplateGroup.WAQAR } }
    val day = DailyContent.dayIndex(app.session.clock, app.session.zone)
    val cards = List(4) {
        prefs.card(templates[it % templates.size], items[(day + it).mod(items.size)], ShareKind.FRIDAY)
    }
    var turn by remember { mutableIntStateOf(0) }
    var busy by remember { mutableStateOf(false) }
    val card = cards[turn.mod(cards.size)]

    fun send(toInstagram: Boolean) {
        if (busy) return
        busy = true
        scope.launch {
            try {
                val picture = runCatching { ShareTargets.link(context, ShareTargets.jpeg(CardArt.picture(context, card))) }.getOrNull() ?: return@launch
                prefs.remember(card)
                if (!toInstagram || !ShareTargets.openInstagram(context, picture)) ShareTargets.openSheet(context, picture)
            } finally { busy = false }
        }
    }

    Row(Modifier.fillMaxWidth().horizonCard(22.dp).padding(14.dp), Arrangement.spacedBy(18.dp), Alignment.CenterVertically) {
        Deck(cards, turn) { turn += it }
        Column(Modifier.weight(1f), Arrangement.spacedBy(10.dp)) {
            Text(tr("جمعة مباركة"), style = Type.title3.bold(), color = ink)
            Text(tr("بطاقة الجمعة جاهزة لأهلك وأصحابك"), style = Type.caption, color = muted)
            Row(
                Modifier.fillMaxWidth().heightIn(min = 48.dp).clip(RoundedCornerShape(14.dp))
                    .background(Brush.linearGradient(listOf(hex(0x3F8A63), hex(0x1F4A35)))).clickable(role = Role.Button) { send(toInstagram = false) },
                Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.IosShare, null, Modifier.size(19.dp), tint = Color.White)
                Text(tr("أرسلها"), style = Type.subheadline.bold(), color = Color.White)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                if (remember { ShareTargets.isInstalled(context, ShareTargets.INSTAGRAM) }) {
                    Box(Modifier.size(40.dp).clip(CircleShape).background(Horizon.page).clickable(role = Role.Button) { send(toInstagram = true) }, Alignment.Center) {
                        Icon(Icons.Outlined.PhotoCamera, tr("ستوري إنستقرام"), Modifier.size(18.dp), tint = ink)
                    }
                }
                // D243: "share_cards" off takes every way into the share page away.
                if (RemoteConfig.config.allows(PanelFeatures.SHARE_CARDS)) Row(
                    Modifier.heightIn(min = 40.dp).clip(CircleShape).background(Horizon.page)
                        .clickable(onClickLabel = tr("يفتح بطاقات للمشاركة لتغيير القالب أو النص"), role = Role.Button) {
                            prefs.shareTemplate.value = card.template.id
                            router.openShare(ShareKind.FRIDAY, card.item)
                        }.padding(horizontal = 12.dp),
                    Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.Tune, null, Modifier.size(16.dp), tint = ink)
                    Text(tr("غيّر"), style = Type.footnote.semibold(), color = ink)
                }
            }
            Text(tr("‹ اسحب لبطاقة ثانية ›"), Modifier.fillMaxWidth().clearAndSetSemantics {}, style = Type.caption2, color = muted, textAlign = TextAlign.Center)
        }
    }
}

/** The card on top of two more, slightly turned. */
@Composable
private fun Deck(cards: List<ShareCard>, turn: Int, onTurn: (Int) -> Unit) = Crossfade(
    turn,
    Modifier.width(104.dp)
        .pointerInput(Unit) {
            // Counted after the first few points, which only decide that it is a swipe.
            var moved = 0f
            detectHorizontalDragGestures(
                onDragStart = { moved = 0f },
                onDragEnd = { if (moved < -22.dp.toPx()) onTurn(1) else if (moved > 22.dp.toPx()) onTurn(-1) },
            ) { _, by -> moved += by }
        }
        .clearAndSetSemantics {
            contentDescription = cards[turn.mod(cards.size)].item.text
            customActions = listOf(CustomAccessibilityAction(tr("البطاقة التالية")) { onTurn(1); true })
        },
    label = "friday",
) { top ->
    Box(Modifier.fillMaxWidth(), Alignment.BottomCenter) {
        for (depth in 2 downTo 0) {
            val shape = RoundedCornerShape(10.dp)
            ShareCardView(
                cards[(top + depth).mod(cards.size)], 96.dp,
                Modifier.graphicsLayer {
                    transformOrigin = TransformOrigin(0.5f, 1f)
                    scaleX = 1 - depth * 0.05f
                    scaleY = scaleX
                    rotationZ = depth * 4f
                }.alpha(if (depth == 2) 0.85f else 1f).shadow(5.dp, shape).clip(shape),
            )
        }
    }
}
