package com.saudux.waqar.core

import java.time.Duration
import java.time.Instant
import java.time.LocalTime
import java.time.ZoneId
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

/** One local day: the five times and sunrise, as epoch milliseconds. */
@Serializable
data class WidgetDay(val localDay: String, val times: Map<Prayer, Long>, val sunrise: Long? = null) {
    fun time(prayer: Prayer): Instant? = times[prayer]?.let(Instant::ofEpochMilli)
    val moments: List<PrayerMoment> get() = Prayer.entries.mapNotNull { p -> time(p)?.let { PrayerMoment(p, it) } }
}

/** One day's dua and verse, both from the official mushaf, written a week ahead so widgets change at midnight on their own. */
@Serializable
data class WidgetDailyText(
    val localDay: String,
    val dua: String,
    val duaReference: String,
    val verse: String,
    val verseReference: String,
)

/** What the app last knew, for the widgets. A missing value is unknown and is never made up. */
@Serializable
data class WidgetSnapshot(
    val savedAt: Long,
    val city: String? = null,
    /** The prayer location's zone; widget times are always shown in it. */
    val zoneId: String? = null,
    val days: List<WidgetDay> = emptyList(),
    val quranPage: Int? = null,
    val quranSurah: String? = null,
    val quranAyah: Int? = null,
    val quranAyahText: String? = null,
    val khatmaPages: Int = 0,
    val adhkarReleased: Boolean = false,
    val dailyTexts: List<WidgetDailyText> = emptyList(),
    /** Opening words of the first released dhikr in each timed section. */
    val adhkarOpeners: Map<TimedAdhkar, String> = emptyMap(),
    /** The five adhkar the counting widget shows, morning and evening (D238). */
    val widgetAdhkar: Map<TimedAdhkar, WidgetAdhkarList> = emptyMap(),
    /** D243: what «من وقار» draws; null shows the daily verse. */
    val panelWidget: PanelWidget? = null,
) {
    val zone: ZoneId? get() = zoneId?.let(::zoneOrNull)
    private val moments: List<PrayerMoment> get() = days.flatMap { it.moments }

    /** Null once the stored days run out: the widget then asks to open the app. */
    fun next(at: Instant): PrayerMoment? = moments.filter { it.time > at }.minByOrNull { it.time }
    fun previous(at: Instant): PrayerMoment? = moments.filter { it.time <= at }.maxByOrNull { it.time }
    fun today(at: Instant): WidgetDay? = zone?.let { z -> days.firstOrNull { it.localDay == dayKey(at, z) } }
    fun dailyText(at: Instant): WidgetDailyText? = zone?.let { z -> dailyTexts.firstOrNull { it.localDay == dayKey(at, z) } }

    /** The prayer that entered less than thirty minutes ago, if any. */
    fun entered(at: Instant): PrayerMoment? = previous(at)?.takeIf { Duration.between(it.time, at) < ENTERED_WINDOW }

    /** The next moment any widget has to be redrawn. The sun moves every twenty minutes by day and night. */
    fun nextChange(now: Instant): Instant {
        val zone = zone ?: ZoneId.systemDefault()
        val today = now.atZone(zone).toLocalDate()
        val clock = (0L..1L).flatMap { d -> clockChanges.map { today.plusDays(d).atTime(it).atZone(zone).toInstant() } }
        val prayers = moments.flatMap { listOf(it.time, it.time + ENTERED_WINDOW) }
        val sky = if (days.isEmpty()) emptyList() else listOf(now + SKY_STEP)
        return (clock + prayers + sky).filter { it > now }.min()
    }

    fun toJson(): String = json.encodeToString(this)

    companion object {
        val ENTERED_WINDOW: Duration = Duration.ofMinutes(30)
        val SKY_STEP: Duration = Duration.ofMinutes(20)
        private val clockChanges = listOf(0, 4, 12, 15, 23).map { LocalTime.of(it, 0) }
        private val json = Json { ignoreUnknownKeys = true }
        fun parse(text: String): WidgetSnapshot? = runCatching { json.decodeFromString<WidgetSnapshot>(text) }.getOrNull()
    }
}

