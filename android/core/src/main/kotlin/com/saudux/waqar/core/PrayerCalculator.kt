package com.saudux.waqar.core

import com.batoulapps.adhan2.CalculationMethod
import com.batoulapps.adhan2.CalculationParameters
import com.batoulapps.adhan2.Coordinates
import com.batoulapps.adhan2.HighLatitudeRule
import com.batoulapps.adhan2.Madhab
import com.batoulapps.adhan2.PrayerAdjustments
import com.batoulapps.adhan2.PrayerTimes
import com.batoulapps.adhan2.data.DateComponents
import com.batoulapps.adhan2.model.Rounding
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.chrono.HijrahDate
import java.time.temporal.ChronoField
import kotlin.math.abs
import kotlin.math.asin
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt

/** A computed day plus the facts the UI must disclose about how it was computed. */
data class DayCalculation(
    val day: PrayerDay, val method: CalcMethod, val highLatitudeApproximation: Boolean, val ramadanIshaRule: Boolean,
)

/**
 * Port of WaqarAdhanSwiftAdapter.swift on the Kotlin edition of the same library.
 * [moroccoElevation] gives the ground height in metres for a place in Morocco, 0 when unknown.
 */
class PrayerCalculator(
    private val moroccoElevation: (GeoPoint) -> Double = { 0.0 },
    /** D243: the panel's minutes on top of every method's own times. */
    private val offsets: () -> PanelPrayerOffsets = { PanelPrayerOffsets.NONE },
) {

    private data class Times(
        val fajr: Instant, val sunrise: Instant, val dhuhr: Instant, val asr: Instant, val maghrib: Instant, val isha: Instant,
    )

    /** null when the sun does not rise or set that day, or the result is not a valid ordered day. */
    fun calculate(point: GeoPoint, date: LocalDate, zone: ZoneId, cityName: String?, method: CalcMethod,
                  settings: CalcSettings = CalcSettings()): DayCalculation? {
        val ramadan = method == CalcMethod.UMM_AL_QURA && isRamadanUmmAlQura(date)
        val raw = times(point, date, method, settings, settings.highLatitude, ramadan) ?: return null
        val t = when (method) {
            CalcMethod.MOROCCO -> morocco(raw, point, date, zone)
            // The official KACST tables round prayer entries UP and sunrise DOWN.
            CalcMethod.UMM_AL_QURA -> Times(up(raw.fajr), down(raw.sunrise), up(raw.dhuhr), up(raw.asr), up(raw.maghrib), up(raw.isha))
            else -> raw
        }.let { own ->
            // D243: whole minutes after each authority's rounding, so the times stay whole minutes.
            val o = offsets()
            if (o.isEmpty) own else Times(o.prayer(Prayer.FAJR, own.fajr), o.sunrise(own.sunrise), o.prayer(Prayer.DHUHR, own.dhuhr),
                o.prayer(Prayer.ASR, own.asr), o.prayer(Prayer.MAGHRIB, own.maghrib), o.prayer(Prayer.ISHA, own.isha))
        }
        val day = PrayerDay.of(
            date.toString(), zone.id, cityName,
            mapOf(Prayer.FAJR to t.fajr, Prayer.DHUHR to t.dhuhr, Prayer.ASR to t.asr, Prayer.MAGHRIB to t.maghrib, Prayer.ISHA to t.isha),
            t.sunrise,
        ) ?: return null
        return DayCalculation(day, method, dependsOnHighLatitudeRule(point, date, method, settings), ramadan)
    }

    private fun times(point: GeoPoint, date: LocalDate, method: CalcMethod, settings: CalcSettings,
                      rule: HighLatitude, ramadanIsha: Boolean): Times? {
        var params = parameters(method).copy(
            madhab = if (settings.asr == AsrMethod.HANAFI) Madhab.HANAFI else Madhab.SHAFI,
            highLatitudeRule = when (rule) {
                HighLatitude.AUTOMATIC -> null
                HighLatitude.MIDDLE_OF_THE_NIGHT -> HighLatitudeRule.MIDDLE_OF_THE_NIGHT
                HighLatitude.SEVENTH_OF_THE_NIGHT -> HighLatitudeRule.SEVENTH_OF_THE_NIGHT
                HighLatitude.TWILIGHT_ANGLE -> HighLatitudeRule.TWILIGHT_ANGLE
            },
        )
        // Whole seconds here; `calculate` applies each authority's own rounding.
        if (method == CalcMethod.UMM_AL_QURA || method == CalcMethod.MOROCCO) params = params.copy(rounding = Rounding.NONE)
        if (ramadanIsha) params = params.copy(prayerAdjustments = PrayerAdjustments(isha = 30))
        val t = run(point, date, params) ?: return null
        if (method != CalcMethod.TEHRAN) return t
        // The Kotlin library has no Maghrib angle. Tehran's Maghrib is the sun at 4.5° below the
        // horizon when that falls between sunset and Isha, exactly as Adhan Swift 1.5.0 does.
        val dusk = run(point, date, params.copy(ishaAngle = TEHRAN_MAGHRIB_ANGLE))?.isha ?: return t
        return if (dusk > t.maghrib && dusk < t.isha) t.copy(maghrib = dusk) else t
    }

    private fun run(point: GeoPoint, date: LocalDate, params: CalculationParameters): Times? {
        val p = try {
            PrayerTimes(Coordinates(point.latitude, point.longitude), DateComponents(date.year, date.monthValue, date.dayOfMonth), params)
        } catch (_: IllegalStateException) {
            return null // polar day or night: the library throws, nothing is invented
        }
        fun at(i: kotlin.time.Instant): Instant = Instant.ofEpochMilli(i.toEpochMilliseconds())
        return Times(at(p.fajr), at(p.sunrise), at(p.dhuhr), at(p.asr), at(p.maghrib), at(p.isha))
    }

    private fun dependsOnHighLatitudeRule(point: GeoPoint, date: LocalDate, method: CalcMethod, settings: CalcSettings): Boolean {
        if (method == CalcMethod.MOONSIGHTING_COMMITTEE) return point.latitude >= 55
        fun at(rule: HighLatitude) = times(point, date, method, settings, rule, false)
        val active = at(settings.highLatitude) ?: return true
        val middle = at(HighLatitude.MIDDLE_OF_THE_NIGHT) ?: return true
        val seventh = at(HighLatitude.SEVENTH_OF_THE_NIGHT) ?: return true
        val angle = at(HighLatitude.TWILIGHT_ANGLE) ?: return true
        val movedByActiveRule = active.fajr != middle.fajr || active.isha != middle.isha
        val noTwilightTime = (middle.fajr != seventh.fajr && middle.fajr != angle.fajr) ||
            (middle.isha != seventh.isha && middle.isha != angle.isha)
        return movedByActiveRule || noTwilightTime
    }

    /** D147: the ministry's rules, checked on iOS against its own published tables. */
    private fun morocco(t: Times, point: GeoPoint, date: LocalDate, zone: ZoneId): Times {
        val transit = t.dhuhr
        val height = maxOf(0.0, moroccoElevation(point))
        val declination = solarDeclination(date.atTime(12, 0).atZone(zone).toInstant())
        fun moved(time: Instant, base: Double, perRootMetre: Double, later: Boolean): Instant {
            val depression = base + perRootMetre * sqrt(height)
            val hourAngle = Math.toRadians(abs(time.toEpochMilli() - transit.toEpochMilli()) / 3_600_000.0 * 15)
            val rate = 0.25 * cos(Math.toRadians(point.latitude)) * cos(declination) * sin(hourAngle)
            if (rate <= 0) return time
            val minutes = ((depression - 50) / 60 / rate).coerceIn(0.0, 15.0)
            return time.plusMillis(((if (later) 1 else -1) * minutes * 60_000).toLong())
        }
        return Times(
            fajr = nearest(t.fajr),
            sunrise = nearest(moved(t.sunrise, 102.0, 1.48, later = false)),
            dhuhr = nearest(transit.plusSeconds(5 * 60 + 20)),
            asr = nearest(t.asr.plusSeconds(60)),
            maghrib = nearest(moved(t.maghrib, 110.0, 1.28, later = true)),
            isha = nearest(t.isha.plusSeconds(23)),
        )
    }

    companion object {
        private const val TEHRAN_MAGHRIB_ANGLE = 4.5
        private const val MINUTE = 60_000L

        /** Umm al-Qura's Ramadan Isha rule follows its own calendar month; never proof of fasting. */
        fun isRamadanUmmAlQura(date: LocalDate): Boolean = HijrahDate.from(date).get(ChronoField.MONTH_OF_YEAR) == 9

        private fun down(i: Instant): Instant = Instant.ofEpochMilli(Math.floorDiv(i.toEpochMilli(), MINUTE) * MINUTE)
        private fun up(i: Instant): Instant = Instant.ofEpochMilli(-Math.floorDiv(-i.toEpochMilli(), MINUTE) * MINUTE)
        private fun nearest(i: Instant): Instant = down(i.plusMillis(MINUTE / 2))

        private fun solarDeclination(noon: Instant): Double {
            val n = noon.epochSecond / 86400.0 + 2440587.5 - 2451545.0
            val g = Math.toRadians((357.529 + 0.98560028 * n) % 360)
            val q = (280.459 + 0.98564736 * n) % 360
            val l = Math.toRadians(q + 1.915 * sin(g) + 0.020 * sin(2 * g))
            val e = Math.toRadians(23.439 - 0.00000036 * n)
            return asin(sin(e) * sin(l))
        }

        private fun parameters(method: CalcMethod): CalculationParameters = when (method) {
            CalcMethod.UMM_AL_QURA -> CalculationMethod.UMM_AL_QURA.parameters
            CalcMethod.MUSLIM_WORLD_LEAGUE -> CalculationMethod.MUSLIM_WORLD_LEAGUE.parameters
            CalcMethod.EGYPTIAN -> CalculationMethod.EGYPTIAN.parameters
            CalcMethod.KARACHI -> CalculationMethod.KARACHI.parameters
            CalcMethod.DUBAI -> CalculationMethod.DUBAI.parameters
            CalcMethod.KUWAIT -> CalculationMethod.KUWAIT.parameters
            CalcMethod.QATAR -> CalculationMethod.QATAR.parameters
            CalcMethod.SINGAPORE -> CalculationMethod.SINGAPORE.parameters
            CalcMethod.TURKEY -> CalculationMethod.TURKEY.parameters
            CalcMethod.NORTH_AMERICA -> CalculationMethod.NORTH_AMERICA.parameters
            CalcMethod.MOONSIGHTING_COMMITTEE -> CalculationMethod.MOON_SIGHTING_COMMITTEE.parameters
            CalcMethod.TEHRAN -> CalculationParameters(fajrAngle = 17.7, ishaAngle = 14.0)
            CalcMethod.MOROCCO -> CalculationParameters(fajrAngle = 19.0, ishaAngle = 17.0)
        }
    }
}
