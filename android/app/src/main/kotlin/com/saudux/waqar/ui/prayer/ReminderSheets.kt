package com.saudux.waqar.ui.prayer

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.offset
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.Night
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.PrayerTimeline
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.waqar
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlinx.coroutines.launch

private val CHOOSE_CITY: String get() = tr("اختر مدينتك عشان تظهر المواقيت")

private fun Instant.plusMinutes(minutes: Int): Instant = plusSeconds(minutes * 60L)

/** The sheet's side padding does not stop the thread: it runs from edge to edge. */
private fun Modifier.edgeToEdge() = layout { measurable, box ->
    val side = 18.dp.roundToPx()
    val item = measurable.measure(box.offset(horizontal = side * 2))
    layout(item.width - side * 2, item.height) { item.place(-side, 0) }
}

// أذكار الصباح والمساء

/** «أذكار الصباح» and «أذكار المساء» (D203): minutes after the adhan on a thread of beads, one a minute. */
@Composable
internal fun AdhkarReminderSheet(morning: Boolean, close: () -> Unit) {
    val session = LocalContext.current.waqar.session
    val kind = if (morning) NoticeKind.MORNING_ADHKAR else NoticeKind.EVENING_ADHKAR
    val adhan = if (morning) Prayer.FAJR else Prayer.ASR
    val options = session.reminderOptions
    val scope = rememberCoroutineScope()
    // D243: never set by the person: the panel's minutes, then the app's 15.
    val first = if (morning) options.morningMinutes else options.eveningMinutes
    val beads = remember { BeadState(first, 1, maxOf(60, (first + 4) / 5 * 5)) }
    val minutes = beads.value
    val isOn = kind in session.enabledKinds
    // The next day whose reminder is still ahead.
    val day = session.days.firstOrNull { it.time(adhan).plusMinutes(minutes) > Instant.now() }
    val start = day?.time(adhan)
    val end = if (morning) day?.sunrise else day?.time(Prayer.MAGHRIB)
    val reminder = start?.plusMinutes(minutes)
    val time = reminder?.let { Arabic.time(it, session.zone) }

    ReminderSheetColumn(kind.reminderLabel, tr("تذكير يومي بعد أذان {}", adhan.title), close) {
        ReminderDimmed(isOn) {
            AdhkarSkyStrip(morning, minutes, start, end, session.zone)
            ReminderBigFigure(
                if (minutes == 0) tr("التذكير") else tr("بعد أذان {} بـ", adhan.title), if (minutes > 2) "$minutes" else null,
                if (minutes == 0) tr("مع الأذان مباشرة") else ReminderWords.minutesUnit(minutes),
            )
            BeadRuler(beads, 5, tr("الدقائق بعد الأذان"), Modifier.edgeToEdge())
            ReminderQuickChoices(listOf(0, 10, 15, 20, 30).map { ReminderChoice(if (it == 0) tr("مع الأذان") else tr("{} د", it), it) }, minutes) {
                scope.launch { beads.goTo(it) }
            }
        }
        ReminderSwitchRow(tr("يجيك التذكير"), reminder?.let { tr("{} الساعة {}", ReminderWords.day(it, session.zone), time) }, isOn) { session.toggleNotice(kind) }
        ReminderSaveButton(isOn, time) {
            session.saveReminderOptions(
                if (morning) options.copy(morningAdhkarMinutesAfterFajr = minutes) else options.copy(eveningAdhkarMinutesAfterAsr = minutes),
            )
            close()
        }
    }
}

/**
 * The adhan on the reading side (the right in Arabic), sunrise or maghrib on the other, and the reminder's pin between them. In the morning
 * the night lightens toward dawn; in the evening the sun sinks and birds fly home.
 */
