package com.saudux.waqar

import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.ApplicationInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.net.Uri
import android.os.Looper
import android.provider.MediaStore
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.test.swipeUp
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.DailyContent
import com.saudux.waqar.core.RecentShares
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.ShareContent
import com.saudux.waqar.core.ShareItem
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.data.RemoteBackground
import com.saudux.waqar.data.RemoteBackgrounds
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.share.CardArt
import com.saudux.waqar.ui.share.FridayHomeCard
import com.saudux.waqar.ui.share.ShareCard
import com.saudux.waqar.ui.share.ShareFont
import com.saudux.waqar.ui.share.SharePhotos
import com.saudux.waqar.ui.share.ShareScreen
import com.saudux.waqar.ui.share.ShareTargets
import com.saudux.waqar.ui.share.ShareTemplates
import java.io.ByteArrayOutputStream
import java.io.File
import java.time.Instant
import androidx.core.content.FileProvider
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assume
import org.junit.Before
import org.junit.Test
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.Implementation
import org.robolectric.annotation.Implements

class ShareTest : Shots() {
    private val asked = mutableListOf<String>()

    @Before fun noNetworkAndPhotosReady() {
        RemoteBackgrounds.fetch = { url, _ -> asked += url; null }
        await { for (t in ShareTemplates.all) SharePhotos.load(app, t, small = true); SharePhotos.load(app, ShareTemplates.all[0], small = false) }
    }

    private fun items(kind: ShareKind) = ShareContent.items(kind, app.library.quran!!, app.library.adhkar)
    private fun longest(kind: ShareKind) = items(kind).maxBy { it.text.length }

    /** Every dhikr the adhkar page can hand over, the longest included. */
    private val handedOver: List<ShareItem> by lazy {
        AdhkarSection.entries.flatMap { section ->
            app.library.adhkar.released(section, true).mapNotNull { ShareContent.item(it, section, app.library.quran!!) }
        }
    }

    private fun until(what: String, ready: () -> Boolean) {
        val limit = System.nanoTime() + 30_000_000_000
        while (!ready()) {
            check(System.nanoTime() < limit) { "never happened: $what" }
            compose.waitForIdle()
            shadowOf(Looper.getMainLooper()).idle()
            Thread.sleep(2)
        }
        compose.waitForIdle()
    }