/** A dhikr the counting widget shows: the words to recite and how many times (D238). */
@Serializable
data class WidgetDhikr(val id: String, val text: String, val count: Int)

/** The widget's adhkar of a section, and how many the section has in all, for «وباقي N في التطبيق». */
@Serializable
data class WidgetAdhkarList(val items: List<WidgetDhikr>, val total: Int) {
    val rest: Int get() = (total - items.size).coerceAtLeast(0)
}

/**
 * The counting widget's own count (D238), kept on the phone apart from the app's adhkar pages. [period] names the
 * morning or the evening it belongs to; a new period starts again from the first dhikr.
 */
@Serializable
data class WidgetAdhkarCount(val period: String = "", val left: List<Int> = emptyList(), val at: Int = 0) {
    val done: Boolean get() = left.isNotEmpty() && left.all { it <= 0 }

    /** One tap on the big button. At zero it moves on to the next one not finished, after it in order. */
    fun counted(): WidgetAdhkarCount {
        if (left.isEmpty() || done) return this
        val now = left.toMutableList()
        val i = at.coerceIn(0, now.lastIndex)
        if (now[i] > 0) now[i]--
        if (now[i] > 0) return copy(left = now, at = i)
        val next = (1..now.size).map { (i + it) % now.size }.firstOrNull { now[it] > 0 } ?: i
        return copy(left = now, at = next)
    }

    /** The arrows. A finished dhikr that is reached this way starts again. */
    fun moved(step: Int, counts: List<Int>): WidgetAdhkarCount {
        if (left.isEmpty()) return this
        val i = (at + step).mod(left.size)
        val now = left.toMutableList()
        if (now[i] <= 0) now[i] = counts.getOrElse(i) { 1 }
        return copy(left = now, at = i)
    }

    companion object {
        private val json = kotlinx.serialization.json.Json { ignoreUnknownKeys = true }
        fun parse(text: String): WidgetAdhkarCount? = runCatching { json.decodeFromString<WidgetAdhkarCount>(text) }.getOrNull()

        /**
         * Morning from Fajr until Asr, evening from Asr until the next Fajr, in the prayer location's zone. Without the
         * day's times the clock decides: morning from 4 am to 3 pm.
         */
        fun section(now: Instant, snapshot: WidgetSnapshot?): Pair<TimedAdhkar, String> {
            val zone = snapshot?.zone ?: ZoneId.systemDefault()
            val local = now.atZone(zone)
            val day = snapshot?.today(now)
            val fajr = day?.time(Prayer.FAJR)
            val asr = day?.time(Prayer.ASR)
            val (morning, beforeDawn) = if (fajr != null && asr != null) (now >= fajr && now < asr) to (now < fajr)
                else (local.hour in 4..14) to (local.hour < 4)
            val date = if (beforeDawn) local.toLocalDate().minusDays(1) else local.toLocalDate()
            val timed = if (morning) TimedAdhkar.MORNING else TimedAdhkar.EVENING
            return timed to "${timed.id}/$date"
        }

        /** The count for [period]: the saved one, or a new one from the first dhikr. */
        fun current(stored: String, period: String, list: WidgetAdhkarList): WidgetAdhkarCount {
            val saved = parse(stored)
            val counts = list.items.map { it.count }
            return saved?.takeIf { it.period == period && it.left.size == counts.size } ?: WidgetAdhkarCount(period, counts, 0)
        }
    }
}

/**
 * Which adhkar belong to a moment of the day (D185), in the prayer location's zone: thirty minutes
 * after each adhan, morning until Dhuhr, evening from Asr to 11 pm, then sleep until Fajr.
 */
enum class TimedAdhkar(val id: String, private val lead: String, private val word: String, val section: AdhkarSection) {
    MORNING("morning", "أذكار", "الصباح", AdhkarSection.MORNING),
    AFTER_PRAYER("afterPrayer", "أذكار بعد", "الصلاة", AdhkarSection.AFTER_PRAYER),
    EVENING("evening", "أذكار", "المساء", AdhkarSection.EVENING),
    SLEEP("sleep", "أذكار", "النوم", AdhkarSection.SLEEP_AND_WAKING);

