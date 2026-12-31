package com.saudux.waqar

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Intent
import android.graphics.Bitmap
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.WidgetAdhkarCount
import com.saudux.waqar.core.WidgetCatalog
import com.saudux.waqar.core.WidgetControl
import com.saudux.waqar.core.WidgetDay
import com.saudux.waqar.core.WidgetEntry
import com.saudux.waqar.core.WidgetLook
import com.saudux.waqar.core.WidgetSize
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.WidgetStyle
import com.saudux.waqar.core.WidgetReady
import com.saudux.waqar.core.waqarLook
import com.saudux.waqar.core.WidgetStyles
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.more.WidgetEditorScreen
import com.saudux.waqar.ui.more.WidgetsScreen
import com.saudux.waqar.widget.KhatmaWidget
import com.saudux.waqar.widget.PrayerTimesWidget
import com.saudux.waqar.widget.WidgetEditActivity
import com.saudux.waqar.widget.WidgetExtras
import com.saudux.waqar.widget.WidgetKind
import com.saudux.waqar.widget.WidgetListening
import com.saudux.waqar.widget.WidgetLooks
import com.saudux.waqar.widget.WidgetPicture
import com.saudux.waqar.widget.drawWidget
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.Robolectric
import org.robolectric.Shadows.shadowOf

/** D260 «الويدجت»: the 21 widgets in their saved looks, the hub, the editor and «تعديل الويدجت». */
class StyledWidgetsTest : Shots() {
    private val riyadh = ZoneId.of("Asia/Riyadh")
    private val small = DpSize(158.dp, 158.dp)
    private val medium = DpSize(338.dp, 158.dp)
    private val large = DpSize(338.dp, 354.dp)

    /** The app's own snapshot, with round times on Friday 23 October 2026 and the day after. */
    private val snapshot by lazy {
        val saved = WidgetSnapshot.parse(app.prefs.widgetSnapshot.value)!!
        fun LocalDate.at(time: LocalTime) = atTime(time).atZone(riyadh).toInstant().toEpochMilli()
        fun day(date: LocalDate) = WidgetDay(date.toString(), Prayer.entries.zip(listOf(LocalTime.of(4, 43), LocalTime.of(11, 38), LocalTime.of(14, 56),
            LocalTime.of(17, 21), LocalTime.of(18, 51))).associate { (p, t) -> p to date.at(t) }, date.at(LocalTime.of(6, 0)))
        val friday = LocalDate.of(2026, 10, 23)
        saved.copy(days = listOf(day(friday), day(friday.plusDays(1))), khatmaPages = 147,
            dailyTexts = saved.dailyTexts.take(2).mapIndexed { i, t -> t.copy(localDay = friday.plusDays(i.toLong()).toString()) })
    }
    /** After Dhuhr: Fajr and Dhuhr have gone (they fade), Asr is coming at 2:56 (12 and 24 hours differ). */
    private val afternoon = LocalDate.of(2026, 10, 23).atTime(13, 10).atZone(riyadh).toInstant()

    /** The names' first day, اللطيف: October's name is one from the Sunnah, with no verse to show. */
    private fun momentOf(entry: WidgetEntry) = if (entry.id == WidgetCatalog.NAME) LocalDate.of(2026, 12, 28).atTime(9, 0).atZone(riyadh).toInstant() else afternoon

    private val styled = WidgetCatalog.ALL.filter { it.styled }
    private fun kind(entry: WidgetEntry) = WidgetLooks.kind(entry)!!
    private fun size(entry: WidgetEntry) = when (entry.size) { WidgetSize.SMALL -> small; WidgetSize.MEDIUM -> medium; WidgetSize.LARGE -> large }

    /** Maher reciting Yusuf, 500 of 1600 seconds in, and Riyadh's bearing to the Kaaba: each kind shows all it can. */
    private val playing = WidgetListening("maher_almuaiqly", "ماهر المعيقلي", 12, "يوسف", true, true, 500.0, 1600.0,
        listOf(18 to "الكهف", 36 to "يس", 67 to "الملك"), afternoon.toEpochMilli(), afternoon.plusSeconds(1100))
    private fun extrasOf(kind: WidgetKind) = when (kind) {
        WidgetKind.LISTENING, WidgetKind.LISTENING_SMALL -> WidgetExtras(listening = playing)
        WidgetKind.QIBLA -> WidgetExtras(qibla = 244.0)
        else -> WidgetExtras.read(app, kind)
    }