@Composable
private fun AdhkarSkyStrip(morning: Boolean, minutes: Int, start: Instant?, end: Instant?, zone: ZoneId) {
    val span = if (start == null || end == null) 90f else maxOf(30f, Duration.between(start, end).seconds / 60f)
    val (startName, endName) = if (morning) tr("الفجر") to tr("الشروق") else tr("العصر") to tr("المغرب")
    val left = if (start == null || end == null) null else tr("قبل {} {}", endName, ReminderWords.by(maxOf(0, span.roundToInt() - minutes)))
    fun clock(at: Instant?) = at?.let { Arabic.time(it, zone) } ?: "—"
    val spoken = if (start == null) CHOOSE_CITY
    else listOfNotNull(tr("أذان {} {}", startName, clock(start)), end?.let { "$endName ${clock(it)}" }, left).joinToString(tr("، "))
    val shown by animateFloatAsState(minutes.toFloat(), tween(200), label = "minutes")
    val light = ((shown + if (morning) 15 else 25) / span).coerceAtMost(1f)

    ReminderSky.Strip(spoken) {
        val (w, h) = maxWidth to maxHeight
        val startX = w * ReminderSky.side(0.91f)
        val endX = w * ReminderSky.side(0.09f)
        val pinX = startX + (endX - startX) * (shown / span).coerceAtMost(1f)
        val railY = h - 39.dp
        Canvas(Modifier.fillMaxSize()) {
            if (morning) {
                drawRect(ReminderSky.between(listOf(0x0F1A38, 0x36396A, 0x9A7896, 0xE6B097), listOf(0x264A78, 0x6080AA, 0xDEA08C, 0xFAD6A8), light))
                stars(1 - light * 1.6f)
                sun(Offset(endX.toPx(), (h + 38.dp - 26.dp * light).toPx()))
            } else {
                drawRect(ReminderSky.between(listOf(0x2E608C, 0x7098B2, 0xE2C086, 0xF8DEA4), listOf(0x24264C, 0x764868, 0xD67458, 0xF2B06C), light))
                stars((light - 0.55f) * 2)
                // On their way to the end of the day.
                birds(Offset((if (Words.language.isRtl) w * 0.28f - 40.dp * light else w * 0.55f + 40.dp * light).toPx(), 22.dp.toPx()), 0.35f + light * 0.6f)
                sun(Offset(endX.toPx(), (h - 14.dp + 44.dp * light).toPx()), hex(0xFFC478), hex(0xEC8C50))
            }
        }
        ReminderSky.Land()
        Canvas(Modifier.fillMaxSize()) {
            rail(endX, startX, pinX, startX, railY)
            ring(startX, railY)
            ring(endX, railY)
        }
        ReminderSky.EndLabel(startName, clock(start), startX + 14.dp * ReminderSky.inward, h - 15.dp)
        ReminderSky.EndLabel(endName, clock(end), endX - 16.dp * ReminderSky.inward, h - 15.dp)
        ReminderSky.Pin(pinX, railY, w, clock(start?.plusMinutes(minutes)))
        if (left != null) Text(left, Modifier.align(if (Words.language.isRtl) Alignment.TopEnd else Alignment.TopStart).padding(top = 10.dp, start = 14.dp, end = 14.dp), style = Type.caption,
            color = ReminderSky.cream.copy(alpha = 0.85f))
    }
}

private fun DrawScope.birds(origin: Offset, alpha: Float) {
    for ((x, y, s) in listOf(Triple(4f, 14f, 5f), Triple(34f, 6f, 4f), Triple(58f, 18f, 3.5f))) {
        fun at(dx: Float, dy: Float) = origin + Offset((x + dx).dp.toPx(), (y + dy).dp.toPx())
        val path = Path().apply {
            at(0f, 0f).let { moveTo(it.x, it.y) }
            for (wing in listOf(0f, 2f)) {
                val top = at(s * (wing + 1), -s * 1.2f)
                val tip = at(s * (wing + 2), 0f)
                quadraticTo(top.x, top.y, tip.x, tip.y)
            }
        }
        drawPath(path, hex(0xFFF6E6).copy(alpha = alpha), style = Stroke(1.6.dp.toPx(), cap = StrokeCap.Round))
    }
}

// الورد اليومي

