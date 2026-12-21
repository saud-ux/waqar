package com.saudux.waqar.core

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * D230: the web page of a dhikr link (waqarapp.com/d/<id>) shows the same words as the app, so its texts are
 * made by the app's own code. `docs/wallet/dhikr_texts.json` must be what this code gives; to write it again
 * after the adhkar change, run this test with WAQAR_WRITE_WEB_TEXTS=1, then `python docs/wallet/build_dhikr_pages.py`.
 */
class DhikrWebTextsTest {
    @Serializable data class Part(val t: String, val q: Boolean = false)
    @Serializable data class Page(val id: String, val section: String, val sectionId: String, val title: String, val count: Int, val words: List<Part>)

    private val file = File("../../docs/wallet/dhikr_texts.json")
    private val json = Json { prettyPrint = true; prettyPrintIndent = " " }

    private fun pages(): List<Page> = AdhkarSection.entries.flatMap { section ->
        Bundled.adhkar.released(section, verifiedQuran = true).mapNotNull { item ->
            val words = DhikrMessage.words(item, section, Bundled.quran) ?: return@mapNotNull null
            Page(item.id, section.title, section.id, DhikrPresentation.title(item, section), item.repeatCount, words.map { Part(it.text, it.isQuran) })
        }
    }

    @Test fun theWebPagesSayWhatTheAppSays() {
        val now = json.encodeToString(pages()) + "\n"
        if (System.getenv("WAQAR_WRITE_WEB_TEXTS") == "1") file.writeText(now)
        assertEquals(now, file.readText(), "docs/wallet/dhikr_texts.json is not what the app shows; write it again (see above)")
    }
}
