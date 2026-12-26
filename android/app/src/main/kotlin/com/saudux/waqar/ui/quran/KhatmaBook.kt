package com.saudux.waqar.ui.quran

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.ConfirmDialog
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import kotlin.math.roundToInt
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** The two pages that lie open together start with the odd one, on the right. */
private fun opening(page: Int) = if (page % 2 == 1) page else page - 1

/**
 * «الختمة» as an open mushaf (owner, 2026-12-20, look «ب»): the user ticks the pages they have read, and the leaf
 * turns when both are ticked. Reading and turning pages in the reader never counts one.
 */
@Composable
internal fun KhatmaBook(quran: QuranStore, session: WaqarSession) {
    val ink = remember { MushafInk(WaqarFonts.mushafFace()) }
    val pages = remember(quran) { smallPages(quran, ink) }
    val scope = rememberCoroutineScope()
    var right by rememberSaveable { mutableIntStateOf(opening((1..604).firstOrNull { !session.isKhatmaConfirmed(it) } ?: 604)) }
    val turn = remember { Animatable(0f) }
    var isTurning by remember { mutableStateOf(false) }
    val done = session.confirmedPages

    fun toggle(page: Int) {
        if (isTurning) return
        if (session.isKhatmaConfirmed(page)) { session.undoKhatma(page); return }
        session.confirmKhatma(page)
        if (right == 603 || !session.isKhatmaConfirmed(right) || !session.isKhatmaConfirmed(right + 1)) return
        isTurning = true
        scope.launch {
            delay(320)
            turn.animateTo(1f, tween(850, easing = CubicBezierEasing(0.45f, 0.05f, 0.3f, 1f)))
            right += 2
            isTurning = false
            turn.snapTo(0f)
        }
    }

    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
        val count = "$done"
        val line = if (done == 604) tr("تمت الختمة") else tr("{} من 604 · بقي {}", count, Arabic.pages(604 - done))
        Text(buildAnnotatedString {
            append(line)
            val at = line.indexOf(count)
            if (done < 604 && at >= 0) addStyle(SpanStyle(color = Horizon.ink, fontWeight = FontWeight.Bold, fontSize = Type.body.fontSize), at, at + count.length)
        }, style = Type.subheadline, color = if (done == 604) Horizon.ink else Horizon.muted, textAlign = TextAlign.Center)
        // A mushaf opens from the right in every language.
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
            Book(pages, right, done / 604f, turn.value.takeIf { isTurning }, ::toggle)
            Row(Modifier.fillMaxWidth().widthIn(max = 338.dp).padding(top = 24.dp), Arrangement.SpaceAround) {
                for (page in listOf(right, right + 1)) Tick(page, session.isKhatmaConfirmed(page)) { toggle(page) }
            }
            Row(Modifier.fillMaxWidth().padding(top = 16.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                Arrow(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, tr("الصفحتان السابقتان"), right > 1) { if (!isTurning) right = (right - 2).coerceAtLeast(1) }
                Text(tr("علّم الصفحة التي قرأتها"), Modifier.weight(1f), style = Type.subheadline, color = Horizon.muted, textAlign = TextAlign.Center)
                Arrow(Icons.AutoMirrored.Rounded.KeyboardArrowRight, tr("الصفحتان التاليتان"), right < 603) { if (!isTurning) right = (right + 2).coerceAtMost(603) }
            }
        }
    }
}

/** [read] is the part of the mushaf that lies on the right; [turned] is how far the leaf has gone, 0 to 1. */
@Composable
private fun Book(pages: MushafPages, right: Int, read: Float, turned: Float?, onTap: (Int) -> Unit) = BoxWithConstraints(Modifier.fillMaxWidth().padding(top = 18.dp), Alignment.Center) {
    val width = minOf(162.dp, (maxWidth - 26.dp) / 2)
    val height = width * (587f / 400f)
    val cover = RoundedCornerShape(13.dp)
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        Box(Modifier.shadow(12.dp, cover, clip = false, ambientColor = Horizon.shadow.copy(alpha = 0.5f), spotColor = Horizon.shadow.copy(alpha = 0.6f)).background(hex(0x2B5A3C), cover).padding(start = 6.dp, end = 6.dp, top = 5.dp, bottom = 8.dp)) {
            Box(Modifier.size(width * 2 + 14.dp, height)) {
                Edges((4 + 9 * (1 - read)).roundToInt().dp, Modifier.align(Alignment.CenterStart), RoundedCornerShape(topStart = 8.dp, bottomStart = 8.dp))
                Edges((4 + 9 * read).roundToInt().dp, Modifier.align(Alignment.CenterEnd), RoundedCornerShape(topEnd = 8.dp, bottomEnd = 8.dp))
                val under = if (turned != null && right + 3 <= 604) right + 3 else right + 1
                Side(pages, under, width, isRight = false, Modifier.offset(x = 7.dp).quietTap { onTap(right + 1) })
                Side(pages, right, width, isRight = true, Modifier.offset(x = 7.dp + width).quietTap { onTap(right) })
                if (turned != null) Box(Modifier.offset(x = 7.dp).graphicsLayer {
                    transformOrigin = TransformOrigin(1f, 0.5f)
                    cameraDistance = 22f
                    rotationY = 180 * turned
                }) {
                    if (turned < 0.5f) Side(pages, right + 1, width, isRight = false)
                    // The back of the leaf: the next right page, seen the right way round once it has turned.
                    else Box(Modifier.graphicsLayer { scaleX = -1f }) { Side(pages, right + 2, width, isRight = true) }
                }
            }
        }
    }
}

