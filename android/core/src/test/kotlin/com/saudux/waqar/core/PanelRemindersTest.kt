package com.saudux.waqar.core

import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.serialization.json.Json

/** D243 `reminders` and `custom_reminders`: anything not of the agreed shape keeps the app as it is. */
class PanelRemindersTest {
    private fun json(text: String) = Json.parseToJsonElement(text)
    private val zone = ZoneId.of("Asia/Riyadh")
    private fun at(day: String, h: Int, m: Int): Instant = LocalDate.parse(day).atTime(h, m).atZone(zone).toInstant()
    private fun day(day: String) = assertNotNull(PrayerDay.of(day, zone.id, "الرياض", mapOf(Prayer.FAJR to at(day, 5, 0), Prayer.DHUHR to at(day, 12, 0),
        Prayer.ASR to at(day, 15, 15), Prayer.MAGHRIB to at(day, 18, 0), Prayer.ISHA to at(day, 19, 30)), at(day, 6, 20)))

    @Test fun missingOrWrongShapeIsNothing() {
        for (bad in listOf("null", "[]", "1", "\"x\"", "{\"adhan\": 3}", "{\"nothing\": {\"title\": \"x\"}}")) {
            assertEquals(emptyMap(), PanelReminderTexts.parse(json(bad)), bad)
        }
        assertEquals(emptyMap(), PanelReminderTexts.parse(null))
    }

    @Test fun wordsNeedTheSameNumberOfPlaces() {
        val parsed = PanelReminderTexts.parse(json("""{
            "adhan": {"title": "صلاة {} الحين", "body": "بلا مكان"},
            "morning_adhkar": {"title": "صباحك {}", "body": "أذكار الصباح يا غالي"},
            "daily_quran": {"body": "كمّل {} صفحة {}"},
            "iftar": {"body": "أفطر في {}"}}"""))
        assertEquals("صلاة {} الحين", parsed[NoticeKind.ADHAN]?.title)
        assertNull(parsed[NoticeKind.ADHAN]?.body)
        assertNull(parsed[NoticeKind.MORNING_ADHKAR]?.title)
        assertEquals("أذكار الصباح يا غالي", parsed[NoticeKind.MORNING_ADHKAR]?.body)
        assertEquals("كمّل {} صفحة {}", parsed[NoticeKind.DAILY_QURAN]?.body)
        assertEquals("أفطر في {}", parsed[NoticeKind.IFTAR]?.body)
    }

    @Test fun minutesAndTimesOnlyWhereTheyMeanSomething() {
        val parsed = PanelReminderTexts.parse(json("""{
            "before_prayer": {"minutes": 20}, "morning_adhkar": {"minutes": 0}, "last_third": {"minutes": 121},
            "adhan": {"minutes": 5}, "daily_quran": {"time": "21:30"}, "friday": {"time": "25:00"}, "iqama": {"minutes": 12.5}}"""))
        assertEquals(20, parsed[NoticeKind.BEFORE_PRAYER]?.minutes)
        assertEquals(0, parsed[NoticeKind.MORNING_ADHKAR]?.minutes)
        assertNull(parsed[NoticeKind.LAST_THIRD])
        assertNull(parsed[NoticeKind.ADHAN])
        assertEquals(LocalTime.of(21, 30), parsed[NoticeKind.DAILY_QURAN]?.time)
        assertNull(parsed[NoticeKind.FRIDAY])
        assertNull(parsed[NoticeKind.IQAMA])
    }

