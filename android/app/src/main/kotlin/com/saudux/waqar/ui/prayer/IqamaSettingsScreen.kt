package com.saudux.waqar.ui.prayer

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.Crossfade
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.core.view.HapticFeedbackConstantsCompat
import androidx.core.view.ViewCompat
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.IqamaRule
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.rightwards
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Duration
import java.time.Instant
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlinx.coroutines.delay

/**
 * «مواعيد الإقامة» as a lock screen (D125): the chosen prayer's iqama as the clock and the real notification,
 * one prayer at a time by swiping or with the dots, − and + at the bottom with the switch between them.
 * WAQAR never knows or assumes a mosque's iqama time.
 */
@Composable
fun IqamaSettingsScreen() {
    val app = LocalContext.current.waqar
    val session = app.session
    val night = app.prefs.settingsNight.value
    val zone = session.zone
    var prayer by rememberSaveable { mutableStateOf(session.prayerAhead()) }
    val rule = session.iqamaRules[prayer]
    val isFixed = rule is IqamaRule.FixedTime
    val adhan = session.today?.time(prayer)
    val iqama = adhan?.let { rule?.time(it, zone) }
    var tries by remember { mutableIntStateOf(0) }
    var island by remember { mutableStateOf(false) }
    LaunchedEffect(tries) { if (tries > 0) { island = true; delay(3_500); island = false } }
    fun time(at: Instant?) = at?.let { Arabic.time(it, zone) } ?: "--:--"

    /** One minute at a time both ways: after the adhan, or on the clock. */
    fun bump(delta: Int) {
        when (val now = session.iqamaRules[prayer]) {
            is IqamaRule.MinutesAfterAdhan -> session.setIqamaRule(prayer, IqamaRule.MinutesAfterAdhan((now.minutes + delta).coerceIn(1, 180)))
            is IqamaRule.FixedTime -> {
                val t = (now.hour * 60 + now.minute + delta).mod(1440)
                session.setIqamaRule(prayer, IqamaRule.FixedTime(t / 60, t % 60))
            }
            null -> Unit
        }
    }
    val spoken = when (rule) {
        null -> tr("متوقف")
        is IqamaRule.MinutesAfterAdhan -> tr("{} بعد الأذان، {}", minutesText(rule.minutes), time(iqama))
        is IqamaRule.FixedTime -> (rule.hour * 60 + rule.minute).let { "${ReminderDayMarks.clock(it)} ${ReminderDayMarks.half(it)}" }
    }

    Box {
        ReminderLockPage(
            tr("مواعيد الإقامة"), night, tr("خيارات الإقامة"),
            // In Arabic the pages run right to left: the next prayer is on the left, so a drag to the right reaches it.
            Modifier.pointerInput(Unit) {
                var dragged = 0f
                detectHorizontalDragGestures(onDragStart = { dragged = 0f }, onDragEnd = {
                    if (abs(dragged) > 50.dp.toPx()) Prayer.entries.getOrNull(prayer.ordinal + if (dragged > 0) rightwards else -rightwards)?.let { prayer = it }
                }) { _, amount -> dragged += amount }
            },
            menu = { close ->
                if (rule != null) {
                    MenuLine(tr("بعد الأذان"), Icons.Rounded.Check.takeIf { !isFixed }) { close(); if (isFixed) session.setIqamaRule(prayer, afterAdhan(adhan, iqama)) }
                    MenuLine(tr("وقت ثابت"), Icons.Rounded.Check.takeIf { isFixed }) { close(); if (!isFixed) session.setIqamaRule(prayer, session.fixedTime(iqama ?: adhan)) }
                    MenuLine(tr("جرّب الإشعار الآن"), Icons.Rounded.NotificationsNone) { close(); tries++ }
                }
                BackgroundLine(close)
            },
            top = {
                Text(ReminderWords.date(Instant.now(), zone), Modifier.padding(top = 8.dp), style = Type.subheadline.semibold(), color = SettingsSky.ink(night).copy(alpha = 0.75f))
                ReminderRollingText(time(iqama), Type.time(84, FontWeight.Bold), SettingsSky.ink(night).copy(alpha = if (rule == null) 0.35f else 1f),
                    Modifier.testTag("iqama.clock").clearAndSetSemantics {
                        contentDescription = tr("إقامة {}", prayer.title)
                        stateDescription = spoken
                        if (rule is IqamaRule.MinutesAfterAdhan) {
                            progressBarRangeInfo = ProgressBarRangeInfo(rule.minutes.toFloat(), 1f..180f, 178)
                            setProgress { bump(it.roundToInt() - rule.minutes); true }
                        }
                    }, shrinkTo = 40)
                Text(
                    when (rule) {
                        null -> tr("تذكير إقامة {} متوقف", prayer.title)
                        is IqamaRule.MinutesAfterAdhan -> tr("إقامة {} · بعد الأذان بـ {}", prayer.title, minutesText(rule.minutes))
                        is IqamaRule.FixedTime -> tr("إقامة {} · وقت ثابت{}", prayer.title, adhan?.let { tr(" (الأذان {})", time(it)) }.orEmpty())
                    },
                    style = Type.subheadline.semibold(), color = if (rule == null) SettingsSky.ink(night).copy(alpha = 0.6f) else SettingsSky.gold(night), textAlign = TextAlign.Center,
                )
                if (rule == null) NoNotice(prayer, SettingsSky.ink(night))
                else NotificationCard(prayer, time(iqama), night, Modifier.padding(top = 10.dp).testTag("iqama.try"), tr("عرض الإشعار كما سيصلك")) { tries++ }
                Text(if (rule == null) " " else tr("اضغط على الإشعار لتجربته"), style = Type.caption, color = SettingsSky.ink(night).copy(alpha = 0.6f))
            },
            bottom = {
                Pager(prayer, SettingsSky.ink(night), session.iqamaRules.keys) { prayer = it }
                Row(Modifier.padding(start = 12.dp, end = 12.dp, top = 10.dp).fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                    RoundButton(Icons.Rounded.Remove, if (isFixed) tr("أبكر بدقيقة") else tr("أقل بدقيقة"), rule != null, night) { bump(-1) }
                    Row(
                        Modifier.clip(CircleShape).background(SettingsSky.soft(night)).toggleable(rule != null, role = Role.Switch) { on ->
                            // D243: the panel's minutes for a first iqama reminder, else ten.
                            session.setIqamaRule(prayer, if (on) IqamaRule.MinutesAfterAdhan(PanelSettings.minutes(NoticeKind.IQAMA) ?: 10) else null)
                        }.semantics { contentDescription = tr("تذكير إقامة {}", prayer.title) }.testTag("iqama.toggle").padding(horizontal = 14.dp, vertical = 8.dp),
                        Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
                    ) {
                        Text(tr("التذكير"), Modifier.clearAndSetSemantics {}, style = Type.subheadline.semibold(), color = SettingsSky.ink(night))
                        Switch(rule != null, null, colors = reminderSwitchColors(SettingsSky.gold(night)))
                    }
                    RoundButton(Icons.Rounded.Add, if (isFixed) tr("أكثر تأخرًا بدقيقة") else tr("أكثر بدقيقة"), rule != null, night) { bump(1) }
                }
            },
        )
        // The trial: the same notification drops in from the top and goes away.
        AnimatedVisibility(
            island, Modifier.statusBarsPadding().padding(start = 12.dp, end = 12.dp, top = 56.dp),
            enter = slideInVertically(spring(0.78f, 160f)) { -it * 2 } + fadeIn(), exit = slideOutVertically { -it * 2 } + fadeOut(),
        ) { NotificationCard(prayer, tr("الآن"), night = true, Modifier.testTag("iqama.island"), tr("إغلاق")) { island = false } }
    }
}

