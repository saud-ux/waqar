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
        assertEquals(AppConfig.DEFAULT, config)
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
                   "en":{"يومك":"Your day"},"fr":{"يومك":"Ta journée"}}""",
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

    @Test fun atMostFiveHundredWordsALanguage() {
        val many = (1..600).joinToString(",", "{", "}") { "\"كلمة $it\":\"word $it\"" }
        assertEquals(AppConfig.WORDS_PER_LANGUAGE, AppConfig.parse(rows("strings" to """{"en":$many}"""))!!.strings["en"]!!.size)
    }
}
