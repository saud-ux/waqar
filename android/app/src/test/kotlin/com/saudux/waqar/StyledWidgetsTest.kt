package com.saudux.waqar

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Intent
import android.graphics.Bitmap
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.WidgetCatalog
import com.saudux.waqar.core.WidgetControl
import com.saudux.waqar.core.WidgetDay
import com.saudux.waqar.core.WidgetEntry
import com.saudux.waqar.core.WidgetLook
import com.saudux.waqar.core.WidgetSize
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.WidgetStyle
import com.saudux.waqar.core.WidgetStyles
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.more.WidgetEditorScreen
import com.saudux.waqar.ui.more.WidgetsScreen
import com.saudux.waqar.widget.PrayerTimesWidget
import com.saudux.waqar.widget.WidgetEditActivity
import com.saudux.waqar.widget.WidgetKind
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

/** D260 «الويدجت»: the eight prayer widgets in their saved looks, the hub, the editor and «تعديل الويدجت». */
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
        saved.copy(days = listOf(day(friday), day(friday.plusDays(1))))
    }
    /** After Dhuhr: Fajr and Dhuhr have gone (they fade), Asr is coming at 2:56 (12 and 24 hours differ). */
    private val afternoon = LocalDate.of(2026, 10, 23).atTime(13, 10).atZone(riyadh).toInstant()

    private val styled = WidgetCatalog.ALL.filter { it.styled }
    private fun kind(entry: WidgetEntry) = WidgetLooks.kind(entry)!!
    private fun size(entry: WidgetEntry) = when (entry.size) { WidgetSize.SMALL -> small; WidgetSize.MEDIUM -> medium; WidgetSize.LARGE -> large }

    private fun draw(entry: WidgetEntry, look: WidgetLook?, dark: Boolean = false, now: Instant = afternoon, scale: Float = 1f): WidgetPicture =
        drawWidget(app, kind(entry), snapshot, now, size(entry), dark, scale, look = look)

    private fun same(a: WidgetPicture, b: WidgetPicture) = a.bitmap.sameAs(b.bitmap) && a.times == b.times

    private fun save(bitmap: Bitmap, path: String) =
        File(path).apply { parentFile!!.mkdirs() }.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }

    // Nothing saved draws exactly what was drawn before

    @Test fun aKindWithNothingSavedIsDrawnAsBefore() {
        assertEquals(8, styled.size)
        assertEquals(WidgetKind.entries.size, WidgetCatalog.ALL.mapNotNull { WidgetLooks.kind(it) }.toSet().size)
        // Another kind's look changes nothing for the others.
        WidgetLooks.save(app, WidgetCatalog.of("times")!!, WidgetLook(WidgetStyle(bg = "solid")))
        for (entry in styled - WidgetCatalog.of("times")!!) for (dark in listOf(false, true)) {
            assertNull(entry.id, WidgetLooks.of(app, kind(entry)))
            assertTrue(entry.id, same(draw(entry, null, dark), draw(entry, WidgetLooks.of(app, kind(entry)), dark)))
        }
        // The thirteen not styled yet keep their drawing whatever is saved for them.
        val verse = WidgetCatalog.of("verse")!!
        app.prefs.widgetStyles.value = WidgetStyles.with(app.prefs.widgetStyles.value, verse.id, WidgetLook(WidgetStyle(bg = "solid")))
        assertNull(WidgetLooks.of(app, WidgetKind.DAILY_VERSE))
        assertEquals(WidgetLook(WidgetStyle(bg = "solid")), WidgetLooks.of(app, WidgetKind.PRAYER_TIMES))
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
        WidgetControl.BORDER -> listOf(s.copy(border = !s.border))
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
                // «تلقائي» already shadows the text on a clear ground, so there «دايم» is the same picture and «بدون»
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

    @Test fun styleShotsOfTheEightInBothLooks() {
        val looks = listOf(
            "default" to WidgetStyle(), "clear" to WidgetStyle().withBackground("clear"), "glass" to WidgetStyle(bg = "glass", op = 35, border = true),
            "night" to WidgetStyle(bg = "solid", solid = "#10161F", op = 100, acc = "#7FB8F0", radius = 20), "line" to WidgetStyle(bg = "clear", parts = "line"),
            "sand" to WidgetStyle(bg = "solid", solid = "#F8F6EF", txt = "auto", acc = "#234F40", mks = "fill", cg = "sky", font = "kufi", size = 110, dig = "ar", h24 = "24"),
        )
        for (entry in styled) for ((name, style) in looks) for (dark in listOf(false, true)) {
            val picture = draw(entry, WidgetLook(style), dark, scale = 2f)
            save(picture.bitmap, "build/shots/widgets/styled-${entry.id}-$name-${if (dark) "dark" else "light"}.png")
        }
    }

    // The pages

    @Test fun theHubListsEveryWidgetAndOpensItsEditor() {
        shot("widgets-hub") { WidgetsScreen() }
        compose.onNodeWithText("الصلاة الجاية على شاشة القفل").assertExists()
        compose.onNodeWithText("مواقيت الصلاة").performScrollTo().performClick()
        compose.waitForIdle()
        assertEquals(Screen.WidgetEditor("times"), router.stack(WaqarTab.HOME).last())
        compose.onNodeWithText("عدّاد الأذكار — متوسط").performScrollTo()
        again("widgets-hub-bottom")
    }

    @Test fun theEditorKeepsEveryChangeAndUndoesIt() {
        val times = WidgetCatalog.of("times")!!
        shot("widget-editor-times") { WidgetEditorScreen("times") }
        compose.onNodeWithText("تراجع").assertDoesNotExist()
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
        compose.onNodeWithText("رجّع الشكل الأصلي").assertDoesNotExist()
        compose.onNodeWithText("الخط والأرقام").performClick()
        compose.onNodeWithText("كوفي").performScrollTo().performClick()
        compose.waitForIdle()
        val kept = WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id]!!
        assertEquals("kufi", kept.style.font)
        compose.onNodeWithText("رجّع الشكل الأصلي").performScrollTo()
        again("widget-editor-restore-shown")
        compose.onNodeWithText("رجّع الشكل الأصلي").performClick()
        compose.waitForIdle()
        // Nothing saved for the kind: the phone draws the widget exactly as before the page.
        assertNull(WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id])
        assertNull(WidgetLooks.of(app, kind(times)))
        for (dark in listOf(false, true)) assertTrue(same(draw(times, null, dark), draw(times, WidgetLooks.of(app, kind(times)), dark)))
        compose.onNodeWithText("رجّع الشكل الأصلي").assertDoesNotExist()
        // «تراجع» brings the look back and saves it again.
        compose.onNodeWithText("تراجع").performClick()
        compose.waitForIdle()
        assertEquals(kept, WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id])
        assertEquals(kept, WidgetLooks.of(app, kind(times)))
        compose.onNodeWithText("رجّع الشكل الأصلي").assertExists()
        // And once more, back to before anything was saved.
        compose.onNodeWithText("تراجع").performClick()
        compose.waitForIdle()
        assertNull(WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id])
    }

    @Test fun aTapOnThePictureHidesThatPart() {
        val times = WidgetCatalog.of("times")!!
        shot("widget-editor-tap") { WidgetEditorScreen("times") }
        compose.waitUntil(20_000) { compose.onAllNodesWithContentDescription("إخفاء عنوان الويدجت").fetchSemanticsNodes().isNotEmpty() }
        compose.onNodeWithContentDescription("إخفاء عنوان الويدجت").performClick()
        compose.waitForIdle()
        assertEquals(false, WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id]?.content?.get("title"))
        compose.onNodeWithText("المحتوى").performClick()
        again("widget-editor-content")
        compose.onNodeWithText("رجّع كل الأجزاء").performScrollTo().performClick()
        compose.waitForIdle()
        assertTrue(WidgetStyles.parse(app.prefs.widgetStyles.value)[times.id]!!.content.values.all { it })
    }

    @Test fun aWidgetNotStyledYetSaysSoon() {
        shot("widget-editor-verse", Look.CHARCOAL) { WidgetEditorScreen("verse") }
        compose.onNodeWithText("قريبًا").assertExists()
        compose.onNodeWithText("سما الوقت").assertIsNotEnabled()
        assertEquals("", app.prefs.widgetStyles.value)
    }

    @Test fun theEditorInTheDarkLook() {
        shot("widget-editor-summary-dark", Look.CHARCOAL) { WidgetEditorScreen("summary") }
        compose.onNodeWithText("الألوان").performClick(); again("widget-editor-summary-dark-colours")
    }

    @Test fun theEditorInTheOliveLook() {
        shot("widget-editor-tidy-olive", Look.OLIVE) { WidgetEditorScreen("tidy") }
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
    }
}