    private fun write(name: String, picture: Bitmap) {
        val file = File("build/shots/$name.png").apply { parentFile!!.mkdirs() }
        file.outputStream().use { picture.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    /** Many exported cards side by side. */
    private fun sheet(name: String, columns: Int, cards: List<Pair<ShareCard, Float>>, width: Int = 300) {
        val height = width * 16 / 9
        val sheet = Bitmap.createBitmap(columns * width, (cards.size + columns - 1) / columns * height, Bitmap.Config.ARGB_8888)
        cards.forEachIndexed { i, (card, shift) ->
            val picture = await { CardArt.picture(app, card, shift) }
            assertEquals(1080 to 1920, picture.width to picture.height)
            val (x, y) = i % columns * width to i / columns * height
            Canvas(sheet).drawBitmap(picture, null, Rect(x, y, x + width, y + height), Paint(Paint.FILTER_BITMAP_FLAG))
        }
        write(name, sheet)
    }

    // The card

    @Test fun noTextIsEverCutOrBroken() {
        assertEquals(21, ShareTemplates.all.size)
        val shared = ShareKind.entries.flatMap { kind -> items(kind).map { kind to it } } + handedOver.map { ShareKind.DHIKR to it }
        for (template in ShareTemplates.all) for ((kind, item) in shared) for (font in if (item.isQuran) listOf(ShareFont.SYSTEM) else ShareFont.entries) {
            val text = CardArt(app, ShareCard(template, item, kind, font)).text
            val name = "${template.id} ${item.id} $font"
            assertEquals(name, item.text, text.text.toString())
            assertEquals(name, item.text.length, text.getLineEnd(text.lineCount - 1))
            for (line in 0 until text.lineCount - 1) {
                val end = text.getLineEnd(line)
                val around = item.text.substring(maxOf(0, end - 12), minOf(item.text.length, end + 12))
                fun inWord(c: Char) = c.isLetter() || Character.getType(c) == Character.NON_SPACING_MARK.toInt()
                assertFalse("$name breaks a word: $around", inWord(item.text[end - 1]) && inWord(item.text[end]))
            }
            for (line in 0 until text.lineCount) assertTrue("$name is too wide", text.getLineMax(line) <= text.width + 1)
            val room = 1920 - (template.box.top + maxOf(template.box.bottom, 31f)) * 10.8f
            assertTrue("$name is too tall", text.height <= room)
        }
    }

    @Test fun ayatAreTheMushafsOwnText() {
        val quran = app.library.quran!!
        for (item in ShareKind.entries.flatMap(::items).filter { it.isQuran }) {
            val (surah, ayah) = item.id.split(':').map(String::toInt)
            assertEquals(quran.verse(VerseKey(surah, ayah))!!.uthmani, item.text.replace("\u2060", ""))
            assertEquals(QuranStore.displayText(quran.verse(VerseKey(surah, ayah))!!.uthmani), item.text)
        }
    }

    @Test fun theDraggedTextStaysOnTheCardAndOffTheLogo() {
        for (template in ShareTemplates.all) for (item in listOf(longest(ShareKind.DUA), handedOver.maxBy { it.text.length })) {
            val plain = CardArt(app, ShareCard(template, item, ShareKind.DUA))
            assertEquals(0f, plain.clampShift(0f), 0f)
            val room = 1920 - (template.box.top + maxOf(template.box.bottom, 31f)) * 10.8f
            val top = template.box.top * 10.8f + (room - plain.text.height) / 2
            assertTrue(template.id, top + plain.clampShift(-1f) * 1920 >= 43)
            assertTrue(template.id, top + plain.text.height + plain.clampShift(1f) * 1920 <= 1920 - 43)
            assertTrue(plain.clampShift(-1f) >= -0.25f && plain.clampShift(1f) <= 0.25f)
            val branded = CardArt(app, ShareCard(template, item, ShareKind.DUA, logo = true, name = true))
            val logoTop = 1920 - (template.brandBottom + 7.5f + 1.2f + 4f) * 10.8f
            assertTrue(template.id, top + branded.text.height + branded.clampShift(1f) * 1920 <= logoTop + 1)
        }
    }

    @Test fun thePictureIsTheSameOnEveryPhone() {
        val card = ShareCard(ShareTemplates.all[0], longest(ShareKind.FRIDAY), ShareKind.FRIDAY, logo = true, name = true)
        val config = android.content.res.Configuration(app.resources.configuration).apply { fontScale = 2f; densityDpi = 160 }
        val other = app.createConfigurationContext(config)
        assertTrue(await { CardArt.picture(app, card, 0f) }.sameAs(await { CardArt.picture(other, card, 0f) }))
    }

    @Test fun cardPictures() {
        sheet("share-ayah-longest", 7, ShareTemplates.all.map { ShareCard(it, longest(ShareKind.AYAH), ShareKind.AYAH, logo = true, name = true) to 0f })
        sheet("share-friday-longest", 7, ShareTemplates.all.map { ShareCard(it, longest(ShareKind.FRIDAY), ShareKind.FRIDAY, name = true) to 0f })
        sheet("share-dua-longest", 7, ShareTemplates.all.map { ShareCard(it, items(ShareKind.DUA).filter { i -> !i.isQuran }.maxBy { i -> i.text.length }, ShareKind.DUA) to 0f })
        sheet("share-dhikr-longest", 7, ShareTemplates.all.mapIndexed { i, t ->
            ShareCard(t, longest(ShareKind.DHIKR), ShareKind.DHIKR, ShareFont.entries[i % ShareFont.entries.size], logo = true, name = true) to 0f
        })
        sheet("share-handed-over-longest", 7, ShareTemplates.all.map { ShareCard(it, handedOver.maxBy { i -> i.text.length }, ShareKind.DHIKR) to 0f })
        val short = items(ShareKind.DHIKR).minBy { it.text.length }
        sheet("share-fonts-short", 9, ShareFont.entries.map { ShareCard(ShareTemplates.all[3], short, ShareKind.DHIKR, it, logo = true) to 0f })
        for ((name, card) in mapOf(
            "share-one-friday" to ShareCard(ShareTemplates.all[1], items(ShareKind.FRIDAY)[0], ShareKind.FRIDAY, logo = true, name = true),
            "share-one-quran-long" to ShareCard(ShareTemplates.all.first { it.id == "09-prophets-mosque-light" }, handedOver.filter { it.isQuran }.maxBy { it.text.length }, ShareKind.DHIKR),
            "share-one-dhikr" to ShareCard(ShareTemplates.all.first { it.id == "16-clock-tower-night" }, longest(ShareKind.DHIKR), ShareKind.DHIKR, ShareFont.AMIRI, name = true),
        )) write(name, await { CardArt.picture(app, card) })
    }

    // The page

    private fun page(name: String, look: Look = Look.LIGHT, kind: ShareKind = ShareKind.AYAH, pinned: ShareItem? = null) {
        router.openShare(kind, pinned)
        shot(name, look) { ShareScreen(kind, pinned) }
    }

    private fun tap(text: String) { compose.onNodeWithText(text).performScrollTo().performClick(); compose.waitForIdle() }

    @Test fun pageInLight() {
        page("share-page")
        compose.onNodeWithText("صور عامة").performScrollTo(); tap("صور عامة"); again("share-page-photos")
        tap("النص"); tap("دعاء"); again("share-page-text")
        compose.onNodeWithContentDescription("النص التالي").performScrollTo().performClick()
        tap("الخط"); again("share-page-fonts")
    }

    @Test fun pageInDark() = page("share-page-dark", Look.CHARCOAL, ShareKind.FRIDAY)
    @Test fun pageInOlive() { app.prefs.shareLogo.value = true; page("share-page-olive", Look.OLIVE, ShareKind.DHIKR) }

    @Test fun pageWithLargeText() = shot("share-page-large") {
        androidx.compose.runtime.CompositionLocalProvider(LocalDensity provides Density(2f, 1.6f)) { ShareScreen(ShareKind.DHIKR, null) }
    }

    @Test fun choicesAreSaved() {
        page("share-page-choices", kind = ShareKind.DHIKR)
        tap("شعار وقار"); tap("اسم وقار")
        assertTrue(app.prefs.shareLogo.value && app.prefs.shareName.value)
        compose.onNodeWithContentDescription("القوس الذهبي").performScrollTo().performClick()
        assertEquals("22-gold-arch", app.prefs.shareTemplate.value)
        tap("الخط"); compose.onNodeWithText("أميري").performScrollTo().performClick()
        assertEquals("amiri", app.prefs.shareFont.value)
        until("full photo") { SharePhotos.cached(ShareTemplates.all[2], small = false) != null }
        again("share-page-choices")
    }

    @Test fun draggingMovesTheTextAndSwipingChangesIt() {
        val mine = handedOver.first { !it.isQuran }
        page("share-page-pinned", pinned = mine, kind = ShareKind.DHIKR)
        val card = compose.onNodeWithContentDescription(mine.text)
        card.performTouchInput { swipe(center, center - Offset(0f, height / 10f), 200) }
        compose.waitForIdle()
        compose.onNodeWithText("إرجاعه للوسط").assertExists()
        again("share-page-dragged")
        compose.onNodeWithText("إرجاعه للوسط").performClick(); compose.waitForIdle()
        compose.onNodeWithText("إرجاعه للوسط").assertDoesNotExist()
        card.performTouchInput { swipe(center, center - Offset(width / 2f, 0f), 200) }
        compose.waitForIdle()
        compose.onNodeWithContentDescription(mine.text).assertDoesNotExist()
        val dhikr = items(ShareKind.DHIKR)
        val today = DailyContent.dayIndex(Instant.now(), app.session.zone).mod(dhikr.size)
        compose.onNodeWithContentDescription(dhikr[(today + 1) % dhikr.size].text).assertExists()
    }

    @Config(shadows = [AnyPathFileProvider::class])
    @Test fun sharingOpensTheSheetWithTheRealPictureAndIsRemembered() {
        val mine = ShareItem("only-here", "سبحان الله وبحمده")
        page("share-page-before", pinned = mine, kind = ShareKind.DHIKR)
        compose.onNodeWithText("الأخيرة").assertDoesNotExist()
        compose.onAllNodesWithContentDescription("مشاركة").onFirst().performClick()
        val started = shadowOf(app)
        until("share sheet") { started.peekNextStartedActivity() != null }
        val chooser = started.nextStartedActivity
        assertEquals(Intent.ACTION_CHOOSER, chooser.action)
        val send = chooser.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)!!
        assertEquals("image/jpeg", send.type)
        assertTrue(send.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION != 0)
        val link = send.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)!!
        assertEquals("com.saudux.waqar.shared", link.authority)
        val picture = BitmapFactory.decodeFile(File(app.cacheDir, "shared_cards/${link.lastPathSegment}").path)
        assertEquals(1080 to 1920, picture.width to picture.height)
        val recent = RecentShares.parse(app.prefs.recentShares.value).single()
        assertEquals(listOf("dhikr", "only-here", "20-wall-shadow", "system", mine.text), listOf(recent.kind, recent.itemId, recent.templateId, recent.font, recent.text))

        // Restoring brings back the text, the template and the font.
        tap("النص"); tap("دعاء")
        app.prefs.shareTemplate.value = "03-moon-sea"; app.prefs.shareFont.value = "amiri"
        tap("الأخيرة"); again("share-page-recent")
        compose.onNodeWithContentDescription(mine.text).performScrollTo().performClick(); compose.waitForIdle()
        assertEquals("20-wall-shadow", app.prefs.shareTemplate.value); assertEquals("system", app.prefs.shareFont.value)
        assertEquals(2, compose.onAllNodesWithContentDescription(mine.text).fetchSemanticsNodes().size)
    }

