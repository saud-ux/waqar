package com.saudux.waqar

import android.content.pm.ApplicationInfo
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTextInput
import com.saudux.waqar.core.NameCardText
import com.saudux.waqar.core.NameOfAllah
import com.saudux.waqar.core.NameReminder
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.data.Library
import com.saudux.waqar.data.NamesStore
import com.saudux.waqar.data.PanelFiles
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.home.Home
import com.saudux.waqar.ui.names.AllNames
import com.saudux.waqar.ui.names.NameCardArt
import com.saudux.waqar.ui.names.NamePage
import com.saudux.waqar.ui.names.NamePhotos
import androidx.compose.ui.test.performTouchInput
import com.saudux.waqar.ui.share.ShareFont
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
    // The list is the owner's to change (D281): each test takes a name by what it has.
    private val today get() = names.ofDay(monday)
    private val withVerse get() = names.fromToday(monday).drop(2).first { it.verses.isNotEmpty() && it.hadith == null }
    private val withHadith get() = names.names.firstOrNull { it.verses.isEmpty() && it.hadithFitsCard && it.hadith != null }

    /** The photos are read away from the main thread, so they are ready before the page is drawn. */
    private fun ready(vararg list: NameOfAllah) = list.forEach { for (small in listOf(true, false)) assertNotNull(await { NamePhotos.load(app, it, small) }) }

    /** The owner's own list may still wait for its review; the app's own is reviewed (D281). */
    @Test fun aStoreBuildShowsNothingBeforeTheReview() {
        assertNotNull(names)
        asOnTheStore { assertNotNull(Library(app).names) }
        publish("""{"file":"names/wait.json"}""", ownersList.replaceFirst("\"reviewed\": true", "\"reviewed\": false"))
        val info = app.applicationInfo
        info.flags = info.flags and ApplicationInfo.FLAG_DEBUGGABLE.inv()
        try { assertNull(Library(app).names) } finally { info.flags = info.flags or ApplicationInfo.FLAG_DEBUGGABLE }
    }

    private fun home(shot: String, look: Look) {
        ready(today)
        val days: List<PrayerDay> = (0L..2L).map { app.session.prayerDay(monday.plusDays(it))!! }
        shot(shot, look) { Home(app.session, days) { monday.atTime(LocalTime.of(15, 0)).atZone(app.session.zone).toInstant() } }
        compose.onNodeWithText("آية اليوم").performScrollTo()
        again(shot)
    }

    @Test fun homeOlive() { home("names-home-olive", Look.OLIVE); compose.onNodeWithTag("home.name").performClick(); assertEquals(Screen.NameDay(), router.stack(router.tab).last()) }
    @Test fun homeDark() = home("names-home-dark", Look.CHARCOAL)
    @Test fun homeLight() = home("names-home-light", Look.LIGHT)

    @Test fun nameOfTheDay() {
        val several = names.fromToday(monday).drop(1).first { it.verses.size > 2 }
        ready(today, several)
        shot("names-day", Look.OLIVE) { NamePage(names, monday, null) }
        compose.onNodeWithText("اسم اليوم · الاثنين 19 رجب").assertIsDisplayed()
        compose.onNodeWithTag("names.strip").performScrollToNode(hasText(several.name))
        compose.onNodeWithText(several.name).performClick()
        compose.waitForIdle()
        compose.onNodeWithText(names.dayText(several, monday)).performScrollTo()
        again("names-day-other")
        val last = several.verses.last()
        val surah = com.saudux.waqar.ui.names.placeText(last.key, app.library.quran)
        compose.onAllNodesWithText(surah.substringAfter("سورة ").substringBefore("،")).onFirst().performClick()
        compose.onNodeWithText(surah).performScrollTo()
        again("names-day-verses")
        withHadith?.let { sunnah ->
            ready(sunnah)
            compose.onNodeWithTag("names.strip").performScrollTo().performScrollToNode(hasText(sunnah.name))
            compose.onNodeWithText(sunnah.name).performClick()
            compose.onNodeWithText("الدليل من السنة").performScrollTo().assertIsDisplayed()
            again("names-day-sunnah")
        }
    }

    @Test fun allNames() {
        ready(today)
        shot("names-all", Look.LIGHT) { AllNames(names, monday) }
        compose.onNodeWithTag("names.search").performTextInput(withVerse.name)
        compose.onAllNodesWithText(withVerse.name).onLast().performClick()
        assertEquals(Screen.NameDay(withVerse.id), router.stack(router.tab).last())
        again("names-all-search")
    }

    @Test fun oneNameFromTheList() {
        ready(withVerse)
        shot("names-one") { NamePage(names, monday, withVerse.id) }
        compose.onAllNodesWithText("ذكّرني باسم اليوم").assertCountEquals(0)
    }

    @Test fun shareCard() {
        ready(withVerse)
        app.prefs.shareLogo.value = true; app.prefs.shareName.value = true
        shot("names-share", Look.OLIVE) { NameShareScreen(withVerse.id, 0) }
        for (option in listOf(NameCardText.TAFSIR, NameCardText.BOTH, NameCardText.NONE)) {
            compose.onNodeWithText(option.title).performClick()
            assertEquals(option.id, app.prefs.nameCardText.value)
            again("names-share-${option.id}")
        }
    }

    /** D271: the name goes up and down, never over the words nor off the card, and has a face and a size of its own. */
    @Test fun theNameMovesAndChangesItsFace() {
        ready(withVerse)
        shot("names-share-place", Look.OLIVE) { NameShareScreen(withVerse.id, 0) }
        compose.onNodeWithText("إعادته إلى مكانه").assertDoesNotExist()
        compose.onNodeWithTag("names.card").performTouchInput { down(percentOffset(0.5f, 0.35f)); repeat(8) { moveBy(androidx.compose.ui.geometry.Offset(0f, height * 0.02f)) }; up() }
        again("names-share-lower")
        compose.onNodeWithText("إعادته إلى مكانه").performClick()
        compose.onNodeWithText("إعادته إلى مكانه").assertDoesNotExist()
        compose.onNodeWithText("الخط والشعار").performClick()
        compose.onNodeWithText("ريم كوفي").performScrollTo().performClick()
        assertEquals("reemKufi", app.prefs.nameCardFont.value)
        app.prefs.nameCardNameSize.value = "1.4"
        again("names-share-tools")
        compose.onNodeWithText("تم").performClick()
        again("names-share-kufi")
        for (n in names.names) for (choice in listOf(NameCardText.BOTH, NameCardText.NONE)) {
            val art = NameCardArt(app, NameCardArt.card(n, 0, choice, names.tafsirCredit, app.library.quran, logo = true, word = true), ShareFont.AMIRI, 1.4f, 1.25f)
            assertTrue(n.name, art.fits)
            for (by in listOf(-1f, 1f)) for (words in listOf(-1f, 0f)) {
                val (a, b) = art.clamp(by, words)
                assertTrue("${n.name} $by $words", a in -0.6f..0.6f && b in -0.8f..0f)
            }
        }
    }

    @Test fun aNameFromTheSunnahSharesItsHadithOrItsMeaning() {
        val sunnah = withHadith ?: return
        ready(sunnah)
        shot("names-share-sunnah") { NameShareScreen(sunnah.id, 0) }
        compose.onAllNodesWithText("الآية").assertCountEquals(0)
    }

    @Test fun longWordsAreWholeOnTheCard() {
        for (n in names.names) for (at in n.verses.indices) for (choice in NameCardText.entries) {
            val card = NameCardArt.card(n, at, choice, names.tafsirCredit, app.library.quran, logo = true, word = true)
            assertTrue("${n.name} $at $choice", NameCardArt(app, card).fits)
        }
        for (n in names.names) for (choice in NameCardText.choices(n)) assertTrue("${n.name} $choice",
            NameCardArt(app, NameCardArt.card(n, 0, choice, names.tafsirCredit, app.library.quran, logo = true, word = true), ShareFont.AMIRI, 1.4f, 1.25f).fits)
        val longest = names.names.maxBy { it.verses.firstOrNull()?.tafsir?.length ?: 0 }
        ready(longest)
        val card = NameCardArt.card(longest, 0, NameCardText.BOTH, names.tafsirCredit, app.library.quran, logo = true, word = true)
        val picture = await { NameCardArt.picture(app, card) }
        java.io.File("build/shots").mkdirs()
        java.io.File("build/shots/names-card-long.png").outputStream().use { picture.compress(android.graphics.Bitmap.CompressFormat.PNG, 90, it) }
    }

    // D267: the panel's tab «الأسماء»

    private fun publish(row: String, file: String? = null, image: ByteArray? = null) {
        RemoteConfig.fetch = { _, _ -> """[{"key":"names_of_allah","value":$row}]""".toByteArray() }
        NamesStore.fetch = { url, _ -> file?.takeIf { url.endsWith(".json") }?.toByteArray() }
        PanelFiles.fetch = { _, _ -> image }
        await { RemoteConfig.refresh(app, force = true) }
    }

    private fun asOnTheStore(check: () -> Unit) {
        val info = app.applicationInfo
        info.flags = info.flags and ApplicationInfo.FLAG_DEBUGGABLE.inv()
        try { check() } finally { info.flags = info.flags or ApplicationInfo.FLAG_DEBUGGABLE }
    }

    /** The app's own name that the made-up hadith is given to; its id stays. */
    private val given by lazy { withVerse }
    private val ownersList get() = app.assets.open("Names/waqar_names.json").bufferedReader().readText()
        .replaceFirst("\"name\": \"${given.name}\",", "\"name\": \"${given.name}\", \"hadith\": \"[نص تجريبي للاختبار]\", \"hadithSource\": \"[مصدر تجريبي]\", \"image\": \"names/own.png\",")

    @Test fun theOwnerDecidesWhenTheStoreShowsThem() {
        asOnTheStore { assertNotNull(app.library.names) }
        publish("""{"visible":true}""")
        asOnTheStore { assertTrue(app.library.names!!.names.size > 90) }
        publish("""{"visible":false}""")
        asOnTheStore { assertNull(app.library.names) }
        assertNotNull(app.library.names)
    }

    @Test fun theOwnersListTakesThePlaceOfTheBundledOne() {
        val own = android.graphics.Bitmap.createBitmap(70, 110, android.graphics.Bitmap.Config.ARGB_8888).apply { eraseColor(0xFF335577.toInt()) }
        val png = java.io.ByteArrayOutputStream().also { own.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }.toByteArray()
        assertTrue("hadith" in ownersList)
        publish("""{"file":"names/one.json","words":{"الدليل من السنة":"دليله"}}""", ownersList, png)
        assertEquals("[نص تجريبي للاختبار]", names.names.single { it.id == given.id }.hadith)
        assertEquals(70, await { NamePhotos.load(app, names.names.single { it.id == given.id }, false) }!!.width)
        shot("names-panel-hadith", Look.OLIVE) { NamePage(names, monday, given.id) }
        compose.onNodeWithText("[نص تجريبي للاختبار]").performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("دليله").performScrollTo().assertIsDisplayed()
        // A broken new list keeps the last good one, also after a restart; none on the panel is the app's own again.
        publish("""{"file":"names/two.json"}""", "{ broken")
        assertEquals("[نص تجريبي للاختبار]", names.names.single { it.id == given.id }.hadith)
        publish("""{"file":"names/one.json"}""")
        NamesStore.load(app)
        assertEquals("[نص تجريبي للاختبار]", names.names.single { it.id == given.id }.hadith)
        publish("null")
        assertNull(names.names.single { it.id == given.id }.hadith)
    }

    @Test fun theOwnerTakesPartsAwayAndChangesTheLook() {
        ready(today)
        publish("""{"home":false,"show":{"strip":false,"date":false,"tafsir":false,"reminder":false,"share":false},"font":"amiri","name_size":0.8,"text_size":1.2,"card":{"texts":["ayah","none"],"first":"none"}}""")
        var page by androidx.compose.runtime.mutableIntStateOf(0)
        shot("names-panel-look", Look.OLIVE) { if (page == 0) NamePage(names, monday, null) else NameShareScreen(today.id, 0) }
        compose.onNodeWithText("اقرأ في المصحف").performScrollTo().assertIsDisplayed()
        again("names-panel-look")
        for (gone in listOf("الشرح", "ذكّرني باسم اليوم", "الكل", "اسم اليوم · الاثنين 19 رجب")) compose.onAllNodesWithText(gone).assertCountEquals(0)
        page = 1
        again("names-panel-card")
        compose.onAllNodesWithText("الآية والشرح").assertCountEquals(0)
        compose.onNodeWithText("بدون").assertIsDisplayed()
    }

    @Test fun theOwnerChangesTheReminder() {
        app.session.setNameReminder(true)
        publish("""{"reminder":{"title":"عنوان","body":"نص","time":"21:30"}}""")
        val next = app.session.plannedCustomNotices().first { it.reminderId == NameReminder.ID }
        assertEquals("عنوان", next.title)
        assertEquals(LocalTime.of(21, 30), next.date.atZone(app.session.zone).toLocalTime())
    }

    /** D276: the person's own time goes before the panel's, and the card shows it. */
    @Test fun thePersonPicksTheRemindersTime() {
        org.robolectric.Shadows.shadowOf(app).grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS)
        app.session.refreshWhenOpened()
        app.session.setNameReminder(true)
        publish("""{"visible":true,"reminder":{"time":"21:30"}}""")
        app.session.setNameReminderTime(LocalTime.of(6, 15))
        val next = app.session.plannedCustomNotices().first { it.reminderId == NameReminder.ID }
        assertEquals(LocalTime.of(6, 15), next.date.atZone(app.session.zone).toLocalTime())
        shot("names-reminder-time", Look.OLIVE) { NamePage(names, monday, null) }
        compose.onNodeWithTag("names.reminder.time").performScrollTo().assertIsDisplayed()
        again("names-reminder-time")
        compose.onNodeWithTag("names.reminder.time").performClick()
        compose.onNodeWithText("حفظ").assertIsDisplayed().performClick()
        assertEquals("375", app.prefs.nameReminderAt.value)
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
