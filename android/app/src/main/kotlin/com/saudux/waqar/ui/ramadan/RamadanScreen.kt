package com.saudux.waqar.ui.ramadan

import android.graphics.Paint
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.asAndroidPath
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.HapticFeedbackConstantsCompat
import androidx.core.view.ViewCompat
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.MethodResolution
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.Ramadan
import com.saudux.waqar.core.RamadanLog
import com.saudux.waqar.data.PlaceStatus
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.CountdownText
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.calendar.brandNumbers
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.ZoneId
import kotlin.math.roundToInt
import kotlinx.coroutines.delay

/** The Ramadan night (D89): a navy sky with gold, cream text and warm grey detail, in both appearances. */
private object Night {
    val sky = hex(0x24346B)
    val navy2 = hex(0x141D42)
    val navy = hex(0x0F1630)
    /** The ground under the mosque skyline, behind the cards. */
    val ground = hex(0x0A1026)
    val cream = hex(0xFFF6E2)
    val soft = hex(0xC9BFA8)
    val gold = hex(0xE9C97E)
    val gold2 = hex(0xC9A25A)
    val glow = hex(0xFFE3A6)
}

/** The time now, again every second. */
@Composable
internal fun rememberNow(): State<Instant> = produceState(Instant.now()) {
    while (true) {
        delay(1_000 - System.currentTimeMillis() % 1_000)
        value = Instant.now()
    }
}

/**
 * «رمضان» (D30, D89): the days left before the month, and during it the fast's countdown, the five
 * prayers and the day's checklist; then the khatma plan and the iftar dua. [previewDay] shows a chosen
 * Ramadan day, for tests and pictures only.
 */
@Composable
fun RamadanScreen(previewDay: Int? = null) {
    val app = LocalContext.current.waqar
    val session = app.session
    val today = HijriCalendar.today(maxOf(session.clock, Instant.now()), session.zone)
    val day = previewDay ?: today.day.takeIf { today.month == 9 }
    val scroll = rememberScrollState()
    val barShade by animateFloatAsState(if (scroll.value > 0) 0.96f else 0f, label = "bar")
    LightStatusBar()
    Scaffold(
        containerColor = Night.ground, contentWindowInsets = WindowInsets(0),
        topBar = { WaqarTopBar("رمضان", Modifier.drawBehind { drawRect(Night.navy, alpha = barShade) }, tint = Night.cream) },
    ) { inner ->
        Column(Modifier.fillMaxSize().verticalScroll(scroll).padding(top = inner.calculateTopPadding())) {
            Column(Modifier.fillMaxWidth().drawBehind { nightSky() }.padding(horizontal = 16.dp), Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
                if (day != null) DuringHero(day, session) else BeforeHero(session.zone)
            }
            Spacer(Modifier.fillMaxWidth().height(50.dp).drawBehind { skyline() })
            Column(Modifier.padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 28.dp), Arrangement.spacedBy(12.dp)) {
                if (day != null) Checklist(day, today.year, session)
                Plan(day, today.year)
                remember { Ramadan.iftarDua(app.library.adhkar) }?.let { DuaCard(it) }
            }
        }
    }
}

// Before Ramadan («أ١»)