    private fun draw(
        entry: WidgetEntry, look: WidgetLook?, dark: Boolean = false, now: Instant = momentOf(entry), scale: Float = 1f, at: DpSize = size(entry),
        extras: WidgetExtras = extrasOf(kind(entry)),
    ): WidgetPicture = drawWidget(app, kind(entry), snapshot, now, at, dark, scale, extras = extras, look = look)

    private fun same(a: WidgetPicture, b: WidgetPicture) = a.bitmap.sameAs(b.bitmap) && a.times == b.times

    private fun save(bitmap: Bitmap, path: String) =
        File(path).apply { parentFile!!.mkdirs() }.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }

    /** D268: «اسم اليوم» as «الويدجت» changes it. */
    @Test fun theNameOfTheDayTakesItsLook() {
        val entry = WidgetCatalog.of("name")!!
        val looks = listOf(
            "start" to WidgetLook(), "big-kufi" to WidgetLook(WidgetStyle(size = 118, font = "kufi", bw = 2)),
            "no-verse" to WidgetLook(content = mapOf("verse" to false)), "no-place" to WidgetLook(content = mapOf("place" to false, "title" to false)),
            "ivory" to WidgetLook(WidgetStyle(bg = "solid", solid = "#F8F6EF", op = 100), mapOf("photo" to false)),
            "green" to WidgetLook(WidgetStyle(bg = "solid", solid = "#234F40", op = 100, size = 110), mapOf("photo" to false)),
        )
        for ((label, look) in looks) for ((name, at) in listOf("small" to DpSize(158.dp, 158.dp), "medium" to medium, "large" to DpSize(338.dp, 354.dp))) {
            val drawn = draw(entry, look, at = at, scale = 2f)
            save(drawn.bitmap, "build/shots/widgets/name-look-$label-$name.png")
            val parts = drawn.parts.map { it.id }.toSet()
            assertEquals("$label $name", look.drawn(entry, "photo"), "photo" in parts)
            assertEquals("$label $name", look.drawn(entry, "title"), "title" in parts)
            if (name != "small") assertEquals("$label $name", look.drawn(entry, "verse"), "verse" in parts)
            assertTrue("$label $name", parts.all { entry.part(it) != null })
        }
    }

    /** D293: every ready look of the three widgets on a photo, in every size. */
    @Test fun theWidgetsOnAPhotoInEveryLook() {
        for (id in WidgetCatalog.ON_PHOTO) for ((name, at) in listOf("small" to small, "medium" to medium, "large" to large)) {
            val entry = WidgetCatalog.of(id)!!
            save(draw(entry, null, at = at, scale = 2f).bitmap, "build/shots/widgets/photo-$id-waqar-$name.png")
            for (ready in com.saudux.waqar.core.WidgetReady.all(entry)) save(draw(entry, ready.look(entry), at = at, scale = 2f).bitmap, "build/shots/widgets/photo-$id-${ready.id}-$name.png")
        }
    }

    /** D270 (owner: «يدخلني التعديل على ثيم وقار نفسه»): «تعديل» on «تصميم وقار» starts from the very same picture. */
    @Test fun editingStartsFromWaqarsOwnPicture() {
        for (entry in WidgetCatalog.ALL) for (dark in listOf(false, true)) {
            val own = draw(entry, entry.waqarLook(), dark)
            // The name's edited look keeps the same corners as every styled one.
            val before = draw(entry, null, dark)
            if (entry.id !in WidgetCatalog.ON_PHOTO) assertTrue("${entry.id} $dark", same(before, own))
            for (part in own.parts) assertTrue("${entry.id}.${part.id}", entry.of(entry.waqarLook()).part(part.id) != null)
        }
    }

    /** Every part of WAQAR's own drawing can go, and what is changed keeps the drawing. */
    @Test fun waqarsOwnPictureIsChanged() {
        for (entry in WidgetCatalog.ALL) {
            val start = entry.waqarLook()
            val shown = entry.of(start)
            val whole = draw(entry, start)
            for (part in shown.parts) if (entry.waqar != null) assertFalse("${entry.id}.${part.id}", same(whole, draw(entry, start.with(part.id, false))))
            if (entry.waqar == null) continue
            val none = shown.parts.fold(start) { look, part -> look.with(part.id, false) }
            for ((name, look) in listOf(
                "none" to none, "small" to start.copy(style = start.style.copy(size = 85)), "large" to start.copy(style = start.style.copy(size = 104)),
                "kufi" to start.copy(style = start.style.copy(font = "kufi", dig = "ar", h24 = "24", bw = 3)),
                "green" to start.copy(style = start.style.copy(bg = "solid", solid = "#234F40")), "sand" to start.copy(style = start.style.copy(bg = "solid", solid = "#D7C49E", font = "plex")),
            )) save(draw(entry, look, scale = 2f).bitmap, "build/shots/widgets/own-${entry.id}-$name.png")
        }
    }

    // Nothing saved draws exactly what was drawn before

    @Test fun aKindWithNothingSavedIsDrawnAsBefore() {
        // Phase 2: all 21 are styled.
        assertEquals(23, styled.size)
        assertEquals(WidgetKind.entries.size, WidgetCatalog.ALL.mapNotNull { WidgetLooks.kind(it) }.toSet().size)
        // Another kind's look changes nothing for the others: every one of them, at every size it has, in both looks,
        // is the very picture drawn without the page.
        WidgetLooks.save(app, WidgetCatalog.of("times")!!, WidgetLook(WidgetStyle(bg = "solid")))
        for (entry in styled - WidgetCatalog.of("times")!!) for (dark in listOf(false, true)) {
            assertNull(entry.id, WidgetLooks.of(app, kind(entry)))
            val sizes = listOfNotNull(size(entry), medium.takeIf { kind(entry).wide != null && size(entry) != medium })
            for (at in sizes) assertTrue("${entry.id} $at", same(draw(entry, null, dark, at = at), draw(entry, WidgetLooks.of(app, kind(entry)), dark, at = at)))
        }
        // A look saved for one of the thirteen of phase 2 draws it styled now, and only it.
        val verse = WidgetCatalog.of("verse")!!
        WidgetLooks.save(app, verse, WidgetLook(WidgetStyle(bg = "glass"), mapOf("photo" to false)))
        assertEquals(WidgetLook(WidgetStyle(bg = "glass"), mapOf("photo" to false)), WidgetLooks.of(app, WidgetKind.DAILY_VERSE))
        assertFalse(same(draw(verse, null), draw(verse, WidgetLooks.of(app, WidgetKind.DAILY_VERSE))))
        assertEquals(WidgetLook(WidgetStyle(bg = "solid")), WidgetLooks.of(app, WidgetKind.PRAYER_TIMES))
        assertNull(WidgetLooks.of(app, WidgetKind.KHATMA))
    }

    @Test fun aDamagedSaveDrawsAsBefore() {
        app.prefs.widgetStyles.value = "{not json"
        for (entry in styled) assertNull(WidgetLooks.of(app, kind(entry)))
    }

    // Every control the editor shows changes the widget

    private fun changes(control: WidgetControl, s: WidgetStyle): List<WidgetStyle> = when (control) {
        WidgetControl.BG -> listOf(s.withBackground("tint"), s.withBackground("clear"), s.withBackground("glass"), s.withBackground("solid"))
        WidgetControl.PARTS -> listOf(s.copy(parts = "line"), s.copy(parts = "none"))
        WidgetControl.OP -> listOf(s.copy(op = 40))
        WidgetControl.SOLID -> listOf(s.copy(solid = "#6B3A3A"))
        WidgetControl.RADIUS -> listOf(s.copy(radius = 8))
        WidgetControl.BW -> listOf(s.copy(bw = if (s.bw > 0) 0 else 1), s.copy(bw = 6))
        WidgetControl.ACC -> listOf(s.copy(acc = "#7FB8F0"))
        WidgetControl.CG -> listOf(s.copy(cg = "sky"))
        WidgetControl.MK -> listOf(s.copy(mk = "#F2A7B8"))
        WidgetControl.MKS -> listOf(s.copy(mks = "thick"), s.copy(mks = "fill"))
        WidgetControl.TXT -> listOf(s.copy(txt = "d"))
        WidgetControl.TSH -> listOf(s.copy(tsh = "on"))
        WidgetControl.FONT -> listOf(s.copy(font = "kufi"), s.copy(font = "plex"))
        WidgetControl.SIZE -> listOf(s.copy(size = 115))
        WidgetControl.DIG -> listOf(s.copy(dig = "ar"))
        WidgetControl.H24 -> listOf(s.copy(h24 = "24"))
    }

    @Test fun everyControlTheEditorShowsChangesTheWidget() {
        val starts = listOf(WidgetStyle(), WidgetStyle(bg = "clear", parts = "none"), WidgetStyle(bg = "solid", op = 30))
        val dull = mutableListOf<String>()
        for (entry in styled) for (start in starts) {
            val look = WidgetLook(start)
            val before = draw(entry, look)
            for (control in WidgetControl.entries) if (entry.shows(control, look)) for (style in changes(control, start)) {
                if (style == start) continue
                // «تلقائي» already shadows the text on a clear ground, so there «دائمًا» is the same picture and «بدون»
                // is the one that differs.
                if (control == WidgetControl.TSH && same(before, draw(entry, look.copy(style = style)))) {
                    if (same(before, draw(entry, look.copy(style = start.copy(tsh = "off"))))) dull += "${entry.id} $control on and off"
                    continue
                }
                if (same(before, draw(entry, look.copy(style = style)))) dull += "${entry.id} $control $style"
            }
        }
        assertEquals(emptyList<String>(), dull)
    }

    @Test fun everyTileTurnsItsPartOffAndOn() {
        val dull = mutableListOf<String>()
        for (entry in styled) {
            val all = WidgetLook().allParts(entry)
            val before = draw(entry, all)
            for (part in entry.parts) if (entry.showsTile(part, all) && same(before, draw(entry, all.with(part.id, false)))) dull += "${entry.id} ${part.id}"
        }
        assertEquals(emptyList<String>(), dull)
        // «التاريخ الهجري» starts off.
        val times = WidgetCatalog.of("times")!!
        assertFalse(same(draw(times, WidgetLook()), draw(times, WidgetLook().with("hijri", true))))
    }

    @Test fun eachPartIsWhereItIsDrawn() {
        for (entry in styled) {
            val picture = draw(entry, WidgetLook().allParts(entry))
            val ids = picture.parts.map { it.id }.toSet()
            assertEquals(entry.id, emptySet<String>(), ids - entry.parts.map { it.id }.toSet())
            for (box in picture.parts) assertTrue("${entry.id} ${box.id}", box.box.width() > 0 && box.box.height() > 0)
        }
    }

    // Pictures

    @Test fun styleShotsOfTheTwentyOneInBothLooks() {
        val looks = listOf(
            "default" to WidgetStyle(), "clear" to WidgetStyle().withBackground("clear"), "glass" to WidgetStyle(bg = "glass", op = 35, bw = 1),
            "night" to WidgetStyle(bg = "solid", solid = "#10161F", op = 100, acc = "#7FB8F0", radius = 20), "line" to WidgetStyle(bg = "clear", parts = "line"),
            "sand" to WidgetStyle(bg = "solid", solid = "#F8F6EF", txt = "auto", acc = "#234F40", mks = "fill", cg = "sky", font = "kufi", size = 110, dig = "ar", h24 = "24"),
        )
        for (entry in styled) for ((name, style) in looks) for (dark in listOf(false, true)) {
            val picture = draw(entry, WidgetLook(style), dark, scale = 2f)
            save(picture.bitmap, "build/shots/widgets/styled-${entry.id}-$name-${if (dark) "dark" else "light"}.png")
        }
        // The medium size of «دعاء اليوم» and «من وقار» in the same look as their small one.
        for (id in listOf("dua", "panel")) for ((name, style) in looks.take(3)) {
            val picture = draw(WidgetCatalog.of(id)!!, WidgetLook(style), scale = 2f, at = medium)
            save(picture.bitmap, "build/shots/widgets/styled-$id-medium-$name.png")
        }
        // «سمك الإطار» at 3 on a few kinds, on a ground and on none.
        for (id in listOf("next", "times", "ring", "verse", "listen", "panel")) for ((name, style) in listOf(
            "sky" to WidgetStyle(bw = 3), "clear" to WidgetStyle().withBackground("clear").copy(bw = 3), "sand" to WidgetStyle(bg = "solid", solid = "#F8F6EF", radius = 12, bw = 3),
        )) {
            val entry = WidgetCatalog.of(id)!!
            val picture = draw(entry, WidgetLook(style), scale = 2f)
            assertFalse("$id $name", same(draw(entry, WidgetLook(style.copy(bw = 0)), scale = 2f), picture))
            save(picture.bitmap, "build/shots/widgets/styled-$id-bw3-$name.png")
        }
    }

    // What can be tapped keeps working

    @Test fun theButtonsOfAStyledWidgetStillAct() {
        fun actions(id: String, look: WidgetLook = WidgetLook()) = WidgetCatalog.of(id)!!.let { entry -> draw(entry, look).taps.map { it.action } }
        // The counter counts and moves on the widget; hiding the arrows leaves the count.
        val adhkar = WidgetCatalog.of("acount")!!
        assertEquals(listOf("adhkar:count", "adhkar:move:-1", "adhkar:move:1"), actions("acount"))
        assertEquals(listOf("adhkar:count"), actions("acount", WidgetLook().with("arrows", false)))
        assertEquals(listOf("adhkar:move:-1", "adhkar:move:1"), actions("acount", WidgetLook().with("count", false)))
        assertEquals(listOf("adhkar:count"), actions("acountm"))
        // All five said: «أكملها في وقار» opens them.
        val done = WidgetExtras(kotlinx.serialization.json.Json.encodeToString(WidgetAdhkarCount.serializer(), WidgetAdhkarCount("morning/2026-10-23", listOf(0, 0, 0, 0, 0), 0)))
        val finished = draw(adhkar, WidgetLook(), extras = done)
        assertTrue(finished.description, "تقبّل الله" in finished.description)
        assertEquals("waqar://adhkar/morning", finished.taps.single().link.url)
        // The recitation plays and pauses, goes to the surah before and after, and plays a favourite.
        val favourites = listOf(18, 36, 67).map { "listen:surah:$it" }
        assertEquals(favourites + listOf("listen:toggle", "listen:surah:13", "listen:surah:11"), actions("listen"))
        assertEquals(favourites, actions("listen", WidgetLook().with("controls", false)))
        assertEquals(listOf("listen:toggle", "listen:surah:13", "listen:surah:11"), actions("listen", WidgetLook().with("fav", false)))
        assertEquals(listOf("listen:toggle"), actions("listens"))
        assertEquals(emptyList<String?>(), actions("listens", WidgetLook().with("play", false)))
        // «شارك» hands the verse of the day to the phone's share sheet; it is off until it is turned on.
        val verse = WidgetCatalog.of("verse")!!
        assertTrue(draw(verse, WidgetLook()).taps.isEmpty())
        val share = draw(verse, WidgetLook().with("share", true)).taps.single()
        assertTrue(share.share!!.startsWith(snapshot.dailyTexts[0].verse))
        // The others open their place with a tap anywhere, as before.
        for (id in listOf("resume", "khatma", "adhkar", "dua", "hijri", "qibla", "panel")) assertEquals(id, emptyList<String?>(), actions(id))
        assertEquals(listOf("waqar://quran/resume", "waqar://adhkar"), draw(WidgetCatalog.of("wird")!!, WidgetLook()).taps.map { it.link.url })
    }

    // The pages

    @Test fun theHubListsEveryWidgetAndOpensItsEditor() {
        shot("widgets-hub") { WidgetsScreen() }
        compose.onNodeWithText("الصلاة القادمة على شاشة القفل").assertExists()
        compose.onNodeWithText("المواقيت: شريط").performScrollTo().performClick()
        compose.waitForIdle()
        assertEquals(Screen.WidgetEditor("times"), router.stack(WaqarTab.HOME).last())
        compose.onNodeWithText("عدّاد الأذكار: متوسط").performScrollTo()
        again("widgets-hub-bottom")
    }

    /** D268: «اسم اليوم» is on the page, its photo comes off with a tile and then its ground can be chosen. */
    @Test fun theNameIsListedAndEdited() {
        shot("widgets-hub-name") { WidgetsScreen() }
        compose.onNodeWithText("اسم اليوم").performScrollTo()
        Thread.sleep(1500)
        again("widgets-hub-name")
        compose.onNodeWithText("اسم اليوم").performClick()
        assertEquals(Screen.WidgetEditor("name"), router.stack(WaqarTab.HOME).last())
    }

    @Test fun theNamesPhotoComesOff() {
        shot("widget-editor-name") { WidgetEditorScreen("name") }
        customize()
        compose.waitUntil(20_000) { compose.onAllNodesWithContentDescription("إخفاء عنوان الويدجت").fetchSemanticsNodes().isNotEmpty() }
        again("widget-editor-name")
        compose.onNodeWithText("الخلفية").assertDoesNotExist()
        compose.onNodeWithText("المحتوى").performClick()
        compose.onNodeWithText("صورة الاسم").performScrollTo().performClick()
        compose.waitForIdle()
        assertEquals(false, WidgetStyles.parse(app.prefs.widgetStyles.value)["name"]?.content?.get("photo"))
        compose.onNodeWithText("الشكل").performClick()
        compose.onNodeWithText("الخلفية").assertExists()
        Thread.sleep(800)
        again("widget-editor-name-plain")
    }

    private fun done() { compose.onNodeWithText("تم").performClick(); compose.waitForIdle() }
    /** The tools of a ready look, which has all of them. */
    private fun customizeSky() { compose.onNodeWithText("سماء الوقت").performScrollTo().performClick(); customize() }
    private fun customize() { compose.onNodeWithText("تعديل").performScrollTo().performClick(); compose.waitForIdle() }

    /** D269: «تصميم وقار» and the ready looks, and one's own kept while another is shown. */
    @Test fun aReadyLookAndBackToWaqarsKeepsOnesOwn() {
        fun now() = WidgetStyles.parse(app.prefs.widgetStyles.value)["times"]
        shot("widget-editor-looks") { WidgetEditorScreen("times") }
        Thread.sleep(1500); again("widget-editor-looks")
        compose.onNodeWithText("تصميم وقار").assertIsSelected()
        compose.onNodeWithText("تصميمي").assertDoesNotExist()
        customize()
        compose.onNodeWithText("الخط والأرقام").performClick()
        compose.onNodeWithText("كوفي").performScrollTo().performClick()
        val own = now()!!
        again("widget-editor-looks-edit")
        done()
        compose.onNodeWithText("عاجي").performScrollTo().performClick()
        compose.waitForIdle()
        assertEquals(WidgetReady.IVORY.look(WidgetCatalog.of("times")!!), now())
        Thread.sleep(1500); again("widget-editor-looks-ivory")
        compose.onNodeWithText("تصميم وقار").performScrollTo().performClick()
        compose.waitForIdle()
        assertNull(now())
        compose.onNodeWithText("تصميمي").performScrollTo().performClick()
        compose.waitForIdle()
        assertEquals(own, now())
        // Changing a ready look is kept in «تصميمي», and «تراجع» puts the one before back.
        compose.onNodeWithText("أخضر").performScrollTo().performClick()
        customize()
        compose.onNodeWithText("الخط والأرقام").performClick()
        compose.onNodeWithText("بسيط").performScrollTo().performClick()
        assertEquals("plex", WidgetLooks.mine(app, WidgetCatalog.of("times")!!)?.style?.font)
        compose.onNodeWithText("تراجع").performClick()
        assertEquals(own, WidgetLooks.mine(app, WidgetCatalog.of("times")!!))
        done()
        compose.onNodeWithText("أخضر").assertIsSelected()
        compose.onNodeWithText("تصميمي").performScrollTo().performClick()
        Thread.sleep(1500); again("widget-editor-looks-mine")
    }

    @Test fun theEditorKeepsEveryChangeAndUndoesIt() {
        val times = WidgetCatalog.of("times")!!
        shot("widget-editor-times") { WidgetEditorScreen("times") }
        compose.onNodeWithText("تراجع").assertDoesNotExist()
        compose.onNodeWithText("الخط والأرقام").assertDoesNotExist()
        customize()
        compose.onNodeWithText("الخط والأرقام").performClick()
        compose.onNodeWithText("كوفي").performScrollTo().performClick()
        compose.waitForIdle()
        assertEquals("kufi", WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id]?.style?.font)
        compose.onNodeWithText("١٢٣").performScrollTo().performClick()
        assertEquals("ar", WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id]?.style?.dig)
        again("widget-editor-times-digits")
        compose.onNodeWithText("تراجع").performClick()
        assertEquals("en", WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id]?.style?.dig)
        compose.onNodeWithText("تراجع").performClick()
        // Back to before anything was saved: the widget is drawn as it always was.
        compose.waitForIdle()
        assertNull(WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id])
        compose.onNodeWithText("تراجع").assertDoesNotExist()
    }

    @Test fun restoreOriginalForgetsTheLookAndUndoBringsItBack() {
        val times = WidgetCatalog.of("times")!!
        shot("widget-editor-restore") { WidgetEditorScreen("times") }
        customize()
        compose.onNodeWithText("الخط والأرقام").performClick()
        compose.onNodeWithText("كوفي").performScrollTo().performClick()
        compose.waitForIdle()
        val kept = WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id]!!
        assertEquals("kufi", kept.style.font)
        done()
        compose.onNodeWithText("تصميم وقار").performScrollTo()
        again("widget-editor-restore-shown")
        compose.onNodeWithText("تصميم وقار").performClick()
        compose.waitForIdle()
        // Nothing saved for the kind: the phone draws the widget exactly as before the page.
        assertNull(WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id])
        assertNull(WidgetLooks.of(app, kind(times)))
        for (dark in listOf(false, true)) assertTrue(same(draw(times, null, dark), draw(times, WidgetLooks.of(app, kind(times)), dark)))
        compose.onNodeWithText("تصميم وقار").assertIsSelected()
        // «تراجع» brings the look back and saves it again.
        compose.onNodeWithText("تراجع").performClick()
        compose.waitForIdle()
        assertEquals(kept, WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id])
        assertEquals(kept, WidgetLooks.of(app, kind(times)))
        compose.onNodeWithText("تصميمي").assertIsSelected()
        // And back to before anything was saved.
        compose.onNodeWithText("تراجع").performClick()
        compose.waitForIdle()
        assertNull(WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id])
    }

    @Test fun aTapOnThePictureHidesThatPart() {
        val times = WidgetCatalog.of("times")!!
        shot("widget-editor-tap") { WidgetEditorScreen("times") }
        customize()
        compose.waitUntil(20_000) { compose.onAllNodesWithContentDescription("إخفاء عنوان الويدجت").fetchSemanticsNodes().isNotEmpty() }
        compose.onNodeWithContentDescription("إخفاء عنوان الويدجت").performClick()
        compose.waitForIdle()
        assertEquals(false, WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id]?.content?.get("title"))
        compose.onNodeWithText("المحتوى").performClick()
        again("widget-editor-content")
        compose.onNodeWithText("أعِد كل الأجزاء").performScrollTo().performClick()
        compose.waitForIdle()
        assertTrue(WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id]!!.content.values.all { it })
    }

    @Test fun theThirteenOfPhaseTwoAreEditedToo() {
        shot("widget-editor-verse", Look.CHARCOAL) { WidgetEditorScreen("verse") }
        assertEquals("nothing is saved by opening", "", app.prefs.widgetStyles.value)
        customizeSky()
        compose.onNodeWithText("زجاج").performScrollTo().performClick()
        compose.waitForIdle()
        assertEquals("glass", WidgetStyles.parse(app.prefs.widgetStyles.value)["verse"]?.style?.bg)
        assertEquals("glass", WidgetLooks.of(app, WidgetKind.DAILY_VERSE)?.style?.bg)
        compose.onNodeWithText("المحتوى").performClick()
        again("widget-editor-verse-content")
        compose.onNodeWithText("زر المشاركة").performScrollTo().performClick()
        compose.waitForIdle()
        assertEquals(true, WidgetStyles.parse(app.prefs.widgetStyles.value)["verse"]?.content?.get("share"))
    }

    @Test fun theEditorOfTheCounter() {
        shot("widget-editor-acount") { WidgetEditorScreen("acount") }
        customize()
        compose.onNodeWithText("المحتوى").performClick(); again("widget-editor-acount-content")
    }

    // A test can set its page once, so the listening widget has a test of its own.
    @Test fun theEditorOfTheListening() {
        shot("widget-editor-listen-olive", Look.OLIVE) { WidgetEditorScreen("listen") }
        customizeSky()
        compose.onNodeWithText("الألوان").performClick(); again("widget-editor-listen-olive-colours")
    }

    /** D286 (owner: «ما اقدر انزل زين ... خصوصا بالمحتوى»): a slanting thumb goes down the page, and never changes the tab or a bar. */
    @Test fun theEditorScrollsToItsEnd() {
        shot("widget-editor-scroll-start") { WidgetEditorScreen("summary") }
        customizeSky()
        val body = compose.onRoot()
        fun up(times: Int) = repeat(times) {
            body.performTouchInput {
                down(androidx.compose.ui.geometry.Offset(width * 0.72f, height * 0.88f))
                for (i in 1..10) moveBy(androidx.compose.ui.geometry.Offset(-width * 0.03f, -height * 0.035f))
                up()
            }
            compose.waitForIdle()
        }
        val before = app.prefs.widgetStyles.value
        up(4)
        assertEquals("a bar under the thumb keeps its value", before, app.prefs.widgetStyles.value)
        compose.onNodeWithText("المحتوى").performScrollTo().performClick()
        compose.waitForIdle()
        up(8)
        compose.onNodeWithText("اضغط المربع ليتوقف، واضغطه مرة أخرى ليعمل.").assertIsDisplayed()
        assertEquals(before, app.prefs.widgetStyles.value)
        Thread.sleep(800)
        again("widget-editor-scroll-end")
    }

    /** D287 (owner: «لون الويدجت على حسب الصلاة»): WAQAR's own drawing on the coming prayer's sky, another one at each prayer. */
    @Test fun waqarsOwnDrawingTakesThePrayersSky() {
        val hours = listOf("fajr" to 3, "dhuhr" to 9, "asr" to 13, "maghrib" to 16, "isha" to 18)
        for (entry in WidgetCatalog.ALL.filter { it.waqar != null && it.of(it.waqarLook()).shows(WidgetControl.BG, it.waqarLook()) }) {
            val look = entry.waqarLook().let { it.copy(style = it.style.withBackground("sky").checked()) }
            assertEquals(entry.id, "sky", look.style.bg)
            val pictures = hours.map { (name, hour) ->
                val at = LocalDate.of(2026, 10, 23).atTime(hour, 30).atZone(riyadh).toInstant()
                draw(entry, look, now = at, scale = 2f).also { save(it.bitmap, "build/shots/widgets/sky-${entry.id}-$name.png") }
            }
            for ((a, b) in pictures.zipWithNext()) assertFalse(entry.id, a.bitmap.sameAs(b.bitmap))
        }
    }

    @Test fun theEditorInTheDarkLook() {
        shot("widget-editor-summary-dark", Look.CHARCOAL) { WidgetEditorScreen("summary") }
        customizeSky()
        compose.onNodeWithText("الألوان").performClick(); again("widget-editor-summary-dark-colours")
    }

    @Test fun theEditorInTheOliveLook() {
        shot("widget-editor-tidy-olive", Look.OLIVE) { WidgetEditorScreen("tidy") }
        customizeSky()
        compose.onNodeWithText("المحتوى").performClick(); again("widget-editor-tidy-olive-content")
    }

    // «تعديل الويدجت» from the Home Screen

    @Test fun theLaunchersEditOpensTheEditor() {
        val id = 41
        shadowOf(AppWidgetManager.getInstance(app)).addBoundWidget(id, AppWidgetProviderInfo().apply { provider = ComponentName(app, PrayerTimesWidget::class.java) })
        val activity = Robolectric.buildActivity(WidgetEditActivity::class.java, Intent(AppWidgetManager.ACTION_APPWIDGET_CONFIGURE).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
            .create().get()
        val shadow = shadowOf(activity)
        assertEquals(Activity.RESULT_OK, shadow.resultCode)
        assertEquals(id, shadow.resultIntent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, 0))
        val started = shadow.nextStartedActivity
        assertEquals(MainActivity.ACTION_EDIT_WIDGET, started.action)
        assertEquals("times", started.getStringExtra(MainActivity.WIDGET))
        assertTrue(activity.isFinishing)
        // Phase 2: the thirteen are reconfigurable too.
        val khatma = 42
        shadowOf(AppWidgetManager.getInstance(app)).addBoundWidget(khatma, AppWidgetProviderInfo().apply { provider = ComponentName(app, KhatmaWidget::class.java) })
        val second = Robolectric.buildActivity(WidgetEditActivity::class.java, Intent(AppWidgetManager.ACTION_APPWIDGET_CONFIGURE).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, khatma))
            .create().get()
        assertEquals("khatma", shadowOf(second).nextStartedActivity.getStringExtra(MainActivity.WIDGET))
    }
}
