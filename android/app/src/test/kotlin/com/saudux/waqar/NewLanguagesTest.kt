package com.saudux.waqar

import android.graphics.Typeface
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.github.takahirom.roborazzi.captureRoboImage
import com.saudux.waqar.core.EncKind
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.adhkar.AdhkarScreen
import com.saudux.waqar.ui.calendar.HijriCalendarScreen
import com.saudux.waqar.ui.home.Home
import com.saudux.waqar.ui.more.MeaningLanguagesScreen
import com.saudux.waqar.ui.more.MeaningsQuestion
import com.saudux.waqar.ui.more.MoreScreen
import com.saudux.waqar.ui.more.Source
import com.saudux.waqar.ui.more.SourceDetailScreen
import com.saudux.waqar.ui.names.NamePage
import com.saudux.waqar.ui.prayer.NotificationSettingsScreen
import com.saudux.waqar.ui.prayer.PrayerTimes
import com.saudux.waqar.ui.quran.QuranScreen
import com.saudux.waqar.ui.quran.VerseMeaningCard
import com.saudux.waqar.ui.quran.rememberMeanings
import com.saudux.waqar.ui.ramadan.RamadanScreen
import com.saudux.waqar.widget.WidgetFonts
import java.io.File
import java.time.LocalDate
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.annotation.Config

private const val TALL = "ar-rSA-w390dp-h1700dp-port-xhdpi"

/** D281: the ten languages after English, and the published texts beside the Arabic. */
class NewLanguagesTest : Shots() {
    private val date = LocalDate.of(2026, 12, 19)
    private fun days() = (0L..2L).map { app.session.prayerDay(date.plusDays(it))!! }
    private fun after(prayer: Prayer, minutes: Long) = days().first().time(prayer).plusSeconds(minutes * 60)

    @After fun backToArabic() { app.enc.reset(); Words.use(Language.ARABIC) }

    @Test fun allOfThemAreOfferedEachWithItsWords() {
        app.languages
        assertEquals("ar en ur id tr fr bn hi fa ru es de", Language.entries.joinToString(" ") { it.code })
        // The phone's own settings offer the same ones.
        val listed = Regex("android:name=\"(\\w+)\"").findAll(File("src/main/res/xml/languages.xml").readText()).map { it.groupValues[1] }.toList()
        assertEquals(Language.OWN.map { it.code }, listed)
        val russian = Words.parse(app.assets.open("lang/ru.json").bufferedReader().use { it.readText() })
        for (plural in listOf("آيات", "سور", "أيام", "صفحات", "ركعات")) assertNotNull(plural, russian["$plural|few"])
    }

    @Test fun thePhonesNamesForTheWidgetsAreInEveryLanguage() {
        fun keys(folder: String) = Regex("<string name=\"(\\w+)\"").findAll(File("src/main/res/$folder/widget_strings.xml").readText()).map { it.groupValues[1] }.toList()
        for (language in Language.OWN - Language.ARABIC) assertEquals(language.code, keys("values"), keys("values-" + if (language.code == "id") "in" else language.code))
    }

    @Test fun aLanguageWithoutItsLettersInPlexHasThePhonesFace() {
        val fonts = WidgetFonts(app)
        for (language in Language.OWN) {
            app.choose(language)
            val plex = language.code !in listOf("tr", "bn", "hi", "ru")
            assertEquals(language.code, plex, WaqarFonts.words == WaqarFonts.plex)
            assertEquals(language.code, plex, fonts.plex !== Typeface.DEFAULT)
            assertSame("adhkar keep the app's face", fonts.arabic, fonts.of("سبحان الله"))
        }
    }

    // The main pages: nothing cut, and each from its own side

    private fun nodes(node: SemanticsNode): List<SemanticsNode> = listOf(node) + node.children.flatMap(::nodes)

