package com.saudux.waqar.ui.more

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkHorizontally
import androidx.compose.animation.expandHorizontally
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import kotlin.math.abs
import kotlin.math.roundToInt

// D260: the approved editor's controls (approved-widget-editor SPEC §5): icon and word segments that can be
// scrubbed, wide bars with their icon and value inside, swatches, a switch, and the tabs.

/** A card of the editor, with its label and the label's small second part. */
@Composable
internal fun EditorCard(label: String?, small: String? = null, note: String? = null, content: @Composable ColumnScope.() -> Unit) =
    Column(Modifier.fillMaxWidth().background(Horizon.card, RoundedCornerShape(16.dp)).padding(horizontal = 12.dp, vertical = 10.dp)) {
        if (label != null) Row(Modifier.fillMaxWidth().padding(bottom = 7.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            Text(label, style = Type.footnote.bold().copy(fontFamily = WaqarFonts.kufi), color = Horizon.ink)
            if (small != null) Text(small, style = Type.caption.copy(fontSize = 11.5.sp), color = Horizon.muted)
        }
        content()
        if (note != null) Text(note, Modifier.padding(top = 6.dp), style = Type.caption, color = Horizon.muted)
    }

/** One choice of a segment: its value, its word, an optional second line, and an optional chip drawn above. */
internal class Choice<T>(
    val value: T, val label: String, val small: String? = null, val chip: (DrawScope.(selected: Boolean) -> Unit)? = null,
    /** A chip that is a word instead of a drawing («أبج» for «كلام بس»). */
    val chipWord: String? = null,
)

/**
 * The design's segments: a forest thumb under the chosen one; with chips they are the tall icon tiles. A finger can
 * slide along them and each choice it passes is applied with a light tick.
 */
@Composable
internal fun <T> Segments(label: String, choices: List<Choice<T>>, selected: T, enabled: Boolean, onSelect: (T) -> Unit) {
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    val view = LocalView.current
    val current by rememberUpdatedState(selected)
    val pick by rememberUpdatedState(onSelect)
    val tall = choices.any { it.chip != null || it.chipWord != null }
    val width = remember { FloatArray(1) { 1f } }
    Row(
        Modifier.fillMaxWidth().semantics { contentDescription = label }.selectableGroup()
            .then(if (!enabled) Modifier else Modifier.sideways(choices.size, onMove = { x, _ ->
                val cell = width[0] / choices.size
                val index = ((if (rtl) width[0] - x else x) / cell).toInt().coerceIn(0, choices.lastIndex)
                val value = choices[index].value
                if (value != current) { view.tick(); pick(value) }
            }))
            .onSizeChanged { width[0] = it.width.toFloat().coerceAtLeast(1f) },
        Arrangement.spacedBy(6.dp),
    ) {
        for (choice in choices) {
            val chosen = choice.value == selected
            val ground by androidx.compose.animation.animateColorAsState(
                if (chosen) Horizon.accent else WidgetEditorColors.segment, if (motionAllowed) tween(340) else snap(), label = "segment",
            )
            val ink = if (chosen) Horizon.onAccent else Horizon.muted
            Column(
                Modifier.weight(1f).heightIn(min = if (tall) 72.dp else 48.dp).clip(RoundedCornerShape(15.dp)).background(ground)
                    .selectable(chosen, enabled = enabled, role = Role.RadioButton) { if (!chosen) onSelect(choice.value) }
                    .padding(top = if (tall) 9.dp else 6.dp, bottom = if (tall) 7.dp else 6.dp, start = 2.dp, end = 2.dp),
                Arrangement.spacedBy(5.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
            ) {
                choice.chip?.let { draw -> Canvas(Modifier.size(34.dp, 26.dp)) { draw(chosen) } }
                choice.chipWord?.let { word ->
                    Box(Modifier.size(34.dp, 26.dp).clearAndSetSemantics {}, Alignment.Center) {
                        Text(word, style = Type.footnote.bold().copy(fontFamily = WaqarFonts.kufi, fontSize = 14.sp), color = if (chosen) Horizon.onAccent else Horizon.accent, maxLines = 1)
                    }
                }
                val word = if (chosen && !tall && choice.small == null) "✓ ${choice.label}" else choice.label
                Text(word, style = (if (tall) Type.caption.copy(fontSize = 12.5.sp) else Type.subheadline.copy(fontSize = 13.5.sp)).let { if (chosen) it.bold() else it },
                    color = ink, textAlign = TextAlign.Center, maxLines = 2)
                choice.small?.let { Text(it, style = Type.caption2.copy(fontSize = 11.5.sp), color = ink.copy(alpha = 0.8f), textAlign = TextAlign.Center) }
            }
        }
    }
}

/** The chips of the icon tiles (SPEC §5.2). */
internal object Chips {
    private fun DrawScope.chip(brush: Brush, ring: Boolean) {
        drawRoundRect(brush, cornerRadius = CornerRadius(9.dp.toPx()))
        if (ring) drawRoundRect(Color.White.copy(alpha = 0.75f), cornerRadius = CornerRadius(9.dp.toPx()), style = Stroke(1.5.dp.toPx()))
    }

    val sky: DrawScope.(Boolean) -> Unit = { chip(Brush.linearGradient(listOf(hex(0x2E5C8A), hex(0xC9A86A)), Offset.Zero, Offset(size.width, size.height)), it) }
    val clear: DrawScope.(Boolean) -> Unit = {
        drawRoundRect(if (it) Color.White else hex(0x8C8069), cornerRadius = CornerRadius(9.dp.toPx()),
            style = Stroke(2.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 3.dp.toPx()))))
    }
    val tint: DrawScope.(Boolean) -> Unit = { chip(Brush.verticalGradient(listOf(hex(0x59626E), hex(0x2B323B))), it) }
    val glass: DrawScope.(Boolean) -> Unit = {
        chip(Brush.linearGradient(0f to Color.White, 0.38f to Color.White, 0.38f to hex(0xC9D6E2), 0.56f to hex(0xC9D6E2), 0.56f to hex(0xF4F8FB),
            start = Offset.Zero, end = Offset(size.width, size.height)), it)
        drawRoundRect(hex(0xB4C1CD), cornerRadius = CornerRadius(9.dp.toPx()), style = Stroke(1.5.dp.toPx()))
    }
    fun solid(color: Color): DrawScope.(Boolean) -> Unit = { chip(androidx.compose.ui.graphics.SolidColor(color), it) }
    /** Filled, outlined, outlined thick, in the button's own colour. */
    fun shape(kind: String, ink: Color): DrawScope.(Boolean) -> Unit = { chosen ->
        val color = if (chosen) Color.White else ink
        when (kind) {
            "fill" -> drawRoundRect(color, cornerRadius = CornerRadius(9.dp.toPx()))
            "thick" -> drawRoundRect(color, Offset(2.5.dp.toPx(), 2.5.dp.toPx()), Size(size.width - 5.dp.toPx(), size.height - 5.dp.toPx()),
                CornerRadius(8.dp.toPx()), Stroke(5.dp.toPx()))
            else -> drawRoundRect(color, Offset(1.dp.toPx(), 1.dp.toPx()), Size(size.width - 2.dp.toPx(), size.height - 2.dp.toPx()),
                CornerRadius(8.dp.toPx()), Stroke(2.dp.toPx()))
        }
    }
    val plain: DrawScope.(Boolean) -> Unit = { chip(androidx.compose.ui.graphics.SolidColor(hex(0x8AA3BD)), it) }
    val daySky: DrawScope.(Boolean) -> Unit = {
        chip(Brush.horizontalGradient(0f to hex(0x2A2E55), 0.18f to hex(0xA8674F), 0.4f to hex(0x7FA6CF), 0.65f to hex(0xC08A6A), 1f to hex(0x2A2E55)), it)
    }
}

