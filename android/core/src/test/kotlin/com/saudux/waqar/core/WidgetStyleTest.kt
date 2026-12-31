package com.saudux.waqar.core

import java.time.Instant
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** D260: the saved looks of «الويدجت», the catalogue, which controls each widget shows, and undo. */
class WidgetStyleTest {
    private val times = WidgetCatalog.of("times")!!

    // The model

    @Test fun theDefaultsAreTheDesignsBase() {
        val base = WidgetStyle()
        assertEquals(
            listOf("sky", 92, "#234F40", 24, 0, "#D7C49E", "auto", "waqar", 100, "en", "12", "sec", "", "line", "plain", "fill", "auto"),
            listOf(base.bg, base.op, base.solid, base.radius, base.bw, base.acc, base.txt, base.font, base.size, base.dig, base.h24, base.cd,
                base.mk, base.mks, base.cg, base.parts, base.tsh),
        )
        assertEquals("#D7C49E", base.markColor)
        assertTrue(WidgetLook().isDefault(times))
        assertFalse(WidgetLook().shows(times.part("hijri")!!), "the Hijri date starts off")
        assertTrue(WidgetLook().shows(times.part("cd")!!))
    }

    @Test fun nothingSavedIsNothing() {
        assertEquals(emptyMap(), WidgetStyles.parse(""))
        assertEquals(emptyMap(), WidgetStyles.parse("not json"))
        assertEquals(emptyMap(), WidgetStyles.parse("[1,2]"))
        assertEquals(emptyMap(), WidgetStyles.parse("""{"mars":{"style":{}}}"""), "an unknown kind is left out")
    }

    @Test fun aSavedLookComesBackTheSame() {
        val look = WidgetLook(WidgetStyle(bg = "solid", op = 70, solid = "#10161F", radius = 18, acc = "#7FB8F0", font = "kufi", size = 110, dig = "ar", h24 = "24",
            mk = "#F5C451", mks = "thick", cg = "sky", parts = "line", tsh = "on", txt = "w", bw = 4), mapOf("hijri" to true, "cd" to false))
        val text = WidgetStyles.encode(mapOf("times" to look, "next" to WidgetLook()))
        assertEquals(mapOf("times" to look, "next" to WidgetLook()), WidgetStyles.parse(text))
        val again = WidgetStyles.with(text, "next", look.copy(content = emptyMap()))
        assertEquals(look.copy(content = emptyMap()), WidgetStyles.parse(again)["next"])
        assertEquals(look, WidgetStyles.parse(again)["times"], "the other kinds are kept")
        // «تراجع» back to nothing saved.
        val without = WidgetStyles.without(again, "next")
        assertEquals(setOf("times"), WidgetStyles.parse(without).keys)
        assertEquals(without, WidgetStyles.without(without, "next"))
        // «سمك الإطار» is written as bw, and the old «إطار رفيع» never again.
        assertTrue("\"bw\":4" in text); assertFalse("\"border\"" in text)
    }

    /** «سمك الإطار» replaced «إطار رفيع»: an old look keeps its thin line, as 1 point. */
    @Test fun theOldThinBorderIsOnePoint() {
        fun bw(style: String) = WidgetStyles.parse("""{"times":{"style":$style}}""").getValue("times").style.bw
        assertEquals(1, bw("""{"border":true}"""))
        assertEquals(0, bw("""{"border":false}"""))
        assertEquals(0, bw("""{}"""))
        assertEquals(3, bw("""{"border":true,"bw":3}"""), "a saved bw wins")
        assertEquals(0, bw("""{"border":true,"bw":0}"""))
        assertEquals(6, bw("""{"bw":40}""")); assertEquals(0, bw("""{"bw":-2}""")); assertEquals(2, bw("""{"bw":2.4}"""))
        assertEquals(0, bw("""{"bw":"wide"}""")); assertEquals(0, bw("""{"bw":null}"""))
        assertEquals(WidgetStyle(), WidgetStyles.parse("""{"times":{"style":{"border":false}}}""").getValue("times").style)
        assertEquals(6, WidgetStyle(bw = 9).checked().bw); assertEquals(0, WidgetStyle(bw = -1).checked().bw)
        val again = WidgetStyles.encode(WidgetStyles.parse("""{"times":{"style":{"border":true}}}"""))
        assertTrue("\"bw\":1" in again); assertFalse("border" in again)
    }

