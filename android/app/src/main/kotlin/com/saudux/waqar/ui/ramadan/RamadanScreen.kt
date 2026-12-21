package com.saudux.waqar.ui.ramadan

import android.graphics.BlurMaskFilter
import android.graphics.Paint
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.absoluteOffset
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.asAndroidPath
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.layout.layout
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
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.HapticFeedbackConstantsCompat
import androidx.core.view.ViewCompat
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.Ramadan
import com.saudux.waqar.core.RamadanLog
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.CountdownText
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.calendar.brandNumbers
import com.saudux.waqar.ui.fromReadingSide
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.prayer.prayerEmptyMessage
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.ZoneId
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlinx.coroutines.delay

/**
 * The Ramadan night (D89, D226 «الهلال يحضن العدّاد»): a navy sky with gold, cream text and warm grey
 * detail, in both appearances.
 */
private object Night {
    /** The sky from the top of the screen down, at 0 %, 38 % and 62 % of a phone's height, then flat. */
    val sky = hex(0x1D2C62)
    val navy2 = hex(0x141D42)
    val navy = hex(0x0B1129)
    val cream = hex(0xFFF6E2)
    val soft = hex(0xC9C3B4)
    val gold = hex(0xE9C97E)
    val glow = hex(0xFFE3A6)
    val moonLight = hex(0xFFF0C6)
    val moonDeep = hex(0xCFA352)
    val card = Color.White.copy(alpha = 0.06f)
    val edge = gold.copy(alpha = 0.2f)
    val well = Color.White.copy(alpha = 0.1f)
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
 * «رمضان» (D30, D89, D226): before the month a large waxing crescent holds the days left; during it
 * the crescent becomes a ring round the fast's countdown that fills from Fajr to Maghrib, over the five
 * prayers and the day's three tiles; then the khatma plan and the iftar dua. [previewDay] shows a
 * chosen Ramadan day, for tests and pictures only.
 */
@Composable
fun RamadanScreen(previewDay: Int? = null) {
    val app = LocalContext.current.waqar
    val session = app.session
    val today = HijriCalendar.today(maxOf(session.clock, Instant.now()), session.zone)
    val day = previewDay ?: today.day.takeIf { today.month == 9 }
    val scroll = rememberScrollState()
    val barShade by animateFloatAsState(if (scroll.value > 0) 0.96f else 0f, label = "bar")
    val twinkle by rememberInfiniteTransition(label = "stars").animateFloat(0f, 1f, infiniteRepeatable(tween(4_000, easing = LinearEasing)), label = "twinkle")
    LightStatusBar()
    Box(Modifier.fillMaxSize().drawBehind { nightSky() }) {
        Scaffold(
            containerColor = Color.Transparent, contentWindowInsets = WindowInsets(0),
            topBar = { WaqarTopBar(tr("رمضان"), Modifier.drawBehind { drawRect(Night.sky, alpha = barShade) }, tint = Night.cream) },
        ) { inner ->
            Column(
                Modifier.fillMaxSize().verticalScroll(scroll).drawBehind { stars(twinkle) }
                    .padding(top = inner.calculateTopPadding() + 4.dp, start = 16.dp, end = 16.dp, bottom = 40.dp),
                Arrangement.spacedBy(14.dp),
            ) {
                if (day != null) {
                    DuringHero(day, session)
                    PrayerRow(session)
                    DayTiles(day, today.year, session)
                } else BeforeHero(session.zone)
                Plan(day, today.year)
                remember { Ramadan.iftarDua(app.library.adhkar) }?.let { DuaCard(it) }
            }
        }
    }
}

// Before Ramadan: the crescent holds the count

@Composable
private fun BeforeHero(zone: ZoneId) {
    val now by rememberNow()
    val date = now.atZone(zone).toLocalDate()
    val (start, days) = remember(date, zone) { Ramadan.untilRamadan(now, zone) }
    val left = (start.date.atStartOfDay(zone).toEpochSecond() - now.epochSecond).coerceAtLeast(0)
    val wholeDays = (left / 86_400).toInt()
    // The count sits in the crescent's hollow, so it does not grow with the phone's text size.
    val fixed = with(LocalDensity.current) { 1.dp.toSp().value }
    Box(
        Modifier.fillMaxWidth().height(302.dp).clearAndSetSemantics { contentDescription = tr("رمضان {}", HijriCalendar.distance(days)) },
        Alignment.Center,
    ) {
        Spacer(Modifier.size(302.dp).drawBehind { crescent() })
        Column(Modifier.absoluteOffset(x = (-13).dp).widthIn(max = 170.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(tr("باقي على رمضان"), style = Type.subheadline.copy(fontSize = (15 * fixed).sp), color = Night.soft, textAlign = TextAlign.Center, maxLines = 1,
                autoSize = TextAutoSize.StepBased(9.sp, (15 * fixed).sp, 0.5.sp))
            // The face's tall line box would push the words onto the horns: the digits keep a 96 dp slot.
            Text("$wholeDays", Modifier.layout { measurable, constraints ->
                val number = measurable.measure(constraints)
                val slot = 96.dp.roundToPx()
                layout(number.width, slot) { number.place(0, (slot - number.height) / 2) }
            }, style = brandNumbers(92, FontWeight.Bold).copy(fontSize = (92 * fixed).sp, lineHeight = (92 * fixed).sp,
                lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.Both)), color = Night.gold, maxLines = 1)
            Text(countWord(wholeDays, "يوم", "يومان", "أيام", "يومًا"), style = Type.title2.bold().copy(fontSize = (22 * fixed).sp), color = Night.cream, maxLines = 1)
        }
    }
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally) {
        // It changes every second; a screen reader gets the days above instead.
        Text(clockLine(left), Modifier.clearAndSetSemantics {}, style = Type.subheadline.copy(fontFeatureSettings = "tnum"), color = Night.soft, textAlign = TextAlign.Center)
        Text(tr("رمضان {} هـ · يبدأ {}", start.year, start.gregorianText), style = Type.subheadline.copy(fontSize = 14.sp), color = Night.soft, textAlign = TextAlign.Center)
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
    !Words.isArabic -> tr(if (n == 1) one else few)
    n == 1 -> one
    n == 2 -> two
    n % 100 in 3..10 -> few
    n % 100 in 11..99 -> many
    else -> one
}

// During Ramadan: the crescent becomes the fast's ring

@Composable
private fun DuringHero(day: Int, session: WaqarSession) {
    val now by rememberNow()
    val phase = Ramadan.phase(now, session.days)
    // The fast so far: empty before Fajr, full after Maghrib.
    val fraction = phase?.fastFraction ?: if (phase?.kind == Ramadan.Kind.AFTER_IFTAR) 1.0 else 0.0
    val fasting = phase?.kind == Ramadan.Kind.FASTING
    val fixed = with(LocalDensity.current) { 1.dp.toSp().value }
    Box(Modifier.fillMaxWidth().height(302.dp), Alignment.Center) {
        Spacer(
            Modifier.size(302.dp)
                .clearAndSetSemantics { if (phase?.fastFraction != null) { contentDescription = tr("مضى من الصيام"); stateDescription = "${(fraction * 100).toInt()}%" } }
                .drawBehind { fromReadingSide { fastRing(fraction.toFloat(), fasting) } },
        )
        Column(Modifier.widthIn(max = 206.dp).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally) {
            if (phase == null) Text(prayerEmptyMessage(session), style = Type.footnote, color = Night.soft, textAlign = TextAlign.Center)
            else {
                Text(phase.kind.countdownLabel, style = Type.subheadline.bold(), color = Night.gold, textAlign = TextAlign.Center, maxLines = 2)
                CountdownText(phase.target, brandNumbers(42, FontWeight.Bold).copy(fontSize = (42 * fixed).sp), Night.cream)
            }
            Text(tr("اليوم {} من رمضان", day), style = Type.subheadline.copy(fontSize = 14.sp), color = Night.soft, textAlign = TextAlign.Center)
        }
    }
}

/** All five prayers; the next one is gold, and Fajr and Maghrib carry «السحور» and «الإفطار». */
@Composable
private fun PrayerRow(session: WaqarSession) {
    val now by rememberNow()
    val times = session.today?.times ?: return
    val next = Prayer.entries.firstOrNull { times.getValue(it) > now }
    Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max), Arrangement.spacedBy(5.dp)) {
        for (prayer in Prayer.entries) {
            val isNext = prayer == next
            val tag = when (prayer) { Prayer.FAJR -> tr("السحور"); Prayer.MAGHRIB -> tr("الإفطار"); else -> "" }
            val shape = RoundedCornerShape(14.dp)
            val ink = if (isNext) Night.navy2 else Night.cream
            Column(
                Modifier.weight(1f).fillMaxHeight().background(if (isNext) Night.gold else Night.card, shape).border(1.dp, if (isNext) Night.gold else Night.edge, shape)
                    .padding(start = 2.dp, end = 2.dp, top = 8.dp, bottom = 7.dp).semantics(mergeDescendants = true) { selected = isNext },
                Arrangement.spacedBy(1.dp), Alignment.CenterHorizontally,
            ) {
                Text(tag, Modifier.heightIn(min = 16.dp), style = Type.caption2.bold(), color = if (isNext) Night.navy2 else Night.gold, maxLines = 1,
                    autoSize = TextAutoSize.StepBased(7.sp, 11.sp, 0.5.sp))
                Text(prayer.title, style = Type.caption.copy(fontSize = 12.5.sp), color = if (isNext) Night.navy2 else Night.soft, maxLines = 1,
                    autoSize = TextAutoSize.StepBased(7.sp, 12.5.sp, 0.5.sp))
                Text(Arabic.clock(times.getValue(prayer), session.zone), style = Type.time(15, FontWeight.Bold).copy(fontSize = 15.5.sp), color = ink, maxLines = 1,
                    autoSize = TextAutoSize.StepBased(9.sp, 15.5.sp, 0.5.sp))
            }
        }
    }
}