/** «الورد اليومي» (D204): the whole day on a prayer-time scale, and a thread with a bead every five minutes. */
@Composable
internal fun WirdReminderSheet(close: () -> Unit) {
    val session = LocalContext.current.waqar.session
    val scope = rememberCoroutineScope()
    val isOn = NoticeKind.DAILY_QURAN in session.enabledKinds
    val marks = ReminderDayMarks.of(session.days, session.zone)
    // An older time picked to the minute moves to the nearest bead.
    val beads = remember { BeadState(ReminderDayMarks.round5(session.reminderOptions.dailyQuran.toSecondOfDay() / 60), 5, 1435) }
    val clock = beads.value
    val now = Instant.now().atZone(session.zone)
    val today = now.toLocalDate().atTime(clock / 60, clock % 60).atZone(session.zone)
    val reminder = (if (today > now) today else today.plusDays(1)).toInstant()
    val time = Arabic.time(reminder, session.zone)
    fun store() {
        val new = session.reminderOptions.copy(dailyQuranHour = clock / 60, dailyQuranMinute = clock % 60)
        if (new != session.reminderOptions) session.saveReminderOptions(new)
    }

    ReminderSheetColumn(tr("الورد اليومي"), tr("تذكير كل يوم بقراءة وردك"), close) {
        ReminderDimmed(isOn) {
            WirdSkyStrip(clock, marks)
            ReminderBigFigure(marks?.relation(clock) ?: tr("التذكير الساعة"), ReminderDayMarks.clock(clock), ReminderDayMarks.half(clock))
            BeadRuler(beads, 60, tr("وقت التذكير"), Modifier.edgeToEdge(),
                label = {
                    if (it % 60 == 0) "${ReminderDayMarks.hour(it)} ${ReminderDayMarks.half(it)}" else if (it % 30 == 0) ReminderDayMarks.clock(it) else null
                },
                spoken = { "${ReminderDayMarks.clock(it)} ${ReminderDayMarks.half(it)}" })
            if (marks != null) ReminderQuickChoices(marks.presets, clock) { scope.launch { beads.goTo(it) } }
        }
        // The time shown is the one that comes, so turning it on also saves it.
        ReminderSwitchRow(tr("التذكير القادم"), tr("{} الساعة {}", ReminderWords.day(reminder, session.zone), time), isOn) {
            if (!isOn) store()
            session.toggleNotice(NoticeKind.DAILY_QURAN)
        }
        ReminderSaveButton(isOn, time) { store(); close() }
    }
}

