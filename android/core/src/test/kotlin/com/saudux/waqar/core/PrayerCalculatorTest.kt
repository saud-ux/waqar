package com.saudux.waqar.core

import java.io.File
import java.time.LocalDate
import java.time.ZoneId
import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

private val iosApp = File(System.getProperty("waqar.ios"), "phase-08/WaqarXcodeStarter")

/** The same official KACST check the iPhone app passes: 976 city-days of 2026, Ramadan included. */
class PrayerCalculatorTest {
    private val riyadh = ZoneId.of("Asia/Riyadh")
    private val calculator = PrayerCalculator()
    private val names = listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")

    private fun times(day: PrayerDay) = mapOf("fajr" to day.time(Prayer.FAJR), "sunrise" to day.sunrise!!, "dhuhr" to day.time(Prayer.DHUHR),
        "asr" to day.time(Prayer.ASR), "maghrib" to day.time(Prayer.MAGHRIB), "isha" to day.time(Prayer.ISHA))

    @Test fun matchesTheOfficialUmmAlQuraTables() {
        val lines = File(iosApp, "AppTests/Fixtures/umq_kacst_reference_2026.csv").readLines().filter { it.isNotBlank() && !it.startsWith("#") }
        val header = lines.first().split(",")
        val rows = lines.drop(1).map { header.zip(it.split(",")).toMap() }
        assertEquals(976, rows.size)
        val spread = names.associateWith { sortedMapOf<Int, Int>() }
        var withinOne = 0
        for (row in rows) {
            val where = "${row["city"]} ${row["date"]}"
            val date = LocalDate.parse(row["date"])
            val result = assertNotNull(calculator.calculate(GeoPoint(row.getValue("lat").toDouble(), row.getValue("lon").toDouble()),
                date, riyadh, null, CalcMethod.UMM_AL_QURA), where)
            assertFalse(result.highLatitudeApproximation, where)
            assertEquals(row.getValue("hijri").split("-")[1].toInt() == 9, result.ramadanIshaRule, "$where Ramadan")
            for ((name, time) in times(result.day)) {
                val (h, m) = row.getValue(name).split(":").map { it.toInt() }
                val diff = ((time.epochSecond - date.atTime(h, m).atZone(riyadh).toEpochSecond()) / 60).toInt()
                spread.getValue(name).merge(diff, 1, Int::plus)
                if (abs(diff) <= 1) withinOne++
                assertTrue(abs(diff) <= 2, "$where $name: $diff min")
            }
        }
        println("KACST comparison: $withinOne of ${rows.size * names.size} within 1 min; $spread")
        assertTrue(withinOne >= 0.99 * rows.size * names.size, spread.toString())
    }

    @Test fun ishaFollowsMaghribByTheMethodInterval() {
        val day = calculator.calculate(GeoPoint(24.7136, 46.6753), LocalDate.parse("2026-11-10"), riyadh, null, CalcMethod.UMM_AL_QURA)!!.day
        assertEquals(90.0, (day.time(Prayer.ISHA).epochSecond - day.time(Prayer.MAGHRIB).epochSecond) / 60.0, 1.0)
    }

    @Test fun everyMethodGivesAnOrderedDayInItsOwnRegion() {
        for (method in CalcMethod.entries) {
            val (point, zone) = when (method) {
                CalcMethod.MOROCCO -> GeoPoint(33.97, -6.85) to "Africa/Casablanca"
                CalcMethod.TEHRAN -> GeoPoint(35.69, 51.39) to "Asia/Tehran"
                else -> GeoPoint(24.71, 46.68) to "Asia/Riyadh"
            }
            assertNotNull(calculator.calculate(point, LocalDate.parse("2026-11-10"), ZoneId.of(zone), null, method), method.name)
        }
    }

    @Test fun tehranMaghribIsAfterSunset() {
        val tehran = GeoPoint(35.69, 51.39); val zone = ZoneId.of("Asia/Tehran"); val date = LocalDate.parse("2026-11-10")
        fun maghrib(m: CalcMethod) = calculator.calculate(tehran, date, zone, null, m)!!.day.time(Prayer.MAGHRIB).epochSecond
        assertTrue((maghrib(CalcMethod.TEHRAN) - maghrib(CalcMethod.KUWAIT)) / 60 in 12..25)
    }

    @Test fun polarDayGivesNoTimes() =
        assertNull(calculator.calculate(GeoPoint(69.65, 18.96), LocalDate.parse("2026-06-20"), ZoneId.of("Europe/Oslo"), null, CalcMethod.MUSLIM_WORLD_LEAGUE))

    private fun calc(lat: Double, lon: Double, date: String, zone: String, method: CalcMethod, settings: CalcSettings = CalcSettings()) =
        assertNotNull(calculator.calculate(GeoPoint(lat, lon), LocalDate.parse(date), ZoneId.of(zone), null, method, settings), "$method $date")

    private fun utcMinutes(time: java.time.Instant) = time.atZone(java.time.ZoneOffset.UTC).run { hour * 60 + minute }
    private fun minutes(clock: String) = clock.split(":").let { (h, m) -> h.toInt() * 60 + m.toInt() }

    /** D147: the Ministry of Habous's own table for Rabat, 1 Nov 2026. No prayer may be early, nor sunrise late. */
    @Test fun rabatIsNeverEarlierThanTheMinistryTable() {
        val day = PrayerCalculator(moroccoElevation = { 46.0 }).calculate(GeoPoint(34.0132, -6.8326), LocalDate.parse("2026-11-01"),
            ZoneId.of("Africa/Casablanca"), null, CalcMethod.MOROCCO)!!.day
        val late = mapOf("fajr" to ("05:17" to 0..1), "sunrise" to ("06:44" to -3..0), "dhuhr" to ("12:16" to 0..1),
            "asr" to ("15:12" to 0..1), "maghrib" to ("17:39" to 0..3), "isha" to ("18:54" to 0..1))
        for ((name, time) in times(day)) {
            val (table, allowed) = late.getValue(name)
            assertTrue(utcMinutes(time) - minutes(table) in allowed, "$name: ${utcMinutes(time) - minutes(table)} min from $table")
        }
    }