// Today

/** «يومك»: three tiles; a done one turns gold with a tick. */
@Composable
private fun DayTiles(day: Int, year: Int, session: WaqarSession) {
    val prefs = LocalContext.current.waqar.prefs
    val log = RamadanLog.parse(prefs.ramadanLog.value)
    Column(Modifier.nightCard()) {
        Text(tr("يومك"), Modifier.padding(bottom = 10.dp).semantics { heading() }, style = Type.headline.bold(), color = Night.gold)
        Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max), Arrangement.spacedBy(8.dp)) {
            DayTile(tr("صيام اليوم"), TileIcons.moon, session.todayKey in session.fastingDays) { session.setFasting(it, session.todayKey) }
            DayTile(tr("صلاة التراويح"), TileIcons.prayer, log.prayedTarawih(year, day)) { prefs.ramadanLog.value = log.toggleTarawih(year, day).toJson() }
            DayTile(tr("ورد القرآن"), TileIcons.book, log.finishedWird(year, day)) { prefs.ramadanLog.value = log.toggleWird(year, day).toJson() }
        }
    }
}

@Composable
private fun RowScope.DayTile(title: String, icon: ImageVector, isOn: Boolean, onChange: (Boolean) -> Unit) {
    val view = LocalView.current
    Column(
        Modifier.weight(1f).fillMaxHeight().heightIn(min = 96.dp).clip(RoundedCornerShape(18.dp)).background(if (isOn) Night.gold else Night.well)
            .toggleable(isOn, role = Role.Checkbox) {
                ViewCompat.performHapticFeedback(view, HapticFeedbackConstantsCompat.SEGMENT_TICK)
                onChange(it)
            }.padding(start = 4.dp, end = 4.dp, top = 12.dp, bottom = 10.dp),
        Arrangement.spacedBy(8.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
    ) {
        Icon(if (isOn) TileIcons.tick else icon, null, Modifier.size(30.dp), tint = if (isOn) Night.navy2 else Night.cream)
        Text(title, style = Type.subheadline.bold().copy(fontSize = 14.sp), color = if (isOn) Night.navy2 else Night.cream, textAlign = TextAlign.Center)
    }
}

/** The design's line icons, on a 24-point grid. */
private object TileIcons {
    val moon = line("M14.5 3.5a8.5 8.5 0 1 0 6 11.5 7 7 0 0 1-6-11.5z")
    val prayer = line("M5 20h14M7.5 20v-3l4-3.5 2-5M13.5 8.5l4 3v3M11.5 13.5l4 1.5 1 5", "M12.7 5a1.8 1.8 0 1 0 3.6 0a1.8 1.8 0 1 0-3.6 0z")
    val book = line("M12 6.5C10 5 7 4.5 3.5 4.8v13C7 17.5 10 18 12 19.5c2-1.5 5-2 8.5-1.7v-13C17 4.5 14 5 12 6.5zM12 6.5v13")
    val tick = line("M5 12.5l4.5 4.5L19 7")

    private fun line(vararg paths: String) = ImageVector.Builder(defaultWidth = 24.dp, defaultHeight = 24.dp, viewportWidth = 24f, viewportHeight = 24f).apply {
        for (d in paths) addPath(addPathNodes(d), fill = null, stroke = SolidColor(Color.Black), strokeLineWidth = 1.9f,
            strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round)
    }.build()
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
            Text(tr("خطة الختمة"), Modifier.weight(1f).semantics { heading() }, style = Type.headline.bold(), color = Night.gold)
            Text(tr("{} صفحة يوميًا", pagesPerDay(plan).roundToInt()), style = Type.subheadline.copy(fontSize = 14.sp), color = Night.soft)
        }
        Row(Modifier.fillMaxWidth().background(Night.well, RoundedCornerShape(14.dp)).padding(4.dp).selectableGroup(), Arrangement.spacedBy(4.dp)) {
            listOf(tr("ختمة"), tr("ختمتان"), tr("ثلاث")).forEachIndexed { index, name ->
                val isOn = plan == index + 1
                Box(
                    Modifier.weight(1f).heightIn(min = 40.dp).clip(RoundedCornerShape(11.dp)).background(if (isOn) Night.gold else Color.Transparent)
                        .selectable(isOn, role = Role.RadioButton) { prefs.ramadanPlan.value = "${index + 1}" },
                    Alignment.Center,
                ) { Text(name, style = Type.subheadline.bold().copy(fontSize = 14.5.sp), color = if (isOn) Night.navy2 else Night.cream) }
            }
        }
        if (day == null) {
            val perPrayer = (pagesPerDay(plan) / 5).roundToInt()
            Text(tr("يعني تقريبًا {} بعد كل صلاة. وإذا دخل الشهر يطلع لك ورد كل يوم هنا.", "$perPrayer ${countWord(perPrayer, "صفحة", "صفحتين", "صفحات", "صفحة")}"),
                style = Type.subheadline.copy(fontSize = 14.sp), color = Night.soft)
        } else {
            val log = RamadanLog.parse(prefs.ramadanLog.value)
            val wird = Ramadan.wird(day, plan)
            val doneDays = log.wirdDays(year)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
                    Text(tr("ورد اليوم: الصفحات {}–{}", wird.from, wird.to), style = Type.subheadline.bold().copy(fontSize = 15.5.sp), color = Night.cream)
                    Text(planStatus(day, doneDays, log.finishedWird(year, day), plan), style = Type.subheadline.copy(fontSize = 14.sp), color = Night.soft)
                }
                Box(
                    Modifier.heightIn(min = 44.dp).clip(CircleShape).background(Night.gold).clickable(role = Role.Button) { router.push(Screen.Reader(wird.from)) }
                        .clearAndSetSemantics { contentDescription = tr("ابدأ ورد اليوم من الصفحة {}", wird.from) }.padding(horizontal = 20.dp),
                    Alignment.Center,
                ) { Text(tr("ابدأ"), style = Type.subheadline.bold().copy(fontSize = 16.sp), color = Night.navy2) }
            }
            Spacer(Modifier.fillMaxWidth().height(6.dp).clearAndSetSemantics { contentDescription = tr("أيام الورد المكتملة"); stateDescription = tr("{} من 30", doneDays) }.drawBehind { fromReadingSide {
                val round = CornerRadius(size.height / 2)
                val done = size.width * (doneDays / 30f).coerceAtMost(1f)
                drawRoundRect(Color.White.copy(alpha = 0.13f), cornerRadius = round)
                drawRoundRect(Night.gold, Offset(size.width - done, 0f), Size(done, size.height), round)
            } })
        }
    }
}

