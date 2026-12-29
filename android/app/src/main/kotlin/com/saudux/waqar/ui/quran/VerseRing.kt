package com.saudux.waqar.ui.quran

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.absoluteOffset
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Bookmark
import androidx.compose.material.icons.rounded.BookmarkBorder
import androidx.compose.material.icons.automirrored.rounded.Article
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.PinDrop
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.ownHex
import com.saudux.waqar.ui.more.motionAllowed
import com.saudux.waqar.ui.semibold
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin
import kotlinx.coroutines.delay

/** From the left. «التفسير» is in the middle, at the top of the arc (D281). */
enum class VerseTool { SAVE, BOOKMARK, TAFSIR, LISTEN, COPY }

/** Where the circles stand: an arc around the finger, above it, or below it near the top. All in dp. */
object VerseRing {
    const val CIRCLE = 64f
    private const val REACH = 100f
    /** Five stand a little further out and closer together, so the outer two stay clear of the finger's line. */
    private const val WIDE_REACH = 118f
    private const val WIDE_STEP = 35.0
    /** From a circle's middle to the side of the screen, at the least. */
    private const val KEEP = CIRCLE / 2 + 4

    /** The middles of the circles, from left to right. */
    fun places(finger: Offset, width: Float, height: Float, count: Int = VerseTool.entries.size): List<Offset> {
        val wide = count > 4 && width >= 2 * (WIDE_REACH + KEEP)
        val (reach, step) = if (wide) WIDE_REACH to WIDE_STEP else REACH to 42.0
        val arc = List(count) { (-90 - step / 2 * (count - 1) + it * step) * PI / 180 }.map { Offset((reach * cos(it)).toFloat(), (reach * sin(it)).toFloat()) }
        val rise = -arc.minOf { it.y }
        val isAbove = finger.y - rise >= KEEP
        val x = between(finger.x, KEEP - arc.first().x, width - KEEP - arc.last().x)
        val y = if (isAbove) between(finger.y, KEEP + rise, height - KEEP) else between(finger.y, KEEP, height - KEEP - rise)
        return arc.map { Offset(x + it.x, if (isAbove) y + it.y else y - it.y) }
    }

    /** [most] gives way when a screen is too small for both. */
    private fun between(value: Float, least: Float, most: Float) = value.coerceAtMost(most).coerceAtLeast(least)
}

private val shade = ownHex(0x3C2A12)

/**
 * A verse's tools in circles that come out from under the finger (owner, 2026-12-19, choice «ز»).
 * [done] is the tool just used: its circle turns gold and says what happened.
 */
@Composable
fun VerseRing(finger: Offset, width: Float, height: Float, isBookmarked: Boolean, done: VerseTool?, onTool: (VerseTool) -> Unit) = Box(Modifier.fillMaxSize()) {
    // D267: the owner can take «استماع» and «نسخ» away; the others close up around the finger.
    val tools = VerseTool.entries.filter {
        when (it) {
            VerseTool.LISTEN -> RemoteConfig.config.allows(PanelFeatures.RECITATIONS) && PanelSettings.shows(PanelLook.Part.VERSE_LISTEN)
            VerseTool.COPY -> PanelSettings.shows(PanelLook.Part.VERSE_COPY)
            else -> true
        }
    }
    val places = remember(finger, width, height, tools.size) { VerseRing.places(finger, width, height, tools.size) }
    for ((index, tool) in tools.withIndex()) {
        val isDone = tool == done
        val bookmark = if (isBookmarked) Icons.Rounded.Bookmark else Icons.Rounded.BookmarkBorder
        // What is read aloud, and the shorter word in the circle.
        val (spoken, title, icon) = when (tool) {
            VerseTool.SAVE -> if (isDone) Triple(tr("حُفظ الموضع"), tr("حُفظ"), Icons.Rounded.Check) else Triple(tr("حفظ الموضع"), tr("الموضع"), Icons.Rounded.PinDrop)
            VerseTool.BOOKMARK -> if (isDone) (if (isBookmarked) tr("حُفظت") else tr("أُزيلت")).let { Triple(tr("{} العلامة", it), it, bookmark) }
                else if (isBookmarked) Triple(tr("إزالة العلامة"), tr("إزالة"), bookmark) else Triple(tr("علامة"), tr("علامة"), bookmark)
            VerseTool.TAFSIR -> Triple(tr("التفسير"), tr("التفسير"), Icons.AutoMirrored.Rounded.Article)
            VerseTool.LISTEN -> Triple(tr("استماع"), tr("استماع"), Icons.Rounded.Headphones)
            VerseTool.COPY -> if (isDone) Triple(tr("نُسخت"), tr("نُسخت"), Icons.Rounded.Check) else Triple(tr("نسخ"), tr("نسخ"), Icons.Rounded.ContentCopy)
        }
        Circle(spoken, title, icon, isDone, index, places[index], finger) { onTool(tool) }
    }
}

@Composable
private fun Circle(spoken: String, title: String, icon: ImageVector, isDone: Boolean, index: Int, place: Offset, finger: Offset, onClick: () -> Unit) {
    val out = remember { Animatable(if (motionAllowed) 0f else 1f) }
    LaunchedEffect(Unit) { if (out.value < 1f) { delay(index * 35L); out.animateTo(1f, spring(dampingRatio = 0.7f, stiffness = 500f)) } }
    val colours = ReaderInk.current
    val color = if (isDone) colours.onGold else colours.accent
    Box(Modifier.fillMaxSize(), AbsoluteAlignment.TopLeft) {
        Column(
            Modifier.absoluteOffset((place.x - VerseRing.CIRCLE / 2).dp, (place.y - VerseRing.CIRCLE / 2).dp).size(VerseRing.CIRCLE.dp)
                .graphicsLayer {
                    translationX = (finger.x - place.x).dp.toPx() * (1 - out.value)
                    translationY = (finger.y - place.y).dp.toPx() * (1 - out.value)
                    scaleX = 0.3f + 0.7f * out.value; scaleY = scaleX
                    alpha = out.value.coerceIn(0f, 1f)
                }
                .shadow(8.dp, CircleShape, ambientColor = shade, spotColor = shade).background(if (isDone) colours.mark else colours.card, CircleShape)
                .border(1.dp, if (isDone) colours.mark else colours.edge, CircleShape).clip(CircleShape)
                .clickable(role = Role.Button, onClick = onClick).semantics { contentDescription = spoken }.padding(horizontal = 7.dp),
            Arrangement.Center, Alignment.CenterHorizontally,
        ) {
            Icon(icon, null, Modifier.size(22.dp), tint = color)
            FittedText(title, Type.caption2.semibold(), color, Modifier.clearAndSetSemantics {})
        }
    }
}