    @Test fun onlyTheCardsFolderCanBeShared() {
        val provider = app.packageManager.resolveContentProvider("com.saudux.waqar.shared", 0)!!
        assertFalse(provider.exported); assertTrue(provider.grantUriPermissions)
        Assume.assumeTrue("not on Windows, see AnyPathFileProvider", File.separatorChar == '/')
        val link = await { ShareTargets.link(app, byteArrayOf(1, 2)) }
        assertEquals("/cards/", link.path!!.substringBeforeLast('/') + "/")
        assertEquals(2, app.contentResolver.openInputStream(link)!!.use { it.readBytes() }.size)
        val other = File(app.cacheDir, "ShareBackgrounds/list.json")
        assertTrue(runCatching { FileProvider.getUriForFile(app, "com.saudux.waqar.shared", other) }.isFailure)
    }

    private fun install(name: String) = shadowOf(app.packageManager).installPackage(
        PackageInfo().apply { packageName = name; applicationInfo = ApplicationInfo().apply { packageName = name; enabled = true } },
    )

    @Test fun quickButtonsShowOnlyForInstalledApps() {
        page("share-page-none")
        compose.onNodeWithContentDescription("ستوري إنستقرام").assertDoesNotExist()
        compose.onNodeWithContentDescription("سناب شات").assertDoesNotExist()
    }