internal fun savedPlan(stored: String): Int = stored.toIntOrNull()?.takeIf { it in 1..3 } ?: 1
private fun pagesPerDay(plan: Int): Double = 604.0 * plan / 30

/** Where the reader stands: the pages of the days that should be done by now, less the finished ones. */
internal fun planStatus(day: Int, doneDays: Int, finishedToday: Boolean, plan: Int): String {
    val behind = ((day - doneDays) * pagesPerDay(plan)).roundToInt()
    return when {
        finishedToday && behind <= 0 -> tr("أنت على الخطة، بارك الله فيك.")
        behind > 0 -> tr("متأخر {} صفحة عن الخطة", behind)
        else -> tr("متقدّم {} صفحة عن الخطة", -behind)
    }
}

@Composable
private fun DuaCard(text: String) = Column(
    Modifier.nightCard().semantics(mergeDescendants = true) {}, Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally,
) {
    Text(tr("دعاء الإفطار"), style = Type.subheadline.bold().copy(fontSize = 14.sp), color = Night.gold)
    Text(text, style = Type.title3.bold().copy(fontSize = 21.sp, lineHeight = 40.sp), color = Night.cream, textAlign = TextAlign.Center)
}

// Drawing

private fun Modifier.nightCard(): Modifier {
    val shape = RoundedCornerShape(22.dp)
    return fillMaxWidth().background(Night.card, shape).border(1.dp, Night.edge, shape).padding(16.dp)
}

