package com.saudux.waqar.ui.prayer

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.BrightnessLow
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material.icons.rounded.WbTwilight
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TimePicker
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.LocalTime
import java.time.ZoneId
import kotlin.math.roundToInt

/** The settings of «قبل الصلاة», «يوم الجمعة» and «الإفطار»: the notice's switch, then what that kind needs. */
@Composable
internal fun ReminderForm(kind: NoticeKind) {
    val session = LocalContext.current.waqar.session
    val planned = session.plannedNotices()
    Column(
        Modifier.fillMaxWidth().background(Horizon.page).verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, bottom = 24.dp),
        Arrangement.spacedBy(16.dp),
    ) {
        Text(kind.reminderLabel, Modifier.fillMaxWidth().semantics { heading() }, style = Type.headline, color = Horizon.ink, textAlign = TextAlign.Center)
        FormCard {
            SwitchLine(tr("التنبيه"), kind in session.enabledKinds, "notice.sheet.toggle") { session.toggleNotice(kind) }
            // «قبل الصلاة» says each prayer's own time on its card (D189).
            val next = planned.firstOrNull { it.kind == kind }
            if (kind != NoticeKind.BEFORE_PRAYER && next != null) {
                HorizontalDivider(Modifier.padding(horizontal = 16.dp), color = Horizon.track)
                Line(tr("الموعد القادم")) { Text(Arabic.time(next.date, session.zone), style = Type.body, color = Horizon.muted) }
            }
        }
        when (kind) {
            NoticeKind.BEFORE_PRAYER -> Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Prayer.entries.forEach { prayer ->
                    BeforePrayerCard(prayer, session.reminderOptions.minutesBefore(prayer), planned.firstOrNull { it.kind == kind && it.prayer == prayer }?.date, session.zone) {
                        val options = session.reminderOptions
                        session.saveReminderOptions(options.copy(minutesBeforeByPrayer = options.minutesBeforeByPrayer + (prayer to it)))
                    }
                }
            }
            NoticeKind.FRIDAY -> Section(tr("يصلك يوم الجمعة في هذا الوقت.")) {
                TimeLine(session.reminderOptions.friday, session.zone) {
                    session.saveReminderOptions(session.reminderOptions.copy(fridayHour = it.hour, fridayMinute = it.minute))
                }
            }
            NoticeKind.IFTAR -> Section(tr("يصلك مع أذان المغرب في اليوم الذي تختار أنك صائم فيه.")) {
                session.fastingCandidateDays.forEachIndexed { index, day ->
                    if (index > 0) HorizontalDivider(Modifier.padding(horizontal = 16.dp), color = Horizon.track)
                    SwitchLine(if (index == 0) tr("صائم اليوم") else tr("صائم غدًا"), day in session.fastingDays, "fasting.$index") { session.setFasting(it, day) }
                }
            }
            else -> Unit
        }
    }
}

@Composable
private fun FormCard(content: @Composable ColumnScope.() -> Unit) =
    Column(Modifier.fillMaxWidth().clip(corners(20.dp)).background(Horizon.card), content = content)

@Composable
private fun Section(footer: String, content: @Composable ColumnScope.() -> Unit) = Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
    FormCard(content)
    Text(footer, Modifier.padding(horizontal = 16.dp), style = Type.footnote, color = Horizon.muted)
}

@Composable
private fun Line(title: String, modifier: Modifier = Modifier, value: @Composable () -> Unit) =
    Row(modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 16.dp, vertical = 8.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f), style = Type.body, color = Horizon.ink)
        value()
    }

@Composable
private fun SwitchLine(title: String, isOn: Boolean, tag: String, set: (Boolean) -> Unit) =
    Line(title, Modifier.toggleable(isOn, role = Role.Switch, onValueChange = set).testTag(tag)) {
        Switch(isOn, null, colors = reminderSwitchColors(WaqarPalette.forest))
    }

/** The time, and Android's clock to change it. */
@Composable
private fun TimeLine(time: LocalTime, zone: ZoneId, save: (LocalTime) -> Unit) {
    var choosing by remember { mutableStateOf(false) }
    val text = Arabic.time(time.atDate(Instant.now().atZone(zone).toLocalDate()).atZone(zone).toInstant(), zone)
    Line(tr("الوقت"), Modifier.clickable { choosing = true }.testTag("notice.time.friday")) {
        Text(text, Modifier.background(Horizon.chip, corners(10.dp)).padding(horizontal = 12.dp, vertical = 6.dp), style = Type.body, color = Horizon.ink)
    }
    if (choosing) ClockDialog(time, { choosing = false }, save)
}

