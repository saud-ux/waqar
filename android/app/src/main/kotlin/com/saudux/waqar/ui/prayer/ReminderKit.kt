package com.saudux.waqar.ui.prayer

import android.media.AudioAttributes
import android.media.SoundPool
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.snapping.SnapPosition
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.WbTwilight
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.zIndex
import androidx.core.view.HapticFeedbackConstantsCompat
import androidx.core.view.ViewCompat
import com.saudux.waqar.R
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.rememberAssetImage
import com.saudux.waqar.ui.semibold
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import kotlin.math.roundToInt
import kotlinx.coroutines.flow.filterNotNull
import kotlinx.coroutines.launch

/**
 * The olive night or day cream of the prayer settings pages (D126). A small copy for the notification and
 * iqama pages; the other pages use the shared one in `SettingsSky.kt`.
 */
internal class ReminderNight(val night: Boolean) {
    val ink = if (night) hex(0xF1EBDD) else hex(0x16302A)
    val gold = if (night) hex(0xD9B56E) else hex(0xB5873F)
    val soft = Color.White.copy(alpha = if (night) 0.10f else 0.65f)
    val sky = Brush.verticalGradient(
        if (night) listOf(hex(0x1C2620), hex(0x2C2A1F)) else listOf(hex(0xFFF7E6), hex(0xF1E6CC), hex(0xE6D7B4)),
    )
}

/** The night sky of each prayer (D173), from its top corner to the opposite one. */
internal fun reminderPrayerSky(prayer: Prayer): List<Color> = when (prayer) {
    Prayer.FAJR -> listOf(0x0E1734L, 0x2C2F5CL, 0x5A4A6AL)
    Prayer.DHUHR -> listOf(0x173F62L, 0x2F6690L, 0x5E93B8L)
    Prayer.ASR -> listOf(0x1E4766L, 0x3E6C8AL, 0x8C7A4EL)
    Prayer.MAGHRIB -> listOf(0x1F1F3CL, 0x5E3446L, 0x9A5A35L)
    Prayer.ISHA -> listOf(0x111A33L, 0x252A50L, 0x43375AL)
}.map(::hex)

internal val NoticeKind.reminderIcon: ImageVector
    get() = when (this) {
        NoticeKind.ADHAN -> Icons.Rounded.NotificationsNone
        NoticeKind.BEFORE_PRAYER -> Icons.Rounded.Schedule
        NoticeKind.IQAMA -> Icons.Rounded.AccountBalance
        NoticeKind.AFTER_PRAYER -> Icons.Rounded.CheckCircle
        NoticeKind.MORNING_ADHKAR -> Icons.Rounded.LightMode
        NoticeKind.EVENING_ADHKAR -> Icons.Rounded.NightsStay
        NoticeKind.DAILY_QURAN -> Icons.AutoMirrored.Rounded.MenuBook
        NoticeKind.LAST_THIRD -> Icons.Rounded.Bedtime
        NoticeKind.FRIDAY -> Icons.Rounded.CalendarToday
        NoticeKind.IFTAR -> Icons.Rounded.WbTwilight
    }

internal val NoticeKind.reminderLabel: String
    get() = when (this) {
        NoticeKind.ADHAN -> "الأذان"
        NoticeKind.BEFORE_PRAYER -> "قبل الصلاة"
        NoticeKind.IQAMA -> "الإقامة"
        NoticeKind.AFTER_PRAYER -> "أذكار بعد الصلاة"
        NoticeKind.MORNING_ADHKAR -> "أذكار الصباح"
        NoticeKind.EVENING_ADHKAR -> "أذكار المساء"
        NoticeKind.DAILY_QURAN -> "الورد اليومي"
        NoticeKind.LAST_THIRD -> "الثلث الأخير من الليل"
        NoticeKind.FRIDAY -> "يوم الجمعة"
        NoticeKind.IFTAR -> "الإفطار"
    }

// Words

internal object ReminderWords {
    /** «الخميس، 26 نوفمبر» */
    fun date(at: Instant, zone: ZoneId): String =
        HijriDay(at.atZone(zone).toLocalDate()).let { "${it.weekday}، ${it.date.dayOfMonth} ${it.gregorianMonth}" }

    /** The word beside the minutes: «دقيقة واحدة»، «دقيقتين»، «5 دقائق»، «15 دقيقة». */
    fun minutesUnit(value: Int): String = when (value) {
        0 -> ""
        1 -> "دقيقة واحدة"
        2 -> "دقيقتين"
        in 3..10 -> "دقائق"
        else -> "دقيقة"
    }

