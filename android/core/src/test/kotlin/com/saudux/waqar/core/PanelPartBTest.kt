package com.saudux.waqar.core

import java.time.Instant
import java.time.ZoneId
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement

/** D243, part B: adhkar, share texts, daily, occasions, reciters and languages from the panel; anything unexpected keeps the app as it is. */
class PanelPartBTest {
    private val catalog = Bundled.adhkar
    private val quran = Bundled.quran

    @AfterTest fun noPanel() {
        PanelReader.read = { null }
        Language.downloaded = emptyList()
    }

    /** The panel as the app would read it: key → JSON. */
    private fun panel(vararg pairs: Pair<String, String>) {
        val values: Map<String, JsonElement> = pairs.associate { (key, json) -> key to Json.parseToJsonElement(json) }
        PanelReader.read = { values[it] }
    }

    // Adhkar

    @Test fun withoutTheKeyTheAdhkarAreTheFile() {
        assertEquals(AdhkarPanel.NONE, AdhkarPanel.now())
        for (section in AdhkarSection.entries) assertEquals(catalog.approved(section, true), catalog.released(section, true))
        assertEquals(AdhkarSection.entries, AdhkarSection.shown)
        assertEquals("أذكار الصباح", AdhkarSection.MORNING.title)
        for (bad in listOf("[]", "\"x\"", "7", "null")) {
            panel("adhkar" to bad)
            assertEquals(AdhkarPanel.NONE, AdhkarPanel.now(), bad)
        }
    }

    @Test fun sectionsFollowTheListAndAtLeastOneStays() {
        val long = "ر".repeat(61)
        panel("adhkar" to """{"sections":[{"id":"evening","title":"  المساء  "},{"id":"morning","hidden":true},{"id":"nope"},{"id":"evening","title":"twice"},
            {"id":"ruqyah","title":"$long"}]}""")
        val shown = AdhkarSection.shown
        assertEquals(AdhkarSection.EVENING, shown.first())
        assertFalse(AdhkarSection.MORNING in shown)
        assertEquals(AdhkarSection.entries.size - 1, shown.size)
        assertEquals("المساء", AdhkarSection.EVENING.title)
        assertEquals("الرقية الشرعية", AdhkarSection.RUQYAH.title)
        val allHidden = AdhkarSection.entries.joinToString { "{\"id\":\"${it.id}\",\"hidden\":true}" }
        panel("adhkar" to """{"sections":[$allHidden]}""")
        assertEquals(AdhkarSection.entries, AdhkarSection.shown)
    }

    @Test fun entriesChangeTheirCountTextAndSourceButNeverTheQuran() {
        val kursi = "MORNING_H75"
        val plain = catalog.approved(AdhkarSection.MORNING, true).first { it.quranRef == null && it.segments.orEmpty().none { s -> s.quran != null } }
        panel("adhkar" to """{"entries":{"${plain.id}":{"count":7,"text":"سبحان الله","source":"من مصدر"},
            "$kursi":{"text":"typed by hand","count":0},"MORNING_H91":{"hidden":true},"unknown":{"count":3}}}""")
        val morning = catalog.released(AdhkarSection.MORNING, true)
        val changed = morning.single { it.id == plain.id }
        assertEquals(7, changed.repeatCount)
        assertEquals(listOf("سبحان الله"), changed.segments.orEmpty().mapNotNull { it.text })
        assertEquals("من مصدر", DhikrMessage.sourceLine(changed))
        assertTrue(changed.mayPublish(verifiedQuran = false))
        val verse = morning.single { it.id == kursi }
        assertEquals(catalog.entries.single { it.id == kursi }, verse)
        assertTrue(morning.none { it.id == "MORNING_H91" })
    }