/** The design's crescent on a 300 × 300 grid round the centre, lit on the right as on the first nights. */
private val crescentShape = PathParser().parsePathString("M-34 -132A136 136 0 1 1 -34 132A143 143 0 0 0 -34 -132z").toPath()
private val crescentGlow = PathParser().parsePathString("M-34 -132A137 137 0 1 1 -34 132A146 146 0 0 0 -34 -132z").toPath()

/** A large waxing crescent turned 30°, with a soft glow (no glow before Android 9, which cannot blur a path). */
private fun DrawScope.crescent() {
    val unit = size.width / 300
    withTransform({
        translate(center.x, center.y)
        scale(unit, unit, Offset.Zero)
        rotate(30f, Offset.Zero)
    }) {
        val glow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Night.gold.copy(alpha = 0.4f).toArgb()
            maskFilter = BlurMaskFilter(20f * unit, BlurMaskFilter.Blur.NORMAL)
        }
        drawIntoCanvas { it.nativeCanvas.drawPath(crescentGlow.asAndroidPath(), glow) }
        drawPath(crescentShape, Brush.linearGradient(listOf(Night.moonLight, Night.moonDeep), Offset(-34f, -136f), Offset(135f, 136f)))
    }
}

/**
 * The fast as a ring: it starts at the top and goes round towards the reading side as the day passes,
 * with a glowing dot at now while fasting.
 */