@Composable
private fun BeforeHero(zone: ZoneId) {
    val now by rememberNow()
    val date = now.atZone(zone).toLocalDate()
    val (start, days) = remember(date, zone) { Ramadan.untilRamadan(now, zone) }
    Crescent(84.dp, Modifier.padding(top = 18.dp, bottom = 10.dp).drawBehind {
        val radius = 95.dp.toPx()
        drawCircle(Brush.radialGradient(listOf(Night.gold.copy(alpha = 0.22f), Night.gold.copy(alpha = 0f)), center, radius), radius)
    })
    Text("رمضان كريم", style = Type.largeTitle.bold(), color = Night.cream)
    Text("رمضان ${start.year} هـ · يبدأ ${start.gregorianText}", style = Type.caption, color = Night.soft, textAlign = TextAlign.Center)
    val left = (start.date.atStartOfDay(zone).toEpochSecond() - now.epochSecond).coerceAtLeast(0)
    Column(
        Modifier.padding(top = 10.dp, bottom = 18.dp).clearAndSetSemantics { contentDescription = "رمضان ${HijriCalendar.distance(days)}" },
        Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally,
    ) {
        val wholeDays = (left / 86_400).toInt()
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("$wholeDays", Modifier.alignByBaseline(), style = brandNumbers(60, FontWeight.Bold), color = Night.gold)
            Text(countWord(wholeDays, "يوم", "يومان", "أيام", "يومًا"), Modifier.alignByBaseline(), style = Type.title3.bold(), color = Night.cream)
        }
        Text(clockLine(left), style = Type.footnote.copy(fontFeatureSettings = "tnum"), color = Night.soft, textAlign = TextAlign.Center)
    }
}

/** «4 ساعات · 58 دقيقة · 17 ثانية». */
internal fun clockLine(seconds: Long): String {
    val (h, m, s) = Triple((seconds / 3_600 % 24).toInt(), (seconds / 60 % 60).toInt(), (seconds % 60).toInt())
    return "$h ${countWord(h, "ساعة", "ساعتان", "ساعات", "ساعة")} · " +
        "$m ${countWord(m, "دقيقة", "دقيقتان", "دقائق", "دقيقة")} · " +
        "$s ${countWord(s, "ثانية", "ثانيتان", "ثوانٍ", "ثانية")}"
}

/** The word after an Arabic count: 1 «يوم», 2 «يومان», 3–10 «أيام», 11–99 «يومًا», else «يوم». */
internal fun countWord(n: Int, one: String, two: String, few: String, many: String): String = when {
    n == 1 -> one
    n == 2 -> two
    n % 100 in 3..10 -> few
    n % 100 in 11..99 -> many
    else -> one
}

// During Ramadan («خ١»)

@Composable
private fun DuringHero(day: Int, session: WaqarSession) {
    val now by rememberNow()
    Crescent(48.dp, Modifier.padding(top = 12.dp, bottom = 6.dp))
    Text("رمضان مبارك", style = Type.title.bold(), color = Night.cream)
    Text("اليوم $day من رمضان", style = Type.caption, color = Night.soft)
    val phase = Ramadan.phase(now, session.days)
    if (phase == null) Text(noTimesMessage(session), Modifier.padding(top = 6.dp), style = Type.footnote, color = Night.soft, textAlign = TextAlign.Center)
    else {
        Column(Modifier.padding(top = 6.dp).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally) {
            Text(phase.kind.countdownLabel, style = Type.caption.bold(), color = Night.gold, textAlign = TextAlign.Center)
            CountdownText(phase.target, brandNumbers(40, FontWeight.Bold), Night.cream)
        }
        phase.fastFraction?.let { FastTrack(it, session) }
    }
    PrayerChips(now, session)
    Spacer(Modifier.height(12.dp))
}

/** Fajr to Maghrib, from the right: the gold part is the fast already done, the glowing dot is now. */
@Composable
private fun FastTrack(fraction: Double, session: WaqarSession) = Column(
    Modifier.fillMaxWidth().padding(start = 6.dp, end = 6.dp, top = 8.dp)
        .clearAndSetSemantics { contentDescription = "مضى من الصيام"; stateDescription = "${(fraction * 100).toInt()}%" },
    Arrangement.spacedBy(4.dp),
) {
    Spacer(Modifier.fillMaxWidth().height(13.dp).drawBehind {
        val round = CornerRadius(size.height / 2)
        val done = size.width * fraction.toFloat()
        drawRoundRect(Color.White.copy(alpha = 0.1f), cornerRadius = round)
        drawRoundRect(Brush.horizontalGradient(listOf(Night.gold, Night.gold2), size.width - done, size.width),
            Offset(size.width - done, 0f), Size(done, size.height), round)
        val radius = size.height / 2
        val dot = Offset(size.width - maxOf(done, radius), radius)
        drawCircle(Brush.radialGradient(0.4f to Night.glow.copy(alpha = 0.6f), 1f to Night.glow.copy(alpha = 0f), center = dot, radius = radius * 2.4f), radius * 2.4f, dot)
        drawCircle(Night.glow, radius, dot)
    })
    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
        Text("السحور انتهى ${shortClock(session, Prayer.FAJR)}", style = Type.caption2, color = Night.soft)
        Text("الإفطار ${shortClock(session, Prayer.MAGHRIB)}", style = Type.caption2, color = Night.soft)
    }
}