    private fun minutesWord(value: Int): String = when (value) {
        1 -> "دقيقة"
        2 -> "دقيقتين"
        in 3..10 -> "$value دقائق"
        else -> "$value دقيقة"
    }

    /** A span after «قبل … / بعد …»: «بساعة و8 دقائق»، «بساعتين»، «بـ 3 ساعات و58 دقيقة»، «بـ 49 دقيقة». */
    fun by(minutes: Int): String {
        val hours = minutes / 60
        val rest = if (minutes % 60 == 0) "" else minutesWord(minutes % 60)
        val hourText = when (hours) {
            0 -> return "بـ $rest"
            1 -> "بساعة"
            2 -> "بساعتين"
            in 3..10 -> "بـ $hours ساعات"
            else -> "بـ $hours ساعة"
        }
        return if (rest.isEmpty()) hourText else "$hourText و$rest"
    }

    /** «اليوم» / «غدًا»; [tonight] says «الليلة» for a time after midnight that belongs to this night. */
    fun day(at: Instant, zone: ZoneId, tonight: Boolean = false): String {
        val today = Instant.now().atZone(zone).toLocalDate()
        val day = at.atZone(zone).toLocalDate()
        return when {
            tonight && Duration.between(Instant.now(), at) < Duration.ofHours(18) -> "الليلة"
            day == today -> "اليوم"
            day == today.plusDays(1) -> "غدًا"
            else -> ""
        }
    }
}

// Small parts

/** The real app icon, as in the notifications themselves (D86). */
@Composable
internal fun ReminderAppIcon(size: Dp) {
    val shape = RoundedCornerShape(size * 0.2237f)
    Image(rememberAssetImage("WaqarAppIconSmall.imageset/waqar-app-icon-180.png"), null,
        Modifier.size(size).clip(shape).border(0.5.dp, Color.Black.copy(alpha = 0.08f), shape))
}

/** Digits that roll when they change. With [shrinkTo] the text gets smaller instead of being cut off. */
@Composable
internal fun ReminderRollingText(text: String, style: TextStyle, color: Color, modifier: Modifier = Modifier, shrinkTo: Int? = null) =
    AnimatedContent(text, modifier, label = "digits", contentAlignment = Alignment.Center, transitionSpec = {
        (fadeIn(tween(200)) + slideInVertically(tween(220)) { it / 4 }) togetherWith
            (fadeOut(tween(120)) + slideOutVertically(tween(220)) { -it / 4 }) using SizeTransform(clip = false)
    }) { shown ->
        Text(shown, style = style, color = color, maxLines = 1, softWrap = false, textAlign = TextAlign.Center,
            autoSize = shrinkTo?.let { TextAutoSize.StepBased(it.sp, style.fontSize, 1.sp) })
    }

/** The frame of the four «المسطرة» sheets (D203, D204): the header and the scrolling parts. */
@Composable
internal fun ReminderSheetColumn(title: String, subtitle: String, close: () -> Unit, content: @Composable ColumnScope.() -> Unit) =
    Column(
        Modifier.fillMaxWidth().background(WaqarPalette.cream).verticalScroll(rememberScrollState())
            .padding(start = 18.dp, end = 18.dp, bottom = 12.dp),
        Arrangement.spacedBy(14.dp),
    ) {
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
            ReminderAppIcon(40.dp)
            Column(Modifier.weight(1f)) {
                Text(title, Modifier.semantics { heading() }, style = Type.title3.bold(), color = WaqarPalette.ink)
                Text(subtitle, style = Type.footnote, color = WaqarPalette.muted)
            }
            IconButton(close) {
                Box(Modifier.size(36.dp).background(Horizon.chip, CircleShape), Alignment.Center) {
                    Icon(Icons.Rounded.Close, "إغلاق", Modifier.size(18.dp), tint = WaqarPalette.ink)
                }
            }
        }
        content()
    }

/** The parts that set the time: faint and out of reach while the notice is off. */
@Composable
internal fun ReminderDimmed(isOn: Boolean, content: @Composable ColumnScope.() -> Unit) =
    Column(
        Modifier.fillMaxWidth().alpha(if (isOn) 1f else 0.35f).pointerInput(isOn) {
            if (!isOn) awaitPointerEventScope { while (true) awaitPointerEvent(PointerEventPass.Initial).changes.forEach { it.consume() } }
        },
        Arrangement.spacedBy(14.dp), content = content,
    )

