package com.saudux.waqar.ui.hadith

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold

/** A source of a page's texts. [short] is seen when the card is closed; null for a reference that only the open card lists. */
internal data class Source(val text: String, val short: String? = null, val url: String? = null)

/**
 * «المصدر» at the end of a hadith's or a name's page (D292): closed until it is tapped, then it opens where it stands. The
 * sources' names stay in sight when it is closed: the texts are shown with their source beside them, as their permission says.
 */
@Composable
internal fun SourcesCard(sources: List<Source>) {
    var open by rememberSaveable { mutableStateOf(false) }
    val turn by animateFloatAsState(if (open) 180f else 0f, tween(300), label = "sources")
    val browser = LocalUriHandler.current
    val cream = hex(0xFFF9EC)
    val soft = hex(0xDFE0D6)
    val shape = corners(22.dp)
    val state = if (open) tr("مفتوح") else tr("مغلق")
    Column(Modifier.fillMaxWidth().clip(shape).background(cream.copy(alpha = 0.09f)).border(1.dp, cream.copy(alpha = 0.16f), shape)) {
        Row(
            Modifier.fillMaxWidth().clickable(role = Role.Button) { open = !open }.semantics { stateDescription = state }.testTag("page.sources").heightIn(min = 54.dp).padding(horizontal = 16.dp, vertical = 8.dp),
            Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
        ) {
            Text(tr("المصدر"), style = Type.subheadline.semibold(), color = cream, maxLines = 1)
            Text(sources.mapNotNull { it.short }.joinToString(" · "), Modifier.weight(1f), style = Type.footnote, color = soft)
            Icon(Icons.Rounded.KeyboardArrowDown, null, Modifier.size(22.dp).rotate(turn), tint = hex(0xEFD9A6))
        }
        AnimatedVisibility(open, enter = expandVertically(tween(320)) + fadeIn(tween(220)), exit = shrinkVertically(tween(280)) + fadeOut(tween(160))) {
            Column(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, bottom = 8.dp)) {
                for (source in sources) {
                    Box(Modifier.fillMaxWidth().height(1.dp).background(cream.copy(alpha = 0.12f)))
                    Text(
                        source.text, (source.url?.let { url -> Modifier.clickable(role = Role.Button) { runCatching { browser.openUri(url) } } } ?: Modifier).fillMaxWidth().padding(vertical = 9.dp),
                        style = Type.footnote.copy(lineHeight = 21.sp, textDirection = TextDirection.Content, textDecoration = if (source.url == null) null else TextDecoration.Underline),
                        color = if (source.url == null) soft else cream,
                    )
                }
            }
        }
    }
}
