package com.saudux.waqar.ui.quran

import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.awaitHorizontalTouchSlopOrCancellation
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.changedToUpIgnoreConsumed
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.input.pointer.util.addPointerInputChange
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.tr
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.sign
import kotlinx.coroutines.Job

/**
 * Turning the mushaf's pages (owner, 2027-01-01, D296, in place of D211): the page follows the finger one to one, a quick
 * flick or half the way turns it, and two pages have an empty space between them with no shadow or curl. A tap on an edge
 * still turns one page. The iPhone uses the system's own paging; these numbers were measured from it.
 */
object PageTurning {
    /** In dp, the space between two pages while they move. */
    const val GAP = 32f
    /** How a page comes to rest: no bounce, and as quick as the iPhone's. */
    private const val REST = 21.75f
    val settling = spring(dampingRatio = Spring.DampingRatioNoBouncy, stiffness = REST * REST, visibilityThreshold = 0.0005f)
    /** In widths a second, the finger's speed that turns a page by itself. */
    private const val FLICK = 0.2f
    /** In milliseconds without moving, after which the finger has stopped. */
    const val STOPPED = 70L

    /** Only a clearly sideways drag moves the page. */
    fun isSideways(dx: Float, dy: Float): Boolean = abs(dx) > abs(dy) * 1.35f

    /** Which page a lifted finger leaves: 1 the next, -1 the one before, 0 the same. [moved] is in pages, [speed] in widths a second. */
    fun target(moved: Float, speed: Float): Int = when {
        speed > FLICK -> 1
        speed < -FLICK -> -1
        else -> moved.roundToInt().coerceIn(-1, 1)
    }

    /** At the first and last page there is nothing to turn to; the page only gives, less and less. */
    fun give(moved: Float): Float = (1 - 1 / (abs(moved) * 0.55f + 1)) * sign(moved)

    /** The finger's way that gave [given], so a page caught while it comes back does not jump. */
    fun taken(given: Float): Float = abs(given).coerceAtMost(0.9f).let { it / (1 - it) / 0.55f } * sign(given)
}

/** How far the pages have moved from the open one's place, in pages: above 0 the next page comes in from the left. */
class PageRoll {
    var moved by mutableFloatStateOf(0f)
    /** The page coming to rest, if one is. */
    var settling: Job? = null
    /** Under a finger too: another finger on an edge must not turn a page then. */
    val isMoving: Boolean get() = moved != 0f || settling?.isActive == true
}

/**
 * Follows a sideways drag. [onTouch] says whether the finger took hold of a page that was still moving: that touch is never
 * a tap. [onDrag] gets the finger's way in pixels since the drag began, and [onEnd] its speed in pixels a second.
 */
fun Modifier.pagePull(onTouch: () -> Boolean, onStart: () -> Unit, onDrag: (way: Float, width: Int) -> Unit, onEnd: (speed: Float, width: Int) -> Unit): Modifier =
    pointerInput(Unit) {
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            val caught = onTouch()
            if (caught) down.consume()
            // The same touch again, once the page under it has seen it: the drag is looked for after it.
            awaitFirstDown(requireUnconsumed = false)
            val tracker = VelocityTracker().apply { addPointerInputChange(down) }
            var isPulling = false
            var speed = 0f
            try {
                val drag = awaitHorizontalTouchSlopOrCancellation(down.id) { change, _ ->
                    val way = change.position - down.position
                    if (caught || PageTurning.isSideways(way.x, way.y)) { isPulling = true; change.consume() }
                }
                if (drag == null || !isPulling) return@awaitEachGesture
                onStart()
                tracker.addPointerInputChange(drag)
                var moved = drag.uptimeMillis
                while (true) {
                    val change = awaitPointerEvent().changes.firstOrNull { it.id == drag.id } ?: break
                    if (change.changedToUpIgnoreConsumed()) {
                        // A finger that stopped before it was lifted has no speed, nor one the phone took for its own back gesture.
                        if (!change.isConsumed && change.uptimeMillis - moved <= PageTurning.STOPPED) speed = tracker.calculateVelocity().x
                        break
                    }
                    if (change.isConsumed) break
                    if (change.positionChange().x != 0f) moved = change.uptimeMillis
                    tracker.addPointerInputChange(change)
                    onDrag(change.position.x - drag.position.x, size.width)
                    change.consume()
                }
            } finally {
                if (isPulling || caught) onEnd(speed, size.width)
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
