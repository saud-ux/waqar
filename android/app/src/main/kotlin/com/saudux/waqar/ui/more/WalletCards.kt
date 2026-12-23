package com.saudux.waqar.ui.more

import android.graphics.BitmapFactory
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Wallet
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.shadow.Shadow
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.zIndex
import com.saudux.waqar.core.TimedAdhkar
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant

/**
 * D225, design «و · بطاقة كبيرة والباقي تحتها» (D187 otherwise unchanged): the card for this moment large
 * at the top, the six others as coloured squares two by two under it. A tap on a square makes it the large
 * card, and the large one takes the square's place. Google Wallet passes are not there yet, so the squares
 * carry no «+» and the foot says «قريبًا» where the iPhone has Apple's button.
 */
@Composable
fun WalletCardsScreen() {
    val context = LocalContext.current
    // D243: the panel's list (`wallet_cards`), followed while the page is open; a new order starts the squares again.
    val shown = WalletPasses.shown(RemoteConfig.config.raw)
    val order = shown.map { it.id }
    val moment = remember { TimedAdhkar.at(Instant.now(), WidgetSnapshot.parse(context.waqar.prefs.widgetSnapshot.value)) }
    var bigId by remember { mutableStateOf(WalletPasses.suggestion(moment, shown).id) }
    // The panel's order it was made from, and the squares after the person's taps.
    var arranged by remember { mutableStateOf(order to order) }
    val squareIds = if (arranged.first == order) arranged.second else order
    val big = shown.firstOrNull { it.id == bigId } ?: WalletPasses.suggestion(moment, shown)
    val squares = squareIds.filter { it != big.id }.mapNotNull { id -> shown.firstOrNull { it.id == id } }
    // A card's tap handler lives as long as the card: it reads the page as it is now.
    val now by rememberUpdatedState(Triple(order, big, squares))
    // The large card that has just stepped down: it passes over the other squares on its way.
    var leaving by remember { mutableStateOf<WalletCard?>(null) }
    val pictures = remember { mutableStateMapOf<String, ImageBitmap>() }
    LaunchedEffect(Unit) {
        WalletPasses.pictures(context.cacheDir) { id, bytes -> BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.let { pictures[id] = it.asImageBitmap() } }
    }
    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        WaqarTopBar(tr("بطاقات المحفظة"))
        Box(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 14.dp)) {
            Cards(big, squares, leaving, pictures) { tapped ->
                val (seen, large, small) = now
                val slot = small.indexOfFirst { it.id == tapped.id }
                if (slot >= 0) {
                    leaving = large
                    arranged = seen to small.map { it.id }.toMutableList().also { it[slot] = large.id }
                    bigId = tapped.id
                }
            }
        }
        Foot(shown.size)
    }
}

private const val SQUARE = 88
private const val ROW = 98
private const val GAP = 10

@Composable
private fun Cards(big: WalletCard, squares: List<WalletCard>, leaving: WalletCard?, pictures: Map<String, ImageBitmap>, onTap: (WalletCard) -> Unit) =
    BoxWithConstraints(Modifier.fillMaxWidth()) {
        val width = maxWidth
        val bigHeight = width * (452f / 720f)
        val squareWidth = (width - GAP.dp) / 2
        val top = bigHeight + 32.dp
        // D243: the panel may show fewer than six squares.
        val rows = (squares.size + 1) / 2
        Box(Modifier.fillMaxWidth().height(if (rows == 0) bigHeight else top + (ROW * (rows - 1) + SQUARE).dp)) {
            for (card in listOf(big) + squares) {
                key(card.id) {
                    val slot = squares.indexOf(card)
                    val isBig = slot < 0
                    // Offsets are from the start: in Arabic the first square is on the right.
                    Face(
                        card, pictures[card.id], isBig,
                        x = if (isBig || slot % 2 == 0) 0.dp else squareWidth + GAP.dp,
                        y = if (isBig) 0.dp else top + (ROW * (slot / 2)).dp,
                        w = if (isBig) width else squareWidth,
                        h = if (isBig) bigHeight else SQUARE.dp,
                        corner = if (isBig) width * 0.07f else 18.dp,
                        modifier = Modifier.zIndex(if (isBig) 5f else if (card.id == leaving?.id) 4f else 1f)
                            .pointerInput(card) { detectTapGestures { onTap(card) } }
                            .clearAndSetSemantics {
                                contentDescription = card.name
                                if (!isBig) {
                                    role = Role.Button
                                    onClick(tr("تكبر البطاقة")) { onTap(card); true }
                                }
                            },
                    )
                }
            }
        }
    }

/** CSS's cubic-bezier(.2,.8,.2,1) over 0.45 s, as in the design. Nothing moves when animations are off. */
private fun glide(): FiniteAnimationSpec<Dp> = if (motionAllowed) tween(450, easing = CubicBezierEasing(0.2f, 0.8f, 0.2f, 1f)) else snap()
private fun fade(millis: Int): FiniteAnimationSpec<Float> = if (motionAllowed) tween(millis) else snap()