    /** Words that end in «…». */
    private fun cut(): List<String> = compose.onAllNodes(isRoot(), useUnmergedTree = true).fetchSemanticsNodes().flatMap(::nodes).mapNotNull { node ->
        val results = mutableListOf<TextLayoutResult>()
        node.config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action?.invoke(results)
        val result = results.firstOrNull() ?: return@mapNotNull null
        val text = node.config.getOrNull(SemanticsProperties.Text)?.joinToString { it.text }.orEmpty()
        // A name that shrinks to its room says it all the same.
        // A word cut in two at the end of a line.
        val broken = (0 until result.lineCount - 1).any { line -> result.getLineEnd(line).let { it in 1 until text.length && text[it - 1].isLetter() && text[it].isLetter() } }
        // Cut at its edge, or a line that is not shown at all.
        val hidden = result.lineCount > 0 && (result.getLineEnd(result.lineCount - 1) < text.trimEnd().length || (0 until result.lineCount).any { result.getLineRight(it) - result.getLineLeft(it) > result.size.width + 2 })
        text.takeIf { broken || hidden || (0 until result.lineCount).any(result::isLineEllipsized) || result.didOverflowHeight && result.lineCount >= result.layoutInput.maxLines && result.layoutInput.maxLines > 1 }
    }.distinct()

    private fun pages(code: String) {
        val language = Language.of(code)!!
        app.choose(language)
        var page by mutableStateOf<@Composable () -> Unit>({ })
        var side: LayoutDirection? = null
        shot("$code-home") { side = LocalLayoutDirection.current; page() }
        val left = mutableListOf<String>()
        for ((name, content) in listOf<Pair<String, @Composable () -> Unit>>(
            "home" to { Home(app.session, days()) { after(Prayer.ASR, -40) } }, "times" to { PrayerTimes(app.session, days()) { after(Prayer.ASR, -40) } },
            "more" to { MoreScreen() }, "adhkar" to { AdhkarScreen() }, "quran" to { QuranScreen() }, "notifications" to { NotificationSettingsScreen() },
            "calendar" to { HijriCalendarScreen() }, "ramadan" to { RamadanScreen() }, "root" to { WaqarRoot(router) },
        )) {
            compose.runOnUiThread { page = content }
            again("$code-$name")
            left += cut().map { "$name: $it" }
        }
        assertEquals(if (language.isRtl) LayoutDirection.Rtl else LayoutDirection.Ltr, side)
        File("build/shots/cut-$code.txt").writeText(left.joinToString("\n"))
        // The dua on Home is a preview in every language.
        assertEquals(emptyList<String>(), left.filterNot { line -> line.count { it in '\u064B'..'\u0652' } > 6 })
    }

    @Test @Config(qualifiers = TALL) fun german() = pages("de")
    @Test @Config(qualifiers = TALL) fun russian() = pages("ru")
    @Test @Config(qualifiers = TALL) fun urdu() = pages("ur")
    @Test @Config(qualifiers = TALL) fun persian() = pages("fa")
    @Test @Config(qualifiers = TALL) fun hindi() = pages("hi")
    @Test @Config(qualifiers = TALL) fun bengali() = pages("bn")
    @Test @Config(qualifiers = TALL) fun turkish() = pages("tr")
    @Test @Config(qualifiers = TALL) fun french() = pages("fr")
    @Test @Config(qualifiers = TALL) fun spanish() = pages("es")
    @Test @Config(qualifiers = TALL) fun indonesian() = pages("id")

    // The published texts, made up, from a server inside the test

    private fun serve(): TinyServer {
        val quran = EncFixture.zip(EncFixture.quran(app, "urdu_test", "ur", "اردو ترجمہ", "ترجمہ"))
        val french = EncFixture.zip(EncFixture.quran(app, "french_test", "fr", "Français", "sens"))
        val ids = app.library.adhkar.entries.map { it.id }.filter { it.startsWith("MORNING") }
        val adhkar = EncFixture.zip("""{"language":"ur","dir":"rtl","books":[{"id":1,"title":"حصن المسلم","version":"2","source":"IslamHouse.com","url":"https://islamhouse.com/ur/books/1/"}],
            "items":{${ids.drop(1).joinToString(",") { """"$it":{"text":"[نمونہ معنی]","book":0}""" }},"${ids[0]}":{"quran":"2:255"}}}""")
        val names = EncFixture.zip("""{"language":"ur","dir":"rtl","source":"TerminologyEnc.com","url":"https://terminologyenc.com/ur/","version":"2026-12-29",
            "items":{${app.library.names!!.names.joinToString(",") { """"${it.id}":{"name":"[نام]","meaning":"[نمونہ وضاحت]"}""" }}}}""")
        fun entry(kind: String, id: String, code: String, native: String, english: String, dir: String, data: ByteArray) = EncFixture.entry(id, code, native, english, dir, "1.0", "$kind/$id-1.0.json.gz", data)
        val index = """{"format":1,"made":"2026-12-29","meanings":[${entry("meanings", "urdu_test", "ur", "اردو", "Urdu", "rtl", quran)},${entry("meanings", "french_test", "fr", "Français", "French", "ltr", french)}],"tafsirs":[],
            "adhkar":[${entry("adhkar", "adhkar_test", "ur", "اردو", "Urdu", "rtl", adhkar)}],"names":[${entry("names", "names_test", "ur", "اردو", "Urdu", "rtl", names)}]}"""
        return TinyServer(mutableMapOf("index.json" to index.toByteArray(), "meanings/urdu_test-1.0.json.gz" to quran, "meanings/french_test-1.0.json.gz" to french,
            "adhkar/adhkar_test-1.0.json.gz" to adhkar, "names/names_test-1.0.json.gz" to names)).also { app.enc.reset(); app.enc.base = it.base; app.enc.allowsNetwork = true }
    }