    val title get() = tr("$lead $word")

    companion object {
        /** Null between Dhuhr and Asr: the adhkar page opens as it is. */
        fun at(now: Instant, snapshot: WidgetSnapshot?): TimedAdhkar? {
            if (snapshot?.entered(now) != null) return AFTER_PRAYER
            val hour = now.atZone(snapshot?.zone ?: ZoneId.systemDefault()).hour
            if (hour >= 23) return SLEEP
            val day = snapshot?.today(now)
            val fajr = day?.time(Prayer.FAJR)
            val dhuhr = day?.time(Prayer.DHUHR)
            val asr = day?.time(Prayer.ASR)
            // Without the day's times the clock decides, never a guessed adhan.
            if (fajr == null || dhuhr == null || asr == null) return when {
                hour < 4 -> SLEEP
                hour < 12 -> MORNING
                hour >= 15 -> EVENING
                else -> null
            }
            return when {
                now < fajr -> SLEEP
                now < dhuhr -> MORNING
                now < asr -> null
                else -> EVENING
            }
        }
    }
}

/** An sRGB colour as 0…1 components. */
data class Rgb(val r: Double, val g: Double, val b: Double, val a: Double = 1.0) {
    fun mixed(other: Rgb, f: Double) = Rgb(r + (other.r - r) * f, g + (other.g - g) * f, b + (other.b - b) * f, a + (other.a - a) * f)
    val argb: Int get() = listOf(a, r, g, b).fold(0) { acc, v -> (acc shl 8) or Math.round(v.coerceIn(0.0, 1.0) * 255).toInt() }

    companion object {
        fun hex(value: Int, alpha: Double = 1.0) =
            Rgb((value shr 16 and 0xFF) / 255.0, (value shr 8 and 0xFF) / 255.0, (value and 0xFF) / 255.0, alpha)
    }
}

/**
 * Sky of the next-prayer ring (D121). It follows the clock, not the next prayer's name: right after
 * Dhuhr the ring counts to Asr while the sun is still overhead. Decorative, from the day's own times.
 */
class SkyClock private constructor(private val t: Double, private val d: Times) {
    /** [x] and [y] in the widget's 0…1 square from its top left; [height] is 0 on the horizon, 1 at Dhuhr. */
    data class Sun(val x: Double, val y: Double, val height: Double, val color: Rgb)

    /** Minutes since that day's midnight. */
    private class Times(val fajr: Double, val sunrise: Double, val dhuhr: Double, val asr: Double, val maghrib: Double, val isha: Double)
    private class Key(val minute: Double, val stops: List<Rgb>, val city: Rgb, val stars: Double)

    /** Four gradient colours, top to bottom. */
    val stops: List<Rgb>
    val city: Rgb
    /** 0 by day, 1 in full night. */
    val stars: Double
    val sun: Sun? = sunAt()
    val creamRing: Boolean = t >= d.asr + 30 && t < d.maghrib + 40

    init {
        val keys = keys()
        val now = t.coerceIn(0.0, 1440.0)
        val upper = keys.indexOfFirst { it.minute > now }
        val a = keys[if (upper > 0) upper - 1 else keys.lastIndex]
        val b = if (upper > 0) keys[upper] else a
        val f = if (b.minute > a.minute) ((now - a.minute) / (b.minute - a.minute)).coerceIn(0.0, 1.0) else 0.0
        stops = a.stops.zip(b.stops) { x, y -> x.mixed(y, f) }
        city = a.city.mixed(b.city, f)
        stars = a.stars + (b.stars - a.stars) * f
    }

