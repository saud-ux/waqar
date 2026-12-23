package com.saudux.waqar.ui.ramadan

import android.graphics.BlurMaskFilter
import android.graphics.Paint
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ScrollState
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
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentHeight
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
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.asAndroidPath
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.LayoutDirection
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
import com.saudux.waqar.ui.home.rememberReducedMotion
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
 * «رمضان» (D30, D89, D226): before the month «الأفق» (app-designs/98, option ج): a small crescent over
 * a mosque and dunes holds the days left, with the hours, minutes and seconds rolling in three tiles;
 * the sky and its stars stay still behind a clear title bar, and the page fades out under the title.
 * During the month the crescent becomes a ring round the fast's countdown that fills from Fajr to
 * Maghrib, over the five prayers and the day's three tiles; then the khatma plan and the iftar dua.
 * [previewDay] shows a chosen Ramadan day, for tests and pictures only.
 */
@Composable
fun RamadanScreen(previewDay: Int? = null) {
    val app = LocalContext.current.waqar
    val session = app.session
    val today = HijriCalendar.today(maxOf(session.clock, Instant.now()), session.zone)
    val day = previewDay ?: today.day.takeIf { today.month == 9 }
    val before = day == null
    val scroll = rememberScrollState()
    val barShade by animateFloatAsState(if (!before && scroll.value > 0) 0.96f else 0f, label = "bar")
    val twinkle by rememberInfiniteTransition(label = "stars").animateFloat(0f, 1f, infiniteRepeatable(tween(4_000, easing = LinearEasing)), label = "twinkle")
    LightStatusBar()
    // Before the month the stars stay still from the top of the screen; during it they scroll with the page.
    Box(Modifier.fillMaxSize().drawBehind { nightSky(); if (before) stars(twinkle) }) {
        Scaffold(
            containerColor = Color.Transparent, contentWindowInsets = WindowInsets(0),
            topBar = { WaqarTopBar(tr("رمضان"), Modifier.drawBehind { drawRect(Night.sky, alpha = barShade) }, tint = Night.cream) },
        ) { inner ->
            val top = inner.calculateTopPadding()
            Column(
                if (before) Modifier.fillMaxSize().padding(top = top).fadeUnderTitle(scroll).verticalScroll(scroll)
                    .padding(top = 4.dp, start = 16.dp, end = 16.dp, bottom = 40.dp)
                else Modifier.fillMaxSize().verticalScroll(scroll).drawBehind { stars(twinkle) }
                    .padding(top = top + 4.dp, start = 16.dp, end = 16.dp, bottom = 40.dp),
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

// Before Ramadan: «الأفق», the count over the horizon

@Composable
private fun BeforeHero(zone: ZoneId) {
    val now by rememberNow()
    val date = now.atZone(zone).toLocalDate()
    val (start, days) = remember(date, zone) { Ramadan.untilRamadan(now, zone) }
    val left = (start.date.atStartOfDay(zone).toEpochSecond() - now.epochSecond).coerceAtLeast(0)
    val wholeDays = (left / 86_400).toInt()
    val still = rememberReducedMotion()
    // The count and its tiles sit on a drawn scene, so they do not grow with the phone's text size.
    val density = LocalDensity.current
    val fixed = with(density) { 1.dp.toSp().value }
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
        // From one edge of the phone to the other, under the count.
        Box(
            Modifier.bleed(16.dp).height(330.dp).clipToBounds().clearAndSetSemantics { contentDescription = tr("رمضان {}", HijriCalendar.distance(days)) },
            Alignment.TopCenter,
        ) {
            Spacer(Modifier.matchParentSize().graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawBehind {
                horizon()
                // The scene fades into the sky at its foot.
                drawRect(Brush.verticalGradient(0.82f to Color.Black, 1f to Color.Transparent), blendMode = BlendMode.DstIn)
            })
            if (!still) ShootingStar(Modifier.matchParentSize())
            Column(Modifier.padding(top = 58.dp).widthIn(max = 260.dp), Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally) {
                Text(tr("باقي على رمضان"), style = Type.subheadline.copy(fontSize = (15 * fixed).sp, fontWeight = FontWeight.Medium), color = Night.soft,
                    textAlign = TextAlign.Center, maxLines = 1, autoSize = TextAutoSize.StepBased(9.sp, (15 * fixed).sp, 0.5.sp))
                // The face's tall line box would push the words apart: the digits keep a 108 dp slot.
                Text("$wholeDays", Modifier.layout { measurable, constraints ->
                    val number = measurable.measure(constraints)
                    val slot = 108.dp.roundToPx()
                    layout(number.width, slot) { number.place(0, (slot - number.height) / 2) }
                }, style = brandNumbers(104, FontWeight.Bold).copy(fontSize = (104 * fixed).sp, lineHeight = (104 * fixed).sp,
                    lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.Both),
                    shadow = Shadow(Night.gold.copy(alpha = 0.35f), Offset.Zero, with(density) { 17.dp.toPx() })), color = Night.gold, maxLines = 1)
                Text(countWord(wholeDays, "يوم", "يومان", "أيام", "يومًا"), style = Type.title2.bold().copy(fontSize = (22 * fixed).sp), color = Night.cream, maxLines = 1)
            }
        }
        // The hours, minutes and seconds as a clock reads them, from the left. They change every
        // second, so a screen reader gets the days above instead.
        val (h, m, s) = Triple((left / 3_600 % 24).toInt(), (left / 60 % 60).toInt(), (left % 60).toInt())
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
            Row(Modifier.fillMaxWidth().offset(y = (-4).dp).clearAndSetSemantics {}, Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally)) {
                ClockTile(h, countWord(h, "ساعة", "ساعتان", "ساعات", "ساعة"), fixed, still)
                ClockTile(m, countWord(m, "دقيقة", "دقيقتان", "دقائق", "دقيقة"), fixed, still)
                ClockTile(s, countWord(s, "ثانية", "ثانيتان", "ثوانٍ", "ثانية"), fixed, still)
            }
        }
        Text(tr("رمضان {} هـ · يبدأ {}", start.year, start.gregorianText), Modifier.padding(top = 8.dp),
            style = Type.subheadline.copy(fontSize = 14.sp), color = Night.soft, textAlign = TextAlign.Center)
    }
}