    private fun downloadAll() = await { app.enc.refresh(force = true); app.texts.missing().map { (kind, item) -> app.enc.download(kind, item) }.forEach { it.join() } }
    private fun waitFor(what: () -> Boolean) {
        val limit = System.nanoTime() + 30_000_000_000
        while (!what()) {
            check(System.nanoTime() < limit) { "still not there after half a minute" }
            org.robolectric.Shadows.shadowOf(android.os.Looper.getMainLooper()).idleFor(java.time.Duration.ofMillis(20))
            compose.mainClock.advanceTimeBy(20)
            Thread.sleep(5)
        }
        compose.waitForIdle()
    }
    private fun sees(text: String) = compose.onAllNodesWithText(text, substring = true).fetchSemanticsNodes().isNotEmpty()

    @Test fun oneQuestionBringsTheMeaningsOfTheLanguage() = serve().use { server ->
        app.choose(Language.of("ur")!!)
        compose.setContent { com.saudux.waqar.ui.WaqarTheme(com.saudux.waqar.ui.Look.LIGHT) { MeaningsQuestion() } }
        waitFor { sees(tr("تنزيل المعاني بلغتك؟")) }
        compose.onAllNodes(isRoot())[1].captureRoboImage("build/shots/ur-question.png")
        assertEquals("only the list before the answer", listOf("index.json"), server.asked.toList())
        compose.onNodeWithText(tr("تنزيل")).performClick()
        waitFor { listOf(EncKind.MEANINGS, EncKind.ADHKAR, EncKind.NAMES).all { app.enc.installed(it).isNotEmpty() } }
        assertEquals(setOf("ur"), app.enc.asked)
        assertFalse(sees(tr("تنزيل المعاني بلغتك؟")))
    }

    @Test fun laterMeansNotNowAndIsNotAskedAgain() = serve().use { server ->
        app.choose(Language.of("ur")!!)
        compose.setContent { com.saudux.waqar.ui.WaqarTheme(com.saudux.waqar.ui.Look.LIGHT) { MeaningsQuestion() } }
        waitFor { sees(tr("تنزيل المعاني بلغتك؟")) }
        compose.onNodeWithText(tr("ليس الآن")).performClick()
        compose.waitForIdle()
        assertFalse(sees(tr("تنزيل المعاني بلغتك؟")))
        assertEquals(listOf("index.json"), server.asked.toList())
    }

    @Test fun adhkarHaveTheirMeaningUnderThem() = serve().use {
        app.choose(Language.of("ur")!!)
        app.enc.allowsNetwork = false
        shot("ur-adhkar-none") { AdhkarScreen() }
        assertTrue("no switch before there is anything to show", compose.onAllNodesWithTag("adhkar.meaning").fetchSemanticsNodes().isEmpty())
        app.enc.allowsNetwork = true
        downloadAll()
        compose.runOnUiThread { router.adhkarSection = com.saudux.waqar.core.TimedAdhkar.MORNING }
        waitFor { sees("ترجمہ 2:255") }
        compose.onAllNodesWithText("اردو ترجمہ · v1.0 · Source: QuranEnc.com").onFirst().assertExists()
        again("ur-adhkar-verse")
        compose.onNodeWithText(tr("التالي")).performClick()
        waitFor { sees("[نمونہ معنی]") }
        compose.onAllNodesWithText("حصن المسلم · v2 · Source: IslamHouse.com").onFirst().assertExists()
        again("ur-adhkar-meaning")
        compose.onNodeWithTag("adhkar.meaning").performClick()
        compose.waitForIdle()
        assertFalse(sees("[نمونہ معنی]")); assertFalse(app.prefs.adhkarMeaning.value)
    }

