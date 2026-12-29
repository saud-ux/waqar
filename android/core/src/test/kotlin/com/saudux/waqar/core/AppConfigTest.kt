package com.saudux.waqar.core

import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** D240: the control panel's settings, as the app reads them; anything unexpected keeps the app as it is. */
class AppConfigTest {
    @AfterTest fun plainWords() {
        Words.usePanelWords(emptyMap())
        Words.use(Language.ARABIC)
    }

    private fun rows(vararg pairs: Pair<String, String>) =
        pairs.joinToString(",", "[", "]") { (key, value) -> """{"key":"$key","value":$value}""" }

    @Test fun anEmptyTableIsTheAppAsItIs() {
        assertEquals(AppConfig.DEFAULT, AppConfig.parse("[]"))
        assertEquals(listOf("friday", "reading", "progress", "verse"), AppConfig.DEFAULT.homeSections)
        assertNull(AppConfig.DEFAULT.announcement)
        for (feature in AppConfig.FEATURES) assertTrue(AppConfig.DEFAULT.isOn(feature))
    }

    @Test fun anAnswerThatIsNotTheRowsIsRefused() {
        for (bad in listOf("", "<html>", "{\"message\":\"no\"}", "null", "42", "[1,2", "\"text\"")) assertNull(AppConfig.parse(bad), bad)
    }

    @Test fun badRowsAndBadValuesKeepTheirDefaults() {
        val config = AppConfig.parse(
            """[1, null, {"value":true}, {"key":7,"value":[]}, {"key":"home_sections","value":"verse"},
               {"key":"announcement","value":[1]}, {"key":"features","value":false}, {"key":"strings","value":null},
               {"key":"something_new","value":{"a":1}}]""",
        )
        // D243: the rows stay in `raw` for the panel's own keys; the D240 fields keep their defaults.
        assertEquals(AppConfig.DEFAULT, config?.copy(raw = emptyMap()))
    }

    @Test fun sectionsFollowTheListAndTheRestKeepTheirOrder() {
        fun sections(value: String) = AppConfig.parse(rows("home_sections" to value))!!.homeSections
        assertEquals(listOf("verse", "reading", "friday", "progress"), sections("""[{"id":"verse"},{"id":"reading"}]"""))
        assertEquals(listOf("reading", "verse"), sections("""[{"id":"progress","hidden":true},{"id":"friday","hidden":true}]"""))
        assertEquals(
            listOf("progress", "friday", "reading", "verse"),
            sections("""[{"id":"mars"},{"id":"progress"},{"id":"progress","hidden":true},7,{"id":3},{"id":"friday","hidden":"yes"}]"""),
            "unknown ids and repeats are ignored; a hidden flag must be true itself",
        )
        assertEquals(emptyList(), sections(AppConfig.HOME_SECTIONS.joinToString(",", "[", "]") { """{"id":"$it","hidden":true}""" }))
    }

    @Test fun anAnnouncementShowsOnlyWhenActiveAndWhole() {
        fun read(value: String) = AppConfig.parse(rows("announcement" to value))!!.announcement
        assertEquals(
            Announcement("eid-2027", "عيدكم مبارك", "تقبّل الله منا ومنكم", "https://waqarapp.com/eid?x=1"),
            read("""{"id":"eid-2027","active":true,"title":" عيدكم مبارك ","body":"تقبّل الله منا ومنكم","link":"https://waqarapp.com/eid?x=1"}"""),
        )
        assertNull(read("""{"id":"a","active":false,"title":"t","body":"b"}"""))
        assertNull(read("""{"id":"a","title":"t","body":"b"}"""), "active must be said")
        assertNull(read("""{"id":"a","active":"true","title":"t"}"""))
        assertNull(read("""{"active":true,"title":"t"}"""), "no id")
        assertNull(read("""{"id":"a b","active":true,"title":"t"}"""), "an id the phone cannot keep")
        assertNull(read("""{"id":"a","active":true,"title":"  ","body":""}"""), "nothing to show")
        assertNull(read("""{"id":"a","active":true,"title":"${"ا".repeat(81)}"}"""))
        assertNull(read("""{"id":"a","active":true,"body":"${"ا".repeat(401)}"}"""))
        for (link in listOf("http://waqarapp.com", "javascript:alert(1)", "https://", "https://a b.com", "waqar://quran", "https://x.com/${"a".repeat(500)}")) {
            assertNull(read("""{"id":"a","active":true,"title":"t","link":"$link"}""")!!.link, link)
        }
    }