/** The day's prayers and sunrise as minutes after local midnight: today's, or the first day there is. */
internal class ReminderDayMarks private constructor(
    private val fajr: Int, private val sunrise: Int, private val dhuhr: Int, private val asr: Int, private val maghrib: Int, private val isha: Int,
) {
    /** [name] is on the strip, [spoken] in a sentence. */
    class Event(val name: String, val minute: Int, val spoken: String = tr("أذان {}", name))

    val events = listOf(Event(tr("الفجر"), fajr), Event(tr("الشروق"), sunrise, tr("الشروق")), Event(tr("الظهر"), dhuhr), Event(tr("العصر"), asr),
        Event(tr("المغرب"), maghrib), Event(tr("العشاء"), isha))
    private val anchors = listOf(0, fajr, sunrise, dhuhr, asr, maghrib, isha, 1440)

    val presets = listOf(
        ReminderChoice(tr("بعد الفجر"), round5(fajr + 30)), ReminderChoice(tr("الضحى"), round5(sunrise + (dhuhr - sunrise) / 2)),
        ReminderChoice(tr("بعد العصر"), round5(asr + 30)), ReminderChoice(tr("بعد العشاء"), round5(isha + 30)),
    )

    /** 0 at the first midnight, 1 at the next; each gap between two events has the same width. */
    fun position(t: Float): Float {
        val i = (0 until anchors.size - 2).firstOrNull { t <= anchors[it + 1] } ?: (anchors.size - 2)
        return (i + (t - anchors[i]) / maxOf(1, anchors[i + 1] - anchors[i])) / (anchors.size - 1)
    }

    /** «مع أذان الظهر»، «بعد الشروق بساعة و25 دقيقة»، «قبل أذان المغرب بـ 20 دقيقة»، «قبل أذان الفجر بـ 3 ساعات». */
    fun relation(t: Int): String {
        events.firstOrNull { it.minute == t }?.let { return tr("مع {}", it.spoken) }
        val last = events.lastOrNull { it.minute < t } ?: return tr("قبل أذان الفجر {}", ReminderWords.by(fajr - t))
        val next = events.firstOrNull { it.minute > t }
        if (next != null && next.minute - t < t - last.minute && next.minute - t <= 60) return tr("قبل {} {}", next.spoken, ReminderWords.by(next.minute - t))
        return tr("بعد {} {}", last.spoken, ReminderWords.by(t - last.minute))
    }

    fun isDay(t: Float) = t >= sunrise && t <= maghrib

    /** The sun's height: 0 at sunrise and maghrib, 1 between them. */
    fun height(t: Float): Float = sin(PI * (t - sunrise) / (maghrib - sunrise)).toFloat()

    /** 1 in full night, 0 in full day, between them around dawn and dusk. */
    fun nightness(t: Float): Float = when {
        t < fajr || t > isha -> 1f
        t < sunrise -> (sunrise - t) / (sunrise - fajr)
        t > maghrib -> (t - maghrib) / (isha - maghrib)
        else -> 0f
    }

    /** The sky at [t], from key colours through the day. */
    fun sky(t: Float): Brush {
        val keys = listOf(
            0 to night,
            fajr - 30 to listOf(0x0E1836L, 0x2C3060L, 0x6E5C82L, 0xAA828CL),
            sunrise to listOf(0x264A78L, 0x6080AAL, 0xDEA08CL, 0xFAD6A8L),
            minOf(sunrise + 120, dhuhr) to listOf(0x2A6896L, 0x5B9AC3L, 0xA6CDE1L, 0xE2EEF1L),
            asr to listOf(0x2E608CL, 0x7098B2L, 0xE2C086L, 0xF8DEA4L),
            maghrib - 10 to listOf(0x2A2A4EL, 0x7A4A64L, 0xD7775AL, 0xF2B36EL),
            minOf(maghrib + 40, isha) to listOf(0x14303AL, 0x3C6470L, 0x96786EL, 0xC8A082L),
            minOf(isha + 30, 1439) to night,
            1440 to night,
        )
        val (from, to) = keys.zipWithNext().firstOrNull { (a, b) -> t >= a.first && t <= b.first } ?: return ReminderSky.between(night, night, 0f)
        return ReminderSky.between(from.second, to.second, (t - from.first) / maxOf(1, to.first - from.first))
    }

    companion object {
        private val night = listOf(0x0C142CL, 0x1E244AL, 0x34325CL, 0x4E4268L)

        fun of(days: List<PrayerDay>, zone: ZoneId): ReminderDayMarks? {
            val day = PrayerTimeline.today(days, Instant.now()) ?: days.firstOrNull() ?: return null
            val sunrise = day.sunrise ?: return null
            fun minute(at: Instant) = at.atZone(zone).toLocalTime().toSecondOfDay() / 60
            val (fajr, dhuhr, asr, maghrib, isha) = Prayer.entries.map { minute(day.time(it)) }
            val all = listOf(0, fajr, minute(sunrise), dhuhr, asr, maghrib, isha, 1440)
            if (all.zipWithNext().any { (a, b) -> a >= b }) return null
            return ReminderDayMarks(fajr, minute(sunrise), dhuhr, asr, maghrib, isha)
        }

        fun round5(minute: Int): Int = ((minute / 5.0).roundToInt() * 5).coerceAtMost(1435)
        fun hour(t: Int): Int = (t / 60 + 11) % 12 + 1
        fun clock(t: Int): String = "${hour(t)}:${"${t % 60}".padStart(2, '0')}"
        fun half(t: Int): String = Arabic.half(t % 1440 / 60)
    }
}

/**
 * Midnight on the reading side (the right in Arabic), midnight again on the other, the prayers evenly spaced between them. The sun rides an
 * arc over the chosen time by day, the moon by night.
 */
