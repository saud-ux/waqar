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
            listOf("sky", 92, "#234F40", 24, false, "#D7C49E", "auto", "waqar", 100, "en", "12", "sec", "", "line", "plain", "fill", "auto"),
            listOf(base.bg, base.op, base.solid, base.radius, base.border, base.acc, base.txt, base.font, base.size, base.dig, base.h24, base.cd,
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
            mk = "#F5C451", mks = "thick", cg = "sky", parts = "line", tsh = "on", txt = "w", border = true), mapOf("hijri" to true, "cd" to false))
        val text = WidgetStyles.encode(mapOf("times" to look, "next" to WidgetLook()))
        assertEquals(mapOf("times" to look, "next" to WidgetLook()), WidgetStyles.parse(text))
        val again = WidgetStyles.with(text, "next", look.copy(content = emptyMap()))
        assertEquals(look.copy(content = emptyMap()), WidgetStyles.parse(again)["next"])
        assertEquals(look, WidgetStyles.parse(again)["times"], "the other kinds are kept")
        // «تراجع» back to nothing saved.
        val without = WidgetStyles.without(again, "next")
        assertEquals(setOf("times"), WidgetStyles.parse(without).keys)
        assertEquals(without, WidgetStyles.without(without, "next"))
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
        assertEquals("none", clear.parts); assertTrue(clear.showsBorder)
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

    @Test fun theCatalogueHasTheTwentyOneWidgets() {
        assertEquals(21, WidgetCatalog.ALL.size)
        assertEquals(21, WidgetCatalog.ALL.map { it.kind }.toSet().size)
        assertEquals(listOf("next", "ring", "approved", "times", "list", "tidy", "count", "summary"), WidgetCatalog.ALL.filter { it.styled }.map { it.id })
        assertEquals(listOf(8, 4, 4, 2, 3), WidgetCategory.entries.map { c -> WidgetCatalog.ALL.count { it.category == c } })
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
            "listen" to "101111000", "hijri" to "101111000", "verse" to "100011000",
            "adhkar" to "001111000", "listens" to "001111000", "qibla" to "001111000", "panel" to "001111000", "dua" to "000011000",
        )
        assertEquals(WidgetCatalog.ALL.map { it.id }.toSet(), table.keys)
        for (entry in WidgetCatalog.ALL) {
            val shown = optional.joinToString("") { if (entry.shows(it, WidgetLook())) "1" else "0" }
            assertEquals(table[entry.id], shown, entry.id)
            for (always in listOf(WidgetControl.BG, WidgetControl.TXT, WidgetControl.TSH, WidgetControl.FONT, WidgetControl.SIZE)) assertTrue(entry.shows(always, WidgetLook()))
            assertFalse(entry.shows(WidgetControl.SOLID, WidgetLook())); assertFalse(entry.shows(WidgetControl.BORDER, WidgetLook()))
        }
    }

    @Test fun controlsComeAndGoWithTheLook() {
        fun shows(control: WidgetControl, style: WidgetStyle, content: Map<String, Boolean> = emptyMap()) = times.shows(control, WidgetLook(style, content))
        val clear = WidgetStyle().withBackground("clear")
        assertFalse(shows(WidgetControl.OP, clear)); assertTrue(shows(WidgetControl.BORDER, clear))
        assertFalse(shows(WidgetControl.RADIUS, clear), "no ground and no boxes")
        assertTrue(shows(WidgetControl.RADIUS, clear.copy(border = true)))
        assertFalse(shows(WidgetControl.MKS, clear)); assertFalse(shows(WidgetControl.CG, clear))
        assertTrue(shows(WidgetControl.MK, clear))
        assertTrue(shows(WidgetControl.BORDER, WidgetStyle(op = 34))); assertFalse(shows(WidgetControl.BORDER, WidgetStyle(op = 35)))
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
