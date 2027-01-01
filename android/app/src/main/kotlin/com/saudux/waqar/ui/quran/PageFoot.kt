package com.saudux.waqar.ui.quran

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.saudux.waqar.ui.Type

/**
 * Under the page and moving with it (D296, in place of D213): the page's number in its gold border, in the
 * middle. The reader's buttons take its place while they show (D297). A screen reader has the number in the line above the page.
 */
@Composable
fun BoxScope.PageFoot(label: String, isShown: Boolean) {
    val colours = ReaderInk.current
    val shown by animateFloatAsState(if (isShown) 1f else 0f, tween(220), label = "number")
    Box(Modifier.align(Alignment.BottomCenter).fillMaxWidth().height(MushafPages.BAND.dp).graphicsLayer { alpha = shown }.clearAndSetSemantics {}, Alignment.Center) {
        Box(Modifier.widthIn(min = 54.dp).height(26.dp).background(colours.card, CircleShape).border(1.5.dp, colours.gold, CircleShape).padding(horizontal = 12.dp), Alignment.Center) {
            Text(label, style = Type.time(15, FontWeight.Bold).copy(fontSize = with(LocalDensity.current) { 15.dp.toSp() }), color = colours.pillInk, maxLines = 1, softWrap = false)
        }
    }
}
