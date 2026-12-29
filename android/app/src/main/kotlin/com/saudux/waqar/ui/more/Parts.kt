package com.saudux.waqar.ui.more

import androidx.compose.ui.unit.sp
import com.saudux.waqar.ui.WholeWords
import android.animation.ValueAnimator
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import kotlin.math.PI

/** False when the phone's animations are turned off, the iPhone's «Reduce Motion». */
internal val motionAllowed: Boolean get() = ValueAnimator.areAnimatorsEnabled()

/** SwiftUI's `spring(response:dampingFraction:)`. */
internal fun <T> iosSpring(response: Double, damping: Double): FiniteAnimationSpec<T> =
    if (motionAllowed) spring(damping.toFloat(), (2 * PI / response).let { it * it }.toFloat()) else snap()

/** A white symbol on a small coloured square. */
@Composable
internal fun RowIcon(icon: ImageVector, top: Long, bottom: Long) = Box(
    Modifier.size(38.dp).background(Brush.linearGradient(listOf(hex(top), hex(bottom))), corners(12.dp)), Alignment.Center,
) { Icon(icon, null, Modifier.size(20.dp), tint = Color.White) }

/** Points to the page that opens. */
@Composable
internal fun Chevron() = Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(20.dp), tint = Horizon.muted)

/** The iPhone's segmented picker: a light thumb slides under the chosen word. */
@Composable
internal fun <T> SegmentedChoice(label: String, options: List<Pair<T, String>>, selected: T, onSelect: (T) -> Unit) {
    val place by animateFloatAsState(options.indexOfFirst { it.first == selected }.toFloat(), if (motionAllowed) tween(220) else snap(), label = "thumb")
    val track = Horizon.ink.copy(alpha = 0.08f)
    val thumb = if (LocalLook.current.isDark) Horizon.ink.copy(alpha = 0.24f) else Color.White
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    Row(
        Modifier.fillMaxWidth().drawBehind {
            drawRoundRect(track, cornerRadius = CornerRadius(9.dp.toPx()))
            val width = size.width / options.size
            val x = if (rtl) size.width - (place + 1) * width else place * width
            val gap = 2.dp.toPx()
            val area = Size(width - 2 * gap, size.height - 2 * gap)
            val corner = CornerRadius(7.dp.toPx())
            drawRoundRect(Color.Black.copy(alpha = 0.10f), Offset(x + gap, gap + 1.dp.toPx()), area, corner)
            drawRoundRect(thumb, Offset(x + gap, gap), area, corner)
        }.semantics { contentDescription = label }.selectableGroup(),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        options.forEach { (value, title) ->
            val chosen = value == selected
            Box(
                Modifier.weight(1f).clip(corners(9.dp))
                    .selectable(chosen, role = Role.RadioButton) { if (!chosen) onSelect(value) }
                    .heightIn(min = 36.dp).padding(horizontal = 4.dp, vertical = 6.dp),
                Alignment.Center,
            ) { Text(title, style = if (chosen) Type.footnote.semibold() else Type.footnote, color = Horizon.ink, textAlign = TextAlign.Center, autoSize = WholeWords(9.sp, 13.sp)) }
        }
    }
}