private fun minutesText(minutes: Int) = Arabic.count(minutes, "دقيقة", "دقيقتين", "دقائق", one = "دقيقة واحدة")

/** The next prayer still ahead today; Fajr when the day is over or the times are not known. */
private fun WaqarSession.prayerAhead(): Prayer = Prayer.entries.firstOrNull { (today?.time(it) ?: Instant.MAX) > Instant.now() } ?: Prayer.FAJR

/** Starts from today's iqama, so the clock does not jump. */
private fun WaqarSession.fixedTime(from: Instant?): IqamaRule =
    (from ?: Instant.now()).atZone(zone).let { IqamaRule.FixedTime(it.hour, it.minute) }

/** Keeps today's gap when it is allowed, ten minutes otherwise. */
private fun afterAdhan(adhan: Instant?, iqama: Instant?): IqamaRule {
    val gap = if (adhan == null || iqama == null) 10 else (Duration.between(adhan, iqama).seconds / 60.0).roundToInt()
    return IqamaRule.MinutesAfterAdhan(gap.takeIf { it in 1..180 } ?: 10)
}

@Composable
private fun NoNotice(prayer: Prayer, ink: Color) = Box(
    Modifier.padding(top = 10.dp).fillMaxWidth().heightIn(min = 62.dp).drawBehind {
        val dash = PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 4.dp.toPx()))
        drawRoundRect(ink.copy(alpha = 0.25f), cornerRadius = CornerRadius(22.dp.toPx()), style = Stroke(1.2.dp.toPx(), pathEffect = dash))
    }.padding(12.dp),
    Alignment.Center,
) { Text(tr("لن يصلك إشعار لإقامة {}", prayer.title), style = Type.footnote, color = ink.copy(alpha = 0.7f), textAlign = TextAlign.Center) }

