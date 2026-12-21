package com.saudux.waqar.core

import java.io.ByteArrayInputStream
import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** The iPhone share, Umrah, Ramadan, calendar and audio tests, on the same bundled files. */
class ContentTest {
    private val quran = Bundled.quran
    private val adhkar = Bundled.adhkar
    private val riyadh = ZoneId.of("Asia/Riyadh")
    private val harakat = Regex("[\u064B-\u0652\u0670]")
    private fun items(kind: ShareKind) = ShareContent.items(kind, quran, adhkar)
    private fun entry(id: String) = adhkar.entries.single { it.id == id }

    // Share cards

    @Test fun everyChosenShareTextIsAvailable() {
        assertEquals(listOf(7, 16, 9, 22), ShareKind.entries.map { items(it).size })
        assertEquals("33:56", items(ShareKind.FRIDAY).first().id)
        for (item in ShareKind.entries.flatMap(::items)) {
            if (item.isQuran) {
                assertTrue('\u06DD' in item.text && item.reference != null, item.id)
            } else {
                assertFalse(harakat.containsMatchIn(item.text), item.id); assertNull(item.reference)
                assertTrue(listOf("(", "مرات", "مرة").none { it in item.text }, "${item.id}: ${item.text}")
            }
        }
        assertEquals("الحمد لله الذي أحيانا بعد ما أماتنا، وإليه النشور", items(ShareKind.DHIKR).first { it.id == "WAKE_H1" }.text)
    }

    @Test fun adhkarPageCards() {
        val evening = ShareContent.item(entry("EVENING_H77"), AdhkarSection.EVENING, quran)!!
        assertTrue(evening.text.startsWith("أمسينا وأمسى الملك لله")); assertFalse(evening.isQuran)
        val kursi = ShareContent.item(entry("MORNING_H75"), AdhkarSection.MORNING, quran)!!
        assertTrue(kursi.isQuran); assertTrue(kursi.text.endsWith(QuranStore.displayText(quran.verse(VerseKey(2, 255))!!.uthmani)), kursi.text)
        assertNull(ShareContent.item(entry("TRAVEL_H207"), AdhkarSection.VARIOUS, quran), "starts inside a verse")
        assertEquals(5 * 1.15 * 1.4 / 100, ShareContent.textSize(ShareItem("s", "ب".repeat(10)), 5.0), 1e-9)
        assertEquals(5 * 1.15 * 0.6 / 100, ShareContent.textSize(ShareItem("l", "ب".repeat(400)), 5.0), 1e-9)
    }

    @Test fun fridayNoteIsTheApprovedCopy() {
        val copy = File(System.getProperty("waqar.ios")).resolveSibling("config/WAQAR_NOTIFICATION_COPY_AR.json")
        assertTrue(ShareContent.FRIDAY_NOTE in copy.readText())
    }

    @Test fun recentSharesKeepTheNewestWithoutRepeats() {
        fun share(n: Int) = RecentShare("dua", "id$n", "20-wall-shadow", "amiri")
        var list = (0..9).fold(emptyList<RecentShare>()) { acc, n -> RecentShares.adding(share(n), acc) }
        assertEquals(RecentShares.LIMIT, list.size)
        list = RecentShares.adding(share(5), list)
        assertEquals(share(5), list.first()); assertEquals(1, list.count { it == share(5) })
        assertEquals(list, RecentShares.parse(RecentShares.toJson(list)))
        for (bad in listOf(null, "", "not json")) assertEquals(emptyList(), RecentShares.parse(bad))
    }

    // Umrah

    @Test fun aFullUmrahAndBack() {
        val taps = generateSequence(UmrahProgress()) { if (it.finished) null else it.advance() }.toList()
        assertEquals(20, taps.size, "nineteen taps"); assertTrue(UmrahStep.entries.all(taps.last()::isDone))
        assertEquals((1..7).toList(), taps.filter { it.step == UmrahStep.TAWAF }.mapNotNull { it.currentRound })
        assertEquals(listOf(true, false, true, false, true, false, true), taps.filter { it.step == UmrahStep.SAI && it.currentRound != null }.map { it.saiHeadsToMarwa })
        assertEquals(2, taps.count { it.roundsComplete }); assertEquals(UmrahProgress(), taps.last().advance())
        assertEquals(taps.reversed(), generateSequence(taps.last()) { if (it.canUndo) it.undo() else null }.toList())
        val jumped = UmrahProgress(UmrahStep.TAWAF, 4).jump(UmrahStep.SAI)
        assertTrue(jumped.isDone(UmrahStep.TAWAF)); assertEquals(5, jumped.jump(UmrahStep.TAWAF).currentRound)
    }

