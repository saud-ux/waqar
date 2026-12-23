package com.saudux.waqar.ui.more

import android.graphics.BitmapFactory
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.Wallet
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Brush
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
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInParent
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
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
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant
import kotlin.math.roundToInt

/**
 * Design ب٢ «الرزمة المحسّنة» (file 100, owner, 2026-12-23), in the place of D225 «و»; D187 otherwise unchanged,
 * and laid out as on the iPhone. At the top, a chip. The other cards are a tight pile of strips (symbol, name, when it
 * is said), and under the pile, in the same stack, the open card is whole: its picture, when it is said, and «قريبًا»
 * where the iPhone has Apple's button. Google Wallet passes are not there yet, so the strips carry no «+» or tick, and
 * the chip says how many cards there are where the iPhone says how many Wallet holds. The first open card is the one
 * for this moment. A tap on a strip lifts it a little, moves it down and opens it, while the open card joins the pile;
 * the page scrolls to it, and its picture shows once it has landed. Under the stack, «اعرضها كلها» lays them all out
 * whole and «رصّها» stacks them again.
 */
@Composable
fun WalletCardsScreen() {
    val context = LocalContext.current
    // D243: the panel's list (`wallet_cards`), followed while the page is open.
    val shown = WalletPasses.shown(RemoteConfig.config.raw)
    val moment = remember { TimedAdhkar.at(Instant.now(), WidgetSnapshot.parse(context.waqar.prefs.widgetSnapshot.value)) }
    var openId by remember { mutableStateOf(WalletPasses.suggestion(moment, shown).id) }
    // When the panel hides the open card, the one for this moment (or the first) is open instead.
    val open = shown.firstOrNull { it.id == openId } ?: WalletPasses.suggestion(moment, shown)
    // «اعرضها كلها»: every card whole, one under the other.
    var spread by remember { mutableStateOf(false) }
    // The strip the last tap opened from the pile: it lifts first, and its picture shows once it has landed.
    var picked by remember { mutableStateOf<String?>(null) }
    // Each tap that stacks the cards scrolls the page to the open one.
    var taps by remember { mutableIntStateOf(0) }
    var stackTop by remember { mutableIntStateOf(0) }
    val scroll = rememberScrollState()
    val density = LocalDensity.current
    val pictures = remember { mutableStateMapOf<String, ImageBitmap>() }
    LaunchedEffect(Unit) {
        WalletPasses.pictures(context.cacheDir) { id, bytes -> BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.let { pictures[id] = it.asImageBitmap() } }
    }
    LaunchedEffect(taps) {
        if (taps > 0) {
            // A little of the pile stays above the open card.
            val target = stackTop + with(density) { (STEP * (shown.size - 1) - 150).dp.roundToPx() }
            scroll.animateScrollTo(target.coerceAtLeast(0), if (motionAllowed) tween<Float>(500) else snap<Float>())
        }
    }
    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        WaqarTopBar(tr("بطاقات المحفظة"))
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(scroll).padding(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 24.dp)) {
            // D243: the panel may hide some.
            Chip(if (shown.size == 7) tr("7 بطاقات من أذكار اليوم والليلة") else tr("بطاقات من أذكار اليوم والليلة"))
            Spacer(Modifier.height(12.dp))
            Stack(shown, open, spread, picked, taps, pictures, Modifier.onGloballyPositioned { stackTop = it.positionInParent().y.roundToInt() }) { card ->
                // The open card itself does nothing; when they are spread, any card stacks them with that one open.
                if (spread || card.id != open.id) {
                    picked = if (spread) null else card.id
                    openId = card.id
                    spread = false
                    taps++
                }
            }
            SpreadButton(spread) {
                picked = null
                spread = !spread
                if (!spread) taps++
            }
        }
    }
}

/** A strip's height in the pile, and how far each one sits under the one before it. */
private const val PEEK = 66
private const val STEP = 54
/** Under the open card's picture: when it is said, and its button. */
private const val FOOT = 100
/** Between the cards when they are all laid out. */
private const val GAP = 14
/** How long a tapped strip lifts before it moves. */
private const val LIFT = 140

private class Place(val card: WalletCard, val y: Dp, val height: Dp, val whole: Boolean, val z: Float)

