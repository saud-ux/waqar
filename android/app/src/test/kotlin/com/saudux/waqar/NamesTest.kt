package com.saudux.waqar

import android.content.pm.ApplicationInfo
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTextInput
import com.saudux.waqar.core.NameCardText
import com.saudux.waqar.core.NameReminder
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.data.Library
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.home.Home
import com.saudux.waqar.ui.names.AllNames
import com.saudux.waqar.ui.names.NameCardArt
import com.saudux.waqar.ui.names.NamePage
import com.saudux.waqar.ui.names.NamePhotos
import com.saudux.waqar.ui.names.NameShareScreen
import java.time.LocalDate
import java.time.LocalTime
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** D266: «أسماء الله الحسنى». */
class NamesTest : Shots() {
    private val names get() = app.library.names!!
    private val monday = LocalDate.of(2026, 12, 28)
    private fun name(text: String) = names.names.single { it.name == text }

    /** The photos are read away from the main thread, so they are ready before the page is drawn. */
    private fun ready(vararg list: String) = list.forEach { for (small in listOf(true, false)) assertNotNull(await { NamePhotos.load(app, name(it), small) }) }

    @Test fun aStoreBuildShowsNothingBeforeTheReview() {
        assertNotNull(names)
        val info = app.applicationInfo
        info.flags = info.flags and ApplicationInfo.FLAG_DEBUGGABLE.inv()
        try { assertNull(Library(app).names) } finally { info.flags = info.flags or ApplicationInfo.FLAG_DEBUGGABLE }
    }

    private fun home(shot: String, look: Look) {
        ready("اللطيف")
        val days: List<PrayerDay> = (0L..2L).map { app.session.prayerDay(monday.plusDays(it))!! }
        shot(shot, look) { Home(app.session, days) { monday.atTime(LocalTime.of(15, 0)).atZone(app.session.zone).toInstant() } }
        compose.onNodeWithText("آية اليوم").performScrollTo()
        again(shot)
    }

    @Test fun homeOlive() { home("names-home-olive", Look.OLIVE); compose.onNodeWithTag("home.name").performClick(); assertEquals(Screen.NameDay(), router.stack(router.tab).last()) }
    @Test fun homeDark() = home("names-home-dark", Look.CHARCOAL)
    @Test fun homeLight() = home("names-home-light", Look.LIGHT)

    @Test fun nameOfTheDay() {
        ready("اللطيف", "المتين", "الباسط")
        shot("names-day", Look.OLIVE) { NamePage(names, monday, null) }
        compose.onNodeWithText("اسم اليوم · الاثنين 19 رجب").assertIsDisplayed()
        compose.onNodeWithText("الأنعام").performClick()
        compose.onNodeWithText("سورة الأنعام، الآية 103").performScrollTo()
        again("names-day-verses")
        compose.onNodeWithTag("names.strip").performScrollToNode(hasText("المتين"))
        compose.onNodeWithText("المتين").performClick()
        compose.waitForIdle()
        compose.onNodeWithText("سيكون اسم اليوم الجمعة 23 رجب، بعد 4 أيام").performScrollTo()
        again("names-day-other")
        compose.onNodeWithTag("names.strip").performScrollToNode(hasText("الباسط"))
        compose.onNodeWithText("الباسط").performClick()
        compose.onNodeWithText("الدليل من السنة").assertIsDisplayed()
        again("names-day-sunnah")
    }

    @Test fun allNames() {
        ready("اللطيف")
        shot("names-all", Look.LIGHT) { AllNames(names, monday) }
        compose.onNodeWithTag("names.search").performTextInput("الود")
        compose.onNodeWithText("الودود").performClick()
        assertEquals(Screen.NameDay(name("الودود").id), router.stack(router.tab).last())
        again("names-all-search")
    }

    @Test fun oneNameFromTheList() {
        ready("الودود")
        shot("names-one") { NamePage(names, monday, name("الودود").id) }
        compose.onAllNodesWithText("ذكّرني باسم اليوم").assertCountEquals(0)
    }

    @Test fun shareCard() {
        ready("الودود")
        app.prefs.shareLogo.value = true; app.prefs.shareName.value = true
        shot("names-share", Look.OLIVE) { NameShareScreen(name("الودود").id, 0) }
        for (option in listOf(NameCardText.TAFSIR, NameCardText.BOTH, NameCardText.NONE)) {
            compose.onNodeWithText(option.title).performClick()
            assertEquals(option.id, app.prefs.nameCardText.value)
            again("names-share-${option.id}")
        }
    }

    @Test fun aNameFromTheSunnahHasNoTextToChoose() {
        ready("الباسط")
        shot("names-share-sunnah") { NameShareScreen(name("الباسط").id, 0) }
        compose.onAllNodesWithText("الآية").assertCountEquals(0)
    }

    @Test fun longWordsAreWholeOnTheCard() {
        for (n in names.names) for (at in n.verses.indices) for (choice in NameCardText.entries) {
            val card = NameCardArt.card(n, at, choice, names.tafsirName, app.library.quran, logo = true, word = true)
            assertTrue("${n.name} $at $choice", NameCardArt(app, card).fits)
        }
        ready("الرؤوف")
        val card = NameCardArt.card(name("الرؤوف"), 0, NameCardText.BOTH, names.tafsirName, app.library.quran, logo = true, word = true)
        val picture = await { NameCardArt.picture(app, card) }
        java.io.File("build/shots").mkdirs()
        java.io.File("build/shots/names-card-long.png").outputStream().use { picture.compress(android.graphics.Bitmap.CompressFormat.PNG, 90, it) }
    }

    @Test fun theReminderIsPlannedOnlyWhenOn() {
        fun mine() = app.session.plannedCustomNotices().filter { it.reminderId == NameReminder.ID }
        assertTrue(mine().isEmpty())
        app.session.setNameReminder(true)
        assertTrue(mine().size >= 7)
        app.session.setNameReminder(false)
        assertTrue(mine().isEmpty())
    }
}