private fun shortClock(session: WaqarSession, prayer: Prayer) = session.today?.let { Arabic.clock(it.time(prayer), session.zone) } ?: "—"

/** All five prayers; the next one is gold, and Fajr and Maghrib carry «السحور» and «الإفطار». */
@Composable
private fun PrayerChips(now: Instant, session: WaqarSession) {
    val times = session.today?.times ?: return
    val next = Prayer.entries.firstOrNull { times.getValue(it) > now }
    // The tag does not grow with the phone's text size: it would cover the prayer's name.
    val tagSize = with(LocalDensity.current) { 9.dp.toSp() }
    Row(Modifier.fillMaxWidth().padding(top = 14.dp), Arrangement.spacedBy(5.dp)) {
        for (prayer in Prayer.entries) {
            val isNext = prayer == next
            val tag = when (prayer) { Prayer.FAJR -> "السحور"; Prayer.MAGHRIB -> "الإفطار"; else -> null }
            val shape = RoundedCornerShape(12.dp)
            Box(Modifier.weight(1f).semantics(mergeDescendants = true) { selected = isNext }, Alignment.TopCenter) {
                Column(
                    Modifier.fillMaxWidth().background(if (isNext) Night.gold else Color.White.copy(alpha = 0.06f), shape)
                        .border(1.dp, if (isNext) Night.gold else Night.gold.copy(alpha = if (tag == null) 0.18f else 0.55f), shape)
                        .padding(start = 2.dp, end = 2.dp, top = if (tag == null) 6.dp else 10.dp, bottom = 6.dp),
                    Arrangement.spacedBy(1.dp), Alignment.CenterHorizontally,
                ) {
                    Text(prayer.arabicName, style = Type.caption2.semibold(), color = if (isNext) Night.navy2 else Night.soft, maxLines = 1,
                        autoSize = TextAutoSize.StepBased(7.sp, 11.sp, 0.5.sp))
                    Text(Arabic.clock(times.getValue(prayer), session.zone), style = Type.time(13), color = if (isNext) Night.navy2 else Night.cream, maxLines = 1,
                        autoSize = TextAutoSize.StepBased(9.sp, 13.sp, 0.5.sp))
                }
                // A solid pill on the chip's top edge; the chip's text starts below it.
                if (tag != null) {
                    val iftar = prayer == Prayer.MAGHRIB
                    Text(
                        tag,
                        Modifier.offset(y = (-8).dp).wrapContentWidth(unbounded = true).background(if (iftar) Night.gold else hex(0x18224A), CircleShape)
                            .border(1.dp, if (iftar) Color.Transparent else Night.gold.copy(alpha = 0.7f), CircleShape).padding(horizontal = 6.dp, vertical = 1.dp),
                        style = Type.caption2.bold().copy(fontSize = tagSize), color = if (iftar) Night.navy2 else Night.gold, maxLines = 1,
                    )
                }
            }
        }
    }
}

