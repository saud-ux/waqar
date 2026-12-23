package com.saudux.waqar.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/** D243: one block of an owner page. Its words are shown as written; a verse and a dhikr come from the app's own files. */
sealed interface PageBlock {
    data class Heading(val text: String) : PageBlock
    data class Paragraph(val text: String) : PageBlock
    /** A `panel-files` path. */
    data class Image(val path: String) : PageBlock
    data class Button(val label: String, val opens: PanelOpens) : PageBlock
    /** Its words are read from the bundled mushaf, never from the panel. */
    data class Verse(val key: VerseKey) : PageBlock
    /** An entry id of the adhkar file. */
    data class Dhikr(val id: String) : PageBlock
}

data class PanelPage(val id: String, val title: String, val blocks: List<PageBlock>)

/** D243, `pages` (docs/backend/app-config/D243-apps.md). A hidden page is left out, so it does not open. */
object PanelPages {
    const val KEY = "pages"
    const val MAX_PAGES = 20
    const val MAX_BLOCKS = 30
    private val pageId = Regex("[a-z0-9-]{1,40}")
    private val verseKey = Regex("([0-9]{1,3}):([0-9]{1,3})")
    private val dhikrId = Regex("[A-Za-z0-9_-]{1,40}")

    private val memo = PanelKeyMemo(::parse)

    fun of(raw: Map<String, JsonElement>): List<PanelPage> = memo.of(raw[KEY])

    /** The page that `page:<id>` opens now; null when it is missing or hidden. */
    fun find(raw: Map<String, JsonElement>, id: String): PanelPage? = of(raw).firstOrNull { it.id == id }

    fun parse(value: JsonElement?): List<PanelPage> {
        val list = value as? JsonArray ?: return emptyList()
        val seen = HashSet<String>()
        val pages = mutableListOf<PanelPage>()
        for (item in list) {
            val fields = item as? JsonObject ?: continue
            val id = PanelRead.text(fields, "id")?.takeIf { pageId.matches(it) } ?: continue
            if (!seen.add(id)) continue
            if (PanelRead.flag(fields, "hidden") == true) continue
            val title = PanelRead.words(fields, "title", 60) ?: continue
            val blocks = (fields["blocks"] as? JsonArray).orEmpty().mapNotNull { (it as? JsonObject)?.let(::block) }.take(MAX_BLOCKS)
            pages += PanelPage(id, title, blocks)
            if (pages.size == MAX_PAGES) break
        }
        return pages
    }

    /** By its one known field; anything not whole is skipped. */
    internal fun block(fields: JsonObject): PageBlock? = when {
        "h" in fields -> PanelRead.words(fields, "h", 80)?.let(PageBlock::Heading)
        "p" in fields -> PanelRead.words(fields, "p", 1200)?.let(PageBlock::Paragraph)
        "image" in fields -> PanelRead.text(fields, "image")?.takeIf(PanelFile::isPath)?.let(PageBlock::Image)
        "button" in fields -> PanelRead.words(fields, "button", 60)?.let { label ->
            PanelOpens.of(fields["opens"]).takeIf { it != PanelOpens.None }?.let { PageBlock.Button(label, it) }
        }
        "verse" in fields -> PanelRead.text(fields, "verse")?.trim()?.let(verseKey::matchEntire)?.let { match ->
            val surah = match.groupValues[1].toInt()
            val ayah = match.groupValues[2].toInt()
            if (surah in 1..114 && ayah in 1..286) PageBlock.Verse(VerseKey(surah, ayah)) else null
        }
        "dhikr" in fields -> PanelRead.text(fields, "dhikr")?.trim()?.takeIf { dhikrId.matches(it) }?.let(PageBlock::Dhikr)
        else -> null
    }
}