    @Test fun aDamagedLookFallsBackToTheDefaults() {
        val parsed = WidgetStyles.parse(
            """{"times":{"style":{"bg":"mars","op":400,"solid":"green","radius":2,"size":300,"dig":"x","mks":"dotted","mk":"#zzzzzz"},"content":{"cd":false}},
               "next":"broken","ring":{"style":{"acc":"#8fd3a8"},"extra":1}}""",
        )
        val times = parsed.getValue("times")
        assertEquals(WidgetStyle(op = 100, radius = 6, size = 118), times.style)
        assertEquals(mapOf("cd" to false), times.content)
        assertNull(parsed["next"], "a broken kind is left out, the others are kept")
        assertEquals("#8FD3A8", parsed.getValue("ring").style.acc)
    }

    @Test fun theBackgroundCouplesTheParts() {
        val clear = WidgetStyle().withBackground("clear")
        assertEquals("none", clear.parts)
        val back = clear.copy(op = 5).withBackground("glass")
        assertEquals("fill", back.parts); assertEquals(60, back.op)
        assertEquals("line", WidgetStyle(parts = "line").withBackground("tint").parts)
    }

    @Test fun onlyWhatDiffersCountsAsChanged() {
        assertTrue(WidgetLook(content = mapOf("hijri" to false, "cd" to true)).isDefault(times))
        assertFalse(WidgetLook(content = mapOf("hijri" to true)).isDefault(times))
        assertFalse(WidgetLook(WidgetStyle(radius = 20)).isDefault(times))
        assertEquals(times.parts.map { true }, times.parts.map { WidgetLook().allParts(times).shows(it) })
    }

    // The catalogue

    @Test fun theCatalogueHasItsTwentyThreeWidgets() {
        assertEquals(23, WidgetCatalog.ALL.size)
        assertEquals(23, WidgetCatalog.ALL.map { it.kind }.toSet().size)
        // Phase 2: every one of them is styled; none says «قريبًا».
        assertEquals(WidgetCatalog.ALL, WidgetCatalog.ALL.filter { it.styled })
        assertEquals(listOf(8, 4, 6, 2, 3), WidgetCategory.entries.map { c -> WidgetCatalog.ALL.count { it.category == c } })
        for (entry in WidgetCatalog.ALL) for (part in entry.parts) part.needs?.let { assertTrue(entry.part(it) != null, "${entry.id}.${part.id}") }
        assertEquals("DAILY_SUMMARY", WidgetCatalog.of("summary")!!.kind); assertEquals("summary", WidgetCatalog.ofKind("DAILY_SUMMARY")!!.id)
    }

    /** SPEC-ALL §4.8: what each widget shows at the defaults. */
    @Test fun theRelevanceTablePerWidget() {
        val optional = listOf(WidgetControl.DIG, WidgetControl.H24, WidgetControl.ACC, WidgetControl.PARTS, WidgetControl.OP, WidgetControl.RADIUS,
            WidgetControl.MK, WidgetControl.MKS, WidgetControl.CG)
        val table = mapOf(
            "next" to "110111000", "ring" to "001011000", "approved" to "110111000", "times" to "110111111", "list" to "110111110",
            "tidy" to "111111001", "count" to "110111110", "summary" to "111111110",
            "resume" to "101111000", "khatma" to "101111000", "wird" to "101111000", "acount" to "101111000", "acountm" to "101111000",
            "listen" to "101111000", "hijri" to "101111000", "verse" to "100001000",
            "adhkar" to "001111000", "listens" to "001111000", "qibla" to "001111000", "panel" to "001111000", "dua" to "000011000", "name" to "000001000", "hadith" to "000001000",
        )
        assertEquals(WidgetCatalog.ALL.map { it.id }.toSet(), table.keys)
        for (entry in WidgetCatalog.ALL) {
            val shown = optional.joinToString("") { if (entry.shows(it, WidgetLook())) "1" else "0" }
            assertEquals(table[entry.id], shown, entry.id)
            assertEquals(entry.id !in WidgetCatalog.ON_PHOTO, entry.shows(WidgetControl.BG, WidgetLook()), "a photo is over the ground")
            for (always in listOf(WidgetControl.TXT, WidgetControl.TSH, WidgetControl.FONT, WidgetControl.SIZE)) assertTrue(entry.shows(always, WidgetLook()))
            assertFalse(entry.shows(WidgetControl.SOLID, WidgetLook())); assertTrue(entry.shows(WidgetControl.BW, WidgetLook()), "«سمك الإطار» always shows")
        }
    }

    /** D268: without its photo «اسم اليوم» has a ground to choose, and its verse takes its place with it. */
    @Test fun theNameWithoutItsPhotoHasAGround() {
        val name = WidgetCatalog.of(WidgetCatalog.NAME)!!
        val plain = WidgetLook(WidgetStyle(bg = "solid"), mapOf("photo" to false))
        for (control in listOf(WidgetControl.BG, WidgetControl.OP, WidgetControl.SOLID)) { assertTrue(name.shows(control, plain)); assertFalse(name.shows(control, plain.with("photo", true))) }
        assertFalse(WidgetLook(content = mapOf("verse" to false)).drawn(name, "place"))
    }