    @Test fun orderAndTheOwnersAdhkar() {
        val ids = catalog.approved(AdhkarSection.EVENING, true).map { it.id }
        panel("adhkar" to """{"order":{"evening":["x-first","${ids[3]}","${ids[3]}","missing"]},
            "added":[{"id":"x-first","section":"evening","text":"ذكر من المالك","count":3,"source":"من المالك"},
                     {"id":"x-nosource","section":"evening","text":"ذكر","count":3},
                     {"id":"bad id","section":"evening","text":"ذكر","count":3,"source":"s"},
                     {"id":"x-late","section":"evening","text":"آخر","count":101,"source":"s"},
                     {"id":"x-sleep","section":"sleepAndWaking","text":"نوم","count":1,"source":"s"}]}""")
        val evening = catalog.released(AdhkarSection.EVENING, true)
        assertEquals(listOf("x-first", ids[3]), evening.take(2).map { it.id })
        assertEquals(ids.size + 1, evening.size)
        val own = evening.first()
        assertEquals(3, own.repeatCount)
        assertTrue(own.mayPublish(verifiedQuran = false))
        assertEquals("من المالك", DhikrMessage.sourceLine(own))
        assertEquals("ذكر من المالك", ShareContent.item(own, AdhkarSection.EVENING, quran)?.text)
        assertTrue(catalog.released(AdhkarSection.SLEEP_AND_WAKING, true).any { it.id == "x-sleep" })
        assertEquals("x-sleep", AdhkarPanel.now().entry(catalog, "x-sleep", verifiedQuran = false)?.id)
    }

    // Share texts

    @Test fun shareTextsReplaceTheirListInOrder() {
        val own = ShareContent.items(ShareKind.DHIKR, quran, catalog).map { it.id }
        panel("share_texts" to """{"dua":["2:201","WUDU_AFTER_H14","999:1","2:999"],"dhikr":[],"friday":"18:10"}""")
        assertEquals(listOf("2:201", "WUDU_AFTER_H14"), ShareContent.items(ShareKind.DUA, quran, catalog).map { it.id })
        assertEquals(own, ShareContent.items(ShareKind.DHIKR, quran, catalog).map { it.id })
        assertEquals(9, ShareContent.items(ShareKind.FRIDAY, quran, catalog).size)
        assertTrue(ShareContent.items(ShareKind.DUA, quran, catalog).first().isQuran)
        panel("share_texts" to """{"dhikr":["NOT_THERE"]}""")
        assertEquals(own, ShareContent.items(ShareKind.DHIKR, quran, catalog).map { it.id })
    }

    // Daily

    @Test fun dailyListsKeepTheDayRule() {
        val riyadh = ZoneId.of("Asia/Riyadh")
        val at = Instant.parse("2026-12-23T10:00:00Z")
        val own = DailyContent.verseOfDay(at, riyadh, quran)
        panel("daily" to """{"verses":["2:255","1:1","x","200:1"],"duas":["bad"]}""")
        assertEquals(listOf(VerseKey(2, 255), VerseKey(1, 1)), DailyContent.verses)
        val index = DailyContent.dayIndex(at, riyadh)
        assertEquals(listOf(VerseKey(2, 255), VerseKey(1, 1))[index.mod(2)], DailyContent.verseOfDay(at, riyadh, quran)?.key)
        assertEquals(DailyContent.ownQuranDuas, DailyContent.quranDuas)
        panel("daily" to """{"verses":[]}""")
        assertEquals(own, DailyContent.verseOfDay(at, riyadh, quran))
        panel("daily" to """{"duas":["2:255"]}""")
        assertTrue(DailyContent.duas(quran).isNotEmpty(), "a dua too long for a widget keeps the app's own")
    }

    // Occasions

    @Test fun occasionsAreRenamedMovedHiddenAndAdded() {
        assertEquals("يوم عرفة", OccasionsPanel.now().name(12, 9))
        panel("occasions" to """[{"id":"arafah","title":"عرفة"},{"id":"ashura","hidden":true},{"id":"o-white","title":"يوم","month":7,"day":27},
            {"id":"o-bad","month":7,"day":28},{"id":"o-late","title":"t","month":13,"day":1},{"id":"o-clash","title":"t","month":1,"day":1}]""")
        val occasions = OccasionsPanel.now()
        assertEquals("عرفة", occasions.name(12, 9))
        assertNull(occasions.name(1, 10))
        assertEquals("يوم", occasions.name(7, 27))
        assertNull(occasions.name(7, 28))
        assertEquals("رأس السنة الهجرية", occasions.name(1, 1))
        val day = generateSequence(java.time.LocalDate.of(2026, 1, 1)) { it.plusDays(1) }.map(::HijriDay).first { it.month == 7 && it.day == 27 }
        assertEquals("يوم", day.occasion)
    }