    @Config(shadows = [AnyPathFileProvider::class])
    @Test fun instagramAndSnapchatGetThePicture() {
        install(ShareTargets.INSTAGRAM); install(ShareTargets.SNAPCHAT)
        page("share-page-apps")
        val started = shadowOf(app)
        compose.onNodeWithContentDescription("ستوري إنستقرام").performClick()
        until("Instagram") { started.peekNextStartedActivity() != null }
        val story = started.nextStartedActivity
        assertEquals("com.instagram.share.ADD_TO_STORY", story.action); assertEquals(ShareTargets.INSTAGRAM, story.`package`)
        assertEquals("content", story.data!!.scheme); assertNotNull(story.getStringExtra("source_application"))
        compose.onNodeWithContentDescription("سناب شات").performClick()
        until("Snapchat") { started.peekNextStartedActivity() != null }
        assertEquals(ShareTargets.SNAPCHAT, started.nextStartedActivity.`package`)
    }

    @Test fun savingWritesAJpegToThePhotos() {
        val photos = shadowOf(app.contentResolver)
        val out = ByteArrayOutputStream()
        // The next picture Robolectric's photo store hands out.
        photos.registerOutputStream(Uri.withAppendedPath(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, "1"), out)
        page("share-page-save")
        compose.onNodeWithContentDescription("حفظ الصورة").performClick()
        until("saved") { compose.onAllNodesWithTextCount("انحفظت في الصور") == 1 }
        again("share-page-saved")
        val picture = BitmapFactory.decodeByteArray(out.toByteArray(), 0, out.size())
        assertEquals(1080 to 1920, picture.width to picture.height)
    }