    @Test fun onlyKnownSwitchesThatAreFalseTurnAnythingOff() {
        val config = AppConfig.parse(rows("features" to """{"verse_share":false,"ramadan_home_card":true,"more_share_cards":"no","quran":false}"""))!!
        assertFalse(config.isOn(AppConfig.VERSE_SHARE))
        assertTrue(config.isOn(AppConfig.RAMADAN_HOME_CARD))
        assertTrue(config.isOn(AppConfig.MORE_SHARE_CARDS), "a switch that is not a boolean is ignored")
        assertEquals(setOf("verse_share", "ramadan_home_card"), config.features.keys)
    }

    @Test fun theOwnersWordsComeFirstButNeverBreakAWord() {
        val config = AppConfig.parse(
            rows(
                "strings" to """{"ar":{"يومك":"يومك اليوم","الصفحة {} من 604":"صفحة {}","{} من {}":"{} فقط","surah.1":"x","آية اليوم":"","فارغ":7},
                   "en":{"يومك":"Your day"},"xx":{"يومك":"Ta journée"}}""",
            ),
        )!!
        assertEquals(mapOf("يومك" to "يومك اليوم", "الصفحة {} من 604" to "صفحة {}"), config.strings["ar"])
        assertEquals(setOf("ar", "en"), config.strings.keys, "only the app's languages")

        Words.usePanelWords(config.strings)
        assertEquals("يومك اليوم", tr("يومك"))
        assertEquals("صفحة 12", tr("الصفحة {} من 604", 12))
        assertEquals("3 من 5", tr("{} من {}", 3, 5), "a word with fewer places keeps the app's own")
        assertEquals("الرئيسية", tr("الرئيسية"))
        Words.use(Language.ENGLISH, mapOf("يومك" to "Today", "الرئيسية" to "Home", "surah.1" to "Al-Fatihah"))
        assertEquals("Your day", tr("يومك"))
        assertEquals("Home", tr("الرئيسية"))
        assertEquals("Al-Fatihah", Words.surah(1), "surah names are never the panel's")
        Words.usePanelWords(emptyMap())
        assertEquals("Today", tr("يومك"))
    }

    @Test fun theOverrideItselfDropsWhatTheParserWouldNot() {
        Words.usePanelWords(mapOf("ar" to mapOf("الصفحة {} من 604" to "صفحة", "يومك" to "يومي")))
        assertEquals("الصفحة 3 من 604", tr("الصفحة {} من 604", 3))
        assertEquals("يومي", tr("يومك"))
    }

    @Test fun atMostTwoThousandWordsALanguage() {
        val many = (1..2100).joinToString(",", "{", "}") { "\"كلمة $it\":\"word $it\"" }
        assertEquals(AppConfig.WORDS_PER_LANGUAGE, AppConfig.parse(rows("strings" to """{"en":$many}"""))!!.strings["en"]!!.size)
    }

    // D242: the adhan sounds

    private fun sounds(value: String) = AppConfig.parse(rows("adhan_sounds" to value))!!.adhanSounds

    @Test fun withoutTheKeyTheAppsOwnThreeSounds() {
        assertEquals(listOf("first", "second", "system"), AppConfig.DEFAULT.adhanSounds.map { it.id })
        assertTrue(AppConfig.DEFAULT.adhanSounds.all { it.isOwn && it.name == null })
        for (bad in listOf("null", "7", "\"first\"", "{\"id\":\"first\"}")) assertEquals(AppConfig.ADHAN_SOUNDS, sounds(bad), bad)
    }