    @Test fun aNameHasItsMeaningInTheLanguage() = serve().use {
        app.choose(Language.of("ur")!!)
        downloadAll()
        shot("ur-name") { NamePage(app.library.names!!, LocalDate.of(2026, 12, 28), null) }
        waitFor { sees("[نمونہ وضاحت]") }
        compose.onNodeWithTag("names.explanation").performScrollTo()
        // The sources are closed until they are asked for (D292).
        compose.onNodeWithTag("page.sources").performScrollTo().performClick()
        compose.onNodeWithText("Source: TerminologyEnc.com").performScrollTo().assertIsDisplayed()
        again("ur-name")
    }

    /** Nobody published the names in French, German or Spanish: the English meanings stand there, and say so. */
    @Test fun namesAreInEnglishWhereNobodyTranslatedThem() = serve().use { server ->
        server.files["index.json"] = server.files["index.json"]!!.decodeToString().replace("\"id\":\"names_test\",\"language\":\"ur\"", "\"id\":\"names_test\",\"language\":\"en\"").toByteArray()
        app.choose(Language.of("fr")!!)
        await { app.enc.refresh(force = true) }
        assertEquals(listOf("french_test", "names_test"), app.texts.missing().map { it.second.id })
        downloadAll()
        assertEquals("names_test", app.texts.namesItem()!!.id)
        assertTrue(app.texts.missing().isEmpty())
        app.choose(Language.ARABIC)
        assertEquals(null, app.texts.namesItem())
    }

    @Test fun anyLanguageOfTheMeaningsCanBeChosen() = serve().use {
        shot("meaning-languages") { MeaningLanguagesScreen() }
        waitFor { sees("Français") }
        again("meaning-languages")
        compose.onNode(hasSetTextAction()).performTextInput("fren")
        compose.waitForIdle()
        assertFalse(sees("اردو"))
        compose.onNodeWithText("Français").performClick()
        waitFor { app.prefs.quranMeaning.value == "french_test" }
        again("meaning-languages-chosen")
        assertEquals("french_test", app.texts.meaningId)
    }

    @Test fun aChoiceMadeWhileAnotherIsOnItsWayStays() = serve().use { server ->
        server.hold = java.util.concurrent.CountDownLatch(1)
        shot("meaning-languages-two") { MeaningLanguagesScreen() }
        waitFor { sees("Français") }
        compose.onNodeWithText("Français").performClick()
        waitFor { app.enc.progress(EncKind.MEANINGS, "french_test") != null }
        compose.onNodeWithText("English").performClick()
        compose.waitForIdle()
        server.hold!!.countDown()
        waitFor { app.enc.installed(EncKind.MEANINGS, "french_test") != null }
        assertEquals("english_rwwad", app.prefs.quranMeaning.value)
    }

    @Test fun aTranslationFromTheRightIsReadFromTheRight() = serve().use {
        await { app.enc.refresh(force = true); app.enc.download(EncKind.MEANINGS, app.enc.index!!.item(EncKind.MEANINGS, "urdu_test")!!).join() }
        app.prefs.quranMeaning.value = "urdu_test"
        val verse = app.library.quran!!.page(42).last()
        shot("ar-meaning-urdu") { Box(Modifier.padding(top = 40.dp)) { VerseMeaningCard(verse, rememberMeanings(), 100f, 700f) } }
        waitFor { sees("ترجمہ ${verse.key.surah}:${verse.key.ayah}") }
        again("ar-meaning-urdu")
        assertTrue(app.texts.meanings("urdu_test")!!.isRtl)
    }

    @Test @Config(qualifiers = TALL) fun theSourcesNameWhatIsOnThePhone() = serve().use {
        app.choose(Language.of("ur")!!)
        downloadAll()
        var source by mutableStateOf(Source.MEANINGS)
        shot("ur-source-meanings") { key(source) { SourceDetailScreen(source.id) } }
        for ((next, credit) in listOf(Source.MEANINGS to "اردو - test · v1.0 · Source: QuranEnc.com", Source.TAFSIR to "التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف · v1.0.1",
            Source.ADHKAR_MEANINGS to "حصن المسلم · v2 · Source: IslamHouse.com", Source.NAMES to app.library.names!!.listSource!!.text)) {
            compose.runOnUiThread { source = next }
            waitFor { sees(credit) }
            again("ur-source-${next.id}")
        }
    }
}