    private fun androidx.compose.ui.test.junit4.ComposeTestRule.onAllNodesWithTextCount(text: String) =
        onAllNodes(androidx.compose.ui.test.hasText(text)).fetchSemanticsNodes().size

    @Test fun theButtonsFoldAboveTheTabBarAndComeBack() {
        router.openShare(ShareKind.AYAH)
        shot("share-root") { WaqarRoot(router) }
        assertNull(router.shareAccessory)
        compose.onNodeWithText("اسم وقار").performTouchInput { swipeUp(startY = centerY, endY = centerY - 600f) }
        until("folded") { router.shareAccessory != null }
        again("share-root-folded")
        compose.onNodeWithContentDescription("حفظ الصورة").assertDoesNotExist()
        compose.onNodeWithContentDescription("مشاركة البطاقة").performClick()
        until("open again") { router.shareAccessory == null }
        compose.onNodeWithContentDescription("حفظ الصورة").assertExists()
        again("share-root-open-again")

        // Another tab and back: the same visit, still scrolled and open.
        router.select(WaqarTab.QIBLA); compose.waitForIdle()
        router.select(WaqarTab.MORE); compose.waitForIdle()
        compose.onNodeWithContentDescription("حفظ الصورة").performClick()
        until("folded after use") { router.shareAccessory != null }
        router.back()
        until("closed") { router.shareAccessory == null }
        // A new visit starts at the top with the buttons.
        router.push(Screen.Share())
        until("new visit") { compose.onAllNodes(hasContentDescription("حفظ الصورة")).fetchSemanticsNodes().size == 1 }
        assertNull(router.shareAccessory)
    }

    @Test fun theFoldedButtonFloatsWhileARecitationPlays() {
        app.listening.play(app.library.audio.track(Reciter.entries.first(), 1)!!.copy(url = "https://127.0.0.1/none.mp3"))
        router.openShare(ShareKind.AYAH)
        shot("share-page-playing", Look.OLIVE) { WaqarRoot(router) }
        compose.onNodeWithText("اسم وقار").performTouchInput { swipeUp(startY = centerY, endY = centerY - 600f) }
        until("folded") { compose.onAllNodes(hasContentDescription("مشاركة البطاقة")).fetchSemanticsNodes().isNotEmpty() }
        assertNull(router.shareAccessory)
        again("share-page-playing")
        compose.onNodeWithContentDescription("مشاركة البطاقة").performClick(); compose.waitForIdle()
        compose.onNodeWithContentDescription("حفظ الصورة").assertExists()
    }

    // Home

    @Config(shadows = [AnyPathFileProvider::class])
    @Test fun fridayCard() = friday("share-friday-home", Look.LIGHT)
    @Config(shadows = [AnyPathFileProvider::class])
    @Test fun fridayCardInDark() = friday("share-friday-home-dark", Look.CHARCOAL)

