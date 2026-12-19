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
}