/** What the icon inside a wide bar draws as its value moves. */
internal enum class BarGlyph { RADIUS, OPACITY, SIZE }

/**
 * «أشرطة سحب عريضة»: a 56 dp bar that fills from the start, its icon, label and value inside, the white copy only
 * over the fill. A tap sets the value there, a drag follows the finger, it snaps to the default and ticks at the
 * default and both ends. The knob always shows (owner, D260). [onDrag] only shows the value; [onDone] keeps it.
 */
@Composable
internal fun WideBar(
    label: String, value: Int, range: IntRange, default: Int, glyph: BarGlyph, shown: String, enabled: Boolean,
    onDrag: (Int) -> Unit, onDone: (Int) -> Unit,
) {
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    val view = LocalView.current
    val span = (range.last - range.first).coerceAtLeast(1)
    val fraction = ((value - range.first).toFloat() / span).coerceIn(0f, 1f)
    val latest by rememberUpdatedState(value)
    var dragged by remember { mutableStateOf<Int?>(null) }
    val drag by rememberUpdatedState(onDrag)
    val done by rememberUpdatedState(onDone)
    val width = remember { FloatArray(1) { 1f } }
    val snapPx = with(LocalDensity.current) { 5.dp.toPx() }
    Row(
        Modifier.fillMaxWidth().background(Horizon.card, RoundedCornerShape(20.dp)).padding(8.dp),
        Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
    ) {
        BoxWithConstraints(
            Modifier.weight(1f).height(56.dp).clip(RoundedCornerShape(14.dp)).background(WidgetEditorColors.track)
                .onSizeChanged { width[0] = it.width.toFloat().coerceAtLeast(1f) }
                .clearAndSetSemantics {
                    contentDescription = label
                    stateDescription = shown
                    progressBarRangeInfo = ProgressBarRangeInfo(value.toFloat(), range.first.toFloat()..range.last.toFloat(), (span - 1).coerceAtLeast(0))
                    if (enabled) setProgress { done(it.roundToInt().coerceIn(range)); true }
                }
                .then(if (!enabled) Modifier else Modifier.sideways(range, onMove = { x, _ ->
                    val at = valueAt(x, width[0], snapPx, rtl, range, default)
                    if (at != (dragged ?: latest)) {
                        if (at == default || at == range.first || at == range.last) view.tick()
                        dragged = at
                        drag(at)
                    }
                }, onEnd = {
                    dragged?.let { done(it) }
                    dragged = null
                }, onTap = { x -> done(valueAt(x, width[0], snapPx, rtl, range, default)) })),
        ) {
            val full = maxWidth
            Box(Modifier.fillMaxHeight().width(full * fraction).align(Alignment.CenterStart).background(Horizon.accent, RoundedCornerShape(14.dp)))
            BarLabel(glyph, label, shown, fraction, Horizon.ink)
            BarLabel(glyph, label, shown, fraction, Horizon.onAccent, Modifier.drawWithContent {
                val edge = size.width * fraction
                clipRect(left = if (rtl) size.width - edge else 0f, right = if (rtl) size.width else edge) { this@drawWithContent.drawContent() }
            })
            val home = (default - range.first).toFloat() / span
            if (value < default) Box(Modifier.align(Alignment.TopStart).offset(full * home - 2.5.dp, 47.dp).size(5.dp).background(Horizon.accent.copy(alpha = 0.55f), CircleShape))
            Box(Modifier.align(Alignment.TopStart).offset(full * fraction - 2.dp, if (dragged != null) 10.dp else 16.dp)
                .size(4.dp, if (dragged != null) 36.dp else 24.dp).background(Color.White, RoundedCornerShape(2.dp)))
        }
        AnimatedVisibility(value != default && enabled, enter = if (motionAllowed) fadeIn() + expandHorizontally() else androidx.compose.animation.EnterTransition.None,
            exit = if (motionAllowed) fadeOut() + shrinkHorizontally() else androidx.compose.animation.ExitTransition.None) {
            Box(
                Modifier.size(48.dp, 56.dp).clip(RoundedCornerShape(14.dp)).background(WidgetEditorColors.track)
                    .clickable(role = Role.Button, onClickLabel = tr("رجّع {} للأصلي", label)) { done(default) },
                Alignment.Center,
            ) { Icon(Icons.Rounded.Refresh, tr("رجّع {} للأصلي", label), Modifier.size(22.dp), tint = Horizon.accent) }
        }
    }
}