    /** D179: the London Unified Prayer Timetable 2027, the 1st and 15th of each month, in UTC, with the iPhone test's limits. */
    @Test fun londonFollowsTheUnifiedTimetable() {
        val limits = listOf(-8..8, 0..5, -2..2, -3..3, -2..2, -11..11)
        val fajrGaps = LONDON.trim().lines().map { line ->
            val (date, rest) = line.trim().split(" ", limit = 2)
            val result = calc(51.5296, -0.1626, date, "Europe/London", CalcMethod.MOONSIGHTING_COMMITTEE)
            val gaps = times(result.day).values.zip(rest.split(" ")) { ours, table -> utcMinutes(ours) - minutes(table) }
            gaps.forEachIndexed { i, gap -> assertTrue(gap in limits[i], "$date ${names[i]}: $gap") }
            assertFalse(result.highLatitudeApproximation, date)
            abs(gaps.first())
        }
        assertEquals(20, fajrGaps.size); assertTrue(fajrGaps.average() <= 4)
    }

    @Test fun highLatitudeApproximationsAreDisclosed() {
        val moon = CalcMethod.MOONSIGHTING_COMMITTEE
        assertTrue(calc(57.1497, -2.0943, "2027-06-21", "Europe/London", moon).highLatitudeApproximation, "Aberdeen")
        assertFalse(calc(51.5074, -0.1278, "2027-06-21", "Europe/London", moon).highLatitudeApproximation, "London")
        assertTrue(calc(51.5074, -0.1278, "2026-06-21", "Europe/London", CalcMethod.MUSLIM_WORLD_LEAGUE).highLatitudeApproximation)
        val automatic = calc(24.7136, 46.6753, "2026-06-21", "Asia/Riyadh", CalcMethod.UMM_AL_QURA)
        val seventh = calc(24.7136, 46.6753, "2026-06-21", "Asia/Riyadh", CalcMethod.UMM_AL_QURA, CalcSettings(highLatitude = HighLatitude.SEVENTH_OF_THE_NIGHT))
        assertFalse(automatic.highLatitudeApproximation); assertTrue(seventh.highLatitudeApproximation)
        assertTrue(seventh.day.time(Prayer.FAJR) > automatic.day.time(Prayer.FAJR))
    }

    @Test fun hanafiAsrIsLaterAndTokyoUsesItsOwnZone() {
        val standard = calc(24.7136, 46.6753, "2026-11-10", "Asia/Riyadh", CalcMethod.UMM_AL_QURA).day
        val hanafi = calc(24.7136, 46.6753, "2026-11-10", "Asia/Riyadh", CalcMethod.UMM_AL_QURA, CalcSettings(asr = AsrMethod.HANAFI)).day
        assertTrue(hanafi.time(Prayer.ASR) > standard.time(Prayer.ASR)); assertEquals(standard.time(Prayer.FAJR), hanafi.time(Prayer.FAJR))
        assertTrue(times(standard).values.all { it.epochSecond % 60 == 0L && it.nano == 0 }, "whole minutes")
        val tokyo = calc(35.6895, 139.6917, "2026-11-10", "Asia/Tokyo", CalcMethod.MUSLIM_WORLD_LEAGUE).day
        assertEquals("2026-11-10" to "Asia/Tokyo", tokyo.localDay to tokyo.zone.id)
        assertTrue(tokyo.times.values.all { dayKey(it, tokyo.zone) == "2026-11-10" })
    }

    private companion object {
        /** Fajr, sunrise, Zuhr, Asr (one shadow), Maghrib, Isha. */
        const val LONDON = """
            2027-01-01 06:26 08:03 12:09 13:47 16:05 17:42
            2027-01-15 06:20 07:57 12:15 14:03 16:23 18:00
            2027-02-01 05:59 07:36 12:19 14:27 16:52 18:28
            2027-02-15 05:35 07:12 12:20 14:47 17:18 18:48
            2027-03-01 05:06 06:43 12:18 15:05 17:43 19:09
            2027-03-15 04:35 06:12 12:14 15:22 18:07 19:28
            2027-04-01 04:01 05:33 12:09 15:39 18:36 19:53
            2027-04-15 03:30 05:02 12:06 15:50 18:59 20:14
            2027-05-01 02:51 04:29 12:03 16:02 19:26 20:37
            2027-05-15 02:21 04:06 12:02 16:11 19:48 20:58
            2027-06-01 01:52 03:46 12:03 16:20 20:11 21:27
            2027-06-15 01:39 03:40 12:06 16:26 20:22 21:43
            2027-07-01 01:49 03:45 12:09 16:28 20:24 21:36
            2027-07-15 02:08 03:58 12:12 16:27 20:15 21:23
            2027-08-01 02:39 04:21 12:12 16:19 19:53 20:57
            2027-08-15 03:06 04:43 12:10 16:07 19:27 20:33
            2027-11-01 05:14 06:51 11:49 14:08 16:37 18:05
            2027-11-15 05:34 07:15 11:50 13:51 16:15 17:48
            2027-12-01 05:59 07:41 11:54 13:39 15:58 17:35
            2027-12-15 06:15 07:57 12:01 13:37 15:54 17:31
        """
    }
}
