package com.saudux.waqar.core

import java.sql.DriverManager
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** The iPhone Quran store, lock adhkar, sky clock and widget tests. Prayer times are made up for the tests. */
class QuranAndWidgetsTest {
    private val quran = Bundled.quran
    private val riyadh = ZoneId.of("Asia/Riyadh")
    private fun at(text: String) = Instant.parse(text)

    private fun day(date: String, vararg utc: String, sunrise: String?) = WidgetDay(date,
        Prayer.entries.zip(utc) { p, t -> p to at("${date}T$t:00Z").toEpochMilli() }.toMap(), sunrise?.let { at("${date}T$it:00Z").toEpochMilli() })
    private val first = day("2026-10-26", "01:45", "08:40", "11:55", "14:25", "15:55", sunrise = "03:00")
    private val snapshot = WidgetSnapshot(0, "الرياض", "Asia/Riyadh", listOf(first,
        day("2026-10-27", "01:46", "08:40", "11:54", "14:24", "15:54", sunrise = "03:01")))

    @Test fun theOfficialMushaf() {
        assertEquals(114, quran.surahs.size); assertEquals(6236, quran.surahs.sumOf { it.ayahCount })
        assertEquals((1..30).toList(), quran.juzStarts.map { it.juz }); assertEquals(1, quran.juzStarts.first().page)
        assertEquals(6236, (1..604).sumOf { quran.page(it).size }); assertEquals(emptyList(), quran.page(605))
        assertEquals(286, quran.surahVerses(2).size); assertNull(quran.verse(VerseKey(2, 287)))
        assertEquals(1, quran.juzForPage(1)); assertEquals(30, quran.juzForPage(604))
        assertTrue(quran.verse(VerseKey(1, 1))!!.uthmani.startsWith(quran.basmala)); assertTrue('\u06DD' !in quran.basmala)
        assertEquals(setOf(1, 9), (1..114).filterNot(quran::showsBasmalaBefore).toSet())
    }

    @Test fun displayTextOnlyAddsTheInvisibleJoiner() {
        for (page in 1..604) for (verse in quran.page(page)) {
            val shown = QuranStore.displayText(verse.uthmani)
            assertEquals(verse.uthmani, shown.replace("\u2060", ""), "${verse.key}")
            assertEquals(1, shown.count { it == '\u2060' }, "${verse.key}")
        }
    }

    @Test fun search() {
        assertEquals("رب العالمين", QuranStore.normalized("رب\u200E العالمين")); assertEquals("الحمد", QuranStore.normalized("الْحَمْدُ"))
        assertEquals("الي", QuranStore.normalized("إِلَى"))
        assertTrue(VerseKey(1, 2) in quran.search("الْحَمْدُ لله رب العالمين").map { it.key })
        for (none in listOf("", "  ", "%", "_", "\\", "' OR 1=1 --")) assertEquals(emptyList(), quran.search(none), "[$none]")
        assertEquals(50, quran.search("الله").size)
    }

    @Test fun unapprovedOrIncompleteDatabasesAreRefused() {
        fun fixture(state: String) = JdbcQuran(DriverManager.getConnection("jdbc:sqlite::memory:")).also { db ->
            db.connection.createStatement().use { s ->
                s.execute("CREATE TABLE provenance(key TEXT PRIMARY KEY,value TEXT)"); s.execute("INSERT INTO provenance VALUES('state','$state')")
                s.execute("CREATE TABLE verse(sura INTEGER,aya INTEGER,sura_name_ar TEXT,page INTEGER,juz INTEGER,uthmani TEXT,normalized_search TEXT)")
            }
        }
        assertFailsWith<QuranNotApproved> { QuranStore(fixture("TEST_FIXTURE_NEVER_PUBLISH")) }
        assertFailsWith<QuranNotApproved> { QuranStore(fixture("VERIFIED_IMPORT_RIGHTS_REVIEWED")) }
    }

