package com.saudux.waqar.core

import java.io.File
import java.nio.file.Files
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class NoticesAndStateTest {
    private val zone = ZoneId.of("Asia/Riyadh")
    private fun at(day: String, h: Int, m: Int): Instant = LocalDate.parse(day).atTime(h, m).atZone(zone).toInstant()
    private fun day(day: String) = assertNotNull(PrayerDay.of(day, zone.id, "الرياض", mapOf(Prayer.FAJR to at(day, 5, 0), Prayer.DHUHR to at(day, 12, 0),
        Prayer.ASR to at(day, 15, 15), Prayer.MAGHRIB to at(day, 18, 0), Prayer.ISHA to at(day, 19, 30)), at(day, 6, 20)))
    // 2026-10-30 is a Friday.
    private val days = listOf(day("2026-10-29"), day("2026-10-30"))
    private val start = at("2026-10-29", 0, 0)
    private fun plan(prefs: ReminderPreferences, now: Instant = start) = NoticePlanner.plan(days, prefs, true, now)

    @Test fun nothingWithoutPermissionOrOptIn() {
        assertTrue(NoticePlanner.plan(days, ReminderPreferences(setOf(NoticeKind.ADHAN)), false, start).isEmpty())
        assertTrue(plan(ReminderPreferences()).isEmpty())
    }

    @Test fun adhanWordingFridayAndCity() {
        val notices = plan(ReminderPreferences(setOf(NoticeKind.ADHAN), includeCityName = false))
        assertEquals(10, notices.size); assertEquals("waqar.phase07.2026-10-29.adhan.fajr", notices.first().id)
        assertEquals("دخل وقت صلاة الفجر. تقبّل الله طاعتك.", notices.first().body)
        assertEquals("حان وقت صلاة الجمعة", notices.first { it.id == "waqar.phase07.2026-10-30.adhan.dhuhr" }.title)
        assertEquals("دخل وقت الصلاة في الرياض. تقبّل الله طاعتك.", plan(ReminderPreferences(setOf(NoticeKind.ADHAN))).first().body)
    }

    @Test fun eachPrayerHasItsOwnTimeBefore() {
        val notices = plan(ReminderPreferences(setOf(NoticeKind.BEFORE_PRAYER), preAdhanMinutesByPrayer = mapOf(Prayer.FAJR to 25)))
        assertEquals(at("2026-10-29", 4, 35), notices[0].date); assertEquals("تبقّى 25 دقيقة على الأذان.", notices[0].body)
        assertEquals(at("2026-10-29", 11, 50), notices[1].date); assertEquals("تبقّى 10 دقائق على الأذان.", notices[1].body)
    }

    @Test fun iqamaOnlyForEnteredRulesAndNeverInvented() {
        val rules = mapOf(Prayer.DHUHR to IqamaRule.FixedTime(12, 25), Prayer.ASR to IqamaRule.FixedTime(11, 0), Prayer.ISHA to IqamaRule.MinutesAfterAdhan(20))
        val notices = plan(ReminderPreferences(setOf(NoticeKind.IQAMA), iqamaRules = rules))
        assertEquals(listOf(at("2026-10-29", 12, 25), at("2026-10-29", 19, 50), at("2026-10-30", 12, 25), at("2026-10-30", 19, 50)), notices.map { it.date })
        assertNull(IqamaRule.MinutesAfterAdhan(181).time(at("2026-10-29", 12, 0), zone))
    }

    @Test fun lastThirdFridayIftarAndDaily() {
        val third = plan(ReminderPreferences(setOf(NoticeKind.LAST_THIRD)))
        assertEquals(listOf(at("2026-10-30", 1, 20)), third.map { it.date }) // 18:00 + 2/3 of 11 h
        assertEquals(listOf(at("2026-10-30", 11, 0)), plan(ReminderPreferences(setOf(NoticeKind.FRIDAY), friday = LocalTime.of(11, 0))).map { it.date })
        assertEquals(listOf(at("2026-10-30", 18, 0)), plan(ReminderPreferences(setOf(NoticeKind.IFTAR), iftarEligibleLocalDays = setOf("2026-10-30"))).map { it.date })
        assertEquals("تابع القراءة من سورة الكهف، صفحة 293.", plan(ReminderPreferences(setOf(NoticeKind.DAILY_QURAN), dailyQuran = LocalTime.of(8, 0),
            quranResume = QuranResume("الكهف", 293))).first().body)
    }

    @Test fun timelineAndDayRules() {
        assertEquals(Prayer.FAJR, PrayerTimeline.next(days, at("2026-10-29", 23, 0))!!.prayer)
        assertEquals(Prayer.ISHA, PrayerTimeline.current(days, at("2026-10-29", 23, 0))!!.prayer)
        assertNull(PrayerTimeline.current(days, at("2026-10-29", 4, 0)))
        val reversed = Prayer.entries.reversed().mapIndexed { i, p -> p to at("2026-10-29", 5 + i, 0) }.toMap()
        assertNull(PrayerDay.of("2026-10-29", zone.id, null, reversed)); assertNull(PrayerDay.of("2026-02-30", zone.id, null, days[0].times))
    }

    private fun temp(): File = Files.createTempDirectory("waqar-state").toFile().also { it.deleteOnExit() }

    @Test fun stateSurvivesRelaunchAndCapsCounts() {
        val dir = temp(); val store = LocalStateStore(dir); val position = ReadingPosition(18, 1, 293, 1)
        store.saveReadingPosition(position); store.addBookmark(" ", position, 2); store.addBookmark("again", position, 3)
        repeat(5) { store.incrementAdhkar("MORNING_H77", AdhkarPeriod.MORNING, 3, "2026-10-29") }
        store.confirmKhatmaPage(293); store.confirmKhatmaPage(605); store.setPerformed(true, Prayer.FAJR, "2026-10-29")
        val again = LocalStateStore(dir).state
        assertEquals(store.state, again); assertEquals(position, again.readingPosition)
        assertEquals(listOf("علامة مرجعية"), again.bookmarks.map { it.label })
        assertEquals(3, again.adhkarCount("MORNING_H77", AdhkarPeriod.MORNING, "2026-10-29"))
        assertEquals(0, again.adhkarCount("MORNING_H77", AdhkarPeriod.MORNING, "2026-10-30"), "a new day starts at zero")
        assertEquals(setOf(293), again.confirmedPages); assertEquals(1, again.performedCount("2026-10-29"))
        assertTrue(store.undoKhatmaPage(293).confirmedPages.isEmpty())
        assertFailsWith<IllegalArgumentException> { store.saveReadingPosition(ReadingPosition(115, 1, 1, 0)) }
    }

    @Test fun corruptFileIsKeptAsideAndNewerSchemaIsRefused() {
        val dir = temp(); File(dir, "waqar-local-state.json").writeText("{ broken")
        val store = LocalStateStore(dir)
        assertEquals(LocalState(), store.state); assertEquals("{ broken", store.quarantinedFile!!.readText())
        val newer = temp(); File(newer, "waqar-local-state.json").writeText("{\"schemaVersion\": 99}")
        assertFailsWith<UnsupportedStateVersion> { LocalStateStore(newer) }
    }
}