@Composable
private fun Stack(
    cards: List<WalletCard>, open: WalletCard, spread: Boolean, picked: String?, taps: Int, pictures: Map<String, ImageBitmap>, modifier: Modifier,
    onTap: (WalletCard) -> Unit,
) = BoxWithConstraints(modifier.fillMaxWidth()) {
    val width = maxWidth
    val pictureHeight = width * (452f / 720f)
    val full = pictureHeight + FOOT.dp
    // The pile in the panel's order, then the open card under it; or all of them whole when spread.
    var y = 0.dp
    val places = (cards.filter { it.id != open.id } + open).mapIndexed { index, card ->
        val isOpen = card.id == open.id
        val whole = spread || isOpen
        Place(card, y, if (whole) full else PEEK.dp, whole, if (isOpen) 20f else index.toFloat()).also {
            y += if (spread) full + GAP.dp else if (isOpen) full else STEP.dp
        }
    }
    val wait = if (picked != null) LIFT else 0
    val total by animateDpAsState(places.maxOfOrNull { it.y + it.height } ?: 0.dp, glide(wait), label = "stack")
    Box(Modifier.fillMaxWidth().height(total)) {
        for (place in places) {
            key(place.card.id) {
                StackCard(
                    place, pictures[place.card.id], front = place.card.id == open.id && !spread, width, pictureHeight, wait,
                    lift = if (place.card.id == picked) taps else 0, arriving = place.card.id == picked, onTap,
                )
            }
        }
    }
}

/** CSS's cubic-bezier(.32,.9,.3,1) over 0.62 s, as in the design. Nothing moves when animations are off. */
private fun glide(wait: Int): FiniteAnimationSpec<Dp> =
    if (motionAllowed) tween(620, delayMillis = wait, easing = CubicBezierEasing(0.32f, 0.9f, 0.3f, 1f)) else snap()
private fun fade(millis: Int, wait: Int = 0): FiniteAnimationSpec<Float> = if (motionAllowed) tween(millis, delayMillis = wait) else snap()

/**
 * One card: its strip or picture on top, and under it when it is said and «قريبًا», which show only when the card is
 * whole. A soft shine on it, and a shadow over the strip above it so the pile reads as stacked.
 */
@Composable
private fun StackCard(
    place: Place, picture: ImageBitmap?, front: Boolean, width: Dp, pictureHeight: Dp, wait: Int, lift: Int, arriving: Boolean,
    onTap: (WalletCard) -> Unit,
) {
    val card = place.card
    val tap by rememberUpdatedState(onTap)
    val top by animateDpAsState(place.y, glide(wait), label = "y")
    val height by animateDpAsState(place.height, glide(wait), label = "height")
    // A card that has just come down from the pile shows its picture once it has landed.
    val body by animateFloatAsState(
        if (place.whole) 1f else 0f, if (!place.whole) fade(200) else fade(350, if (arriving) LIFT + 520 else 120), label = "body",
    )
    val scale = remember { Animatable(1f) }
    LaunchedEffect(lift) {
        if (lift > 0 && motionAllowed) {
            scale.animateTo(1.025f, tween(LIFT))
            scale.animateTo(1f, tween(260))
        } else {
            scale.snapTo(1f)
        }
    }
    val shape = RoundedCornerShape(width * 0.07f)
    val brown = hex(0x32230F)
    val up = Shadow(8.dp, Color.Black, offset = DpOffset(0.dp, (-4).dp), alpha = if (place.whole && !front) 0f else 0.3f)
    val down = when {
        front -> Shadow(18.dp, brown, offset = DpOffset(0.dp, 14.dp), alpha = 0.32f)
        place.whole -> Shadow(15.dp, brown, offset = DpOffset(0.dp, 12.dp), alpha = 0.26f)
        else -> Shadow(9.dp, brown, offset = DpOffset(0.dp, 6.dp), alpha = 0.22f)
    }
    Box(
        // The offset comes first, so taps and the card's place for TalkBack move with it.
        Modifier.offset { IntOffset(0, top.roundToPx()) }.zIndex(place.z).graphicsLayer { scaleX = scale.value; scaleY = scale.value }
            .size(width, height).dropShadow(shape, up).dropShadow(shape, down).clip(shape).background(hex(card.color))
            .background(Brush.verticalGradient(0f to Color.White.copy(alpha = 0.17f), 0.38f to Color.Transparent)),
    ) {
        Column {
            Box(
                Modifier.fillMaxWidth().height(pictureHeight)
                    .pointerInput(card.id) { detectTapGestures { tap(card) } }
                    .clearAndSetSemantics {
                        contentDescription = card.name
                        if (!front) {
                            role = Role.Button
                            onClick(tr("تفتح البطاقة")) { tap(card); true }
                        }
                    },
            ) {
                // Without its picture, the strip stays on the open card.
                Strip(card, Modifier.graphicsLayer { alpha = if (picture != null) 1f - body else 1f })
                if (picture != null) {
                    // Some pictures have up to 4 of their 1440 pixels left ivory at an edge; a 2% zoom keeps that out of sight.
                    Image(
                        picture, null,
                        Modifier.fillMaxSize().graphicsLayer { alpha = body; scaleX = 1.02f; scaleY = 1.02f; transformOrigin = TransformOrigin(0.5f, 0f) },
                        alignment = Alignment.TopCenter, contentScale = ContentScale.Crop,
                    )
                }
            }
            if (place.whole || body > 0f) Foot(card, Modifier.graphicsLayer { alpha = body })
        }
    }
}