    @Test fun adhkarPassagesExistInTheMushaf() {
        for (passage in Bundled.adhkar.entries.flatMap { it.segments.orEmpty() }.mapNotNull { it.quran }) {
            for (ayah in passage.fromAyah..passage.toAyah) assertNotNull(quran.verse(VerseKey(passage.surah, ayah)), "$passage")
        }
    }

    @Test fun timedAdhkarFollowTheApprovedDay() {
        val expected = mapOf("01:30" to TimedAdhkar.SLEEP, "01:45" to TimedAdhkar.AFTER_PRAYER, "02:14" to TimedAdhkar.AFTER_PRAYER,
            "02:15" to TimedAdhkar.MORNING, "08:39" to TimedAdhkar.MORNING, "08:45" to TimedAdhkar.AFTER_PRAYER, "09:30" to null,
            "12:10" to TimedAdhkar.AFTER_PRAYER, "12:30" to TimedAdhkar.EVENING, "14:40" to TimedAdhkar.AFTER_PRAYER, "15:00" to TimedAdhkar.EVENING,
            "16:00" to TimedAdhkar.AFTER_PRAYER, "19:59" to TimedAdhkar.EVENING, "20:00" to TimedAdhkar.SLEEP, "21:30" to TimedAdhkar.SLEEP)
        expected.forEach { (time, section) -> assertEquals(section, TimedAdhkar.at(at("2026-10-26T$time:00Z"), snapshot), time) }
        val bare = WidgetSnapshot(0, zoneId = "Asia/Riyadh")
        mapOf("2026-10-25T23:00:00Z" to TimedAdhkar.SLEEP, "2026-10-26T06:00:00Z" to TimedAdhkar.MORNING, "2026-10-26T10:00:00Z" to null,
            "2026-10-26T13:00:00Z" to TimedAdhkar.EVENING, "2026-10-26T20:30:00Z" to TimedAdhkar.SLEEP)
            .forEach { (time, section) -> assertEquals(section, TimedAdhkar.at(at(time), bare), time) }
        assertEquals("أذكار بعد الصلاة", TimedAdhkar.AFTER_PRAYER.title)
    }

    @Test fun nextAndEnteredPrayer() {
        assertEquals(Prayer.ASR, snapshot.next(at("2026-10-26T09:00:00Z"))?.prayer)
        assertEquals(Prayer.MAGHRIB, snapshot.next(at("2026-10-26T11:55:00Z"))?.prayer)
        assertEquals(at("2026-10-27T01:46:00Z"), snapshot.next(at("2026-10-26T20:00:00Z"))?.time)
        assertNull(snapshot.next(at("2026-10-28T00:00:00Z"))); assertNull(snapshot.previous(at("2026-10-25T23:00:00Z")))
        assertEquals("2026-10-27", snapshot.today(at("2026-10-26T21:30:00Z"))?.localDay); assertNull(snapshot.today(at("2026-10-28T09:00:00Z")))
        for ((time, prayer) in mapOf("08:39:59" to null, "08:40:00" to Prayer.DHUHR, "09:09:59" to Prayer.DHUHR, "09:10:00" to null)) {
            assertEquals(prayer, snapshot.entered(at("2026-10-26T${time}Z"))?.prayer, time)
        }
        assertEquals(snapshot, WidgetSnapshot.parse(snapshot.toJson())); assertNull(WidgetSnapshot.parse("{broken"))
    }

    @Test fun widgetsAreRedrawnWhenSomethingChanges() {
        fun next(time: String, from: WidgetSnapshot = snapshot) = from.nextChange(at("2026-10-26T$time:00Z"))
        assertEquals(at("2026-10-26T08:40:00Z"), next("08:30")); assertEquals(at("2026-10-26T09:10:00Z"), next("09:02"))
        assertEquals(at("2026-10-26T10:20:00Z"), next("10:00")); assertEquals(at("2026-10-26T21:00:00Z"), next("20:50"))
        assertEquals(at("2026-10-26T12:00:00Z"), next("10:00", WidgetSnapshot(0, zoneId = "Asia/Riyadh")))
    }