@Composable
private fun Face(card: WalletCard, picture: ImageBitmap?, isBig: Boolean, x: Dp, y: Dp, w: Dp, h: Dp, corner: Dp, modifier: Modifier) {
    val left by animateDpAsState(x, glide(), label = "x")
    val down by animateDpAsState(y, glide(), label = "y")
    val width by animateDpAsState(w, glide(), label = "w")
    val height by animateDpAsState(h, glide(), label = "h")
    val round by animateDpAsState(corner, glide(), label = "corner")
    val shown by animateFloatAsState(if (isBig) 1f else 0f, fade(300), label = "picture")
    val square by animateFloatAsState(if (isBig) 0f else 1f, fade(250), label = "square")
    val shape = RoundedCornerShape(round)
    val shadow = if (isBig) Shadow(15.dp, hex(0x32230F), offset = DpOffset(0.dp, 14.dp), alpha = 0.26f)
    else Shadow(8.dp, hex(0x32230F), offset = DpOffset(0.dp, 5.dp), alpha = 0.2f)
    Box(
        // The offset comes first, so taps and the card's place for TalkBack move with it.
        Modifier.offset { IntOffset(left.roundToPx(), down.roundToPx()) }.then(modifier).size(width, height)
            .dropShadow(shape, shadow).clip(shape).background(hex(card.color))
            .border(1.dp, Color.White.copy(alpha = 0.1f * square), shape),
    ) {
        if (picture != null) {
            // Some pictures have up to 4 of their 1440 pixels left ivory at an edge; a 2% zoom keeps that out of sight.
            Image(
                picture, null,
                Modifier.fillMaxSize().graphicsLayer { alpha = shown; scaleX = 1.02f; scaleY = 1.02f; transformOrigin = TransformOrigin(0.5f, 0f) },
                alignment = Alignment.TopCenter, contentScale = ContentScale.Crop,
            )
        } else {
            Text(card.name, Modifier.padding(18.dp).graphicsLayer { alpha = shown }, style = Type.headline, color = Color.White.copy(alpha = 0.85f))
        }
        if (square > 0f) Square(card, Modifier.fillMaxSize().graphicsLayer { alpha = square }.background(hex(card.color)))
    }
}

/** A card below the large one: its symbol at the top, its name and when it is said at the bottom. */
@Composable
private fun Square(card: WalletCard, modifier: Modifier) =
    Column(modifier.padding(start = 13.dp, end = 11.dp, top = 11.dp, bottom = 9.dp)) {
        WalletSymbols.of(card.id)?.let { Icon(it, null, Modifier.size(23.dp), tint = Color.White) }
        Spacer(Modifier.weight(1f))
        Text(
            card.name, style = Type.callout.bold().copy(lineHeight = 21.sp), color = Color.White,
            maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis,
        )
        Text(
            card.whenSaid, style = Type.footnote.copy(lineHeight = 17.sp), color = Color.White,
            maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis,
        )
    }

@Composable
private fun Foot(count: Int) = Column(
    Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 12.dp), horizontalAlignment = Alignment.CenterHorizontally,
) {
    Text(
        // D243: the panel may hide some.
        if (count == 7) tr("7 بطاقات من أذكار اليوم والليلة") else tr("بطاقات من أذكار اليوم والليلة"), Modifier.heightIn(min = 30.dp).wrapContentHeight(Alignment.CenterVertically),
        style = Type.subheadline, color = Horizon.muted, textAlign = TextAlign.Center,
    )
    ComingSoon()
}

/** In the place of «Add to Wallet», until Google Wallet passes exist. Not a button. */
@Composable
private fun ComingSoon() = Row(
    Modifier.fillMaxWidth().background(Horizon.soft, RoundedCornerShape(12.dp)).heightIn(min = 50.dp).padding(horizontal = 12.dp, vertical = 8.dp),
    Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
) {
    Icon(Icons.Rounded.Wallet, null, Modifier.size(20.dp), tint = Horizon.ink)
    Text(tr("الإضافة إلى محفظة Google قريبًا"), style = Type.subheadline.semibold(), color = Horizon.ink)
}

/** The design's line symbols for the seven cards, on a 24-point grid with a 2-point stroke. */
private object WalletSymbols {
    private val paths = mapOf(
        "kursi" to listOf("M12 6.5C9.5 4.8 6.5 4.5 3.5 5v13c3-.5 6-.2 8.5 1.5 2.5-1.7 5.5-2 8.5-1.5V5c-3-.5-6-.2-8.5 1.5zM12 6.5v13"),
        "morning" to listOf("M8 12a4 4 0 1 0 8 0a4 4 0 1 0-8 0", "M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6L7 7M17 17l1.4 1.4M18.4 5.6L17 7M7 17l-1.4 1.4"),
        "evening" to listOf("M3 18h18M6.5 18a5.5 5.5 0 0 1 11 0M12 5v4M9.5 6.8L12 9.3l2.5-2.5M4.5 11.5l1.3 1.2M19.5 11.5l-1.3 1.2M8 21.5h8"),
        "travel" to listOf("M10.5 13.5L3.5 11l1.7-1.5 7 .6L17 5.3c1-1 2.6-1.3 3.2-.8.5.6.2 2.2-.8 3.2l-4.8 4.8.6 7-1.5 1.7-2.5-7-3.2 3.2.2 2.1-1.2 1-1.2-3-3-1.2 1-1.2 2.1.2z"),
        "sleep" to listOf("M14.5 3.5a8.5 8.5 0 1 0 6 11.5 7 7 0 0 1-6-11.5z"),
        "home" to listOf("M13 4H6v16h7M10 12h10M16.5 8.5L20 12l-3.5 3.5"),
        "qadr" to listOf("M11 5.5a7 7 0 1 0 5.5 10.5A6 6 0 0 1 11 5.5zM17.5 4v4M15.5 6h4M19.5 11v2.5M18.2 12.3h2.6"),
    )
    private val built = mutableMapOf<String, ImageVector>()

    fun of(id: String): ImageVector? = built[id] ?: paths[id]?.let { data ->
        ImageVector.Builder("wallet.$id", 24.dp, 24.dp, 24f, 24f).apply {
            for (d in data) addPath(
                addPathNodes(d), fill = null, stroke = SolidColor(Color.White), strokeLineWidth = 2f,
                strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round,
            )
        }.build().also { built[id] = it }
    }
}