@Composable
private fun WirdSkyStrip(clock: Int, marks: ReminderDayMarks?) = ReminderSky.Strip(marks?.relation(clock) ?: CHOOSE_CITY) {
    val (w, h) = maxWidth to maxHeight
    if (marks == null) {
        val sky = listOf(0x2E608CL, 0x7098B2L, 0xE2C086L, 0xF8DEA4L)
        Canvas(Modifier.fillMaxSize()) { drawRect(ReminderSky.between(sky, sky, 0f)) }
        ReminderSky.Land()
        ReminderSky.Chip("${ReminderDayMarks.clock(clock)} ${ReminderDayMarks.half(clock)}", w / 2, h / 2 - 12.dp)
        return@Strip
    }
    val t by animateFloatAsState(clock.toFloat(), tween(250), label = "clock")
    // 5% of the width for the first midnight, 95% for the next, counted from the reading side.
    fun x(minute: Float) = w * ReminderSky.side(0.95f - marks.position(minute) * 0.9f)
    val railY = h - 39.dp
    val lift = if (marks.isDay(t)) 6.dp + 36.dp * marks.height(t) else 30.dp
    val pin = ReminderSky.pin
    Canvas(Modifier.fillMaxSize()) {
        drawRect(marks.sky(t))
        stars(marks.nightness(t))
        val at = Offset(x(t).toPx(), (h - 38.dp - lift).toPx())
        if (marks.isDay(t)) {
            sun(at, radius = 55.dp.toPx())
            drawCircle(hex(0xFFF1CF), 11.dp.toPx(), at)
        } else moon(at)
    }
    ReminderSky.Land()
    val prayers = marks.events.filter { it.name != tr("الشروق") }
    fun near(event: ReminderDayMarks.Event) = abs(event.minute - clock) <= 30
    Canvas(Modifier.fillMaxSize()) {
        bar(w / 2, railY, w * 0.92f, 2.dp, ReminderSky.cream.copy(alpha = 0.35f))
        prayers.forEach { ring(x(it.minute.toFloat()), railY, if (near(it)) pin else ReminderSky.cream.copy(alpha = 0.9f), filled = near(it)) }
    }
    prayers.forEach {
        val style = Type.caption2.copy(fontSize = 10.5.sp)
        Text(it.name, Modifier.centerAt(x(it.minute.toFloat()), h - 13.dp), style = if (near(it)) style.bold() else style,
            color = ReminderSky.cream.copy(alpha = if (near(it)) 1f else 0.8f), maxLines = 1)
    }
    ReminderSky.Chip(ReminderDayMarks.clock(clock), x(t).coerceIn(w * 0.14f, w * 0.86f), h - minOf(94.dp, lift + 54.dp) - 10.dp)
}

// الثلث الأخير

/** A night as the planner sees it: maghrib, the next fajr, and where its last third starts. */
internal class ReminderNightSpan(val maghrib: Instant, val fajr: Instant, val start: Instant)

/** The next night whose reminder, [minutes] into its last third, is still ahead. */
internal fun WaqarSession.nightAhead(minutes: Int): ReminderNightSpan? = days.zipWithNext().firstNotNullOfOrNull { (day, following) ->
    val (maghrib, fajr) = day.time(Prayer.MAGHRIB) to following.time(Prayer.FAJR)
    Night.lastThirdStart(maghrib, fajr)?.takeIf { it.plusMinutes(minutes) > Instant.now() }?.let { ReminderNightSpan(maghrib, fajr, it) }
}

/** «الثلث الأخير من الليل» (D204): minutes after the last third begins, which moves every night with the times. */
@Composable
internal fun LastThirdReminderSheet(close: () -> Unit) {
    val session = LocalContext.current.waqar.session
    val scope = rememberCoroutineScope()
    val beads = remember { BeadState(session.reminderOptions.lastThirdMinutes.coerceIn(0, 120), 1, 120) }
    val minutes = beads.value
    val isOn = NoticeKind.LAST_THIRD in session.enabledKinds
    val night = session.nightAhead(minutes)
    val reminder = night?.start?.plusMinutes(minutes)
    val time = reminder?.let { Arabic.time(it, session.zone) }

    ReminderSheetColumn(tr("الثلث الأخير من الليل"), tr("تذكير كل ليلة بوقت القيام والدعاء"), close) {
        ReminderDimmed(isOn) {
            LastThirdSkyStrip(minutes, night, session.zone)
            ReminderBigFigure(
                if (minutes == 0) tr("التذكير") else tr("بعد بداية الثلث الأخير بـ"), if (minutes > 2) "$minutes" else null,
                if (minutes == 0) tr("مع بدايته") else ReminderWords.minutesUnit(minutes),
            )
            BeadRuler(beads, 5, tr("الدقائق بعد بداية الثلث الأخير"), Modifier.edgeToEdge(), label = { if (it % 10 == 0) "$it" else null })
            ReminderQuickChoices(listOf(0, 15, 30, 60, 90).map { ReminderChoice(if (it == 0) tr("مع بدايته") else tr("{} د", it), it) }, minutes) {
                scope.launch { beads.goTo(it) }
            }
        }
        val detail = reminder?.let { tr("{} الساعة {} · يبدأ الثلث {}", ReminderWords.day(it, session.zone, tonight = true), time, Arabic.time(night.start, session.zone)) }
        ReminderSwitchRow(tr("يجيك التذكير"), detail, isOn) { session.toggleNotice(NoticeKind.LAST_THIRD) }
        ReminderSaveButton(isOn, time) {
            if (session.reminderOptions.lastThirdMinutesAfterStart != minutes) session.saveReminderOptions(session.reminderOptions.copy(lastThirdMinutesAfterStart = minutes))
            close()
        }
    }
}