    @Test fun theSkyFollowsTheClock() {
        fun sky(time: String) = SkyClock.of(at("2026-10-26T$time:00Z"), first, riyadh)!!
        assertTrue(sky("08:41").sun!!.height > 0.98)
        val heights = listOf("08:41", "09:40", "10:40", "11:40", "13:03", "13:55").map { sky(it).sun!!.height }
        assertEquals(heights.sortedDescending().distinct(), heights); assertTrue(heights[4] in 0.25..0.5)
        val across = listOf("04:00", "08:40", "14:15").map { sky(it).sun!!.x }
        assertEquals(across.sorted().distinct(), across)
        assertTrue(sky("08:41").sun!!.color.b > sky("13:55").sun!!.color.b)
        assertTrue(!sky("08:41").creamRing && sky("13:55").creamRing)
        assertNull(sky("20:00").sun); assertTrue(sky("20:00").stars > 0.9); assertEquals(0.0, sky("09:00").stars, 0.001)
        assertNull(SkyClock.of(at("2026-10-26T08:41:00Z"), first.copy(sunrise = null), riyadh)); assertNull(SkyClock.of(at("2026-10-26T08:41:00Z"), null, riyadh))
        assertEquals(0xFF2A6896.toInt(), Rgb.hex(0x2A6896).argb)
    }

    @Test fun dailyTextsComeFromTheMushaf() {
        assertEquals(719_163, DailyContent.dayIndex(at("1970-01-01T09:00:00Z"), riyadh), "iOS: ordinality(of: .day, in: .era)")
        val texts = DailyContent.widgetTexts(at("2026-10-26T21:30:00Z"), riyadh, quran)
        assertEquals(7, texts.size); assertEquals("2026-10-27", texts.first().localDay)
        assertEquals(7, texts.map { it.verse }.distinct().size)
        assertEquals(DailyContent.verseOfDay(at("2026-10-27T10:00:00Z"), riyadh, quran)!!.uthmani, texts.first().verse.replace("\u2060", ""))
        println("duas: " + DailyContent.duas(quran).joinToString { it.reference })
        val openers = DailyContent.adhkarOpeners(Bundled.adhkar, verifiedQuran = true)
        assertEquals(TimedAdhkar.entries.toSet(), openers.keys)
        openers.forEach { (section, text) -> println("$section: $text"); assertTrue(text.isNotBlank() && "((" !in text) }
    }

    /** D263: the «دعاء اليوم» sheet's seven days, by the widget's own rotation. */
    @Test fun theDuaWeekEndsOnTheTappedDay() {
        val today = LocalDate.of(2026, 10, 27)
        val week = DailyContent.duaWeek(today, quran)
        assertEquals((6L downTo 0L).map { today.minusDays(it) }, week.map { it.date })
        val shown = DailyContent.widgetTexts(at("2026-10-26T21:30:00Z"), riyadh, quran).first()
        assertEquals(today.toString(), shown.localDay)
        assertEquals(shown.dua, week.last().dua!!.text); assertEquals(shown.duaReference, week.last().dua!!.reference)
        // Each past day has what the widget showed on it: one step back in the list a day.
        assertEquals(DailyContent.widgetTexts(at("2026-10-20T21:30:00Z"), riyadh, quran).map { it.dua }, week.map { it.dua!!.text })
        val duas = DailyContent.duas(quran)
        week.zipWithNext { a, b -> assertEquals((duas.indexOf(a.dua) + 1).mod(duas.size), duas.indexOf(b.dua)) }
        week.forEach { day ->
            val key = assertNotNull(day.dua!!.key)
            assertEquals(QuranStore.displayText(quran.verse(key)!!.uthmani), day.dua!!.text)
        }
        assertEquals("سورة ${quran.surah(3)!!.shownName} · 53", DailyContent.sheetReference(VerseKey(3, 53), quran))
        assertEquals(listOf(10, 11, 12, 13, 14, 15, 16), week.map { it.hijriDay }, "Umm al-Qura, 10–16 Jumada al-Ula 1448")
        assertEquals(today, DailyContent.duaWeek(today, quran, days = 1).single().date)
    }
}
