package com.saudux.waqar.ui.quran

import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.absoluteOffset
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.more.motionAllowed
import kotlinx.coroutines.delay

/**
 * The number under the page while it changes (owner, 2026-12-19, choice «ج»): it grows, and gold wipes the old
 * number away from the side the new page comes from. It stays large for a moment, then goes back to its place.
 */
class PageNumber {
    /** The numbers that change, or null when the number of the open page is simply shown. */
    var change by mutableStateOf<Change?>(null)
        private set
    /** How much of the new number shows, and how far the number has grown: 0 to 1. */
    var shown by mutableFloatStateOf(0f)
        private set
    var grown by mutableFloatStateOf(0f)
        private set

    data class Change(val from: String, val to: String, val forward: Boolean)

    fun begin(from: String, to: String, forward: Boolean) { change = Change(from, to, forward); shown = 0f; grown = 0f }

    /** The finger leads it; only a pull that will turn the page shows the whole new number. */
    fun follow(filled: Float) {
        shown = if (filled >= 1f) 1f else filled.coerceAtLeast(0f) * 0.94f
        grown = (filled * 1.7f).coerceIn(0f, 1f).let { it * it * (3 - 2 * it) }
    }

    /** After the finger lifts or an arrow is tapped. A new turn may cancel it at any point. */
    suspend fun finish(turns: Boolean) {
        val mine = change ?: return
        if (turns) { move(240, 1f, 1f); delay(STAYS); move(260, 1f, 0f) } else move(220, 0f, 0f)
        if (change === mine) change = null
    }

    private suspend fun move(time: Int, show: Float, grow: Float) {
        val (fromShow, fromGrow) = shown to grown
        if (motionAllowed) animate(0f, 1f, animationSpec = tween(time, easing = LinearOutSlowInEasing)) { at, _ ->
            shown = fromShow + (show - fromShow) * at; grown = fromGrow + (grow - fromGrow) * at
        }
        shown = show; grown = grow
    }

    private companion object { const val STAYS = 700L }
}

/** Under the page: its number between the two arrows. The edges themselves stay empty. */
@Composable
fun BoxScope.PageFoot(label: String, number: PageNumber, hasNext: Boolean, hasPrevious: Boolean, onTurn: (forward: Boolean) -> Unit) {
    val change = number.change
    // A page on several screens has «42 · 1/2» for its number, which needs more room.
    val isWide = maxOf(label.length, change?.from?.length ?: 0, change?.to?.length ?: 0) > 3
    val turn by rememberUpdatedState(onTurn)
    val colours = ReaderInk.current
    val gold = colours.gold
    Box(Modifier.align(Alignment.BottomCenter).fillMaxWidth().height(MushafPages.BAND.dp).background(colours.page).clearAndSetSemantics {})
    for (forward in listOf(true, false)) if (if (forward) hasNext else hasPrevious) Box(
        // A screen reader has the edges for this, so the arrows are only for fingers.
        Modifier.align(Alignment.BottomCenter).absoluteOffset(x = (if (isWide) 108 else 80).dp * if (forward) -1 else 1).size(54.dp, 44.dp)
            .clearAndSetSemantics {}.pointerInput(forward) { detectTapGestures { turn(forward) } },
    ) {
        Canvas(Modifier.align(Alignment.BottomCenter).fillMaxWidth().height(MushafPages.BAND.dp)) {
            val x = 3.5.dp.toPx() * if (forward) 1 else -1
            val y = 7.dp.toPx()
            drawPath(Path().apply { moveTo(center.x + x, center.y - y); lineTo(center.x - x, center.y); lineTo(center.x + x, center.y + y) },
                gold, style = Stroke(2.2.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round))
        }
    }
    // Laid out at its large size and drawn small at rest, so it stays sharp as it grows.
    Box(
        Modifier.align(Alignment.BottomCenter).offset(y = (LARGE / 2 - MushafPages.BAND / 2).dp).size((if (isWide) 168 else 104).dp, LARGE.dp).clearAndSetSemantics {}
            .graphicsLayer {
                scaleX = 0.5f + 0.5f * number.grown; scaleY = scaleX
                translationY = -24.dp.toPx() * number.grown
                shadowElevation = 8.dp.toPx() * number.grown; shape = CircleShape
            },
    ) {
        Figure(change?.from ?: label, colours.pillInk, gold, Modifier.background(colours.card, CircleShape))
        if (change != null) Figure(change.to, colours.onGold, gold, Modifier.drawWithContent {
            val part = size.width * number.shown
            clipRect(left = if (change.forward) 0f else size.width - part, right = if (change.forward) part else size.width) { this@drawWithContent.drawContent() }
        }.background(gold, CircleShape))
    }
}

private const val LARGE = 48f

@Composable
private fun Figure(text: String, color: Color, edge: Color, modifier: Modifier) = Box(modifier.fillMaxSize().clip(CircleShape).border(1.5.dp, edge, CircleShape), Alignment.Center) {
    val size = if (text.length > 3) 26 else 32
    Text(text, style = Type.time(size, FontWeight.Bold).copy(fontSize = with(LocalDensity.current) { size.dp.toSp() }), color = color, maxLines = 1, softWrap = false)
}
