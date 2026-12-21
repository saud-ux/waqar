package com.saudux.waqar.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** D230: the message of a shared dhikr, built from the choices of design 52, and its link. */
class DhikrMessageTest {
    private fun entry(id: String) = Bundled.adhkar.entries.first { it.id == id }
    private val section = AdhkarSection.MORNING.title
    /** The words exactly as the data has them (its marks are in the source's own order). */
    private fun said(id: String) = DhikrPresentation.recitation(entry(id).segments!!.first().text!!, id, AdhkarSection.MORNING)

    private fun message(id: String, choices: MessageChoices = MessageChoices(), count: Int = entry(id).repeatCount) =
        DhikrMessage.compose(id, DhikrMessage.words(entry(id), AdhkarSection.MORNING, Bundled.quran)!!, choices, count, section,
            DhikrMessage.sourceLine(entry(id))).text

    @Test fun theDefaultMessageIsTheWordsTheCountTheListAndTheLink() {
        assertEquals(
            said("MORNING_H91") + "\n\n100 مرة · أذكار الصباح\n\nافتح الذكر وعدّاده:\nhttps://waqarapp.com/d/MORNING_H91",
            message("MORNING_H91"),
        )
        assertEquals(
            said("MORNING_H86") + "\n\n3 مرات · أذكار الصباح\n\n" +
                "افتح الذكر وعدّاده:\nhttps://waqarapp.com/d/MORNING_H86",
            message("MORNING_H86"),
        )
    }

    @Test fun eachChoiceAddsOrTakesAwayItsOwnPart() {
        val all = MessageChoices(tashkeel = false, count = false, section = false, source = true, link = false, note = "  تذكير لي ولك ", decoration = "🌿")
        assertEquals("تذكير لي ولك\n\n🌿 سبحان الله وبحمده 🌿\n\nمن حصن المسلم", message("MORNING_H91", all))
        assertEquals(said("MORNING_H91") + "\n\nأذكار الصباح", message("MORNING_H91", MessageChoices(count = false, link = false)))
        assertEquals(said("MORNING_H91") + "\n\n100 مرة", message("MORNING_H91", MessageChoices(section = false, link = false)))
        // Only the three decorations of the design; a note is one line of at most 60 letters.
        assertEquals(said("MORNING_H91"), message("MORNING_H91", MessageChoices(count = false, section = false, link = false, decoration = "<b>")))
        val long = message("MORNING_H91", MessageChoices(note = "سطر\nطويل " + "ب".repeat(80), count = false, section = false, link = false))
        assertEquals(60, long.substringBefore("\n\n").length)
        assertFalse(long.substringBefore("\n\n").contains('\n'))
    }

    @Test fun countsAreSaidAsInArabic() {
        assertEquals(listOf("مرة واحدة", "مرتين", "3 مرات", "10 مرات", "11 مرة", "100 مرة"), listOf(1, 2, 3, 10, 11, 100).map(DhikrMessage::times))
        assertEquals("من القرآن الكريم", DhikrMessage.sourceLine(Bundled.adhkar.entries.first { it.source.work == "القرآن الكريم" }))
    }

    @Test fun versesKeepEveryMarkWhenTheHarakatAreOff() {
        val kursi = DhikrMessage.words(entry("MORNING_H75"), AdhkarSection.MORNING, Bundled.quran)!!
        assertEquals(listOf(false, true), kursi.map { it.isQuran })
        assertEquals(QuranStore.displayText(Bundled.quran.verse(VerseKey(2, 255))!!.uthmani), kursi[1].text)
        val bare = DhikrMessage.compose("MORNING_H75", kursi, MessageChoices(tashkeel = false, count = false, section = false, link = false), 1, section, null).words
        assertEquals("أعوذ بالله من الشيطان الرجيم\n" + kursi[1].text, bare)
        // Without the mushaf, a dhikr with verses has no message rather than a wrong one.
        assertNull(DhikrMessage.words(entry("MORNING_H75"), AdhkarSection.MORNING, null))
        // A staged dhikr shares the words on screen (D134).
        assertEquals(listOf(MessageWords("أَسْتَغْفِرُ اللَّهَ")), DhikrMessage.words(entry("AFTER_PRAYER_H66"), AdhkarSection.AFTER_PRAYER, Bundled.quran, "أَسْتَغْفِرُ اللَّهَ"))
        assertEquals("افتح الذكر وعدّاده:\nhttps://waqarapp.com/d/MORNING_H75", DhikrMessage.cardText("MORNING_H75"))
    }

    @Test fun everyReleasedDhikrHasWordsToSend() {
        for (s in AdhkarSection.entries) for (item in Bundled.adhkar.released(s, true)) {
            val words = DhikrMessage.words(item, s, Bundled.quran)
            assertTrue(!words.isNullOrEmpty() && words.all { it.text.isNotBlank() }, item.id)
        }
    }

    @Test fun theChoicesComeBackAsTheyWereLeft() {
        val chosen = MessageChoices(tashkeel = false, source = true, note = "كلمتي", ownNote = true, decoration = "✦")
        assertEquals(chosen, MessageChoices.parse(chosen.toJson()))
        assertEquals(MessageChoices(), MessageChoices.parse(""))
        assertEquals(MessageChoices(), MessageChoices.parse("{broken"))
        assertEquals(MessageChoices(count = false), MessageChoices.parse("""{"count":false,"later":1}"""))
    }

    @Test fun theLinkOfADhikrOpensItAndNothingElse() {
        assertEquals(DeepLink.Dhikr("MORNING_H98"), DeepLink.parse("https://waqarapp.com/d/MORNING_H98"))
        assertEquals(DeepLink.Dhikr("AFTER_PRAYER_H69_4"), DeepLink.parse("https://www.WaqarApp.com/d/AFTER_PRAYER_H69_4?from=whatsapp"))
        assertEquals(DeepLink.Dhikr("MORNING_H98"), DeepLink.parse(DeepLink.Dhikr("MORNING_H98").url))
        assertEquals(WaqarTab.ADHKAR, DeepLink.Dhikr("MORNING_H98").tab)
        listOf(
            "http://waqarapp.com/d/MORNING_H98", "https://waqarapp.com/", "https://waqarapp.com/#morning", "https://waqarapp.com/d/",
            "https://waqarapp.com/d/morning_h98", "https://waqarapp.com/d/MORNING_H98/x", "https://waqarapp.com/x/MORNING_H98",
            "https://evil.com/d/MORNING_H98", "https://waqarapp.com.evil.com/d/MORNING_H98", "https://user@waqarapp.com/d/MORNING_H98",
            "https://waqarapp.com:8443/d/MORNING_H98", "https://waqarapp.com/d/" + "A".repeat(60), "https://waqarapp.com/d/MORNING%20H98",
        ).forEach { assertNull(DeepLink.parse(it), it) }
        // The waqar:// scheme is as it was.
        assertEquals(DeepLink.Adhkar(TimedAdhkar.EVENING), DeepLink.parse("waqar://adhkar/evening"))
    }
}
