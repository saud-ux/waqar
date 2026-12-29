package com.saudux.waqar.ui.adhkar

import com.saudux.waqar.ui.WholeWords
import com.saudux.waqar.core.Words
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Bed
import androidx.compose.material.icons.rounded.Book
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.Festival
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.MedicalServices
import androidx.compose.material.icons.rounded.Mosque
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.AdhkarItem
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.dayKey
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlin.math.roundToInt

internal val AdhkarSection.symbol: ImageVector
    get() = when (this) {
        AdhkarSection.MORNING -> Icons.Rounded.LightMode
        AdhkarSection.EVENING -> Icons.Rounded.NightsStay
        AdhkarSection.AFTER_PRAYER -> Icons.Rounded.AutoAwesome
        AdhkarSection.SLEEP_AND_WAKING -> Icons.Rounded.Bed
        AdhkarSection.MOSQUE -> Icons.Rounded.Mosque
        AdhkarSection.VARIOUS -> Icons.Rounded.Favorite
        AdhkarSection.HAJJ_UMRAH -> Icons.Rounded.Festival
        AdhkarSection.RUQYAH -> Icons.Rounded.Book
        AdhkarSection.SICKNESS -> Icons.Rounded.MedicalServices
    }

private val AdhkarSection.colors: List<Color>
    get() = when (this) {
        AdhkarSection.MORNING -> listOf(hex(0xE9C25E), hex(0xC6952B))
        AdhkarSection.EVENING -> listOf(hex(0x5B5FA3), hex(0x2D2F66))
        AdhkarSection.AFTER_PRAYER -> listOf(hex(0x3F8A63), hex(0x1F4A35))
        AdhkarSection.SLEEP_AND_WAKING -> listOf(hex(0x58B0AC), hex(0x27727A))
        AdhkarSection.MOSQUE -> listOf(hex(0xC39A72), hex(0x87592F))
        AdhkarSection.VARIOUS -> listOf(hex(0xE0858A), hex(0xB04E63))
        AdhkarSection.HAJJ_UMRAH -> listOf(hex(0x7C8794), hex(0x3F4955))
        AdhkarSection.RUQYAH -> listOf(hex(0x6E9BC9), hex(0x2F5E8E))
        AdhkarSection.SICKNESS -> listOf(hex(0x8DB58A), hex(0x4E7D4B))
    }

@Composable
internal fun SectionPicker(section: AdhkarSection, onSelect: (AdhkarSection) -> Unit) = Box {
    var open by remember { mutableStateOf(false) }
    Row(
        Modifier.horizonCard().clickable(onClickLabel = tr("اختر قسمًا آخر من الأذكار"), role = Role.DropdownList) { open = true }
            .semantics { contentDescription = tr("القسم: {}", section.title) }
            .heightIn(min = 44.dp).padding(start = 8.dp, end = 12.dp),
        Arrangement.spacedBy(7.dp), Alignment.CenterVertically,
    ) {
        Box(Modifier.size(26.dp).background(Brush.linearGradient(section.colors), corners(9.dp)), Alignment.Center) {
            Icon(section.symbol, null, Modifier.size(16.dp), tint = Color.White)
        }
        Text(section.title, Modifier.weight(1f, fill = false).clearAndSetSemantics {}, style = Type.subheadline.bold(), color = Horizon.ink,
            maxLines = if (Words.isArabic) 1 else 2, autoSize = if (Words.isArabic) TextAutoSize.StepBased(11.sp, 15.sp, 0.5.sp) else WholeWords(9.sp, 15.sp))
        Icon(Icons.Rounded.KeyboardArrowDown, null, Modifier.size(16.dp), tint = Horizon.muted)
    }
    DropdownMenu(open, { open = false }, containerColor = Horizon.card, shape = corners(20.dp)) {
        // D243: in the panel's order, without the sections it hides.
        AdhkarSection.shown.forEach { entry ->
            DropdownMenuItem(
                text = { Text(entry.title, style = Type.body, color = Horizon.ink) },
                onClick = { open = false; onSelect(entry) },
                leadingIcon = { Icon(entry.symbol, null, Modifier.size(20.dp), tint = Horizon.ink) },
                trailingIcon = { if (entry == section) Icon(Icons.Rounded.Check, tr("القسم المختار"), Modifier.size(20.dp), tint = Horizon.accent) },
            )
        }
    }
}