/** A card in the pile: its symbol, its name, and when it is said. */
@Composable
private fun Strip(card: WalletCard, modifier: Modifier) = Row(
    modifier.fillMaxWidth().padding(start = 18.dp, end = 14.dp, top = 10.dp), Arrangement.spacedBy(9.dp), Alignment.CenterVertically,
) {
    WalletSymbols.of(card.id)?.let { Icon(it, null, Modifier.size(26.dp), tint = Color.White) }
    Column(Modifier.weight(1f)) {
        Text(
            card.name, style = Type.callout.bold().copy(lineHeight = 21.sp), color = Color.White,
            maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis,
        )
        Text(
            card.whenSaid, style = Type.caption.copy(lineHeight = 16.sp), color = Color.White.copy(alpha = 0.78f),
            maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis,
        )
    }
}

/** Under the open card's picture: when it is said, and «قريبًا» where the iPhone has Apple's button. */
@Composable
private fun Foot(card: WalletCard, modifier: Modifier) = Column(
    modifier.fillMaxWidth().height(FOOT.dp).padding(top = 4.dp), Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally,
) {
    Text(
        card.whenSaid, Modifier.fillMaxWidth().padding(horizontal = 18.dp), style = Type.footnote, color = Color.White.copy(alpha = 0.78f),
        maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis,
    )
    ComingSoon()
}

/** In the place of «Add to Wallet», until Google Wallet passes exist. Not a button. */
@Composable
private fun ComingSoon() = Row(
    Modifier.padding(horizontal = 18.dp).dropShadow(CircleShape, Shadow(6.dp, hex(0x281E0A), offset = DpOffset(0.dp, 3.dp), alpha = 0.2f))
        .background(Horizon.card, CircleShape).heightIn(min = 46.dp).padding(horizontal = 18.dp, vertical = 8.dp),
    Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
) {
    Icon(Icons.Rounded.Wallet, null, Modifier.size(20.dp), tint = Horizon.ink)
    Text(tr("الإضافة إلى محفظة Google قريبًا"), style = Type.subheadline.semibold(), color = Horizon.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
}

/** At the top, in the iPhone's green chip: how many cards there are. */
@Composable
private fun Chip(text: String) {
    val ok = adaptive(0x0A5D4D, 0x8FD0AE)
    Row(
        Modifier.heightIn(min = 30.dp).background(adaptive(0xE6EFE8, 0x1D2C25), CircleShape).padding(horizontal = 12.dp),
        Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
    ) {
        Box(Modifier.size(7.dp).background(ok, CircleShape))
        Text(text, style = Type.footnote.bold(), color = ok)
    }
}

/** «اعرضها كلها» / «رصّها». */
@Composable
private fun SpreadButton(spread: Boolean, onClick: () -> Unit) {
    val turn by animateFloatAsState(if (spread) 180f else 0f, fade(400), label = "chevron")
    Box(Modifier.fillMaxWidth().padding(top = 16.dp), Alignment.Center) {
        Row(
            Modifier.clip(CircleShape).clickable(role = Role.Button, onClick = onClick).heightIn(min = 44.dp).padding(horizontal = 16.dp),
            Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.KeyboardArrowDown, null, Modifier.size(18.dp).rotate(turn), tint = Horizon.accent)
            Text(if (spread) tr("رصّها") else tr("اعرضها كلها"), style = Type.subheadline.bold(), color = Horizon.accent)
        }
    }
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
