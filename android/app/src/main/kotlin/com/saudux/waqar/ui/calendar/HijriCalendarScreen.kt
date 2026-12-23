package com.saudux.waqar.ui.calendar

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.zIndex
import androidx.core.view.HapticFeedbackConstantsCompat
import androidx.core.view.ViewCompat
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.HijriMonth
import com.saudux.waqar.core.OccasionsPanel
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.aheadChevron
import com.saudux.waqar.ui.backChevron
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.home.softShadow
import com.saudux.waqar.ui.rightwards
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import kotlin.math.abs
import kotlinx.coroutines.launch

/**
 * The Umm al-Qura month with its occasions and white days (D24), worked out on the phone, as a sheet of
 * a wall calendar on its wire (D221): another month turns the sheet over the wire, by the arrows, a drag
 * or the folded corner.
 */
@Composable
fun HijriCalendarScreen() {
    val session = LocalContext.current.waqar.session
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val scroll = rememberScrollState()
    var offset by rememberSaveable { mutableIntStateOf(0) }
    var selected by rememberSaveable { mutableStateOf<LocalDate?>(null) }
    /** The month the sheet turns from; the same as [offset] when nothing turns. */
    var leaving by remember { mutableIntStateOf(offset) }
    val today = HijriCalendar.today(maxOf(session.clock, Instant.now()), session.zone)
    val turn = remember(offset) { Animatable(0f) }
    LaunchedEffect(offset) {
        if (leaving == offset) return@LaunchedEffect
        turn.animateTo(1f, tween(550, easing = FastOutSlowInEasing))
        leaving = offset
    }

    fun show(month: Int, day: LocalDate?) {
        selected = day
        if (month == offset) return
        leaving = offset
        offset = month
        ViewCompat.performHapticFeedback(view, HapticFeedbackConstantsCompat.SEGMENT_TICK)
    }
    fun move(step: Int) = show(offset + step, null)

    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        WaqarTopBar(tr("التقويم الهجري"))
        Column(Modifier.fillMaxSize().verticalScroll(scroll).padding(vertical = 12.dp), Arrangement.spacedBy(20.dp)) {
            val month = remember(today, offset) { HijriCalendar.month(today.date, offset) }
            Column(Modifier.padding(horizontal = 14.dp)) {
                Header(month, if (offset == 0 && (selected ?: today.date) == today.date) null else ({ show(0, null) }), Modifier.zIndex(2f), ::move)
                Box(
                    Modifier.zIndex(1f).pullUp(4.dp).pointerInput(Unit) {
                        var start = Offset.Zero
                        var end = Offset.Zero
                        detectHorizontalDragGestures(
                            onDragStart = { start = it; end = it },
                            onDragEnd = {
                                // As on the day's leaf: in Arabic a drag to the right turns to what comes next.
                                val (dx, dy) = end - start
                                if (abs(dx) > 40.dp.toPx() && abs(dx) > abs(dy) * 1.5f) move(if (dx > 0) rightwards else -rightwards)
                            },
                        ) { change, _ -> end = change.position }
                    },
                    Alignment.BottomCenter,
                ) {
                    Thickness(left = 29)
                    Box(Modifier.padding(bottom = 10.dp).fillMaxWidth(), Alignment.TopCenter) {
                        val from = leaving
                        val turned = if (from == offset) 0f else turn.value
                        val isBack = offset < from
                        Sheet(month, today, offset, selected, if (isBack) Modifier.turning(1 - turned).zIndex(1f) else Modifier, { move(1) }) { selected = it }
                        if (from != offset) {
                            val old = remember(today, from) { HijriCalendar.month(today.date, from) }
                            Sheet(old, today, from, null, (if (isBack) Modifier else Modifier.turning(turned)).clearAndSetSemantics {}, {}) {}
                        }
                    }
                }
            }
            Upcoming(today) { day ->
                show((day.year - today.year) * 12 + day.month - today.month, day.date)
                scope.launch { scroll.animateScrollTo(0) }
            }
        }
    }
}

/** Lifts the sheet over the wire at its top: 0 lies flat, 1 is out of sight. */
private fun Modifier.turning(turned: Float) = graphicsLayer {
    transformOrigin = TransformOrigin(0.5f, 0f)
    rotationX = 90f * turned
    cameraDistance = 30 * density
    alpha = if (turned >= 1f) 0f else 1f
}.drawWithContent {
    drawContent()
    drawOutline(leafShape.createOutline(size, layoutDirection, this), Color.Black, alpha = 0.22f * turned)
}

