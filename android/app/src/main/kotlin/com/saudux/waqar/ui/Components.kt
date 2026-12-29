package com.saudux.waqar.ui

import android.graphics.BitmapFactory
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.text.modifiers.TextAutoSizeLayoutScope
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import java.time.Instant
import kotlinx.coroutines.delay

/** A page that opens on top of a tab: a title bar with a back button, over a scrolling column. */
@Composable
fun WaqarPage(
    title: String,
    background: Color = WaqarPalette.ivory,
    actions: @Composable RowScope.() -> Unit = {},
    content: @Composable ColumnScope.() -> Unit,
) {
    Column(Modifier.fillMaxSize().background(background)) {
        WaqarTopBar(title, actions = actions)
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp), content = content,
        )
    }
}

/** The bar alone, for pages that scroll in their own way (a `LazyColumn`, the mushaf). */
@Composable
fun WaqarTopBar(
    title: String,
    modifier: Modifier = Modifier,
    tint: Color = WaqarPalette.ink,
    onBack: (() -> Unit)? = LocalRouter.current.let { router -> { router.back() } },
    titlePadding: Dp = 60.dp,
    actions: @Composable RowScope.() -> Unit = {},
) {
    Box(modifier.fillMaxWidth().statusBarsPadding().heightIn(min = 52.dp).padding(horizontal = 4.dp)) {
        if (onBack != null) IconButton(onBack, Modifier.align(Alignment.CenterStart)) {
            Icon(Icons.AutoMirrored.Rounded.ArrowBack, tr("رجوع"), tint = tint)
        }
        Text(title, Modifier.align(Alignment.Center).padding(horizontal = titlePadding).semantics { heading() },
            style = Type.headline, color = tint, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Row(Modifier.align(Alignment.CenterEnd), verticalAlignment = Alignment.CenterVertically, content = actions)
    }
}

/** A pair of arrows points where reading comes from and where it goes: right and left in Arabic. */
internal val backChevron: ImageVector get() = if (Words.language.isRtl) Icons.Rounded.ChevronRight else Icons.Rounded.ChevronLeft
internal val aheadChevron: ImageVector get() = if (Words.language.isRtl) Icons.Rounded.ChevronLeft else Icons.Rounded.ChevronRight

/** A drag to the right goes ahead, like a page of an Arabic book (1), or back in a language read from the left (-1). */
internal val rightwards: Int get() = if (Words.language.isRtl) 1 else -1

/** The side where a line of the language on screen begins, whatever is typed on it. */
internal val readingSide: TextAlign get() = if (Words.language.isRtl) TextAlign.Right else TextAlign.Left

/** For a drawing made for Arabic, from the right: the same one from the left for the other languages. */
internal fun DrawScope.fromReadingSide(draw: DrawScope.() -> Unit) = scale(if (layoutDirection == LayoutDirection.Rtl) 1f else -1f, 1f, block = draw)

/** `WaqarSurface`: the bordered card of settings-style pages. */
@Composable
fun WaqarSurface(modifier: Modifier = Modifier, padding: PaddingValues = PaddingValues(16.dp), content: @Composable ColumnScope.() -> Unit) {
    val shape = corners(20.dp)
    Column(modifier.fillMaxWidth().background(WaqarPalette.cream, shape).border(1.dp, WaqarPalette.sage.copy(alpha = 0.12f), shape).padding(padding), content = content)
}

/** `waqarHorizonCard`: the Home card, with a soft shadow instead of a border. Apply it before any inner padding. */
@Composable
fun Modifier.horizonCard(radius: Dp = 26.dp, lifted: Boolean = false): Modifier {
    val shape = corners(radius)
    val tint = hex(0x142A20)
    return shadow(if (lifted) 12.dp else 5.dp, shape, ambientColor = tint.copy(alpha = 0.35f), spotColor = tint.copy(alpha = if (lifted) 0.45f else 0.3f))
        .background(Horizon.card, shape)
}

@Composable
fun SectionTitle(title: String, modifier: Modifier = Modifier) =
    Text(title, modifier.fillMaxWidth().semantics { heading() }, style = Type.title3.bold(), color = WaqarPalette.ink)

@Composable
fun EmptyState(icon: ImageVector, title: String, explanation: String) = WaqarSurface {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Icon(icon, null, Modifier.size(26.dp), tint = WaqarPalette.forest)
        Text(title, style = Type.headline, color = WaqarPalette.ink)
        Text(explanation, style = Type.subheadline, color = WaqarPalette.muted)
    }
}

/** A state said in words, such as «قريبًا», never by colour alone. */
@Composable
fun StatusBadge(text: String, modifier: Modifier = Modifier) =
    Text(text, modifier.background(WaqarPalette.sageSoft, CircleShape).padding(horizontal = 10.dp, vertical = 4.dp),
        style = Type.caption.semibold(), color = WaqarPalette.forest)