/** Maghrib on the reading side (the right in Arabic), fajr on the other, the night in three with the last lit and the pin inside it. */
@Composable
private fun LastThirdSkyStrip(minutes: Int, night: ReminderNightSpan?, zone: ZoneId) {
    val third = (if (night == null) 660f else maxOf(1f, Duration.between(night.maghrib, night.fajr).seconds / 60f)) / 3
    val left = night?.let { tr("قبل الفجر {}", ReminderWords.by(maxOf(0, third.roundToInt() - minutes))) }
    fun clock(at: Instant?) = at?.let { Arabic.time(it, zone) } ?: "—"
    val spoken = if (night == null) CHOOSE_CITY
    else tr("المغرب {}، يبدأ الثلث الأخير {}، الفجر {}، {}", clock(night.maghrib), clock(night.start), clock(night.fajr), left)
    val shown by animateFloatAsState(minutes.toFloat(), tween(200), label = "minutes")
    val progress = (shown / third).coerceAtMost(1f)

    ReminderSky.Strip(spoken) {
        val (w, h) = maxWidth to maxHeight
        // Counted from the reading side: maghrib at 5%, the cuts at 35% and 65%, fajr at 95%.
        fun x(part: Float) = w * ReminderSky.side(1 - part)
        val pinX = x(0.65f + 0.3f * progress)
        val railY = h - 39.dp
        Canvas(Modifier.fillMaxSize()) {
            drawRect(ReminderSky.between(listOf(0x0A1028, 0x1A2046, 0x2C2C56, 0x423A62), listOf(0x101A3A, 0x2C3060, 0x6E5C82, 0xAA828C), progress * 0.8f))
            stars(1f, count = 40)
            val glow = hex(0xFFECBE)
            val corner = Offset(minOf(x(0.65f), x(0.95f)).toPx(), 0f)
            val lit = Size(size.width * 0.3f, size.height)
            drawRect(Brush.verticalGradient(0f to glow.copy(alpha = 0f), 0.55f to glow.copy(alpha = 0.10f), 1f to hex(0xFFE2AA).copy(alpha = 0.22f)), corner, lit)
            // The brighter edge is where the last third begins.
            fun edge(x: Float, alpha: Float) = drawRect(glow.copy(alpha = alpha), Offset(x, 0f), Size(1.dp.toPx(), size.height))
            val far = corner.x + lit.width - 1.dp.toPx()
            edge(corner.x, if (Words.language.isRtl) 0.12f else 0.35f)
            edge(far, if (Words.language.isRtl) 0.35f else 0.12f)
            moon(Offset((x(0.12f) + 11.dp * ReminderSky.inward).toPx(), 25.dp.toPx()))
        }
        ReminderSky.Land()
        Canvas(Modifier.fillMaxSize()) {
            rail(x(0.95f), x(0.05f), pinX, x(0.65f), railY)
            for (cut in listOf(0.35f, 0.65f)) bar(x(cut), railY, 2.dp, 12.dp, ReminderSky.cream.copy(alpha = 0.7f))
            ring(x(0.05f), railY)
            ring(x(0.95f), railY)
        }
        listOf(tr("الأول"), tr("الثاني"), tr("الأخير")).forEachIndexed { index, name ->
            val last = index == 2
            Text(name, Modifier.centerAt(x(0.2f + 0.3f * index), h - 54.dp), style = if (last) Type.caption2.bold() else Type.caption2,
                color = if (last) hex(0xFFF1CF) else ReminderSky.cream.copy(alpha = 0.6f), maxLines = 1)
        }
        ReminderSky.EndLabel(tr("المغرب"), clock(night?.maghrib), w * ReminderSky.side(1f), h - 15.dp)
        ReminderSky.EndLabel(tr("الفجر"), clock(night?.fajr), w * ReminderSky.side(0f), h - 15.dp)
        ReminderSky.Pin(pinX, railY, w, clock(night?.start?.plusMinutes(minutes)))
        if (left != null) Box(Modifier.fillMaxSize().padding(top = 10.dp, start = 14.dp, end = 14.dp), if (Words.language.isRtl) Alignment.TopStart else Alignment.TopEnd) {
            Text(left, style = Type.caption, color = ReminderSky.cream.copy(alpha = 0.8f))
        }
    }
}
