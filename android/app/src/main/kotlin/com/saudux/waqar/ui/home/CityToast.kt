package com.saudux.waqar.ui.home

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.WaqarPalette
import kotlinx.coroutines.delay

/** D237: «صارت المواقيت حسب …» for a moment after a city is chosen, once the sheet has gone down. */
@Composable
internal fun CityToast(session: WaqarSession, modifier: Modifier = Modifier) {
    val choices = session.cityChoiceCount
    var seen by remember { mutableIntStateOf(choices) }
    var name by remember { mutableStateOf("") }
    var shown by remember { mutableStateOf(false) }
    LaunchedEffect(choices) {
        if (choices == seen) return@LaunchedEffect
        seen = choices
        name = session.manualCity?.displayName ?: return@LaunchedEffect
        delay(500)
        shown = true
        delay(2_600)
        shown = false
    }
    AnimatedVisibility(
        shown, modifier.padding(start = 20.dp, end = 20.dp, bottom = 16.dp),
        enter = slideInVertically(tween(450)) { it } + fadeIn(tween(300)),
        exit = slideOutVertically(tween(350)) { it } + fadeOut(tween(300)),
    ) {
        val forest = WaqarPalette.forest
        Row(
            Modifier.softShadow(CircleShape, WaqarPalette.forestDeep.copy(alpha = 0.35f), 12.dp, 10.dp).background(forest, CircleShape)
                .padding(horizontal = 16.dp, vertical = 9.dp).semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite },
            Arrangement.spacedBy(7.dp), Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.Check, null, Modifier.size(15.dp), tint = Color.White)
            Text(tr("أصبحت المواقيت حسب {}", name), style = text(12.5, FontWeight.Bold), color = Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}