internal data class ReminderChoice(val label: String, val value: Int)

/** Quick choices as capsules; the chosen one is filled. */
@Composable
internal fun ReminderQuickChoices(options: List<ReminderChoice>, selected: Int, pick: (Int) -> Unit) =
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(5.dp)) {
        options.forEach { option ->
            val chosen = option.value == selected
            Box(
                Modifier.weight(1f).heightIn(min = 36.dp).clip(CircleShape)
                    .background(if (chosen) Horizon.accent else WaqarPalette.cream)
                    .border(1.dp, if (chosen) Color.Transparent else Horizon.track, CircleShape)
                    .selectable(chosen, role = Role.Button) { pick(option.value) }.padding(horizontal = 6.dp),
                Alignment.Center,
            ) {
                val style = if (chosen) Type.subheadline.semibold() else Type.subheadline
                Text(option.label, style = style, color = if (chosen) Horizon.onAccent else WaqarPalette.ink, maxLines = 1,
                    softWrap = false, autoSize = TextAutoSize.StepBased(8.sp, style.fontSize, 0.5.sp))
            }
        }
    }

/** When the notice comes, and its switch, which works at once. */
@Composable
internal fun ReminderSwitchRow(title: String, detail: String?, isOn: Boolean, toggle: () -> Unit) =
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(WaqarPalette.ivory)
            .toggleable(isOn, role = Role.Switch) { toggle() }.testTag("notice.sheet.toggle")
            .heightIn(min = 56.dp).padding(horizontal = 14.dp, vertical = 10.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            Text(title, style = Type.body, color = WaqarPalette.ink)
            if (detail != null) Text(detail, style = Type.footnote, color = WaqarPalette.muted)
        }
        Switch(isOn, null, colors = reminderSwitchColors(Horizon.accent, Horizon.onAccent))
    }

@Composable
internal fun reminderSwitchColors(track: Color, thumb: Color = Color.White) = SwitchDefaults.colors(
    checkedTrackColor = track, checkedThumbColor = thumb,
    uncheckedTrackColor = Color.Gray.copy(alpha = 0.22f), uncheckedThumbColor = Color.White, uncheckedBorderColor = Color.Gray.copy(alpha = 0.35f),
)

@Composable
internal fun ReminderSaveButton(isOn: Boolean, time: String?, save: () -> Unit) =
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Horizon.accent)
            .clickable(role = Role.Button, onClick = save).testTag("notice.save").heightIn(min = 54.dp).padding(horizontal = 12.dp),
        Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
    ) {
        Text(if (isOn) "حفظ التذكير" else "حفظ", style = Type.body.semibold(), color = Horizon.onAccent)
        if (isOn && time != null) Text("· $time", style = Type.body, color = Horizon.onAccent.copy(alpha = 0.85f))
    }

/** The large figure under the strip: a small line above it and its unit beside it. The ruler says it to screen readers. */
@Composable
internal fun ReminderBigFigure(lead: String, figure: String?, unit: String) =
    Column(Modifier.fillMaxWidth().clearAndSetSemantics {}, horizontalAlignment = Alignment.CenterHorizontally) {
        Text(lead, style = Type.footnote, color = WaqarPalette.muted, textAlign = TextAlign.Center)
        Row(Modifier.heightIn(min = 64.dp), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
            if (figure != null) ReminderRollingText(figure, Type.time(56, FontWeight.Bold), Horizon.accent, Modifier.alignByBaseline())
            Text(unit, if (figure != null) Modifier.alignByBaseline() else Modifier, style = Type.headline, color = WaqarPalette.ink)
        }
    }

// The bead ruler

/** The bead under the ring. [goTo] glides there without a click for every bead on the way. */
internal class BeadState(start: Int, val step: Int, val maximum: Int) {
    var value by mutableIntStateOf(start)
    val list = LazyListState(start / step)
    var gliding by mutableStateOf(false)
    var onBead: (Int) -> Unit = {}

    suspend fun goTo(target: Int) {
        if (target == value) return
        value = target
        onBead(target)
        gliding = true
        try { list.animateScrollToItem(target / step) } finally { gliding = false }
    }
}

private val beadSpacing = 16.dp

/**
 * One bead a step on a thread, pulled under a ring in the middle. Each bead that reaches the ring gives a
 * light tick and a bead click; a gold bead, every [majorEvery], a heavier one.
 */