/** A tile of the count: two rolling digits over the word for them. */
@Composable
private fun ClockTile(value: Int, word: String, fixed: Float, still: Boolean) {
    val shape = RoundedCornerShape(16.dp)
    Column(
        Modifier.width(96.dp).background(Color.White.copy(alpha = 0.07f), shape).border(1.dp, Night.gold.copy(alpha = 0.22f), shape)
            .padding(start = 4.dp, end = 4.dp, top = 10.dp, bottom = 8.dp),
        Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally,
    ) {
        RollingDigits(value, places = 2, size = 34, fixed = fixed, still = still)
        Text(word, style = Type.footnote.copy(fontSize = (13 * fixed).sp), color = Night.soft, maxLines = 1,
            autoSize = TextAutoSize.StepBased(7.sp, (13 * fixed).sp, 0.5.sp))
    }
}

/**
 * Digits that roll to their new value like the wheels of a counter (app-designs/98 «الأفق»), padded with
 * zeros to [places]; with the phone's animations off ([still]) they simply change.
 */
@Composable
private fun RollingDigits(value: Int, places: Int, size: Int, fixed: Float, still: Boolean) {
    val style = brandNumbers(size, FontWeight.Bold).copy(fontSize = (size * fixed).sp, lineHeight = (size * fixed).sp,
        lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.Both))
    val cell = (size * 1.2f).roundToInt().dp
    Row {
        value.coerceAtLeast(0).toString().padStart(places, '0').forEachIndexed { index, digit ->
            key(index) { Wheel(digit.digitToInt(), cell, style, still) }
        }
    }
}

/** One wheel: 0 to 9 in a column, showing [digit] through a window one [cell] high. */
@Composable
private fun Wheel(digit: Int, cell: Dp, style: TextStyle, still: Boolean) {
    val turn by animateFloatAsState(digit.toFloat(), if (still) snap<Float>() else tween<Float>(550, easing = CubicBezierEasing(0.3f, 0.8f, 0.25f, 1f)), label = "wheel")
    Box(Modifier.height(cell).clipToBounds()) {
        Column(Modifier.wrapContentHeight(Alignment.Top, unbounded = true).offset { IntOffset(0, -(turn * cell.toPx()).roundToInt()) }) {
            for (face in 0..9) Box(Modifier.height(cell), Alignment.Center) { Text("$face", style = style, color = Night.cream, maxLines = 1) }
        }
    }
}

/**
 * The design's shooting star: a 90 dp streak turned 18° up towards the right, which crosses 160 dp to the
 * left and 52 dp down in 1.1 seconds, half a second after the page opens and then every seven seconds.
 */