private fun noTimesMessage(session: WaqarSession): String {
    val status = session.placeStatus
    return when {
        session.place == null && status is PlaceStatus.Unavailable -> status.explanation
        session.place == null && status == PlaceStatus.Locating -> "جارٍ تحديد موقعك…"
        session.place == null -> "حدّد موقعك أو اختر مدينتك لعرض المواقيت الفعلية."
        session.method is MethodResolution.NeedsUserChoice -> "اختر طريقة الحساب المعتمدة في بلدك من إعدادات الصلاة."
        session.calculationUnavailable -> "لا تُحسب مواقيت موثوقة لهذا اليوم في موقعك (الشمس لا تشرق أو لا تغرب)."
        else -> "لا توجد مواقيت محسوبة حاليًا."
    }
}

// Today

@Composable
private fun Checklist(day: Int, year: Int, session: WaqarSession) {
    val prefs = LocalContext.current.waqar.prefs
    val log = RamadanLog.parse(prefs.ramadanLog.value)
    Column(Modifier.nightCard()) {
        Text("يومك", Modifier.padding(bottom = 6.dp).semantics { heading() }, style = Type.headline, color = Night.gold)
        CheckRow("صيام اليوم", "يُستخدم لتذكير الإفطار إن فعّلته", session.todayKey in session.fastingDays) { session.setFasting(it, session.todayKey) }
        HorizontalDivider(color = Night.gold.copy(alpha = 0.16f))
        CheckRow("صلاة التراويح", "تسجيل لك فقط", log.prayedTarawih(year, day)) { prefs.ramadanLog.value = log.toggleTarawih(year, day).toJson() }
        HorizontalDivider(color = Night.gold.copy(alpha = 0.16f))
        CheckRow("ورد اليوم من القرآن", "يحسب في خطة الختمة", log.finishedWird(year, day)) { prefs.ramadanLog.value = log.toggleWird(year, day).toJson() }
    }
}

@Composable
private fun CheckRow(title: String, detail: String, isOn: Boolean, onChange: (Boolean) -> Unit) {
    val view = LocalView.current
    val box = RoundedCornerShape(8.dp)
    Row(
        Modifier.fillMaxWidth().toggleable(isOn, role = Role.Checkbox) {
            ViewCompat.performHapticFeedback(view, HapticFeedbackConstantsCompat.SEGMENT_TICK)
            onChange(it)
        }.padding(vertical = 8.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Box(Modifier.size(26.dp).background(if (isOn) Night.gold else Color.Transparent, box).border(1.5.dp, if (isOn) Night.gold else Night.gold.copy(alpha = 0.5f), box), Alignment.Center) {
            if (isOn) Icon(Icons.Rounded.Check, null, Modifier.size(18.dp), tint = Night.navy2)
        }
        Column(Modifier.weight(1f), Arrangement.spacedBy(1.dp)) {
            Text(title, style = Type.body.semibold(), color = Night.cream)
            Text(detail, style = Type.caption, color = Night.soft)
        }
    }
}

// Khatma plan

/** [day] is null before the month: the plan can be chosen, but there is no wird yet. */
@Composable
private fun Plan(day: Int?, year: Int) {
    val prefs = LocalContext.current.waqar.prefs
    val router = LocalRouter.current
    val plan = savedPlan(prefs.ramadanPlan.value)
    Column(Modifier.nightCard(), Arrangement.spacedBy(12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("خطة الختمة", Modifier.weight(1f).semantics { heading() }, style = Type.headline, color = Night.gold)
            Text("${pagesPerDay(plan).roundToInt()} صفحة يوميًا", style = Type.caption, color = Night.soft)
        }
        Row(Modifier.fillMaxWidth().background(Color.White.copy(alpha = 0.1f), RoundedCornerShape(10.dp)).padding(2.dp).selectableGroup()) {
            listOf("ختمة", "ختمتان", "ثلاث").forEachIndexed { index, name ->
                val isOn = plan == index + 1
                Box(
                    Modifier.weight(1f).heightIn(min = 36.dp).clip(RoundedCornerShape(8.dp)).background(Color.White.copy(alpha = if (isOn) 0.28f else 0f))
                        .selectable(isOn, role = Role.RadioButton) { prefs.ramadanPlan.value = "${index + 1}" },
                    Alignment.Center,
                ) { Text(name, style = if (isOn) Type.footnote.semibold() else Type.footnote, color = Color.White) }
            }
        }
        if (day == null) Text("يُقسَّم المصحف على أيام رمضان، ويظهر ورد كل يوم هنا عند دخول الشهر.", style = Type.caption, color = Night.soft)
        else {
            val log = RamadanLog.parse(prefs.ramadanLog.value)
            val wird = Ramadan.wird(day, plan)
            val doneDays = log.wirdDays(year)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
                    Text("ورد اليوم: الصفحات ${wird.from}–${wird.to}", style = Type.subheadline.semibold(), color = Night.cream)
                    Text(planStatus(day, doneDays, log.finishedWird(year, day), plan), style = Type.caption, color = Night.soft)
                }
                Text(
                    "ابدأ",
                    Modifier.clip(CircleShape).background(Night.gold).clickable(role = Role.Button) { router.push(Screen.Reader(wird.from)) }
                        .clearAndSetSemantics { contentDescription = "ابدأ ورد اليوم من الصفحة ${wird.from}" }.padding(horizontal = 16.dp, vertical = 8.dp),
                    style = Type.subheadline.bold(), color = Night.navy2,
                )
            }
            Spacer(Modifier.fillMaxWidth().height(4.dp).clearAndSetSemantics { contentDescription = "أيام الورد المكتملة"; stateDescription = "$doneDays من 30" }.drawBehind {
                val round = CornerRadius(size.height / 2)
                val done = size.width * (doneDays / 30f).coerceAtMost(1f)
                drawRoundRect(Color.White.copy(alpha = 0.14f), cornerRadius = round)
                drawRoundRect(Night.gold, Offset(size.width - done, 0f), Size(done, size.height), round)
            })
        }
    }
}

