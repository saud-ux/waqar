package com.saudux.waqar

import android.content.pm.ApplicationInfo
import android.graphics.Bitmap
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.data.Library
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.hadith.AllHadithsScreen
import com.saudux.waqar.ui.hadith.HadithCardArt
import com.saudux.waqar.ui.hadith.HadithPage
import com.saudux.waqar.ui.hadith.HadithShareScreen
import com.saudux.waqar.ui.home.Home
import com.saudux.waqar.ui.names.NamePhotos
import java.time.LocalDate
import java.time.LocalTime
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.annotation.Config

/** D289: «زاد اليوم» on Home, and the hadiths' pages. */
class ZadTest : Shots() {
    private val list get() = app.library.hadiths!!
    private val saturday = LocalDate.of(2027, 1, 2)

    private fun home(shot: String, look: Look) {
        for (small in listOf(true, false)) assertNotNull(await { NamePhotos.load(app, app.library.names!!.ofDay(saturday), small) })
        val days: List<PrayerDay> = (0L..2L).map { app.session.prayerDay(saturday.plusDays(it))!! }
        shot(shot, look) { Home(app.session, days) { saturday.atTime(LocalTime.of(10, 5)).atZone(app.session.zone).toInstant() } }
        compose.onNodeWithText("آية اليوم").performScrollTo()
        compose.mainClock.advanceTimeBy(1_000)
        again(shot)
    }

    @Test fun homeLight() {
        home("zad-home-light", Look.LIGHT)
        compose.onNodeWithTag("home.hadith").performClick()
        assertEquals(Screen.HadithDay(), router.stack(router.tab).last())
        assertNotNull(router.card)
    }
    @Test fun homeDark() = home("zad-home-dark", Look.CHARCOAL)
    /** The three cards whole, at the foot of the page. */
    @Test @Config(qualifiers = TALL) fun wholeLight() = whole("zad-whole-light", Look.LIGHT)
    @Test @Config(qualifiers = TALL) fun wholeDark() = whole("zad-whole-dark", Look.CHARCOAL)
    @Test @Config(qualifiers = TALL) fun wholeOlive() = whole("zad-whole-olive", Look.OLIVE)
    private fun whole(name: String, look: Look) {
        home(name, look)
        compose.onNodeWithTag("home.verse").performScrollTo()
        again(name)
    }

    @Test fun homeOlive() = home("zad-home-olive", Look.OLIVE)

    @Test fun page() {
        shot("zad-page", Look.LIGHT) { HadithPage(list, saturday, null) }
        compose.onNodeWithTag("hadith.all").performClick()
        assertEquals(Screen.AllHadiths(), router.stack(router.tab).last())
        // D292: the sources are closed, with the site's name in sight, until they are asked for.
        val book = list.ofDay(saturday).reference.lines().first { it.isNotBlank() }.trim()
        compose.onNodeWithText(book).assertDoesNotExist()
        compose.onNodeWithTag("page.sources").performScrollTo().performClick()
        compose.onNodeWithText(book).performScrollTo().assertIsDisplayed()
        again("zad-page-foot")
    }

    @Test fun search() {
        shot("zad-all", Look.LIGHT) { AllHadithsScreen(null) }
        compose.onNodeWithTag("hadith.search").performTextInput("يحب لأخيه")
        compose.onNodeWithText(list.hadith(4717)!!.quote).assertIsDisplayed().performClick()
        assertEquals(Screen.HadithDay(4717), router.stack(router.tab).last())
    }

    @Test fun shareCard() {
        app.prefs.hadithCardExplained.value = true
        shot("zad-share", Look.LIGHT) { HadithShareScreen(4717) }
        app.prefs.hadithCardExplained.value = false
    }

    /** No hadith is ever cut: every card, with the logo, has room for all of its words. */
    @Test fun everyCardHoldsItsHadith() {
        assertNotNull(Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888))
        for (item in list.hadiths) for (explained in listOf(false, true)) if (!explained || HadithCardArt.offersExplanation(item)) {
            assertTrue("${item.id} $explained", HadithCardArt(app, item, explained, logo = true, word = true).fits)
        }
    }

    @Test fun aStoreBuildWaitsForTheReview() {
        val info = app.applicationInfo
        info.flags = info.flags and ApplicationInfo.FLAG_DEBUGGABLE.inv()
        try { assertNull(Library(app).hadiths) } finally { info.flags = info.flags or ApplicationInfo.FLAG_DEBUGGABLE }
    }
}

private const val TALL = "ar-rSA-w390dp-h1280dp-port-xhdpi"