    @Test fun umrahStorage() {
        // D228: six parts now (mode and the walk back to Safa); the old four-part form still reads.
        assertEquals("3,7,3,0,${CountMode.AUTO.id},0", UmrahProgress(UmrahStep.SAI, 7, 3).stored())
        assertEquals(UmrahProgress(UmrahStep.SAI, 7, 3), UmrahProgress.parse(UmrahProgress(UmrahStep.SAI, 7, 3).stored()))
        assertEquals(UmrahProgress(UmrahStep.SAI, 7, 3), UmrahProgress.parse("3,7,3,0")); assertEquals(true, UmrahProgress.parse("4,7,7,1")?.finished)
        for (bad in listOf(null, "", "3,7,3", "9,0,0,0", "1,8,0,0", "1,0,-1,0", "1,0,0,2", "a,b,c,d")) assertNull(UmrahProgress.parse(bad), "$bad")
    }

    // Hijri calendar and Ramadan

    @Test fun hijriCalendar() {
        val day = HijriDay(LocalDate.of(2026, 2, 18))
        assertEquals("الأربعاء 1 رمضان 1447 هـ", day.fullText); assertEquals("18 فبراير 2026 م", day.gregorianText)
        assertEquals("بداية شهر رمضان", day.occasion)
        // 22:00 UTC is already the next day in Riyadh.
        assertEquals(day, HijriCalendar.today(Instant.parse("2026-02-17T22:00:00Z"), riyadh))
        for (offset in -24..24) {
            val month = HijriCalendar.month(LocalDate.of(2026, 2, 18), offset)
            assertEquals((1..month.days.size).toList(), month.days.map { it.day }); assertTrue(month.days.size in 29..30)
            assertEquals(1, month.days.map { it.month }.distinct().size)
        }
        assertEquals("رمضان 1447 هـ", HijriCalendar.month(LocalDate.of(2026, 3, 1)).title)
        assertEquals("فبراير – مارس 2026 م", HijriCalendar.month(LocalDate.of(2026, 3, 1)).gregorianTitle)
        val week = HijriCalendar.week(LocalDate.of(2026, 2, 18))
        assertEquals(listOf("الأحد", "السبت"), listOf(week.first().weekday, week.last().weekday))
        val next = HijriCalendar.upcoming(LocalDate.of(2026, 2, 18))
        assertEquals(listOf("بداية شهر رمضان", "عيد الفطر", "يوم عرفة", "عيد الأضحى", "رأس السنة الهجرية"), next.map { it.first.occasion })
        assertEquals(0, next.first().second); assertEquals(12, HijriCalendar.daysToWhiteDays(LocalDate.of(2026, 2, 18)))
        assertEquals(listOf("اليوم", "غدًا", "بعد يومين", "بعد 5 أيام", "بعد 97 يومًا"), listOf(0, 1, 2, 5, 97).map(HijriCalendar::distance))
    }

    @Test fun ramadanPhasesAndPlan() {
        val times = listOf("2026-02-18", "2026-02-19").map { date ->
            fun at(t: String) = Instant.parse("${date}T$t:00Z")
            PrayerDay.of(date, "Asia/Riyadh", null, Prayer.entries.zip(listOf("02:10", "09:07", "12:25", "14:51", "16:51").map(::at)).toMap())!!
        }
        fun phase(at: String) = Ramadan.phase(Instant.parse(at), times)
        assertEquals(Ramadan.Kind.SUHOOR, phase("2026-02-18T01:00:00Z")?.kind)
        val fasting = phase("2026-02-18T08:30:30Z")!!
        assertEquals(Ramadan.Kind.FASTING, fasting.kind); assertEquals(0.5, fasting.fastFraction!!, 0.01)
        assertEquals(times[1].time(Prayer.FAJR), phase("2026-02-18T15:00:00Z")?.target); assertNull(phase("2026-02-19T15:00:00Z"))
        assertEquals(1, Ramadan.day(Instant.parse("2026-02-18T09:00:00Z"), riyadh)?.day); assertNull(Ramadan.day(Instant.parse("2026-02-17T09:00:00Z"), riyadh))
        assertEquals(1, Ramadan.untilRamadan(Instant.parse("2026-02-17T09:00:00Z"), riyadh).second)
        for (plan in 1..3) {
            val month = (1..30).map { Ramadan.wird(it, plan) }
            assertEquals(604 * plan, month.sumOf { it.count }); assertEquals(1, month.first().from); assertEquals(604, month.last().to)
            month.zipWithNext().forEach { (a, b) -> assertEquals(a.to % 604 + 1, b.from) }
        }
        assertNotNull(Ramadan.iftarDua(adhkar))
        val log = RamadanLog().toggleTarawih(1447, 3).toggleWird(1447, 1).toggleWird(1447, 2).toggleWird(1447, 1).withPlan(9)
        assertTrue(log.prayedTarawih(1447, 3) && log.finishedWird(1447, 2) && !log.finishedWird(1447, 1) && !log.prayedTarawih(1448, 3))
        assertEquals(1, log.wirdDays(1447)); assertEquals(3, log.plan); assertEquals(log, RamadanLog.parse(log.toJson())); assertEquals(RamadanLog(), RamadanLog.parse("{x"))
    }