    @Test fun theListedSoundsComeFirstThenTheAppsOwnMinusTheHidden() {
        val list = sounds(
            """[{"id":"m-k3x9","name":" أذان الحرم ","seconds":27.4,"file":"m-k3x9-5f2c1a.wav"},
               {"id":"first"},{"id":"second","hidden":true}]""",
        )
        assertEquals(listOf("m-k3x9", "first", "system"), list.map { it.id })
        assertEquals(PanelAdhanSound("m-k3x9", "أذان الحرم", "m-k3x9-5f2c1a.wav", 27.4), list.first())
        assertFalse(list.first().isOwn)
        assertEquals(PanelAdhanSound("first", null), list[1])
        assertEquals("أذاني", sounds("""[{"id":"system","name":"أذاني"}]""").first { it.id == "system" }.name, "the app's own sound may be renamed")
        assertEquals(listOf("second", "first", "system"), sounds("""[{"id":"second"},{"id":"second","hidden":true},{"id":"first","hidden":"yes"}]""").map { it.id },
            "the first entry of an id wins; hidden must be true itself")
    }

    @Test fun aNewSoundNeedsAGoodIdNameFileAndLength() {
        fun one(fields: String) = sounds("[{$fields}]").map { it.id }.filter { it !in AppConfig.OWN_ADHAN_SOUNDS }
        val good = """"id":"m-1","name":"المؤذن","seconds":20,"file":"m-1.wav""""
        assertEquals(listOf("m-1"), one(good))
        for (bad in listOf(
            good.replace("\"m-1\",\"name\"", "\"M 1\",\"name\""),
            good.replace("\"id\":\"m-1\"", "\"id\":\"${"a".repeat(41)}\""),
            good.replace("\"name\":\"المؤذن\"", "\"name\":\"  \""),
            good.replace("\"name\":\"المؤذن\"", "\"name\":\"${"ا".repeat(41)}\""),
            good.replace(",\"name\":\"المؤذن\"", ""),
            good.replace("20", "0"), good.replace("20", "30.5"), good.replace("20", "\"20\""), good.replace(",\"seconds\":20", ""),
            good.replace("m-1.wav", "../m-1.wav"), good.replace("m-1.wav", "m-1.mp3"), good.replace("m-1.wav", "a/b.wav"), good.replace(",\"file\":\"m-1.wav\"", ""),
            good.replace("m-1.wav", "${"a".repeat(81)}.wav"),
        )) assertEquals(emptyList(), one(bad), bad)
        assertEquals(listOf("m-1"), sounds("""[{$good},{"id":"m-2","name":"ب","seconds":5,"file":"m-1.wav"}]""").map { it.id }.filter { it.startsWith("m-") },
            "two sounds never share a file")
    }

    @Test fun atMostTwelveSoundsAndNeverNone() {
        val many = (1..15).joinToString(",", "[", "]") { """{"id":"m-$it","name":"م $it","seconds":10,"file":"m-$it.wav"}""" }
        assertEquals((1..12).map { "m-$it" }, sounds(many).map { it.id })
        val allHidden = AppConfig.OWN_ADHAN_SOUNDS.joinToString(",", "[", "]") { """{"id":"$it","hidden":true}""" }
        assertEquals(AppConfig.ADHAN_SOUNDS, sounds(allHidden))
    }

    @Test fun aBadSoundsKeyLeavesTheOtherKeys() {
        val config = AppConfig.parse(rows("adhan_sounds" to "false", "home_sections" to """[{"id":"verse"}]"""))!!
        assertEquals(AppConfig.ADHAN_SOUNDS, config.adhanSounds)
        assertEquals("verse", config.homeSections.first())
    }

    @Test fun aScreenIsToldOfEveryWordItShows() {
        var reads = 0
        Words.watch = { reads++ }
        try {
            tr("يومك"); tr("{} من {}", 1, 2)
            assertEquals(2, reads)
        } finally {
            Words.watch = {}
        }
    }
}
