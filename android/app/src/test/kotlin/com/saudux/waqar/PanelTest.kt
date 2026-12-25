package com.saudux.waqar

import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.saudux.waqar.core.AppConfig
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.home.Home
import com.saudux.waqar.ui.more.MoreScreen
import java.io.File
import java.time.Instant
import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** D240: the control panel's settings reach Home and «المزيد»; without them the app is exactly as it was. */
class PanelTest : Shots() {
    /** A plain Saturday, outside Ramadan. */
    private val date = LocalDate.of(2026, 12, 19)
    private fun days(): List<PrayerDay> = (0L..2L).map { app.session.prayerDay(date.plusDays(it))!! }
    private val asr: Instant get() = days().first().time(Prayer.ASR).minusSeconds(50 * 60)
    private fun home(name: String) = shot(name) { Home(app.session, days()) { asr } }

    private var answer: String? = null
    private var asked = 0
    private fun serve(rows: String?) {
        answer = rows
        RemoteConfig.fetch = { url, key ->
            assertEquals(RemoteConfig.URL, url)
            assertEquals("test-key", key)
            asked++
            answer?.encodeToByteArray()
        }
    }
    private fun refresh(force: Boolean = true) = await { RemoteConfig.refresh(app, "test-key", force) }
    private val kept get() = File(app.filesDir, "AppConfig/config.json")

    private val panel = """[
        {"key":"home_sections","value":[{"id":"verse"},{"id":"reading","hidden":true},{"id":"nothing"}]},
        {"key":"announcement","value":{"id":"eid-2027","active":true,"title":"عيدكم مبارك","body":"تقبّل الله منا ومنكم صالح الأعمال","link":"https://waqarapp.com"}},
        {"key":"features","value":{"verse_share":false,"more_share_cards":false}},
        {"key":"strings","value":{"ar":{"يومك":"يومك اليوم"}}}
    ]"""

    @Test fun withoutThePanelHomeIsAsItWas() {
        for (bad in listOf(null, "<html>", "{\"message\":\"relation does not exist\"}", "[]")) {
            serve(bad)
            assertFalse(refresh())
            assertEquals(AppConfig.DEFAULT, RemoteConfig.config)
        }
        home("panel-none")
        compose.onNodeWithText("يومك").assertExists()
        compose.onNodeWithText("وقفت هنا").assertExists()
        compose.onNodeWithText("مشاركة").assertExists()
        compose.onNodeWithContentDescription("إغلاق").assertDoesNotExist()
    }

    @Test fun thePanelOrdersHidesSwitchesAndAnnounces() {
        serve(panel)
        assertTrue(refresh())
        assertEquals(listOf("verse", "friday", "progress"), RemoteConfig.config.homeSections)
        assertTrue("the answer is kept on the phone", kept.exists())
        home("panel-home")
        compose.onNodeWithText("يومك اليوم").assertExists()
        compose.onNodeWithText("عيدكم مبارك").assertExists()
        compose.onNodeWithText("افتح الرابط").assertExists()
        compose.onNodeWithText("وقفت هنا").assertDoesNotExist()
        compose.onNodeWithText("مشاركة").assertDoesNotExist()
        compose.onNodeWithText("اقرأ في المصحف").assertExists()

        compose.onNodeWithContentDescription("إغلاق").performScrollTo().performClick()
        compose.waitForIdle()
        compose.onNodeWithText("عيدكم مبارك").assertDoesNotExist()
        assertEquals("eid-2027", app.prefs.dismissedAnnouncements.value)
        again("panel-home-closed")

        assertFalse("the same answer changes nothing", refresh())
        compose.waitForIdle()
        compose.onNodeWithText("عيدكم مبارك").assertDoesNotExist()
        serve(panel.replace("eid-2027", "ramadan-2027"))
        assertTrue(refresh())
        compose.waitForIdle()
        compose.onNodeWithText("عيدكم مبارك").assertExists()
    }

    @Test fun aFailureKeepsTheLastGoodSettingsAndARestartReadsThem() {
        serve(panel)
        assertTrue(refresh())
        val good = RemoteConfig.config
        for (bad in listOf(null, "<html>", "{\"code\":\"PGRST205\"}")) {
            serve(bad)
            assertFalse(refresh())
            assertEquals(good, RemoteConfig.config)
        }
        RemoteConfig.reset()
        assertEquals(AppConfig.DEFAULT, RemoteConfig.config)
        RemoteConfig.load(app)
        assertEquals("as after a restart, offline", good, RemoteConfig.config)
        assertEquals("يومك اليوم", tr("يومك"))

        serve("[]")
        assertTrue("the owner emptied the table: the app's own again", refresh())
        assertEquals(AppConfig.DEFAULT, RemoteConfig.config)
        assertEquals("يومك", tr("يومك"))
    }

    @Test fun homeAsksAtMostOnceEveryFifteenSeconds() {
        serve(panel)
        assertTrue(refresh(force = false))
        assertFalse(refresh(force = false))
        assertEquals(1, asked)
    }

    @Test fun everyCardHiddenHidesTheHeadingToo() {
        serve("""[{"key":"home_sections","value":[{"id":"friday","hidden":true},{"id":"reading","hidden":true},{"id":"progress","hidden":true},{"id":"verse","hidden":true}]}]""")
        assertTrue(refresh())
        home("panel-home-empty")
        compose.onNodeWithText("يومك").assertDoesNotExist()
        compose.onNodeWithText("آية اليوم").assertDoesNotExist()
    }

    @Test fun moreWithoutTheShareCardsRow() {
        serve(panel)
        assertTrue(refresh())
        shot("panel-more") { MoreScreen() }
        compose.onNodeWithText("بطاقات للمشاركة").assertDoesNotExist()
        compose.onNodeWithText("العمرة").assertExists()
        compose.onNodeWithText("بطاقات المحفظة").assertDoesNotExist()
    }
}