private fun DrawScope.fastRing(fraction: Float, fasting: Boolean) {
    val unit = size.width / 300
    val radius = 128 * unit
    val width = 13 * unit
    drawCircle(Color.White.copy(alpha = 0.1f), radius, style = Stroke(width))
    if (fraction > 0.002f) drawArc(
        Brush.linearGradient(listOf(Night.moonLight, Night.moonDeep), Offset(center.x + radius, center.y + radius), Offset(center.x - radius, center.y - radius)),
        -90f, -360f * fraction.coerceAtMost(1f), false, Offset(center.x - radius, center.y - radius), Size(radius * 2, radius * 2),
        style = Stroke(width, cap = StrokeCap.Round),
    )
    if (fasting) {
        val angle = (-90.0 - 360.0 * fraction) * PI / 180
        val dot = Offset(center.x + radius * cos(angle).toFloat(), center.y + radius * sin(angle).toFloat())
        drawCircle(Night.glow.copy(alpha = 0.25f), 20 * unit, dot)
        drawCircle(hex(0xFFF3D2), 11 * unit, dot)
    }
}

/** The sky fills the screen behind the title bar: the design's three stops over a phone's height, then flat. */
private fun DrawScope.nightSky() {
    drawRect(Brush.verticalGradient(0f to Night.sky, 0.38f to Night.navy2, 0.62f to Night.navy, startY = 0f, endY = 844.dp.toPx()))
}

/** x and y on the design's 390 × 480 dp sky; a quarter of them twinkle, each at its own time. */
private class Star(val x: Float, val y: Float, val radius: Float, val warm: Boolean, val opacity: Float, val twinkles: Boolean, val delay: Float)

/** The design's 40 stars, from the same number sequence (seed 3) as the iPhone, so both skies match. */
private val stars: List<Star> = run {
    var seed = 3L
    fun next(): Float { seed = seed * 16_807 % 2_147_483_647; return seed / 2_147_483_647f }
    List(40) { i ->
        val x = next() * 390; val y = next() * 480; val radius = 0.6f + next(); val opacity = 0.4f + next() * 0.5f
        Star(x, y, radius, i % 3 == 0, opacity, i % 4 == 0, (i % 7) * 0.6f / 4)
    }
}

/** Stars from the top of the screen, scrolling with the page. [phase] is 0…1 of a 4-second twinkle. */
private fun DrawScope.stars(phase: Float) {
    val sx = size.width / 390
    for (star in stars) {
        val alpha = if (!star.twinkles) star.opacity else {
            val t = (phase + star.delay) % 1f
            star.opacity + (0.25f - star.opacity) * (1 - cos(2 * PI * t).toFloat()) / 2
        }
        drawCircle(if (star.warm) hex(0xF6E4B5) else Color.White, star.radius.dp.toPx(), Offset(star.x * sx, star.y.dp.toPx()), alpha)
    }
}