    @Test fun controlsComeAndGoWithTheLook() {
        fun shows(control: WidgetControl, style: WidgetStyle, content: Map<String, Boolean> = emptyMap()) = times.shows(control, WidgetLook(style, content))
        val clear = WidgetStyle().withBackground("clear")
        assertFalse(shows(WidgetControl.OP, clear)); assertTrue(shows(WidgetControl.BW, clear))
        assertFalse(shows(WidgetControl.RADIUS, clear), "no ground and no boxes")
        assertTrue(shows(WidgetControl.RADIUS, clear.copy(bw = 1)), "the frame's corners")
        assertFalse(shows(WidgetControl.RADIUS, clear.copy(bw = 0)))
        assertFalse(shows(WidgetControl.MKS, clear)); assertFalse(shows(WidgetControl.CG, clear))
        assertTrue(shows(WidgetControl.MK, clear))
        for (bg in WidgetStyle.BACKGROUNDS) for (op in listOf(0, 34, 35, 100)) assertTrue(shows(WidgetControl.BW, WidgetStyle(bg = bg, op = op)), "$bg $op")
        assertTrue(shows(WidgetControl.SOLID, WidgetStyle(bg = "solid")))
        assertFalse(shows(WidgetControl.CG, WidgetStyle(parts = "line")))
        assertFalse(shows(WidgetControl.MK, WidgetStyle(), mapOf("mark" to false)), "no mark, nothing to colour")
        val count = WidgetCatalog.of("count")!!
        assertFalse(count.shows(WidgetControl.MK, WidgetLook(content = mapOf("table" to false))), "the mark sits in the table")
    }

    @Test fun tilesFollowThePartTheySitIn() {
        val tidy = WidgetCatalog.of("tidy")!!
        val off = WidgetLook(content = mapOf("others" to false))
        assertEquals(listOf("icons", "pnames", "ptimes", "sun", "fade"), tidy.parts.filter { !tidy.showsTile(it, off) }.map { it.id })
        assertTrue(tidy.parts.all { tidy.showsTile(it, WidgetLook()) })
        assertFalse(off.drawn(tidy, "pnames")); assertTrue(WidgetLook().drawn(tidy, "pnames"))
    }

    /** SPEC-ALL §3, items 9–21: the parts of the thirteen of phase 2, in tile order, and the part each sits in. */
    @Test fun thePartsOfTheThirteen() {
        fun parts(id: String) = WidgetCatalog.of(id)!!.parts.joinToString(" ") { part ->
            part.id + (if (part.on) "" else "-") + (part.needs?.let { "<$it" } ?: "")
        }
        assertEquals("title surah page bar btn", parts("resume"))
        assertEquals("title pct juz left", parts("khatma"))
        assertEquals("title photo ref text share-", parts("verse"))
        assertEquals("title photo", parts("hadith"))
        assertEquals("title date quran adhkar check<quran btn<adhkar", parts("wird"))
        assertEquals("title name time btn", parts("adhkar"))
        assertEquals("title step text arrows count goal<count", parts("acount"))
        assertEquals("title step text count goal<count", parts("acountm"))
        assertEquals("title text src", parts("dua"))
        assertEquals("title status photo surah reciter bar times controls fav", parts("listen"))
        assertEquals("photo play surah reciter bar", parts("listens"))
        assertEquals("band day weekday greg occ", parts("hijri"))
        assertEquals("title city compass label", parts("qibla"))
        assertEquals("title logo text btn", parts("panel"))
        // Only «زر المشاركة» starts off, so «أعِد كل الأجزاء» shows on opening «آية اليوم» and nowhere else of the thirteen.
        val thirteen = listOf("resume", "khatma", "verse", "wird", "adhkar", "acount", "acountm", "dua", "listen", "listens", "hijri", "qibla", "panel")
        assertEquals(listOf("verse"), thirteen.filter { id -> WidgetCatalog.of(id)!!.parts.any { !it.on } })
        val wird = WidgetCatalog.of("wird")!!
        assertEquals(listOf("check"), wird.parts.filter { !wird.showsTile(it, WidgetLook(content = mapOf("quran" to false))) }.map { it.id })
        val counter = WidgetCatalog.of("acount")!!
        assertFalse(WidgetLook(content = mapOf("count" to false)).drawn(counter, "goal"), "the goal sits in the circle")
    }