internal fun savedPlan(stored: String): Int = stored.toIntOrNull()?.takeIf { it in 1..3 } ?: 1
private fun pagesPerDay(plan: Int): Double = 604.0 * plan / 30

/** Where the reader stands: the pages of the days that should be done by now, less the finished ones. */
internal fun planStatus(day: Int, doneDays: Int, finishedToday: Boolean, plan: Int): String {
    val behind = ((day - doneDays) * pagesPerDay(plan)).roundToInt()
    return when {
        finishedToday && behind <= 0 -> "أنت على الخطة، بارك الله فيك."
        behind > 0 -> "متأخر $behind صفحة عن الخطة"
        else -> "متقدّم ${-behind} صفحة عن الخطة"
    }
}

@Composable
private fun DuaCard(text: String) {
    val shape = RoundedCornerShape(20.dp)
    Column(
        Modifier.fillMaxWidth().background(Brush.verticalGradient(listOf(Night.gold.copy(alpha = 0.12f), Night.gold.copy(alpha = 0.03f))), shape)
            .border(1.dp, Night.gold.copy(alpha = 0.3f), shape).padding(horizontal = 14.dp, vertical = 18.dp).semantics(mergeDescendants = true) {},
        Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally,
    ) {
        Text("دعاء الإفطار", style = Type.caption.bold(), color = Night.gold)
        Text(text, style = Type.title3.semibold().copy(lineHeight = 36.sp), color = Night.cream, textAlign = TextAlign.Center)
    }
}

// Drawing

private fun Modifier.nightCard(): Modifier {
    val shape = RoundedCornerShape(20.dp)
    return fillMaxWidth().background(Color.White.copy(alpha = 0.05f), shape).border(1.dp, Night.gold.copy(alpha = 0.2f), shape).padding(16.dp)
}