@Composable
private fun Header(month: HijriMonth, onToday: (() -> Unit)?, modifier: Modifier, onMove: (Int) -> Unit) = Box(
    modifier.fillMaxWidth().softShadow(headerShape, deep.copy(alpha = 0.25f), 6.dp, 3.dp)
        .background(Brush.verticalGradient(listOf(Horizon.heroTop, Horizon.heroBottom)), headerShape),
) {
    Row(Modifier.fillMaxWidth().padding(start = 12.dp, end = 12.dp, top = 14.dp, bottom = 22.dp), verticalAlignment = Alignment.CenterVertically) {
        Arrow(backChevron, tr("الشهر السابق")) { onMove(-1) }
        Column(Modifier.weight(1f).padding(horizontal = 8.dp).heightIn(min = 54.dp), Arrangement.spacedBy(2.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
            Text(month.title, style = Type.title3.bold(), color = Horizon.onHero, textAlign = TextAlign.Center)
            if (onToday == null) Text(month.gregorianTitle, style = Type.caption, color = Horizon.onHero.copy(alpha = 0.86f), textAlign = TextAlign.Center)
            else Text(tr("عودة لليوم"), Modifier.clip(CircleShape).clickable(role = Role.Button, onClick = onToday).background(Horizon.onHero.copy(alpha = 0.16f)).padding(horizontal = 14.dp, vertical = 3.dp),
                style = Type.caption.bold(), color = hex(0xF3D999))
        }
        Arrow(aheadChevron, tr("الشهر التالي")) { onMove(1) }
    }
    // The wire that holds the sheets.
    Row(Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(horizontal = 16.dp).offset(y = 11.dp), Arrangement.SpaceBetween) {
        repeat(14) {
            Spacer(Modifier.size(7.dp, 24.dp).softShadow(CircleShape, Color.Black.copy(alpha = 0.22f), 1.dp, 1.dp)
                .background(Brush.horizontalGradient(listOf(hex(0x7F796C), hex(0xF6F1E6), hex(0x8A8375))), CircleShape))
        }
    }
}

@Composable
private fun Arrow(icon: ImageVector, label: String, onClick: () -> Unit) = Box(
    Modifier.size(44.dp).clip(CircleShape).background(Horizon.onHero.copy(alpha = 0.14f)).clickable(role = Role.Button, onClick = onClick),
    Alignment.Center,
) { Icon(icon, label, tint = Horizon.onHero) }

/** One month on cream paper, in every look (D31). Under it the chosen day: today, or the 1st of another month. */
@Composable
private fun Sheet(month: HijriMonth, today: HijriDay, offset: Int, selected: LocalDate?, modifier: Modifier, onCorner: () -> Unit, onTap: (LocalDate) -> Unit) {
    val dark = LocalLook.current.isDark
    Box(
        modifier.fillMaxWidth().softShadow(leafShape, warmShade.copy(alpha = 0.10f), 8.dp, 4.dp)
            .drawWithContent {
                drawContent()
                if (dark) drawOutline(leafShape.createOutline(size, layoutDirection, this), Color.Black, alpha = 0.08f)
            }
            .background(paper, leafShape),
    ) {
        CompositionLocalProvider(LocalLook provides Look.LIGHT) {
            val day = selected?.let(::HijriDay) ?: if (offset == 0) today else month.days.first()
            Column(Modifier.fillMaxWidth().padding(start = 12.dp, end = 12.dp, top = 24.dp, bottom = 44.dp)) {
                Grid(month, today.date, day.date.takeIf { it != today.date }, onTap)
                HorizontalDivider(Modifier.padding(top = 8.dp, bottom = 12.dp), color = rule)
                DayInfo(day, today)
            }
            // The arrow above says the same, so the corner is silent.
            Corner(Modifier.align(Alignment.BottomEnd).clearAndSetSemantics {}.clickable(remember { MutableInteractionSource() }, null, onClick = onCorner))
        }
    }
}

/** The corner folded up where the next page is, with a glimpse of the sheet under it. */
@Composable
private fun Corner(modifier: Modifier) = Spacer(modifier.size(48.dp).clip(RoundedCornerShape(bottomEnd = 20.dp)).drawBehind {
    val s = size.width
    // Drawn for a corner at the left and mirrored for a language read from left to right.
    scale(if (layoutDirection == LayoutDirection.Rtl) 1f else -1f, 1f) {
        drawPath(Path().apply { moveTo(0f, 0f); lineTo(s, s); lineTo(0f, s); close() },
            Brush.linearGradient(0f to hex(0xA8966F), 0.22f to hex(0xE4D9C1), 1f to hex(0xEFE7D5), start = Offset(s / 2, s / 2), end = Offset(0f, s)))
        drawPath(Path().apply { moveTo(0f, 0f); lineTo(s, 0f); lineTo(s, s); close() },
            Brush.linearGradient(0f to hex(0xE2D5B8), 0.55f to hex(0xFFFEFA), 1f to hex(0xF3EBDA), start = Offset(s / 2, s / 2), end = Offset(s, 0f)))
        drawPath(Path().apply { moveTo(0f, 0f); lineTo(s, 0f); lineTo(s, s) }, warmShade.copy(alpha = 0.10f), style = Stroke(1.dp.toPx()))
    }
})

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
                stateDescription = listOfNotNull(day.occasion, tr("من الأيام البيض").takeIf { day.isWhiteDay }, tr("اليوم").takeIf { isToday }).joinToString(tr("، "))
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
private fun DayInfo(day: HijriDay, today: HijriDay) = Row(
    Modifier.fillMaxWidth().padding(horizontal = 4.dp).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
) {
    val away = ChronoUnit.DAYS.between(today.date, day.date).toInt()
    Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
        Text(day.fullText, style = Type.callout.bold(), color = Horizon.ink)
        Text(day.gregorianText, style = Type.footnote, color = Horizon.muted)
        (day.occasion ?: tr("من الأيام البيض").takeIf { day.isWhiteDay })?.let { Text(it, style = Type.footnote.bold(), color = Horizon.goldInk) }
    }
    Text(if (away >= 0) HijriCalendar.distance(away) else tr("قبل {}", Arabic.days(-away)),
        Modifier.background(Horizon.goldSoft, CircleShape).padding(horizontal = 11.dp, vertical = 4.dp), style = Type.footnote.bold(), color = Horizon.goldInk)
}