/** The value under the finger at [x] on a bar [width] wide; within [snapPx] of the default it is the default. */
internal fun valueAt(x: Float, width: Float, snapPx: Float, rtl: Boolean, range: IntRange, default: Int): Int {
    val span = range.last - range.first
    val p = ((if (rtl) width - x else x) / width.coerceAtLeast(1f)).coerceIn(0f, 1f)
    val home = (default - range.first).toFloat() / span * width
    if (abs(p * width - home) <= snapPx) return default
    return (range.first + p * span).roundToInt().coerceIn(range)
}

@Composable
private fun BarLabel(glyph: BarGlyph, label: String, shown: String, fraction: Float, color: Color, modifier: Modifier = Modifier) =
    Row(modifier.fillMaxSize().padding(horizontal = 14.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        Box(Modifier.size(26.dp), Alignment.Center) {
            when (glyph) {
                BarGlyph.RADIUS -> Canvas(Modifier.size(24.dp)) {
                    val r = (2 + fraction * 10).dp.toPx()
                    val w = 2.5.dp.toPx()
                    drawRoundRect(color, Offset(w / 2, w / 2), Size(size.width - w, size.height - w), CornerRadius(r), Stroke(w))
                }
                BarGlyph.OPACITY -> Canvas(Modifier.size(24.dp)) {
                    val w = 2.5.dp.toPx()
                    drawCircle(color, size.minDimension / 2 - w / 2, style = Stroke(w))
                    drawCircle(color.copy(alpha = color.alpha * fraction), size.minDimension / 2 - w * 1.8f)
                }
                BarGlyph.SIZE -> Text("أ", style = Type.body.copy(fontFamily = WaqarFonts.kufi, fontSize = (14 + fraction * 11).sp).bold(), color = color)
            }
        }
        Text(label, Modifier.weight(1f), style = Type.subheadline.bold().copy(fontFamily = WaqarFonts.kufi, fontSize = 14.5.sp), color = color, maxLines = 1)
        Text(shown, style = Type.title3.bold().copy(fontSize = 19.sp, fontFeatureSettings = "tnum"), color = color, maxLines = 1)
    }

/** The design's swatches, with «لون من عندك» last; [same] is the «مثل التمييز» pill before them. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun Swatches(colors: List<String>, selected: String?, enabled: Boolean, onSelect: (String) -> Unit, same: (@Composable () -> Unit)? = null) {
    var picking by remember { mutableStateOf(false) }
    FlowRow(Modifier.fillMaxWidth().selectableGroup(), horizontalArrangement = Arrangement.spacedBy(7.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
        same?.invoke()
        for (color in colors) {
            val chosen = color.equals(selected, ignoreCase = true)
            Box(
                Modifier.size(34.dp).swatchRing(chosen).clip(CircleShape).background(hex(color.removePrefix("#").toLong(16)))
                    .border(1.dp, Color.Black.copy(alpha = 0.12f), CircleShape)
                    .selectable(chosen, enabled = enabled, role = Role.RadioButton) { onSelect(color) }
                    .semantics { contentDescription = color },
            )
        }
        val own = selected != null && selected.isNotEmpty() && colors.none { it.equals(selected, ignoreCase = true) }
        Box(
            Modifier.size(34.dp).swatchRing(own).clip(CircleShape)
                .background(if (own) Brush.linearGradient(listOf(hex(selected!!.removePrefix("#").toLong(16)), hex(selected.removePrefix("#").toLong(16))))
                    else Brush.sweepGradient(listOf(hex(0xF25C5C), hex(0xF5C451), hex(0x8FD3A8), hex(0x7FB8F0), hex(0xB9A4F0), hex(0xF25C5C))))
                .selectable(own, enabled = enabled, role = Role.RadioButton) { picking = true }
                .semantics { contentDescription = tr("لون من عندك") },
            Alignment.Center,
        ) { Text(if (own) "✎" else "+", style = Type.headline, color = Color.White) }
    }
    if (picking) OwnColorDialog(onDismiss = { picking = false }) { picking = false; onSelect(it) }
}

@Composable
private fun Modifier.swatchRing(on: Boolean): Modifier {
    val ring = Horizon.accent
    return if (!on) this else drawBehind {
        drawCircle(Color.White, size.minDimension / 2 + 2.dp.toPx())
        drawCircle(ring, size.minDimension / 2 + 4.dp.toPx(), style = Stroke(2.dp.toPx()))
    }
}

/** «لون من عندك»: Android has no colour field of its own, so a palette of tones to choose from. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun OwnColorDialog(onDismiss: () -> Unit, onPick: (String) -> Unit) {
    val palette = remember {
        (0 until 12).flatMap { i ->
            listOf(0.35f to 0.95f, 0.65f to 0.85f, 0.9f to 0.55f).map { (saturation, brightness) ->
                val argb = android.graphics.Color.HSVToColor(floatArrayOf(i * 30f, saturation, brightness))
                "#%06X".format(argb and 0xFFFFFF)
            }
        } + listOf("#FFFFFF", "#D9D4C7", "#8C8476", "#4A463F", "#1E1B17", "#000000")
    }
    AlertDialog(
        onDismissRequest = onDismiss,
        confirmButton = {},
        dismissButton = { TextButton(onDismiss) { Text(tr("إلغاء"), style = Type.subheadline, color = Horizon.muted) } },
        title = { Text(tr("لون من عندك"), style = Type.headline, color = Horizon.ink) },
        text = {
            FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                for (color in palette) Box(
                    Modifier.size(34.dp).clip(CircleShape).background(hex(color.removePrefix("#").toLong(16)))
                        .border(1.dp, Color.Black.copy(alpha = 0.12f), CircleShape).clickable(role = Role.Button) { onPick(color) }
                        .semantics { contentDescription = color },
                )
            }
        },
        containerColor = Horizon.card,
    )
}

/** «مثل التمييز»: the coming prayer's mark in the accent. */
@Composable
internal fun SamePill(chosen: Boolean, enabled: Boolean, onSelect: () -> Unit) = Box(
    Modifier.height(34.dp).swatchRingPill(chosen).clip(RoundedCornerShape(17.dp)).background(Horizon.track)
        .selectable(chosen, enabled = enabled, role = Role.RadioButton, onClick = onSelect).padding(horizontal = 11.dp),
    Alignment.Center,
) { Text(tr("مثل التمييز"), style = Type.caption.semibold().copy(fontSize = 12.5.sp), color = Horizon.ink) }

@Composable
private fun Modifier.swatchRingPill(on: Boolean): Modifier {
    val ring = Horizon.accent
    return if (!on) this else drawBehind {
        drawRoundRect(ring, Offset(-3.dp.toPx(), -3.dp.toPx()), Size(size.width + 6.dp.toPx(), size.height + 6.dp.toPx()),
            CornerRadius(20.dp.toPx()), Stroke(2.dp.toPx()))
    }
}

/** «إطار رفيع». */
@Composable
internal fun SwitchRow(label: String, checked: Boolean, enabled: Boolean, onChange: (Boolean) -> Unit) = Row(
    Modifier.fillMaxWidth().toggleable(checked, enabled = enabled, role = Role.Switch, onValueChange = onChange).padding(vertical = 7.dp),
    Arrangement.SpaceBetween, Alignment.CenterVertically,
) {
    Text(label, style = Type.subheadline.copy(fontSize = 13.5.sp), color = Horizon.ink)
    Switch(checked, null, enabled = enabled, colors = SwitchDefaults.colors(
        checkedThumbColor = Color.White, checkedTrackColor = Horizon.accent, checkedBorderColor = Color.Transparent,
        uncheckedThumbColor = Color.White, uncheckedTrackColor = WidgetEditorColors.switchOff, uncheckedBorderColor = Color.Transparent,
        disabledCheckedTrackColor = Horizon.accent.copy(alpha = 0.45f), disabledUncheckedTrackColor = WidgetEditorColors.switchOff.copy(alpha = 0.45f),
    ))
}

/**
 * The four tabs on one track, a forest thumb sliding under the chosen one. A finger can slide along them too, and
 * each tab it reaches opens with a tick.
 */
@Composable
internal fun EditorTabs(titles: List<String>, selected: Int, onSelect: (Int) -> Unit) {
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    val view = LocalView.current
    val place by animateFloatAsState(selected.toFloat(), if (motionAllowed) tween(460) else snap(), label = "tab")
    val current by rememberUpdatedState(selected)
    val pick by rememberUpdatedState(onSelect)
    val width = remember { FloatArray(1) { 1f } }
    val thumb = Horizon.accent
    Row(
        Modifier.fillMaxWidth().padding(horizontal = 12.dp).padding(top = 8.dp, bottom = 4.dp)
            .background(WidgetEditorColors.tabs, RoundedCornerShape(16.dp)).padding(4.dp)
            .onSizeChanged { width[0] = it.width.toFloat().coerceAtLeast(1f) }
            .drawBehind {
                val cell = size.width / titles.size
                val x = if (rtl) size.width - (place + 1) * cell else place * cell
                drawRoundRect(thumb, Offset(x, 0f), Size(cell, size.height), CornerRadius(12.dp.toPx()))
            }
            .sideways(titles.size, onMove = { x, _ ->
                val cell = width[0] / titles.size
                val index = ((if (rtl) width[0] - x else x) / cell).toInt().coerceIn(0, titles.lastIndex)
                if (index != current) { view.tick(); pick(index) }
            })
            .selectableGroup(),
    ) {
        titles.forEachIndexed { i, title ->
            val chosen = i == selected
            Box(
                Modifier.weight(1f).heightIn(min = 42.dp).clip(RoundedCornerShape(12.dp))
                    .selectable(chosen, role = Role.Tab) { onSelect(i) }.padding(horizontal = 6.dp),
                Alignment.Center,
            ) {
                Text(title, style = Type.footnote.bold().copy(fontFamily = WaqarFonts.kufi), color = if (chosen) Horizon.onAccent else Horizon.muted,
                    maxLines = 1, textAlign = TextAlign.Center)
            }
        }
    }
}
