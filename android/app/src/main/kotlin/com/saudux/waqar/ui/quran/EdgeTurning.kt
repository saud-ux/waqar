package com.saudux.waqar.ui.quran

import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.awaitHorizontalTouchSlopOrCancellation
import androidx.compose.foundation.gestures.horizontalDrag
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.tr
import kotlin.math.abs
import kotlin.math.exp

/**
 * Turning a page at its edge, quick to answer (owner, 2026-12-19, option «و» with «سريع»): a tap on the edge
 * turns it, or a pull of a fifth of the screen. Speed alone never turns a page. The numbers are the iPhone's.
 */
object EdgePull {
    /** Milliseconds a page takes to settle. */
    const val SETTLING = 270
    /** The share of the screen's width that turns a page. */
    private const val REACH = 0.2f

    /** Only a clearly sideways drag pulls the page. */
    fun isSideways(dx: Float, dy: Float): Boolean = abs(dx) > abs(dy) * 1.35f

    /** How complete the pull is, from the finger's way after the drag began: 1 or more turns the page. */
    fun filled(way: Float, forward: Boolean, width: Int): Float =
        if (width <= 0) 0f else (if (forward) way else -way).coerceAtLeast(0f) / (width * REACH)

    /** How far the page follows, as a share of the width: it resists until the finger lifts. */
    fun shift(filled: Float): Float = 0.12f * (1 - exp(-1.6f * filled.coerceIn(0f, 1f)))

    /** At the first and last page there is nothing to turn to; the page only gives a little. */
    fun give(filled: Float, width: Float): Float = if (width <= 0f) 0f else 26f / width * (1 - exp(-3 * filled.coerceAtLeast(0f) * REACH))
}

/** A page on its way. Forward pages come in from the left, as in a mushaf. [to] is null when there is nothing on that side. */
class PageTurn(val from: Leaf, val to: Leaf?, val forward: Boolean) {
    val leaves: List<Leaf> = listOfNotNull(from, to)
    /** 0 shows the page that was open, 1 the one it turns to. */
    var shift by mutableFloatStateOf(0f)
    var filled by mutableFloatStateOf(0f)

    /** Where a page is now, in widths from its place. */
    fun placeOf(leaf: Leaf): Float = (if (leaf == from) shift else shift - 1) * (if (forward) 1 else -1)
}

/** Tells about a sideways drag. [onStart] answers with the turn it began, or null when none may begin now. */
fun Modifier.pagePull(onStart: (forward: Boolean) -> PageTurn?, onPull: (PageTurn, filled: Float, widthInDp: Float) -> Unit, onEnd: (PageTurn, isCancelled: Boolean) -> Unit): Modifier =
    pointerInput(Unit) {
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false)
            var isSideways = false
            val drag = awaitHorizontalTouchSlopOrCancellation(down.id) { change, _ ->
                val way = change.position - down.position
                isSideways = EdgePull.isSideways(way.x, way.y)
                if (isSideways) change.consume()
            } ?: return@awaitEachGesture
            if (!isSideways) return@awaitEachGesture
            val turn = onStart(drag.position.x > down.position.x) ?: return@awaitEachGesture
            var isLifted = false
            try {
                isLifted = horizontalDrag(drag.id) {
                    onPull(turn, EdgePull.filled(it.position.x - drag.position.x, turn.forward, size.width), size.width.toDp().value)
                    it.consume()
                }
            } finally {
                onEnd(turn, !isLifted)
            }
        }
    }

/** The invisible tap area at an edge, as tall as the page. */
@Composable
fun EdgeArea(forward: Boolean, modifier: Modifier, onTap: () -> Unit) = Box(modifier, if (forward) AbsoluteAlignment.CenterLeft else AbsoluteAlignment.CenterRight) {
    val tap by rememberUpdatedState(onTap)
    Box(
        Modifier.width(44.dp).fillMaxHeight()
            .semantics { contentDescription = if (forward) tr("الصفحة التالية") else tr("الصفحة السابقة") }
            .clickable(interactionSource = remember { MutableInteractionSource() }, indication = null, role = Role.Button) { tap() },
    )
}