/** A circle filled clockwise from the top. Draws nothing for screen readers: say the value in text. */
@Composable
fun ProgressRing(
    fraction: Double, modifier: Modifier = Modifier, width: Dp = 6.dp,
    color: Color = Horizon.accent, track: Color = Horizon.track, center: @Composable () -> Unit = {},
) = Box(
    modifier.drawBehind {
        val stroke = width.toPx()
        val box = Size(size.width - stroke, size.height - stroke)
        val corner = Offset(stroke / 2, stroke / 2)
        drawArc(track, 0f, 360f, false, corner, box, style = Stroke(stroke))
        drawArc(color, -90f, 360f * fraction.coerceIn(0.0, 1.0).toFloat(), false, corner, box, style = Stroke(stroke, cap = StrokeCap.Round))
    },
    Alignment.Center,
) { center() }

@Composable
fun PrimaryButton(text: String, modifier: Modifier = Modifier, enabled: Boolean = true, icon: ImageVector? = null, onClick: () -> Unit) =
    Button(onClick, modifier.heightIn(min = 48.dp), enabled, shape = corners(16.dp),
        colors = ButtonDefaults.buttonColors(containerColor = Horizon.accent, contentColor = Horizon.onAccent)) { ButtonLabel(text, icon) }

@Composable
fun SecondaryButton(text: String, modifier: Modifier = Modifier, enabled: Boolean = true, icon: ImageVector? = null, onClick: () -> Unit) =
    OutlinedButton(onClick, modifier.heightIn(min = 48.dp), enabled, shape = corners(16.dp),
        colors = ButtonDefaults.outlinedButtonColors(contentColor = Horizon.accent)) { ButtonLabel(text, icon) }

@Composable
private fun ButtonLabel(text: String, icon: ImageVector?) = Row(Modifier.widthIn(min = 0.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
    if (icon != null) Icon(icon, null, Modifier.size(18.dp))
    Text(text, style = Type.subheadline.bold(), textAlign = TextAlign.Center)
}

/** The iPhone's `confirmationDialog`: nothing happens until the user agrees. */
@Composable
fun ConfirmDialog(title: String, confirm: String, message: String? = null, destructive: Boolean = false, onDismiss: () -> Unit, onConfirm: () -> Unit) =
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title, style = Type.headline) },
        text = message?.let { { Text(it, style = Type.subheadline) } },
        confirmButton = {
            TextButton({ onDismiss(); onConfirm() }) {
                Text(confirm, style = Type.subheadline.bold(), color = if (destructive) adaptive(0xA8402F, 0xE8907F) else Horizon.accent)
            }
        },
        dismissButton = { TextButton(onDismiss) { Text(tr("إلغاء"), style = Type.subheadline, color = Horizon.muted) } },
        containerColor = Horizon.card,
    )

/** Whole seconds until [target], never below zero, changing exactly on the second. */
@Composable
fun secondsUntil(target: Instant): Long {
    fun left() = (target.toEpochMilli() - System.currentTimeMillis()).coerceAtLeast(0)
    var seconds by remember(target) { mutableLongStateOf((left() + 999) / 1000) }
    LaunchedEffect(target) {
        while (true) {
            val millis = left()
            seconds = (millis + 999) / 1000
            if (millis == 0L) break
            delay((millis - 1) % 1000 + 1)
        }
    }
    return seconds
}

/** «01:25:45» running down to [target]. */
@Composable
fun CountdownText(target: Instant, style: TextStyle, color: Color, modifier: Modifier = Modifier) {
    val seconds = secondsUntil(target)
    val text = listOf(seconds / 3600, seconds / 60 % 60, seconds % 60).joinToString(":") { it.toString().padStart(2, '0') }
    Text(text, modifier.clearAndSetSemantics { contentDescription = Arabic.relativeTime(seconds) }, style = style, color = color, maxLines = 1)
}

/** A picture from the iPhone's asset folders, e.g. `"UmrahMaqamIbrahim.imageset/umrah_maqam_ibrahim.jpg"`. */
@Composable
fun rememberAssetImage(path: String): ImageBitmap {
    val assets = LocalContext.current.assets
    return remember(path) { assets.open(path).use(BitmapFactory::decodeStream).asImageBitmap() }
}

/** D281: from [max] down to [min], the largest size at which no word is cut in two and nothing is left out: long words of German or Russian on a small card. */
class WholeWords(private val min: TextUnit, private val max: TextUnit) : TextAutoSize {
    override fun TextAutoSizeLayoutScope.getFontSize(constraints: Constraints, text: AnnotatedString): TextUnit {
        var size = max.value
        while (size > min.value) {
            val shown = performLayout(constraints, text, size.sp)
            val cut = (0 until shown.lineCount - 1).any { line -> shown.getLineEnd(line).let { it in 1 until text.length && text[it - 1].isLetter() && text[it].isLetter() } }
            if (!cut && !shown.hasVisualOverflow && !shown.isLineEllipsized(shown.lineCount - 1)) return size.sp
            size -= 0.5f
        }
        return min
    }

    override fun equals(other: Any?) = other is WholeWords && other.min == min && other.max == max
    override fun hashCode() = 31 * min.hashCode() + max.hashCode()
}