/** Completed and current position are different: e.g. 3 done, current 4/23. */
@Composable
internal fun ProgressRow(state: AdhkarState, items: List<AdhkarItem>, page: Int) = Column(verticalArrangement = Arrangement.spacedBy(7.dp)) {
    val done = items.count { state.isDone(it) }
    val position = (page + 1).coerceAtMost(items.size)
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        Text(tr("الذكر {}/{}", position, items.size), Modifier.semantics { contentDescription = tr("الذكر رقم {} من {}", position, items.size) },
            style = Type.footnote.semibold().copy(fontFeatureSettings = "tnum"), color = Horizon.ink, maxLines = 1)
        // With very large phone text, where both do not fit, «أنجزت» gives way to the size control (D182).
        Box(Modifier.weight(1f), Alignment.CenterEnd) {
            Text(if (done == items.size) tr("أتممتها، تقبّل الله منك") else tr("أنجزت {} من {}", done, items.size), Modifier.hiddenIfTooWide(),
                style = Type.footnote, color = Horizon.muted, maxLines = 1)
        }
        TextSizeControl()
    }
    // One segment for each dhikr: gold when complete, dark for the one on screen.
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(if (items.size > 40) 1.dp else 3.dp)) {
        items.forEachIndexed { index, item ->
            val color = if (state.isDone(item)) Horizon.gold else if (index == page) Horizon.ink else Horizon.track
            Box(Modifier.weight(1f).height(5.dp).background(color, CircleShape))
        }
    }
}

private fun Modifier.hiddenIfTooWide() = layout { measurable, constraints ->
    val content = measurable.measure(Constraints())
    if (content.width > constraints.maxWidth) layout(0, 0) {} else layout(content.width, content.height) { content.place(0, 0) }
}

/** D182: «أ−» «تكبير» «أ+»; once enlarged it shows the size. One adjustable control for TalkBack. */
@Composable
private fun TextSizeControl() {
    val saved = LocalContext.current.waqar.prefs.adhkarTextSize
    val level = DhikrTextSize.level(saved.value)
    val largest = DhikrTextSize.levels.lastIndex
    val value = DhikrTextSize.percent(level)?.let { "$it٪" } ?: tr("تكبير")
    fun change(new: Int) { saved.value = new.coerceIn(0, largest).toString() }
    Row(
        Modifier.horizonCard().clearAndSetSemantics {
            contentDescription = tr("حجم خط الأذكار")
            stateDescription = if (level == 0) tr("بلا تكبير، يصغر الذكر الطويل ليظهر كاملًا") else value
            progressBarRangeInfo = ProgressBarRangeInfo(level.toFloat(), 0f..largest.toFloat(), largest - 1)
            setProgress { change(it.roundToInt()); true }
        },
        verticalAlignment = Alignment.CenterVertically,
    ) {
        SizeButton(tr("أ−"), enabled = level > 0) { change(level - 1) }
        Text(value, Modifier.widthIn(min = 44.dp), style = Type.caption.copy(fontFeatureSettings = "tnum"), color = Horizon.muted,
            textAlign = TextAlign.Center, maxLines = 1)
        SizeButton(tr("أ+"), enabled = level < largest) { change(level + 1) }
    }
}

@Composable
private fun SizeButton(text: String, enabled: Boolean, onClick: () -> Unit) =
    Box(Modifier.width(38.dp).heightIn(min = 30.dp).clickable(enabled = enabled, onClick = onClick), Alignment.Center) {
        Text(text, Modifier.alpha(if (enabled) 1f else 0.35f), style = Type.footnote.bold(), color = Horizon.accent, maxLines = 1)
    }

@Composable
internal fun AfterPrayerStatus(state: AdhkarState) = Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(3.dp)) {
    val session = LocalContext.current.waqar.session
    val prayer = state.prayer
    val time = state.suggested?.second
    if (prayer == null) Text(tr("المواقيت غير متاحة؛ اختر الصلاة يدويًا"), style = Type.footnote, color = Horizon.muted)
    else Text(if (state.chosenByHand) tr("اخترت أذكار ما بعد صلاة {}", prayer.title) else tr("أذكار آخر صلاة دخل وقتها: {}", prayer.title),
        style = Type.footnote.semibold(), color = Horizon.accent)
    if (prayer != null && state.chosenByHand) Text(tr("العودة للاختيار التلقائي"),
        Modifier.clickable(role = Role.Button) { state.suggestPrayer(force = true) }.padding(vertical = 4.dp), style = Type.caption, color = Horizon.accent)
    else if (prayer != null && time != null) {
        val yesterday = if (dayKey(time, session.zone) != session.todayKey) tr(" (أمس)") else ""
        Text(tr("بحسب مواقيت {} · {}{} — دخول الوقت لا يعني تأكيد أداء الصلاة", session.city ?: tr("الموقع المختار"), Arabic.time(time, session.zone), yesterday),
            style = Type.caption2, color = Horizon.muted)
    }
}

/** The timetable chooses by default; the user can switch to another prayer. */
@Composable
internal fun AfterPrayerPicker(selected: Prayer?, onChoose: (Prayer) -> Unit) =
    Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), Arrangement.spacedBy(7.dp)) {
        Prayer.entries.forEach { prayer ->
            val on = prayer == selected
            Box(
                Modifier.background(if (on) Horizon.accent else Horizon.card, CircleShape)
                    .border(1.dp, if (on) Color.Transparent else Horizon.track, CircleShape)
                    .selectable(on, role = Role.RadioButton) { onChoose(prayer) }
                    .heightIn(min = 37.dp).padding(horizontal = 14.dp),
                Alignment.Center,
            ) {
                Text(prayer.title, style = if (on) Type.caption.semibold() else Type.caption, color = if (on) Horizon.onAccent else Horizon.ink)
            }
        }
    }