    // Reciters

    @Test fun recitersFollowTheListAndANewOneByItsFolder() {
        val audio = AudioCatalog.parse(Bundled.audio("mp3quran_verified_tracks.json"))
        assertEquals(Reciter.OWN, Reciter.entries)
        assertTrue(RecitersPanel.now().isOwn)
        panel("reciters" to """[{"id":"maher_almuaiqly","name":"ماهر"},{"id":"yasser_aldossary","hidden":true},
            {"id":"r-new","name":"قارئ جديد","base":"https://server9.mp3quran.net/new/"},
            {"id":"r-evil","name":"x","base":"https://mp3quran.net.evil.com/a/"},{"id":"r-query","name":"x","base":"https://server9.mp3quran.net/a/?x=1"},
            {"id":"r-noname","base":"https://server9.mp3quran.net/b/"},{"id":"hazza","name":"x","base":"https://server9.mp3quran.net/c/"}]""")
        val keys = Reciter.entries.map { it.key }
        assertEquals(listOf("maher_almuaiqly", "r-new"), keys.take(2))
        assertFalse("yasser_aldossary" in keys)
        assertEquals(6, keys.size)
        assertEquals("ماهر", Reciter.MAHER.title)
        assertNotNull(Reciter.of("yasser_aldossary"))
        val added = Reciter.of("r-new")!!
        assertEquals((1..114).toList(), audio.surahs(added))
        val track = audio.track(added, 7)!!
        assertEquals("https://server9.mp3quran.net/new/007.mp3", track.url)
        assertEquals(track, audio.track(track.id))
        assertEquals(8, audio.neighbour(track, 1)?.surah)
        assertNull(audio.track(added, 115))
        val allHidden = Reciter.OWN.joinToString { "{\"id\":\"${it.key}\",\"hidden\":true}" }
        panel("reciters" to "[$allHidden]")
        assertEquals(Reciter.OWN, Reciter.entries)
    }

    // Languages

    @Test fun languagesNeedTheirShapeAndKeepTheBuiltIn() {
        panel("languages" to """[{"code":"fr","name":"Français","file":"lang/fr.json"},{"code":"ur","name":"اردو","rtl":true,"file":"lang/ur.json"},
            {"code":"en","name":"English","file":"lang/en.json"},{"code":"fr","name":"twice","file":"lang/fr2.json"},
            {"code":"de","name":"Deutsch","file":"../de.json"},{"code":"es","name":"Español","file":"lang/es.txt"},{"code":"x1","name":"n","file":"a.json"}]""")
        val listed = LanguagesPanel.now()
        assertEquals(listOf("fr", "ur"), listed.map { it.code })
        assertTrue(listed[1].isRtl)
        assertEquals("Français", listed[0].title)
        assertEquals(Language.OWN, Language.entries)
        Language.downloaded = listed
        assertEquals(listOf("ar", "en", "fr", "ur"), Language.entries.map { it.code })
        assertEquals(listed[0], Language.of("fr"))
    }

    @Test fun aLanguageFileKeepsOnlyWordsWithTheirPlaces() {
        val words = LanguagesPanel.words("""{"الأذكار":"Adhkar","تابع: {}":"Next: {}","بعد {}":"after","surah.1":"Al-Fatiha","n":7,"":"x"}""")!!
        assertEquals(mapOf("الأذكار" to "Adhkar", "تابع: {}" to "Next: {}", "surah.1" to "Al-Fatiha"), words)
        assertNull(LanguagesPanel.words("[1]"))
        assertNull(LanguagesPanel.words("not json"))
        val french = Language("fr", "Français", null, file = "lang/fr.json")
        Language.downloaded = listOf(french)
        try {
            Words.use(french, words)
            assertEquals("Adhkar", tr("الأذكار"))
            assertEquals("القبلة", tr("القبلة"))
        } finally {
            Words.use(Language.ARABIC)
        }
    }
}