/** A gold crescent with a soft glow (no glow before Android 9, which cannot blur a path). */
@Composable
private fun Crescent(side: Dp, modifier: Modifier) = Spacer(modifier.size(side).drawBehind {
    val full = Path().apply { addOval(Rect(Offset.Zero, size)) }
    val cut = Path().apply { addOval(Rect(Offset(size.width * 0.3f, -size.width * 0.14f), size)) }
    val moon = Path.combine(PathOperation.Difference, full, cut).asAndroidPath()
    val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    paint.color = Night.gold.toArgb()
    paint.setShadowLayer(size.width * 0.27f, 0f, 0f, Night.gold.copy(alpha = 0.45f).toArgb())
    drawIntoCanvas { it.nativeCanvas.drawPath(moon, paint) }
})

/** x and y as fractions of the sky, the radius in dp. Always the same, so nothing flickers. */
private class Star(val x: Float, val y: Float, val radius: Float, val warm: Boolean = false)

private val stars = listOf(
    Star(0.12f, 0.05f, 1.2f), Star(0.30f, 0.02f, 1f), Star(0.72f, 0.045f, 1.4f, true), Star(0.88f, 0.11f, 1f),
    Star(0.52f, 0.015f, 1f), Star(0.08f, 0.15f, 1.2f, true), Star(0.92f, 0.2f, 1f), Star(0.2f, 0.26f, 1f),
    Star(0.8f, 0.28f, 1f, true), Star(0.4f, 0.09f, 0.9f), Star(0.64f, 0.19f, 0.9f), Star(0.03f, 0.33f, 1f),
    Star(0.97f, 0.38f, 1.1f, true), Star(0.34f, 0.36f, 0.8f), Star(0.6f, 0.42f, 0.9f),
)

/** The sky reaches 400 dp above the page, behind the title bar. */
private fun DrawScope.nightSky() {
    val above = 400.dp.toPx()
    val whole = size.height + above
    drawRect(Brush.verticalGradient(listOf(Night.sky, Night.navy2, Night.navy), -above, size.height), Offset(0f, -above), Size(size.width, whole))
    for (star in stars) drawCircle(if (star.warm) hex(0xF6E4B5) else Color.White, star.radius.dp.toPx(), Offset(star.x * size.width, star.y * whole), 0.8f)
}

/** Domes and minarets on a 300 × 54 grid, stretched to the frame, with a few lit windows. */
private fun DrawScope.skyline() {
    drawRect(Night.navy, size = Size(size.width, 30.dp.toPx()))
    val sx = size.width / 300
    val sy = size.height / 54
    val path = Path().apply {
        fun line(vararg points: Int) = points.toList().chunked(2).forEach { (x, y) -> lineTo(x * sx, y * sy) }
        fun curve(x1: Int, y1: Int, x2: Int, y2: Int, x: Int, y: Int) = cubicTo(x1 * sx, y1 * sy, x2 * sx, y2 * sy, x * sx, y * sy)
        moveTo(0f, 54 * sy)
        line(0, 40, 34, 40, 34, 32, 46, 32, 46, 40, 64, 40, 64, 28)
        curve(64, 20, 74, 14, 80, 12); curve(86, 14, 96, 20, 96, 28)
        line(96, 40, 112, 40, 112, 16, 116, 16, 116, 6, 118, 2, 120, 6, 120, 16, 124, 16, 124, 40, 150, 40, 150, 30)
        curve(150, 20, 162, 14, 170, 12); curve(178, 14, 190, 20, 190, 30)
        line(190, 40, 214, 40, 214, 34, 228, 34, 228, 40, 254, 40, 254, 22, 258, 22, 258, 12, 260, 8, 262, 12, 262, 22, 266, 22, 266, 40, 300, 40, 300, 54)
        close()
    }
    drawPath(path, Night.ground)
    for (x in listOf(76, 82, 166, 172)) drawRect(hex(0xFFE7A8).copy(alpha = 0.7f), Offset(x * sx, (if (x < 100) 30 else 32) * sy), Size(3 * sy, 5 * sy))
}