    @Test fun theThirteenFollowTheLookAsThePrayerWidgetsDo() {
        val clear = WidgetLook(WidgetStyle().withBackground("clear"))
        for (id in listOf("resume", "khatma", "wird", "acount", "acountm", "listen", "hijri", "adhkar", "listens", "qibla", "panel")) {
            val entry = WidgetCatalog.of(id)!!
            assertFalse(entry.shows(WidgetControl.OP, clear), id); assertTrue(entry.shows(WidgetControl.BW, clear), id)
            assertFalse(entry.shows(WidgetControl.RADIUS, clear), "$id: no ground and «نص فقط»")
            assertTrue(entry.shows(WidgetControl.RADIUS, WidgetLook(WidgetStyle(bg = "clear", parts = "line"))), "$id: its boxes are round")
            assertTrue(entry.shows(WidgetControl.ACC, clear), id)
            assertFalse(entry.shows(WidgetControl.H24, WidgetLook()), "$id shows no clock")
        }
        for (id in listOf("verse", "dua")) {
            val entry = WidgetCatalog.of(id)!!
            assertFalse(entry.shows(WidgetControl.RADIUS, clear), "$id has no boxes")
            assertFalse(entry.shows(WidgetControl.PARTS, WidgetLook()), id)
            assertTrue(entry.shows(WidgetControl.RADIUS, WidgetLook(clear.style.copy(bw = 2))), "$id: the frame is round")
        }
        assertTrue(WidgetCatalog.of("verse")!!.shows(WidgetControl.DIG, WidgetLook()), "the verse's number")
        assertFalse(WidgetCatalog.of("dua")!!.shows(WidgetControl.DIG, WidgetLook()))
    }

    /** D293: a look of «آية اليوم» from before its photo keeps its ground; what was changed of WAQAR's own is the frame. */
    @Test fun theVerseSavedBeforeItsPhoto() {
        val verse = WidgetCatalog.of(WidgetCatalog.VERSE)!!
        fun saved(json: String) = WidgetStyles.parse("""{"verse":$json}""").getValue("verse")
        assertTrue(WidgetLook().drawn(verse, "photo"), "the photo is what WAQAR draws")
        saved("""{"style":{"bg":"solid","solid":"#234F40"}}""").let { assertEquals("solid", it.style.bg); assertFalse(it.drawn(verse, "photo")) }
        saved("""{"style":{"base":"waqar","bg":"waqar","font":"kufi"},"content":{"ref":false}}""").let {
            assertEquals("frame", it.style.bg); assertEquals("kufi", it.style.font); assertFalse(it.isWaqars)
            assertFalse(it.drawn(verse, "photo")); assertFalse(it.drawn(verse, "ref"))
        }
        val kept = WidgetStyles.with("", "verse", WidgetLook(WidgetStyle(size = 110)))
        assertTrue(WidgetStyles.parse(kept).getValue("verse").drawn(verse, "photo"), "a photo look saved now stays one")
    }

    @Test fun theLooksOfTheWidgetsOnAPhoto() {
        for (entry in WidgetCatalog.ALL) {
            val all = WidgetReady.all(entry)
            assertEquals(entry.id in WidgetCatalog.ON_PHOTO, WidgetReady.FRAME in all && WidgetReady.CLEAR in all, entry.id)
            for (ready in all) assertEquals(ready, WidgetReady.of(entry, WidgetStyles.parse(WidgetStyles.with("", entry.id, ready.look(entry))).getValue(entry.id)), entry.id)
        }
        assertEquals(listOf("summary", "list", "ring"), WidgetCatalog.ALL.take(3).map { it.id }, "the owner's main three")
    }

    // Undo

    @Test fun undoGoesBackStepByStepUpToFifty() {
        val history = UndoHistory<Int>()
        history.reset(0)
        assertFalse(history.canUndo); assertNull(history.undo())
        for (i in 1..60) history.record(i)
        history.record(60)
        var back = 0
        while (history.canUndo) { history.undo(); back++ }
        assertEquals(50, back, "fifty steps, and the same state twice counts once")
        history.reset(5); history.record(6); history.record(7)
        assertEquals(6, history.undo()); assertEquals(5, history.undo()); assertNull(history.undo())
        history.record(8)
        assertEquals(5, history.undo(), "after an undo the next change goes on from there")
    }

    // Digits

    @Test fun theWidgetsOwnDigitsAndClock() {
        assertEquals("٣:٢٧ م", Arabic.indicDigits("3:27 م"))
        assertEquals("١٠٠%", Arabic.indicDigits("100%"))
        val riyadh = ZoneId.of("Asia/Riyadh")
        assertEquals("15:27", Arabic.clock24(Instant.parse("2026-10-23T12:27:00Z"), riyadh))
        assertEquals("4:05", Arabic.clock24(Instant.parse("2026-10-23T01:05:00Z"), riyadh))
    }
}
