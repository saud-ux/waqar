package com.saudux.waqar.ui.calendar

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.EaseOut
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.HijriMonth
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.LocalDate
import java.time.temporal.ChronoUnit

/** The Umm al-Qura month with its occasions and white days (D24), worked out on the phone. */
@Composable
fun HijriCalendarScreen() {
    val session = LocalContext.current.waqar.session
    var offset by rememberSaveable { mutableIntStateOf(0) }
    var selected by rememberSaveable { mutableStateOf<LocalDate?>(null) }
    val today = HijriCalendar.today(maxOf(session.clock, Instant.now()), session.zone)
    fun move(step: Int) { offset += step; selected = null }
    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        WaqarTopBar("التقويم الهجري")
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 14.dp, vertical = 12.dp),
            Arrangement.spacedBy(14.dp),
        ) {
            val month = remember(today, offset) { HijriCalendar.month(today.date, offset) }
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Arrow(Icons.Rounded.ChevronRight, "الشهر السابق") { move(-1) }
                Fade(month, Modifier.weight(1f).padding(horizontal = 8.dp)) {
                    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally) {
                        Text(it.title, style = Type.title3.bold(), color = Horizon.ink, textAlign = TextAlign.Center)
                        Text(it.gregorianTitle, style = Type.caption, color = Horizon.muted, textAlign = TextAlign.Center)
                    }
                }
                Arrow(Icons.Rounded.ChevronLeft, "الشهر التالي") { move(1) }
            }
            Column(Modifier.fillMaxWidth().horizonCard(22.dp).padding(10.dp), Arrangement.spacedBy(6.dp)) {
                Fade(month) { shown -> Grid(shown, today.date, selected) { date -> selected = date.takeIf { it != selected } } }
                Row(Modifier.align(Alignment.CenterHorizontally).clearAndSetSemantics {}, Arrangement.spacedBy(14.dp)) {
                    Legend(Horizon.accent, "اليوم")
                    Legend(Horizon.gold, "مناسبة")
                    Legend(Horizon.goldSoft, "الأيام البيض")
                }
            }
            DayInfo(selected?.let(::HijriDay) ?: today, today)
            Upcoming(today)
        }
    }
}

@Composable
private fun Fade(month: HijriMonth, modifier: Modifier = Modifier, content: @Composable (HijriMonth) -> Unit) = AnimatedContent(
    month, modifier, { fadeIn(tween(250, easing = EaseOut)) togetherWith fadeOut(tween(250, easing = EaseOut)) }, Alignment.TopCenter, "month",
) { content(it) }

@Composable
private fun Arrow(icon: ImageVector, label: String, onClick: () -> Unit) = Box(
    Modifier.size(44.dp).clip(CircleShape).background(Horizon.card).border(1.dp, Horizon.track, CircleShape).clickable(role = Role.Button, onClick = onClick),
    Alignment.Center,
) { Icon(icon, label, tint = Horizon.accent) }

@Composable
private fun Grid(month: HijriMonth, today: LocalDate, selected: LocalDate?, onTap: (LocalDate) -> Unit) = Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        for (letter in HijriCalendar.weekdayLetters) Text(letter, Modifier.weight(1f), style = Type.caption2, color = Horizon.muted, textAlign = TextAlign.Center)
    }
    for (week in (List(month.leadingBlanks) { null } + month.days).chunked(7)) Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        for (i in 0..6) {
            val day = week.getOrNull(i)
            if (day == null) Spacer(Modifier.weight(1f))
            else DayCell(day, day.date == today, day.date == selected, Modifier.weight(1f)) { onTap(day.date) }
        }
    }
}

@Composable
private fun DayCell(day: HijriDay, isToday: Boolean, isSelected: Boolean, modifier: Modifier, onTap: () -> Unit) {
    val shape = RoundedCornerShape(12.dp)
    val fill = if (isToday) Horizon.accent else if (day.isWhiteDay) Horizon.goldSoft else Color.Transparent
    Column(
        modifier.heightIn(min = 50.dp).clip(shape).background(fill).then(if (isSelected) Modifier.border(2.dp, Horizon.accent, shape) else Modifier)
            .clickable(role = Role.Button, onClick = onTap).clearAndSetSemantics {
                contentDescription = day.fullText
                stateDescription = listOfNotNull(day.occasion, "من الأيام البيض".takeIf { day.isWhiteDay }, "اليوم".takeIf { isToday }).joinToString("، ")
                this.selected = isSelected
            },
        Arrangement.spacedBy(1.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
    ) {
        Text("${day.day}", style = Type.subheadline.bold(), color = if (isToday) Horizon.onAccent else Horizon.ink, maxLines = 1)
        Text("${day.date.dayOfMonth}", style = Type.caption2.copy(fontSize = 10.sp), color = if (isToday) Horizon.onAccent.copy(alpha = 0.85f) else Horizon.muted, maxLines = 1)
        Spacer(Modifier.size(5.dp).alpha(if (day.occasion == null) 0f else 1f).background(if (isToday) hex(0xE3C995) else Horizon.gold, CircleShape))
    }
}

@Composable
private fun Legend(color: Color, text: String) = Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
    Spacer(Modifier.size(9.dp).background(color, CircleShape))
    Text(text, style = Type.caption2, color = Horizon.muted)
}

@Composable
private fun DayInfo(day: HijriDay, today: HijriDay) =
    Column(Modifier.fillMaxWidth().horizonCard(22.dp).padding(16.dp).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(4.dp)) {
        val away = ChronoUnit.DAYS.between(today.date, day.date).toInt()
        Text(day.fullText, style = Type.headline, color = Horizon.ink)
        Text(day.gregorianText, style = Type.subheadline, color = Horizon.muted)
        day.occasion?.let {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.AutoAwesome, null, Modifier.size(16.dp), tint = Horizon.gold)
                Text(it, style = Type.subheadline.semibold(), color = Horizon.gold)
            }
        }
        if (day.isWhiteDay) Text("من الأيام البيض", style = Type.subheadline, color = Horizon.muted)
        if (away != 0) Text(if (away > 0) HijriCalendar.distance(away) else "قبل ${-away} يومًا", style = Type.footnote, color = Horizon.muted)
    }

@Composable
private fun Upcoming(today: HijriDay) = Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
    Text("المناسبات القادمة", Modifier.padding(horizontal = 4.dp).semantics { heading() }, style = Type.headline, color = Horizon.ink)
    val items = remember(today) { HijriCalendar.upcoming(today.date) }
    Column(Modifier.fillMaxWidth().horizonCard(22.dp)) {
        items.forEachIndexed { index, (day, away) ->
            if (index > 0) HorizontalDivider(Modifier.padding(start = 16.dp), color = Horizon.track)
            Row(
                Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 10.dp).semantics(mergeDescendants = true) {},
                Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
            ) {
                Column(Modifier.widthIn(min = 64.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("${day.day}", style = Type.title3.bold(), color = Horizon.accent)
                    Text(day.monthName, style = Type.caption2, color = Horizon.muted)
                }
                Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                    Text(day.occasion.orEmpty(), style = Type.subheadline.semibold(), color = Horizon.ink)
                    Text("${day.weekday} · ${day.gregorianText}", style = Type.caption, color = Horizon.muted)
                }
                Text(HijriCalendar.distance(away), Modifier.background(Horizon.goldSoft, CircleShape).padding(horizontal = 8.dp, vertical = 3.dp),
                    style = Type.caption.bold(), color = Horizon.goldInk)
            }
        }
    }
}