    @Test fun thePlannerUsesThePanelsWords() {
        val panel = PanelReminderTexts.parse(json("""{
            "adhan": {"title": "أذان {}", "body": "قم إلى صلاة {}"}, "before_prayer": {"body": "باقي {}"},
            "daily_quran": {"body": "كمّل {} صفحة {}"}}"""))
        val days = listOf(day("2026-10-29"))
        val prefs = ReminderPreferences(setOf(NoticeKind.ADHAN, NoticeKind.BEFORE_PRAYER, NoticeKind.DAILY_QURAN), includeCityName = false,
            dailyQuran = LocalTime.of(8, 0), panel = panel)
        val notices = NoticePlanner.plan(days, prefs, true, at("2026-10-29", 0, 0))
        val fajr = notices.first { it.kind == NoticeKind.ADHAN }
        assertEquals("أذان الفجر", fajr.title); assertEquals("قم إلى صلاة الفجر", fajr.body)
        assertEquals("باقي 10 دقائق", notices.first { it.kind == NoticeKind.BEFORE_PRAYER }.body)
        // Two places, but no page to read from: the app's own words.
        assertEquals("حان وقت وردك اليومي من القرآن.", notices.first { it.kind == NoticeKind.DAILY_QURAN }.body)
        val reading = NoticePlanner.plan(days, prefs.copy(quranResume = QuranResume("الكهف", 293)), true, at("2026-10-29", 0, 0))
        assertEquals("كمّل الكهف صفحة 293", reading.first { it.kind == NoticeKind.DAILY_QURAN }.body)
        assertEquals("باقي دقيقتان", NoticePlanner.minutesLeft(2, panel[NoticeKind.BEFORE_PRAYER]))
        assertEquals("تبقّى دقيقتان على الأذان.", NoticePlanner.minutesLeft(2))
        // Without the key nothing changes.
        assertEquals("حان وقت صلاة الفجر", NoticePlanner.plan(days, prefs.copy(panel = emptyMap()), true, at("2026-10-29", 0, 0)).first { it.kind == NoticeKind.ADHAN }.title)
    }

    @Test fun customRemindersSkipBadItems() {
        val list = PanelCustomReminders.parse(json("""[
            {"id": "c-water", "title": "اشرب ماء", "body": "كوب ماء", "time": "10:00"},
            {"id": "c-week", "title": "صيام", "body": "الاثنين والخميس", "time": "20:00", "days": [0, 3], "active": true},
            {"id": "c-off", "title": "موقوف", "body": "x", "time": "09:00", "active": false},
            {"id": "bad", "title": "x", "body": "x", "time": "10:00"},
            {"id": "c-time", "title": "x", "body": "x", "time": "9:00"},
            {"id": "c-days", "title": "x", "body": "x", "time": "09:00", "days": [7]},
            {"id": "c-water", "title": "again", "body": "x", "time": "11:00"},
            {"id": "c-empty", "title": "", "body": "x", "time": "11:00"}, 5]"""))
        assertEquals(listOf("c-water", "c-week", "c-off"), list.map { it.id })
        assertEquals(setOf(0, 3), list[1].days)
        assertEquals(false, list[2].active)
        assertEquals(emptyList(), PanelCustomReminders.parse(json("{}")))
        val many = (1..12).joinToString(",", "[", "]") { """{"id":"c-$it","title":"t","body":"b","time":"08:00"}""" }
        assertEquals(PanelCustomReminders.MAX, PanelCustomReminders.parse(json(many)).size)
    }

    @Test fun customRemindersArePlannedOnTheirDays() {
        val list = PanelCustomReminders.parse(json("""[
            {"id": "c-water", "title": "اشرب ماء", "body": "كوب ماء", "time": "10:00"},
            {"id": "c-week", "title": "صيام", "body": "x", "time": "20:00", "days": [1, 4]},
            {"id": "c-off", "title": "موقوف", "body": "x", "time": "09:00", "active": false}]"""))
        // 2026-10-29 is a Thursday.
        val now = at("2026-10-29", 12, 0)
        val plan = PanelCustomReminders.plan(list, emptySet(), zone, now)
        val water = plan.filter { it.reminderId == "c-water" }
        assertEquals(7, water.size, "today's 10:00 has passed")
        assertEquals(at("2026-10-30", 10, 0), water.first().date)
        assertEquals("waqar.phase07.2026-10-30.custom.c-water", water.first().id)
        assertEquals("c-water", PanelCustomReminders.reminderId(water.first().id))
        assertEquals(listOf("2026-10-29", "2026-11-02", "2026-11-05"),
            plan.filter { it.reminderId == "c-week" }.map { it.date.atZone(zone).toLocalDate().toString() })
        assertTrue(plan.none { it.reminderId == "c-off" })
        assertTrue(PanelCustomReminders.plan(list, setOf("c-water", "c-week"), zone, now).isEmpty())
        assertNull(PanelCustomReminders.reminderId("waqar.phase07.2026-10-30.adhan.fajr"))
    }
}