/** The occasions ahead as small sheets of their own; a tap opens the month of one. */
@Composable
private fun Upcoming(today: HijriDay, onOpen: (HijriDay) -> Unit) = Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
    Text(tr("المناسبات القادمة"), Modifier.padding(horizontal = 18.dp).semantics { heading() }, style = Type.headline, color = Horizon.ink)
    val items = remember(today, OccasionsPanel.now()) { HijriCalendar.upcoming(today.date) }
    val width = (112 * LocalDensity.current.fontScale.coerceIn(1f, 1.7f)).dp
    Row(Modifier.horizontalScroll(rememberScrollState()).padding(start = 14.dp, end = 14.dp, bottom = 12.dp).height(IntrinsicSize.Max), Arrangement.spacedBy(10.dp)) {
        for ((day, away) in items) {
            val shape = RoundedCornerShape(14.dp)
            Column(
                Modifier.width(width).fillMaxHeight().softShadow(shape, warmShade.copy(alpha = 0.16f), 5.dp, 3.dp).clip(shape).background(paper)
                    .clickable(role = Role.Button) { onOpen(day) }.clearAndSetSemantics {
                        contentDescription = listOf(day.occasion.orEmpty(), day.fullText, day.gregorianText, HijriCalendar.distance(away)).joinToString(tr("، "))
                    },
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                CompositionLocalProvider(LocalLook provides Look.LIGHT) {
                    Text(day.monthName, Modifier.fillMaxWidth().background(Brush.verticalGradient(listOf(Horizon.heroTop, Horizon.heroBottom))).padding(vertical = 6.dp),
                        style = Type.footnote.bold(), color = Horizon.onHero, textAlign = TextAlign.Center, maxLines = 1)
                    Text("${day.day}", Modifier.padding(top = 4.dp), style = Type.title3.bold().copy(fontSize = 34.sp, lineHeight = 44.sp), color = Horizon.ink)
                    Text(shortOccasion(day), Modifier.padding(horizontal = 6.dp), style = Type.footnote.bold(), color = Horizon.ink, textAlign = TextAlign.Center)
                    Spacer(Modifier.weight(1f))
                    Text(HijriCalendar.distance(away), Modifier.padding(start = 6.dp, end = 6.dp, top = 2.dp, bottom = 11.dp), style = Type.footnote.bold(), color = Horizon.goldInk, textAlign = TextAlign.Center)
                }
            }
        }
    }
}

/** The month stands above it, so «بداية شهر رمضان» is only «رمضان». */
private fun shortOccasion(day: HijriDay) = when (day.month * 100 + day.day) {
    901 -> day.monthName
    101 -> tr("رأس السنة")
    else -> day.occasion.orEmpty()
}