@Composable
private fun ShootingStar(modifier: Modifier) {
    val flight = remember { Animatable(0f) }
    LaunchedEffect(Unit) {
        delay(500)
        while (true) {
            flight.snapTo(0f)
            flight.animateTo(1f, tween(1_100, easing = LinearEasing))
            delay(7_000 - 1_100)
        }
    }
    Spacer(modifier.drawBehind {
        val t = flight.value
        if (t <= 0f || t >= 1f) return@drawBehind
        val travel = cssEaseOut.transform(t)
        val opacity = if (t < 0.15f) cssEaseOut.transform(t / 0.15f) else 1f - cssEaseOut.transform((t - 0.15f) / 0.85f)
        val centre = Offset(size.width - 85.dp.toPx() - 160.dp.toPx() * travel, 41.dp.toPx() + 52.dp.toPx() * travel)
        val half = 45.dp.toPx()
        rotate(-18f, centre) {
            drawRoundRect(Brush.horizontalGradient(listOf(Night.cream.copy(alpha = 0f), Night.cream), centre.x - half, centre.x + half),
                Offset(centre.x - half, centre.y - 1.dp.toPx()), Size(half * 2, 2.dp.toPx()), CornerRadius(1.dp.toPx()), alpha = opacity)
        }
    })
}

/** CSS «ease-out», as in the design. */
private val cssEaseOut = CubicBezierEasing(0f, 0f, 0.58f, 1f)

/** Wider than the page's margins by [margin] on each side: from one edge of the phone to the other. */
private fun Modifier.bleed(margin: Dp) = layout { measurable, constraints ->
    val extra = (margin * 2).roundToPx()
    val wide = constraints.maxWidth + extra
    val placeable = measurable.measure(constraints.copy(minWidth = wide, maxWidth = wide))
    layout(constraints.maxWidth, placeable.height) { placeable.place(-extra / 2, 0) }
}

/**
 * Before the month the page stops where the title bar ends, and once it has moved up its top fades out
 * over 22 dp instead of going under the title (app-designs/98).
 */
private fun Modifier.fadeUnderTitle(scroll: ScrollState) = graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent {
    drawContent()
    if (scroll.value > 2.dp.toPx()) drawRect(Brush.verticalGradient(listOf(Color.Transparent, Color.Black), startY = 0f, endY = 22.dp.toPx()), blendMode = BlendMode.DstIn)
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

/**
 * «الأفق» (app-designs/98, option ج) on the design's 390 × 330 dp scene: the crescent small at the top
 * left, the far dunes, a mosque with its minaret on the right, kept at its distance from the right edge
 * on any phone, then the near dunes over their foot. The dunes stretch with the phone. Drawn the same
 * in every language.
 */
private fun DrawScope.horizon() {
    // Read here, not inside withTransform, whose block has its own receiver.
    val d = density
    val shift = size.width - 390.dp.toPx()
    crescent(Offset(78.dp.toPx(), 70.dp.toPx()), 0.27f * d)
    withTransform({ scale(size.width / 390, d, Offset.Zero) }) { drawPath(farDunes, hex(0x15204A)) }
    withTransform({
        translate(left = shift)
        scale(d, d, Offset.Zero)
    }) {
        val ink = hex(0x0E1636)
        // The mosque: its hall, dome and crescent finial.
        drawRect(ink, Offset(226f, 262f), Size(96f, 40f))
        drawPath(mosqueDome, ink)
        drawRoundRect(ink, Offset(271f, 214f), Size(6f, 12f), CornerRadius(3f))
        drawPath(finial, ink)
        // The minaret: its shaft, balcony, spire and the light on top.
        drawRect(ink, Offset(334f, 180f), Size(14f, 122f))
        drawRoundRect(ink, Offset(330f, 214f), Size(22f, 5f), CornerRadius(2f))
        drawPath(spire, ink)
        drawCircle(ink, 2.5f, Offset(341f, 154f))
        // A small domed house beside it.
        drawRect(ink, Offset(200f, 280f), Size(30f, 22f))
        drawPath(houseDome, ink)
    }
    withTransform({ scale(size.width / 390, d, Offset.Zero) }) { drawPath(nearDunes, Night.navy) }
}

private val farDunes = PathParser().parsePathString("M0 262Q70 236 150 254T300 246T390 252V330H0z").toPath()
private val nearDunes = PathParser().parsePathString("M0 290Q90 266 190 286T390 280V330H0z").toPath()
private val mosqueDome = PathParser().parsePathString("M236 262a38 38 0 0 1 76 0z").toPath()
private val finial = PathParser().parsePathString("M274 208l3 6h-6z").toPath()
private val spire = PathParser().parsePathString("M334 180l7-22 7 22z").toPath()
private val houseDome = PathParser().parsePathString("M200 280a15 15 0 0 1 30 0z").toPath()

/**
 * The waxing crescent turned 30° round [centre], [unit] pixels to a unit of its 300 grid, with a soft glow
 * (no glow before Android 9, which cannot blur a path).
 */
private fun DrawScope.crescent(centre: Offset, unit: Float) {
    withTransform({
        translate(centre.x, centre.y)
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
