package com.saudux.waqar.ui.quran

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PageSize
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import kotlin.math.abs

/** The space one page or one reciter takes on the shelf. */
internal val shelfItem = 230.dp

/** «الرف» (owner, 2026-12-20): what is in the middle stands forward; its neighbours wait at its sides. */
@Composable
internal fun Shelf(state: PagerState, key: (Int) -> Any, item: @Composable (Int) -> Unit) = BoxWithConstraints(Modifier.fillMaxWidth()) {
    HorizontalPager(
        state, contentPadding = PaddingValues(horizontal = ((maxWidth - shelfItem) / 2).coerceAtLeast(0.dp)), pageSize = PageSize.Fixed(shelfItem),
        beyondViewportPageCount = 1, key = key,
    ) { index ->
        Box(Modifier.fillMaxWidth().graphicsLayer {
            val away = abs(state.currentPage - index + state.currentPageOffsetFraction).coerceAtMost(1f)
            scaleX = 1 - 0.16f * away; scaleY = scaleX; alpha = 1 - 0.35f * away
        }, Alignment.Center) { item(index) }
    }
}

/** Where the shelf stands: one dot for each, up to the [MOST] that fit. */
@Composable
internal fun ShelfDots(count: Int, at: Int) = Row(
    Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 16.dp).clearAndSetSemantics {}, Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
) {
    val first = (at - MOST / 2).coerceIn(0, (count - MOST).coerceAtLeast(0))
    for (index in first until minOf(count, first + MOST)) {
        val on = index == at
        Box(Modifier.size(7.dp).graphicsLayer { if (on) { scaleX = 1.35f; scaleY = 1.35f } }.background(if (on) Horizon.gold else Horizon.muted.copy(alpha = 0.3f), CircleShape))
    }
}

private const val MOST = 11

/** The name under the shelf and one line about it. */
@Composable
internal fun ShelfCaption(title: String, detail: String) = Column(Modifier.fillMaxWidth().padding(horizontal = 20.dp), horizontalAlignment = Alignment.CenterHorizontally) {
    Text(title, style = Type.title.bold().copy(fontSize = 25.sp), color = Horizon.ink, textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis)
    Text(detail, style = Type.subheadline, color = Horizon.muted, textAlign = TextAlign.Center)
}

/** The page's one main button. */
@Composable
internal fun ShelfButton(text: String, icon: ImageVector? = null, onClick: () -> Unit) = Box(Modifier.fillMaxWidth().padding(horizontal = 20.dp), Alignment.Center) {
    Row(
        Modifier.clip(CircleShape).background(Horizon.accent).clickable(role = Role.Button, onClick = onClick).heightIn(min = 52.dp).widthIn(min = 150.dp).padding(horizontal = 30.dp),
        Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
    ) {
        if (icon != null) Icon(icon, null, Modifier.size(22.dp), tint = Horizon.onAccent)
        Text(text, style = Type.body.bold(), color = Horizon.onAccent)
    }
}

internal class ShelfTool(val title: String, val icon: ImageVector, val badge: Int = 0, val onClick: () -> Unit)

/** The round buttons at the foot of the page. */
@Composable
internal fun ShelfTools(tools: List<ShelfTool>) = Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp), Arrangement.SpaceEvenly) {
    for (tool in tools) Column(
        Modifier.weight(1f).clip(corners(20.dp)).clickable(role = Role.Button, onClick = tool.onClick).padding(vertical = 6.dp),
        Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally,
    ) {
        Box {
            val shade = Horizon.shadow.copy(alpha = 0.3f)
            Box(Modifier.size(56.dp).shadow(5.dp, CircleShape, ambientColor = shade, spotColor = shade).background(Horizon.card, CircleShape), Alignment.Center) {
                Icon(tool.icon, null, Modifier.size(25.dp), tint = Horizon.accent)
            }
            if (tool.badge > 0) Box(Modifier.align(Alignment.TopEnd).offset(x = 5.dp, y = (-4).dp).widthIn(min = 22.dp).heightIn(min = 22.dp).background(hex(0x8A6224), CircleShape).padding(horizontal = 5.dp), Alignment.Center) {
                Text("${tool.badge}", style = Type.caption.bold(), color = Color.White)
            }
        }
        Text(tool.title, style = Type.footnote.semibold(), color = Horizon.ink, textAlign = TextAlign.Center)
    }
}

/** «التلاوات · القراءة» beside the page's title. */
@Composable
internal fun ModeSwitch(choices: List<Pair<String, ImageVector>>, chosen: Int, onChoose: (Int) -> Unit) {
    val shade = Horizon.shadow.copy(alpha = 0.3f)
    Row(Modifier.shadow(4.dp, CircleShape, ambientColor = shade, spotColor = shade).background(Horizon.card, CircleShape).padding(3.dp)) {
        choices.forEachIndexed { index, (title, icon) ->
            val on = index == chosen
            Box(
                Modifier.size(52.dp, 46.dp).clip(CircleShape).background(if (on) Horizon.accent else Color.Transparent)
                    .selectable(on, role = Role.Tab) { onChoose(index) }.semantics { contentDescription = title },
                Alignment.Center,
            ) { Icon(icon, null, Modifier.size(24.dp), tint = if (on) Horizon.onAccent else Horizon.muted) }
        }
    }
}

/** The pages drawn small. The text is the reader's own, laid out once for a page of this shape and then scaled. */
internal fun smallPages(quran: QuranStore, ink: MushafInk) = MushafPages(quran, ink, SMALL_WIDTH, SMALL_HEIGHT, 1f)

private const val SMALL_WIDTH = 400f
private const val SMALL_HEIGHT = 587f

/** A whole page of the mushaf, [width] wide, with [focus] marked. Its paper stays cream in every look. */
@Composable
internal fun MushafLeaf(pages: MushafPages, page: Int, width: Dp, modifier: Modifier = Modifier, focus: VerseKey? = null, shape: Shape = corners(9.dp)) {
    val small = width.value / SMALL_WIDTH
    Box(modifier.size(width, width * (SMALL_HEIGHT / SMALL_WIDTH)).clip(shape).background(paper).clearAndSetSemantics {}) {
        Box(Modifier.fillMaxSize().padding((9.5f * small).dp).border(0.8.dp, paperEdge, RoundedCornerShape((12 * small).dp)))
        Canvas(Modifier.fillMaxSize()) { scale(small, Offset.Zero) { drawMushaf(pages, Leaf(page), focus, SMALL_WIDTH.dp.toPx()) } }
        Text("$page", Modifier.align(Alignment.BottomCenter).padding(bottom = (14 * small).dp),
            style = Type.time(10).copy(fontSize = with(LocalDensity.current) { (13.5f * small).dp.toSp() }, lineHeight = with(LocalDensity.current) { (15 * small).dp.toSp() }), color = hex(0x8A7A58))
    }
}