    private fun friday(name: String, look: Look) {
        install(ShareTargets.INSTAGRAM)
        shot(name, look) { Column(Modifier.padding(12.dp)) { FridayHomeCard() } }
        val texts = items(ShareKind.FRIDAY)
        val day = DailyContent.dayIndex(app.session.clock, app.session.zone)
        val deck = compose.onNodeWithContentDescription(texts[day.mod(texts.size)].text)
        deck.performTouchInput { swipe(center, center - Offset(120f, 0f), 200) }
        compose.waitForIdle()
        val second = texts[(day + 1).mod(texts.size)]
        compose.onNodeWithContentDescription(second.text).assertExists()
        compose.onNodeWithText("أرسلها").performClick()
        until("share sheet") { shadowOf(app).peekNextStartedActivity() != null }
        assertEquals(second.id, RecentShares.parse(app.prefs.recentShares.value).single().itemId)
        compose.onNodeWithText("غيّر").performClick()
        assertEquals("21-arch-mosque", app.prefs.shareTemplate.value)
        assertEquals(second, (router.stack(WaqarTab.MORE).single() as Screen.Share).pinned)
    }

    // The owner's backgrounds (D186)

    private fun row(name: String, path: String = "$name.jpg", rights: Boolean = true, kind: String = "photos") =
        """{"id":"$name","name":"$name","path":"$path","rights_confirmed":$rights,"kind":"$kind","more":1}"""

    @Test fun ownersBackgroundsComeGoAndSurviveFailures() {
        val jpeg = app.assets.open("ShareBackground-03-moon-sea.imageset/03-moon-sea.jpg").use { it.readBytes() }
        var list: String? = "[${row("a", kind = "waqar")},${row("b", rights = false)},${row("bad", path = "../x.jpg")}]"
        val keys = mutableListOf<String?>()
        RemoteBackgrounds.fetch = { url, key ->
            asked += url; keys += key
            if (url == RemoteBackgrounds.LIST_URL) list?.encodeToByteArray() else jpeg
        }
        fun refresh() = await { RemoteBackgrounds.refresh(app, "test-key") }
        fun names() = RemoteBackgrounds.cached(app).map(RemoteBackground::name)

        assertFalse("no key, no request", await { RemoteBackgrounds.refresh(app, null) }); assertTrue(asked.isEmpty())
        assertTrue(refresh())
        assertEquals(listOf("a", "b"), names())
        assertEquals(listOf("test-key", null, null), keys)
        assertFalse("nothing new", refresh())
        assertEquals("each photo is downloaded once", 2, asked.count { it.startsWith(RemoteBackgrounds.PHOTO_URL) })
        for (bad in listOf(null, "<html>", "{\"message\":\"no\"}")) { list = bad; assertFalse(refresh()); assertEquals(listOf("a", "b"), names()) }

        val mine = ShareTemplates.available(app).first { it.id == "remote-a" }
        write("share-remote", await { CardArt.picture(app, ShareCard(mine, longest(ShareKind.DUA), ShareKind.DUA, logo = true, name = true)) })
        app.applicationInfo.flags = app.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE.inv()
        assertEquals(listOf("remote-a"), ShareTemplates.available(app).map { it.id } - ShareTemplates.all.map { it.id }.toSet())

        list = "[${(1..60).joinToString { row("n$it") }}]"
        assertTrue(refresh())
        assertEquals(RemoteBackgrounds.LIMIT, names().size)
        assertFalse("a hidden photo is removed", File(app.cacheDir, "ShareBackgrounds/a.jpg").exists())
    }
}

/** Android's own provider compares paths with `/`, so on Windows it refuses every file. */
@Implements(FileProvider::class)
class AnyPathFileProvider {
    companion object {
        @JvmStatic @Implementation
        fun getUriForFile(context: Context, authority: String, file: File): Uri {
            check(file.parentFile == File(context.cacheDir, "shared_cards"))
            return Uri.parse("content://$authority/cards/${file.name}")
        }
    }
}
