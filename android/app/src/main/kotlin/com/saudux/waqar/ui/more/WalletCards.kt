package com.saudux.waqar.ui.more

import android.graphics.BitmapFactory
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.Wallet
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.shadow.Shadow
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import com.saudux.waqar.core.TimedAdhkar
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant

/**
 * D187: the seven cards stacked as in a wallet, the card for this moment in front. A tap opens a card at
 * the top and folds the others into a thin pile under it; a tap on the card or the pile closes it.
 */
@Composable
fun WalletCardsScreen() {
    val context = LocalContext.current
    var order by remember {
        val first = WalletPasses.suggestion(TimedAdhkar.at(Instant.now(), WidgetSnapshot.parse(context.waqar.prefs.widgetSnapshot.value)))
        mutableStateOf(WalletPasses.cards - first + first)
    }
    var open by remember { mutableStateOf<WalletCard?>(null) }
    val pictures = remember { mutableStateMapOf<String, ImageBitmap>() }
    LaunchedEffect(Unit) {
        WalletPasses.pictures(context.cacheDir) { id, bytes -> BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.let { pictures[id] = it.asImageBitmap() } }
    }
    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        WaqarTopBar("بطاقات المحفظة")
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp, vertical = 8.dp)) {
            Stack(order, open, pictures) { tapped ->
                if (open == null) { order = order - tapped + tapped; open = tapped } else open = null
            }
            val card = open
            if (card == null) StackInfo() else OpenInfo(card) { open = null }
        }
    }
}

@Composable
private fun Stack(order: List<WalletCard>, open: WalletCard?, pictures: Map<String, ImageBitmap>, onTap: (WalletCard) -> Unit) =
    BoxWithConstraints(Modifier.fillMaxWidth().padding(top = 4.dp)) {
        val width = maxWidth
        val cardHeight = width * (452f / 720f)
        val peek = width * 0.124f
        val slice = width * 0.024f
        val height by animateDpAsState(
            if (open == null) peek * 6 + cardHeight else cardHeight + 16.dp + slice * 5 + width * 0.07f, iosSpring(0.45, 0.86), label = "stack",
        )
        val pile = order.filter { it != open }
        // The pile is a thin edge of each card: the last one must not spill over the name below it.
        // Room is left for the shadows.
        Box(Modifier.fillMaxWidth().height(height).drawWithContent {
            val room = if (open == null) 40.dp.toPx() else 0f
            clipRect(-30.dp.toPx(), -40.dp.toPx(), size.width + 30.dp.toPx(), size.height + room) { this@drawWithContent.drawContent() }
        }) {
            order.forEachIndexed { index, card ->
                key(card.id) {
                    val folded = open != null && card != open
                    val place = if (open == null) peek * index else if (folded) cardHeight + 16.dp + slice * pile.indexOf(card) else 0.dp
                    val y by animateDpAsState(place, iosSpring(0.45, 0.86), label = "place")
                    val scale by animateFloatAsState(if (folded) 0.94f else 1f, iosSpring(0.45, 0.86), label = "size")
                    Face(
                        card, pictures[card.id], width, cardHeight, isFront = if (open == null) index == order.lastIndex else !folded,
                        Modifier.zIndex(if (card == open) 20f else index.toFloat())
                            .graphicsLayer { translationY = y.toPx(); scaleX = scale; scaleY = scale; transformOrigin = TransformOrigin(0.5f, 0f) }
                            .pointerInput(order, open) { detectTapGestures { onTap(card) } }
                            .clearAndSetSemantics {
                                if (!folded) {
                                    contentDescription = card.name
                                    role = Role.Button
                                    onClick(if (open == null) "تفتح البطاقة" else "ترجع للبطاقات السبع") { onTap(card); true }
                                }
                            },
                    )
                }
            }
        }
    }

@Composable
private fun Face(card: WalletCard, picture: ImageBitmap?, width: Dp, height: Dp, isFront: Boolean, modifier: Modifier) {
    val shape = RoundedCornerShape(width * 0.046f)
    val shadow = Shadow(if (isFront) 15.dp else 8.dp, hex(0x3C2814), offset = DpOffset(0.dp, if (isFront) 14.dp else (-6).dp), alpha = if (isFront) 0.24f else 0.16f)
    Box(modifier.size(width, height).dropShadow(shape, shadow).clip(shape).background(hex(card.color))) {
        // Some pictures have up to 4 of their 1440 pixels left ivory at an edge; a 2% zoom keeps that out of sight.
        if (picture != null) Image(picture, null, Modifier.fillMaxSize().scale(1.02f), contentScale = ContentScale.Crop)
        else Text(card.name, Modifier.padding(width * 0.05f), style = Type.headline, color = Color.White.copy(alpha = 0.85f))
    }
}

@Composable
private fun StackInfo() = Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally) {
    Text("7 بطاقات من أذكار اليوم والليلة", Modifier.padding(top = 10.dp), style = Type.subheadline, color = Horizon.muted)
    ComingSoon()
    Text("اضغط أي بطاقة تفتحها.", style = Type.footnote, color = Horizon.muted, textAlign = TextAlign.Center)
}

@Composable
private fun OpenInfo(card: WalletCard, onBack: () -> Unit) = Column(Modifier.fillMaxWidth()) {
    Text(card.name, Modifier.padding(start = 4.dp, end = 4.dp, top = 14.dp), style = Type.title2.bold(), color = Horizon.ink)
    Row(Modifier.padding(start = 4.dp, end = 4.dp, top = 2.dp, bottom = 14.dp), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
        Icon(Icons.Rounded.Schedule, null, Modifier.size(18.dp), tint = Horizon.muted)
        Text(card.whenSaid, style = Type.subheadline, color = Horizon.muted)
    }
    ComingSoon()
    TextButton(onBack, Modifier.fillMaxWidth().padding(top = 6.dp)) {
        // The iPhone's green is hard to read on the dark looks, so they use the accent.
        Text("رجوع للبطاقات السبع", style = Type.subheadline.semibold(), color = if (LocalLook.current.isDark) Horizon.accent else hex(0x0A5D4D))
    }
}

/** In the place of «Add to Wallet», until Google Wallet passes exist. Not a button. */
@Composable
private fun ComingSoon() = Row(
    Modifier.fillMaxWidth().background(Horizon.soft, RoundedCornerShape(14.dp)).heightIn(min = 50.dp).padding(horizontal = 12.dp, vertical = 8.dp),
    Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
) {
    Icon(Icons.Rounded.Wallet, null, Modifier.size(20.dp), tint = Horizon.ink)
    Text("الإضافة إلى محفظة Google قريبًا", style = Type.subheadline.semibold(), color = Horizon.ink)
}