/** The book is for the eye and the finger; a screen reader has the two ticks under it. */
private fun Modifier.quietTap(onTap: () -> Unit) = clearAndSetSemantics {}.clickable(null, null, onClick = onTap)

@Composable
private fun Side(pages: MushafPages, page: Int, width: Dp, isRight: Boolean, modifier: Modifier = Modifier) = MushafLeaf(
    pages, page, width,
    modifier.drawWithContent {
        drawContent()
        val deep = 12.dp.toPx()
        val shade = hex(0x5A461E).copy(alpha = 0.22f)
        if (isRight) drawRect(Brush.horizontalGradient(listOf(shade, Color.Transparent), 0f, deep), size = size.copy(width = deep))
        else drawRect(Brush.horizontalGradient(listOf(Color.Transparent, shade), size.width - deep, size.width), Offset(size.width - deep, 0f), size.copy(width = deep))
    },
    shape = if (isRight) RoundedCornerShape(topEnd = 7.dp, bottomEnd = 7.dp) else RoundedCornerShape(topStart = 7.dp, bottomStart = 7.dp),
)

/** The other pages under the open two: thicker on the side that has more of them. */
@Composable
private fun Edges(width: Dp, modifier: Modifier, shape: RoundedCornerShape) = Box(modifier.width(width).fillMaxHeight().clip(shape).background(paper).drawBehind {
    val step = 2.4.dp.toPx()
    var x = 0f
    while (x < size.width) { drawRect(hex(0xDCCDA6), Offset(x, 0f), size.copy(width = 1.dp.toPx())); x += step }
})

@Composable
private fun Tick(page: Int, isDone: Boolean, onToggle: () -> Unit) = Row(
    Modifier.clip(CircleShape).background(Horizon.card).toggleable(isDone, role = Role.Checkbox) { onToggle() }.heightIn(min = 48.dp).widthIn(min = 124.dp)
        .semantics { contentDescription = tr("الصفحة {}", page) }.padding(horizontal = 18.dp),
    Arrangement.spacedBy(9.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
) {
    val ring = if (isDone) Modifier.background(hex(0xB5873F), CircleShape) else Modifier.background(Horizon.muted.copy(alpha = 0.45f), CircleShape).padding(2.dp).background(Horizon.card, CircleShape)
    Box(Modifier.size(26.dp).then(ring), Alignment.Center) { if (isDone) Icon(Icons.Rounded.Check, null, Modifier.size(18.dp), tint = Color.White) }
    Text("$page", Modifier.clearAndSetSemantics {}, style = Type.body.bold(), color = Horizon.ink)
}

/** Steps once for a tap, and keeps stepping while it is held. */
@Composable
private fun Arrow(icon: ImageVector, description: String, isEnabled: Boolean, onStep: () -> Unit) {
    val touches = remember { MutableInteractionSource() }
    val isPressed by touches.collectIsPressedAsState()
    val step by rememberUpdatedState(onStep)
    LaunchedEffect(isPressed) {
        if (!isPressed) return@LaunchedEffect
        delay(500)
        while (true) { step(); delay(90) }
    }
    IconButton(onStep, Modifier.size(50.dp).background(Horizon.card, CircleShape), enabled = isEnabled, interactionSource = touches) {
        Icon(icon, description, Modifier.size(28.dp), tint = if (isEnabled) Horizon.accent else Horizon.muted.copy(alpha = 0.4f))
    }
}

/** Asks in the reader before a page is counted, or before its tick is taken back. */
@Composable
internal fun KhatmaDialog(session: WaqarSession, page: Int, onDismiss: () -> Unit) {
    // Read once: the question must not change while the answer closes it.
    val isConfirmed = remember { session.isKhatmaConfirmed(page) }
    if (isConfirmed) ConfirmDialog(tr("التراجع عن تأكيد الصفحة {}؟", page), tr("نعم، تراجع عن التأكيد"), destructive = true, onDismiss = onDismiss) { session.undoKhatma(page) }
    else ConfirmDialog(tr("هل أتممت قراءة الصفحة {} بالفعل؟", page), tr("نعم، أتممت قراءتها"), onDismiss = onDismiss) { session.confirmKhatma(page) }
}