/** Android's clock over the page. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun ClockDialog(time: LocalTime, close: () -> Unit, save: (LocalTime) -> Unit) {
    val picker = rememberTimePickerState(time.hour, time.minute, is24Hour = false)
    AlertDialog(
        onDismissRequest = close,
        text = { Box(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()), Alignment.Center) { TimePicker(picker) } },
        confirmButton = {
            TextButton({ save(LocalTime.of(picker.hour, picker.minute)); close() }) { Text(tr("حفظ"), style = Type.subheadline.bold(), color = Horizon.accent) }
        },
        dismissButton = { TextButton(close) { Text(tr("إلغاء"), style = Type.subheadline, color = Horizon.muted) } },
        containerColor = Horizon.card,
    )
}

private val cream = hex(0xFFF9EC)

/**
 * One prayer's «قبل الصلاة» time on a long card in that prayer's sky (D189): the name, the adhan and «يصلك …»
 * on one side, the minutes between + and − on the other. Screen readers get one adjustable element.
 */
@Composable
private fun BeforePrayerCard(prayer: Prayer, minutes: Int, next: Instant?, zone: ZoneId, save: (Int) -> Unit) {
    val alert = next?.let { Arabic.time(it, zone) }
    val before = tr("قبل الأذان بـ {}", Arabic.count(minutes, "دقيقة", "دقيقتين", "دقائق", one = "دقيقة واحدة"))
    Row(
        Modifier.fillMaxWidth().testTag("notice.minutesBefore.${prayer.id}").clearAndSetSemantics {
            contentDescription = prayer.title
            stateDescription = if (alert == null) before else "$before · $alert"
            progressBarRangeInfo = ProgressBarRangeInfo(minutes.toFloat(), 1f..60f, 58)
            setProgress { save(it.roundToInt().coerceIn(1, 60)); true }
        }
            .shadow(6.dp, corners(24.dp), ambientColor = hex(0x142A20), spotColor = hex(0x142A20).copy(alpha = 0.5f))
            .background(Brush.linearGradient(SettingsSky.prayerSky(prayer, night = true), Offset(Float.POSITIVE_INFINITY, 0f), Offset(0f, Float.POSITIVE_INFINITY)), corners(24.dp))
            .heightIn(min = 112.dp).padding(horizontal = 16.dp, vertical = 14.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), Arrangement.spacedBy(4.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(prayer.symbol, null, Modifier.size(22.dp), tint = hex(0xF2D9A6))
                Text(prayer.title, style = Type.title3.bold(), color = cream)
            }
            if (next != null) {
                Text(tr("الأذان {}", Arabic.time(next.plusSeconds(minutes * 60L), zone)), style = Type.footnote, color = cream.copy(alpha = 0.85f))
                Text(tr("يصلك {}", alert), Modifier.padding(top = 2.dp).background(Color.Black.copy(alpha = 0.22f), CircleShape).padding(horizontal = 10.dp, vertical = 3.dp),
                    style = Type.caption.semibold(), color = cream)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            val plus = @Composable { StepButton(Icons.Rounded.Add, minutes < 60, "plus") { save(minutes + 1) } }
            val minus = @Composable { StepButton(Icons.Rounded.Remove, minutes > 1, "minus") { save(minutes - 1) } }
            // More is on the right in every language.
            if (Words.language.isRtl) plus() else minus()
            Column(Modifier.widthIn(min = 62.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                ReminderRollingText("$minutes", Type.time(40, FontWeight.Bold), cream)
                Text(if (minutes == 1) tr("دقيقة") else ReminderWords.minutesUnit(minutes), style = Type.caption, color = cream.copy(alpha = 0.85f))
            }
            if (Words.language.isRtl) minus() else plus()
        }
    }
}

private val Prayer.symbol: ImageVector
    get() = when (this) {
        Prayer.FAJR, Prayer.MAGHRIB -> Icons.Rounded.WbTwilight
        Prayer.DHUHR -> Icons.Rounded.LightMode
        Prayer.ASR -> Icons.Rounded.BrightnessLow
        Prayer.ISHA -> Icons.Rounded.NightsStay
    }

@Composable
private fun StepButton(icon: ImageVector, enabled: Boolean, tag: String, onClick: () -> Unit) = Box(
    Modifier.size(44.dp).alpha(if (enabled) 1f else 0.4f).clip(CircleShape).background(cream.copy(alpha = 0.16f))
        .border(1.dp, cream.copy(alpha = 0.35f), CircleShape).clickable(enabled, onClick = onClick).testTag(tag),
    Alignment.Center,
) { Icon(icon, null, Modifier.size(22.dp), tint = cream) }
