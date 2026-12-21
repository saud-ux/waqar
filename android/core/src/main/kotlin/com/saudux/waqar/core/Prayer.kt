package com.saudux.waqar.core

import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlin.math.asin
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt
import kotlinx.serialization.Serializable

/** Port of WaqarPrayerCore/PrayerModels.swift. `id` is the Swift raw value used in storage. */
@Serializable
enum class Prayer(val id: String, private val arabic: String) {
    FAJR("fajr", "الفجر"),
    DHUHR("dhuhr", "الظهر"),
    ASR("asr", "العصر"),
    MAGHRIB("maghrib", "المغرب"),
    ISHA("isha", "العشاء");

    val title get() = tr(arabic)

    companion object {
        fun fromId(id: String): Prayer? = entries.firstOrNull { it.id == id }
    }
}

@Serializable
data class GeoPoint(val latitude: Double, val longitude: Double) {
    fun distanceMeters(to: GeoPoint): Double {
        val p1 = Math.toRadians(latitude)
        val p2 = Math.toRadians(to.latitude)
        val dp = Math.toRadians(to.latitude - latitude)
        val dl = Math.toRadians(to.longitude - longitude)
        val a = sin(dp / 2).pow(2) + cos(p1) * cos(p2) * sin(dl / 2).pow(2)
        return 2 * 6_371_000.0 * asin(min(1.0, sqrt(a)))
    }

    companion object {
        fun of(latitude: Double, longitude: Double): GeoPoint? =
            if (latitude.isFinite() && longitude.isFinite() && latitude in -90.0..90.0 && longitude in -180.0..180.0)
                GeoPoint(latitude, longitude) else null
    }
}

fun zoneOrNull(id: String): ZoneId? = runCatching { ZoneId.of(id) }.getOrNull()

/** Gregorian YYYY-MM-DD in `zone`; digits are always ASCII whatever the device locale. */
fun dayKey(instant: Instant, zone: ZoneId): String = instant.atZone(zone).toLocalDate().toString()

/** One valid, ordered local day of prayer times. `of` returns null instead of an invalid day. */
class PrayerDay private constructor(
    val localDay: String,
    val zone: ZoneId,
    val cityName: String?,
    val times: Map<Prayer, Instant>,
    val sunrise: Instant?,
) {
    fun time(prayer: Prayer): Instant = times.getValue(prayer)
    val date: LocalDate get() = LocalDate.parse(localDay)
    val isFriday: Boolean get() = time(Prayer.DHUHR).atZone(zone).dayOfWeek == DayOfWeek.FRIDAY

    companion object {
        fun of(localDay: String, zoneId: String, cityName: String?, times: Map<Prayer, Instant>, sunrise: Instant? = null): PrayerDay? {
            val zone = zoneOrNull(zoneId) ?: return null
            if (localDay.length != 10 || runCatching { LocalDate.parse(localDay) }.isFailure) return null
            val ordered = Prayer.entries.map { times[it] ?: return null }
            if (ordered.zipWithNext().any { (a, b) -> a >= b }) return null
            if (ordered.any { dayKey(it, zone) != localDay }) return null
            if (sunrise != null && !(sunrise > ordered[0] && sunrise < ordered[1])) return null
            return PrayerDay(localDay, zone, cityName?.trim()?.ifEmpty { null }, times.toMap(), sunrise)
        }
    }
}

data class PrayerMoment(val prayer: Prayer, val time: Instant)

/** Today's schedule and the next prayer, always judged in the PRAYER LOCATION's time zone. */
object PrayerTimeline {
    fun today(days: List<PrayerDay>, now: Instant): PrayerDay? = days.firstOrNull { dayKey(now, it.zone) == it.localDay }

    private fun moments(days: List<PrayerDay>) = days.flatMap { day -> Prayer.entries.map { PrayerMoment(it, day.time(it)) } }

    fun next(days: List<PrayerDay>, now: Instant): PrayerMoment? = moments(days).filter { it.time > now }.minByOrNull { it.time }

    fun current(days: List<PrayerDay>, now: Instant): PrayerMoment? = moments(days).filter { it.time <= now }.maxByOrNull { it.time }

    fun localDays(now: Instant, count: Int, zone: ZoneId): List<LocalDate> {
        val start = now.atZone(zone).toLocalDate()
        return (0 until maxOf(0, count)).map { start.plusDays(it.toLong()) }
    }
}

/** Maghrib to the FOLLOWING day's Fajr; the last third starts two thirds of the way through. */
object Night {
    private const val HOUR = 3_600_000L

    fun lastThirdStart(maghrib: Instant, nextFajr: Instant): Instant? {
        val night = nextFajr.toEpochMilli() - maghrib.toEpochMilli()
        if (night !in 3 * HOUR..20 * HOUR) return null
        return maghrib.plusMillis(night * 2 / 3)
    }
}