    // Recitations

    private val audio = AudioCatalog.parse(Bundled.audio("mp3quran_verified_tracks.json"))
    private val timings = AyahTimings.parse(Bundled.audio("mp3quran_ayah_timings.json"))

    @Test fun everyReciterHasEveryVerifiedSurah() {
        for (reciter in Reciter.entries) {
            assertEquals((1..114).toList(), audio.surahs(reciter), reciter.key)
            assertEquals(1, (1..114).map { audio.track(reciter, it)!!.moshaf }.distinct().size)
        }
        val first = audio.track(Reciter.YASSER, 1)!!
        assertEquals(first, audio.track("yasser_aldossary__92__1")); assertEquals(2, audio.neighbour(first, 1)?.surah); assertNull(audio.neighbour(first, -1))
        assertNull(audio.track("hazza__1__1")); assertNull(audio.neighbour(audio.track(Reciter.YASSER, 114)!!, 1))
        for (url in listOf("http://cdn.mp3quran.net/a.mp3", "https://mp3quran.net.evil.com/a.mp3", "https://u:p@mp3quran.net/a.mp3", "https://mp3quran.net/a.mp3?x=1", "file:///a.mp3")) {
            assertFalse(AudioCatalog.isPlayable(first.copy(url = url)), url)
        }
        assertFalse(AudioCatalog.isPlayable(first.copy(reciter = "someone")))
    }

    @Test fun timingsFollowTheSameRecording() {
        val timed = Reciter.entries.filter { timings.of(audio.track(it, 1)!!, 7) != null }
        assertEquals(listOf(Reciter.YASSER, Reciter.MINSHAWI, Reciter.BUAYJAN, Reciter.ALI_JABER), timed)
        val untimed = mutableListOf<String>()
        for (reciter in timed) for (surah in quran.surahs) {
            val times = timings.of(audio.track(reciter, surah.number)!!, surah.ayahCount)
            if (times == null) { untimed += "${reciter.key} ${surah.number}"; continue }
            assertTrue(times.starts.zipWithNext().all { (a, b) -> a < b } && times.end > times.starts.last(), "${reciter.key} ${surah.number}")
        }
        assertEquals(listOf("muhammad_alminshawi 9"), untimed, "the source gives 128 of its 129 ayat")
        val three = AyahTimings.Surah(listOf(5_000, 9_000, 12_000), 15_000)
        assertEquals(listOf(null, 1, 1, 2, 3), listOf(4_999L, 5_000, 8_999, 9_000, 60_000).map(three::ayahAt))
        assertNull(timings.of(audio.track(Reciter.YASSER, 1)!!.copy(moshaf = 1), 7))
    }

    @Test fun onlyACompleteRecordingIsKept() {
        val root = Files.createTempDirectory("waqar-audio").toFile()
        try {
            val library = OfflineAudio(root)
            val bytes = "ID3".toByteArray() + ByteArray(5_000)
            val track = audio.track(Reciter.YASSER, 1)!!.copy(bytes = bytes.size.toLong())
            fun save(status: Int = 200, mime: String? = "audio/mpeg", body: ByteArray = bytes, t: AudioTrack = track) =
                library.save(t, status, mime, ByteArrayInputStream(body))
            assertFailsWith<IOException> { save(status = 302) }; assertFailsWith<IOException> { save(mime = "text/html") }
            assertFailsWith<IOException> { save(body = ByteArray(5_003)) }; assertFailsWith<IOException> { save(body = bytes.copyOf(3_000)) }
            assertNull(library.localFile(track)); assertEquals(0, library.usedBytes())
            assertEquals(bytes.size.toLong(), save().length()); assertEquals(setOf(track.id), library.savedIds())
            assertFailsWith<IOException> { save(body = bytes.copyOf(200)) }
            assertEquals(bytes.size.toLong(), library.localFile(track)?.length(), "a failed download keeps the earlier copy")
            assertFailsWith<IllegalArgumentException> { save(t = track.copy(reciter = "../evil")) }
            File(root, "recitations/left.part").writeText("x"); assertEquals(setOf(track.id), OfflineAudio(root).savedIds())
            library.delete(track); assertNull(library.localFile(track)); assertEquals(0, library.usedBytes())
        } finally {
            root.deleteRecursively()
        }
    }
}