@Composable
internal fun BeadRuler(
    state: BeadState, majorEvery: Int, name: String, modifier: Modifier = Modifier,
    label: (Int) -> String? = { if (it % majorEvery == 0) "$it" else null }, spoken: (Int) -> String = { "$it دقيقة" },
) {
    val view = LocalView.current
    val click = rememberBeadClick()
    val scope = rememberCoroutineScope()
    state.onBead = { bead ->
        val major = bead % majorEvery == 0
        ViewCompat.performHapticFeedback(view, if (major) HapticFeedbackConstantsCompat.SEGMENT_TICK else HapticFeedbackConstantsCompat.SEGMENT_FREQUENT_TICK)
        click(major)
    }
    LaunchedEffect(state) {
        snapshotFlow {
            val size = state.list.layoutInfo.visibleItemsInfo.firstOrNull()?.size
            if (state.gliding || size == null) null
            else (state.list.firstVisibleItemIndex + if (state.list.firstVisibleItemScrollOffset > size / 2) 1 else 0) * state.step
        }.filterNotNull().collect { bead ->
            if (bead != state.value && bead <= state.maximum) { state.value = bead; state.onBead(bead) }
        }
    }
    BoxWithConstraints(
        modifier.fillMaxWidth().height(78.dp).testTag("notice.ruler").clearAndSetSemantics {
            contentDescription = name
            stateDescription = spoken(state.value)
            progressBarRangeInfo = ProgressBarRangeInfo(state.value.toFloat(), 0f..state.maximum.toFloat(), state.maximum / state.step - 1)
            setProgress { target ->
                scope.launch { state.goTo((target / state.step).roundToInt().coerceIn(0, state.maximum / state.step) * state.step) }
                true
            }
        },
    ) {
        LazyRow(
            Modifier.fillMaxSize().graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent {
                drawContent()
                drawRect(Brush.horizontalGradient(0f to Color.Transparent, 0.2f to Color.Black, 0.8f to Color.Black, 1f to Color.Transparent),
                    blendMode = BlendMode.DstIn)
            },
            state.list, PaddingValues(horizontal = (maxWidth - beadSpacing) / 2),
            flingBehavior = rememberSnapFlingBehavior(state.list, SnapPosition.Center),
        ) {
            items(state.maximum / state.step + 1) { index ->
                val bead = index * state.step
                Bead(bead == state.value, bead % majorEvery == 0, label(bead))
            }
        }
        Box(Modifier.align(Alignment.TopCenter).padding(top = 6.dp).size(38.dp).border(2.dp, Horizon.accent.copy(alpha = 0.4f), CircleShape))
    }
}

@Composable
private fun Bead(on: Boolean, major: Boolean, text: String?) = Box(Modifier.zIndex(if (on) 1f else 0f).width(beadSpacing).height(78.dp), Alignment.TopCenter) {
    val scale by animateFloatAsState(if (on) (if (major) 1.3f else 1.55f) else 1f, spring(0.6f, Spring.StiffnessMedium), label = "bead")
    Box(Modifier.padding(top = 24.dp).fillMaxWidth().height(2.dp).background(Horizon.track))
    Box(Modifier.padding(top = if (major) 17.dp else 20.dp).size(if (major) 16.dp else 10.dp).scale(scale)
        .background(if (on) Horizon.accent else if (major) Horizon.gold else adaptive(0xD4C9B6, 0x494237), CircleShape))
    if (text != null) {
        val style = if (major) Type.caption else Type.caption2
        Text(text, Modifier.padding(top = 44.dp).wrapContentWidth(unbounded = true), style = if (on || major) style.bold() else style,
            color = if (on) Horizon.accent else WaqarPalette.muted.copy(alpha = if (major) 1f else 0.75f),
            maxLines = 1, softWrap = false, overflow = TextOverflow.Visible)
    }
}

/** The bead click is one of the phone's system sounds: silent mode mutes it, and it plays over other audio. */
@Composable
private fun rememberBeadClick(): (major: Boolean) -> Unit {
    val context = LocalContext.current
    val pool = remember {
        SoundPool.Builder().setMaxStreams(4).setAudioAttributes(
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build(),
        ).build()
    }
    val minor = remember { pool.load(context, R.raw.waqar_bead_tick, 1) }
    val major = remember { pool.load(context, R.raw.waqar_bead_tick_major, 1) }
    DisposableEffect(pool) { onDispose { pool.release() } }
    return { pool.play(if (it) major else minor, 1f, 1f, 1, 0, 1f) }
}