/** The real iqama notification, word for word, with WAQAR's icon. It stays white on either background. */
@Composable
private fun NotificationCard(prayer: Prayer, time: String, night: Boolean, modifier: Modifier, clickLabel: String, onClick: () -> Unit) {
    val shape = RoundedCornerShape(22.dp)
    Row(
        modifier.fillMaxWidth().shadow(if (night) 10.dp else 5.dp, shape).background(hex(0xF6F6F5), shape).clip(shape)
            .clickable(onClickLabel = clickLabel, onClick = onClick).padding(12.dp),
        Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
    ) {
        ReminderAppIcon(38.dp)
        Column(Modifier.weight(1f)) {
            Row {
                Text(tr("وقار"), Modifier.weight(1f), style = Type.caption.bold(), color = hex(0x111111))
                Text(time, style = Type.caption, color = hex(0x5F5F5F))
            }
            Text(tr("إقامة صلاة {}", prayer.title), style = Type.subheadline.bold(), color = hex(0x111111))
            Text(tr("حان موعد إقامة الصلاة"), style = Type.footnote, color = hex(0x333333))
        }
    }
}

@Composable
private fun Pager(prayer: Prayer, ink: Color, withReminder: Set<Prayer>, choose: (Prayer) -> Unit) =
    Column(verticalArrangement = Arrangement.spacedBy(4.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Crossfade(prayer, label = "prayer") { Text(it.title, style = Type.title2.bold(), color = ink) }
        Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
            Prayer.entries.forEach { item ->
                val on = item == prayer
                val width by animateDpAsState(if (on) 22.dp else 8.dp, label = "dot")
                val color by animateColorAsState(if (on) ink else ink.copy(alpha = 0.25f), label = "dot")
                Box(
                    Modifier.size(width = 36.dp, height = 44.dp).clip(CircleShape).selectable(on, role = Role.Tab) { choose(item) }.semantics {
                        contentDescription = item.title + if (item in withReminder) tr("، التذكير يعمل") else ""
                    }.testTag("iqama.prayer.${item.id}"),
                    Alignment.Center,
                ) { Box(Modifier.width(width).height(8.dp).background(color, CircleShape)) }
            }
        }
        Text(tr("اسحب يمينًا ويسارًا لتغيير الصلاة"), Modifier.clearAndSetSemantics {}, style = Type.caption, color = ink.copy(alpha = 0.6f))
    }

/** One minute a tap; holding it repeats. */
@Composable
private fun RoundButton(icon: ImageVector, label: String, enabled: Boolean, night: Boolean, onClick: () -> Unit) {
    val view = LocalView.current
    val step by rememberUpdatedState {
        ViewCompat.performHapticFeedback(view, HapticFeedbackConstantsCompat.SEGMENT_TICK)
        onClick()
    }
    val touch = remember { MutableInteractionSource() }
    val pressed by touch.collectIsPressedAsState()
    var repeated by remember { mutableStateOf(false) }
    LaunchedEffect(pressed, enabled) {
        if (!pressed || !enabled) return@LaunchedEffect
        repeated = false
        delay(450)
        while (true) { repeated = true; step(); delay(90) }
    }
    Box(
        Modifier.size(62.dp).alpha(if (enabled) 1f else 0.35f).clip(CircleShape).background(SettingsSky.soft(night)).border(1.dp, SettingsSky.ink(night).copy(alpha = 0.12f), CircleShape)
            .clickable(touch, ripple(), enabled, role = Role.Button) { if (!repeated) step(); repeated = false },
        Alignment.Center,
    ) { Icon(icon, label, Modifier.size(28.dp), tint = SettingsSky.ink(night)) }
}