    private fun sunAt(): Sun? {
        val halfDay = if (t < d.dhuhr) d.dhuhr - d.sunrise else d.maghrib - d.dhuhr
        val horizon = cos(minOf(halfDay * 0.25, 179.0) * PI / 180)
        val height = (cos(abs(t - d.dhuhr) * 0.25 * PI / 180) - horizon) / (1 - horizon)
        if (t <= d.sunrise - 8 || t >= d.maghrib + 6 || height <= -0.06) return null
        val up = maxOf(0.0, height)
        val across = ((t - d.sunrise) / (d.maghrib - d.sunrise)).coerceIn(0.0, 1.0)
        // White-yellow high in the sky, gold after Asr, orange on the horizon.
        val afternoon = if (t > d.asr) minOf(1.0, (t - d.asr) / (d.maghrib - d.asr) * 1.6) else 0.0
        var color = Rgb.hex(0xFFF6D2).mixed(Rgb.hex(0xF8D46A), afternoon)
        if (up < 0.18) color = color.mixed(Rgb.hex(0xFFA866), 1 - up / 0.18)
        return Sun((22 + 114 * across) / 158, (134 - up * 138) / 158, up, color)
    }

    private fun keys(): List<Key> {
        fun key(minute: Double, a: Int, b: Int, c: Int, e: Int, city: Int, alpha: Double, stars: Double) =
            Key(minute, listOf(a, b, c, e).map { Rgb.hex(it) }, Rgb.hex(city, alpha), stars)
        return listOf(
            key(0.0, 0x0E1630, 0x1B2B4A, 0x2E3560, 0x4A4470, 0x101628, 0.88, 1.0),
            key(d.fajr, 0x0F1A38, 0x1F2550, 0x3B3A6A, 0x5E4E7A, 0x161A30, 0.88, 0.95),
            key(d.sunrise - 15, 0x0F1A38, 0x36396A, 0x9A7896, 0xE6B097, 0x1E2440, 0.85, 0.5),
            key(d.sunrise + 25, 0x3A73A0, 0x6FA2C6, 0xB9D3DF, 0xEED8B8, 0x344E48, 0.78, 0.0),
            key(maxOf(d.sunrise + 26, minOf(480.0, d.dhuhr - 1)), 0x2A6896, 0x4A8BBA, 0x8FBCD8, 0xCFE3EA, 0x3A5A4A, 0.75, 0.0),
            key(d.asr, 0x2E6A96, 0x5592BE, 0x9DC2D6, 0xD9E4DE, 0x3C5848, 0.75, 0.0),
            key(maxOf(d.asr + 1, d.maghrib - 45), 0x3E719A, 0x8EA9B4, 0xDCC88E, 0xEEC877, 0x4E4A34, 0.78, 0.0),
            key(d.maghrib, 0x2A2A4E, 0x7A4A64, 0xD7775A, 0xF2B36E, 0x3A2A3A, 0.85, 0.0),
            key(minOf(d.maghrib + 40, d.isha - 1), 0x1B2B4A, 0x3B3F6E, 0x7A5A80, 0xB07A86, 0x181C34, 0.85, 0.5),
            key(d.isha, 0x1B2B4A, 0x2E3560, 0x3B3F6E, 0x8E6A86, 0x0F1A2E, 0.85, 1.0),
            key(1440.0, 0x0E1630, 0x1B2B4A, 0x2E3560, 0x4A4470, 0x101628, 0.88, 1.0),
        )
    }

    companion object {
        /** Null when the day lacks any of its six times; the widget then keeps its plain sky. */
        fun of(at: Instant, day: WidgetDay?, zone: ZoneId): SkyClock? {
            val sunrise = day?.sunrise ?: return null
            val moments = day.moments.takeIf { it.size == 5 } ?: return null
            val midnight = moments[1].time.atZone(zone).toLocalDate().atStartOfDay(zone).toInstant().toEpochMilli()
            fun minute(millis: Long) = (millis - midnight) / 60_000.0
            val (fajr, dhuhr, asr, maghrib, isha) = moments.map { minute(it.time.toEpochMilli()) }
            val rise = minute(sunrise)
            if (listOf(fajr, rise, dhuhr, asr, maghrib, isha).zipWithNext().any { (a, b) -> a >= b }) return null
            return SkyClock(minute(at.toEpochMilli()), Times(fajr, rise, dhuhr, asr, maghrib, isha))
        }
    }
}
