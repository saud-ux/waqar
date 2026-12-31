package com.saudux.waqar

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.notify.AdhanSound
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.AsrMethod
import com.saudux.waqar.core.CalcMethod
import com.saudux.waqar.core.HighLatitude
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.TimedAdhkar
import com.saudux.waqar.core.UmrahStep
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.WaqarTheme
import com.saudux.waqar.ui.adhkar.AdhkarScreen
import com.saudux.waqar.ui.calendar.HijriCalendarScreen
import com.saudux.waqar.ui.home.Home
import com.saudux.waqar.ui.listening.FavoriteRecitationsScreen
import com.saudux.waqar.ui.listening.FullPlayer
import com.saudux.waqar.ui.listening.ListeningHome
import com.saudux.waqar.ui.listening.RecitationsScreen
import com.saudux.waqar.ui.listening.RecitersScreen
import com.saudux.waqar.ui.more.MoreScreen
import com.saudux.waqar.ui.more.MyFeedbackScreen
import com.saudux.waqar.ui.more.Source
import com.saudux.waqar.ui.more.SourceDetailScreen
import com.saudux.waqar.ui.more.SourcesScreen
import com.saudux.waqar.ui.more.WidgetEditorScreen
import com.saudux.waqar.ui.more.WidgetsScreen
import com.saudux.waqar.ui.prayer.CityPickerScreen
import com.saudux.waqar.ui.prayer.FocusGuideScreen
import com.saudux.waqar.ui.prayer.IqamaSettingsScreen
import com.saudux.waqar.ui.prayer.NotificationSettingsScreen
import com.saudux.waqar.ui.prayer.PrayerAdvancedScreen
import com.saudux.waqar.ui.prayer.PrayerLocationScreen
import com.saudux.waqar.ui.prayer.PrayerSoundScreen
import com.saudux.waqar.ui.prayer.PrayerTimes
import com.saudux.waqar.ui.prayer.ReminderKindSettings
import com.saudux.waqar.ui.qibla.QiblaScreen
import com.saudux.waqar.ui.quran.KhatmaBook
import com.saudux.waqar.ui.quran.QuranScreen
import com.saudux.waqar.ui.quran.QuranSearchScreen
import com.saudux.waqar.ui.quran.ReaderScreen
import com.saudux.waqar.ui.ramadan.RamadanScreen
import com.saudux.waqar.ui.share.SharePhotos
import com.saudux.waqar.ui.share.ShareScreen
import com.saudux.waqar.ui.share.ShareTemplates
import com.saudux.waqar.ui.umrah.UmrahScreen
import com.saudux.waqar.widget.WidgetKind
import com.saudux.waqar.widget.drawWidget
import java.io.File
import java.time.LocalDate
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.annotation.Config

private const val TALL = "ar-rSA-w390dp-h1700dp-port-xhdpi"

/** D215: the app in more than one language. The words are global, so every test ends in Arabic. */
class LanguageTest : Shots() {
    private val arabic = Regex("[\\u0621-\\u064A]")
    private val english get() = Words.parse(app.assets.open("lang/en.json").bufferedReader().use { it.readText() })

    @After fun backToArabic() = Words.use(Language.ARABIC)

    // The files

    @Test fun everyWordInTheSourceIsInEveryLanguage() {
        val used = listOf("src/main/kotlin", "../core/src/main/kotlin").flatMap { File(it).walk().filter { f -> f.extension == "kt" } }
            .flatMap { file -> Regex("\\btr\\(\"((?:[^\"\\\\]|\\\\.)*)\"").findAll(file.readText()).map { it.groupValues[1] } }
            .filter { '$' !in it && arabic in it }.toSet()
        assertTrue("found ${used.size}", used.size > 600)
        for (language in Language.entries - Language.ARABIC) {
            val table = Words.parse(app.assets.open("lang/${language.code}.json").bufferedReader().use { it.readText() })
            assertEquals(emptyList<String>(), used.filter { it !in table })
            assertEquals("surahs", (1..114).toList(), (1..114).filter { !table["surah.$it"].isNullOrBlank() })
            val slot = Regex("\\{\\d*\\}")
            assertEquals(emptyList<String>(), table.filter { (k, v) -> slot.findAll(k).count() != slot.findAll(v).count() }.keys.toList())
        }
        // Only the dua inside «» stays in its own letters.
        assertEquals(emptyList<String>(), english.filter { (_, v) -> arabic in v.replace(Regex("«[^»]*»"), "") }.keys.toList())
    }

    @Test fun everyNameHasItsEnglish() {
        app.choose(Language.ENGLISH)
        val names = Prayer.entries.map { it.title } + Reciter.entries.map { it.title } + CalcMethod.entries.map { it.title } + AsrMethod.entries.map { it.title } +
            HighLatitude.entries.map { it.title } + WaqarTab.entries.map { it.title } + ShareKind.entries.map { it.title } + AdhkarSection.entries.map { it.title } +
            TimedAdhkar.entries.map { it.title } + UmrahStep.entries.map { it.fullName } + AdhanSound.entries.map { it.title } +
            Source.entries.flatMap { listOf(it.title, it.subtitle) + it.notes + it.links.map { l -> l.first } + it.licenses.map { l -> l.first } } +
            (0L..400L).flatMap { HijriDay(LocalDate.of(2026, 1, 1).plusDays(it)).let { d -> listOf(d.fullText, d.gregorianText, d.monthYear) } } + Language.entries.map { it.title }
        assertEquals(emptyList<String>(), names.filter { arabic in it }.distinct())
        assertEquals("1 minute", Arabic.count(1, "دقيقة", "دقيقتان", "دقائق")); assertEquals("2 pages", Arabic.pages(2)); assertEquals("604 pages", Arabic.pages(604))
        assertEquals("in 2 hours and 15 minutes", Arabic.relativeTime(8100)); assertEquals("1 hour ago", Arabic.relativeTime(-3600))
        assertEquals("Surah Al-Kahf", tr("سورة {}", app.library.quran!!.surah(18)!!.title.removePrefix("Surah ")))
    }

    // Choosing

    @Test fun aNewUserIsAskedFirstAndThenAboutThePlace() {
        app.prefs.didShowLocationChoice.value = false
        compose.setContent { key(app.languages.current) { WaqarTheme(Look.LIGHT) { WaqarRoot(router) } } }
        compose.onNodeWithText("أهلًا بك في وقار").assertIsDisplayed()
        again("language-welcome")
        compose.onNodeWithText("English").performClick()
        compose.waitForIdle()
        assertEquals(Language.ENGLISH, app.languages.current); assertTrue(app.languages.isChosen)
        compose.onNodeWithText("Before you start").assertIsDisplayed()
        again("language-welcome-place")
    }

    /** D276: a new app is light whatever the phone is, and says what it will ask for before the phone asks. */
    @Test fun aNewAppIsLightAndExplainsItsPermissions() {
        assertEquals("light", app.prefs.appearance.value)
        assertEquals(Look.LIGHT, com.saudux.waqar.ui.Appearance.of(app.prefs.appearance.value).look(deviceIsDark = true))
        app.choose(Language.ARABIC)
        app.prefs.didShowLocationChoice.value = false
        compose.setContent { key(app.languages.current) { WaqarTheme(Look.LIGHT) { WaqarRoot(router) } } }
        compose.onNodeWithText("قبل أن تبدأ").assertIsDisplayed()
        compose.onNodeWithText("متابعة").assertIsDisplayed()
        // The last choice is whole on the screen, not under its edge.
        val screen = app.resources.displayMetrics.heightPixels
        assertTrue(compose.onNodeWithText("ليس الآن").fetchSemanticsNode().boundsInWindow.bottom < screen)
        again("welcome-permissions")
    }

    /** D279: a dark phone opens a light app on the light page colour, and each choice on its own. */
    @Test fun theOpeningWindowFollowsTheAppsLook() {
        fun window(appearance: com.saudux.waqar.ui.Appearance) = android.view.ContextThemeWrapper(app, appearance.window).theme
            .obtainStyledAttributes(intArrayOf(android.R.attr.windowBackground)).let { a -> a.getColor(0, 0).also { a.recycle() } }
        val (ivory, night, olive) = listOf(0xFFF5F0E8, 0xFF121110, 0xFF1C2620).map { it.toInt() }
        for ((phone, own) in listOf("+notnight" to ivory, "+night" to night)) {
            org.robolectric.RuntimeEnvironment.setQualifiers(phone)
            assertEquals(listOf(ivory, night, olive, own), com.saudux.waqar.ui.Appearance.entries.map(::window))
        }
    }

    @Test fun whoUsedTheAppBeforeStaysInArabicAndIsNotAsked() {
        assertFalse(app.languages.isChosen); assertEquals(Language.ARABIC, app.languages.current)
        compose.setContent { key(app.languages.current) { WaqarTheme(Look.LIGHT) { WaqarRoot(router) } } }
        compose.onAllNodesWithText("أهلًا بك في وقار").fetchSemanticsNodes().let { assertTrue(it.isEmpty()) }
    }

    @Test fun theCardChangesTheWholeAppAndThePhonesSettings() {
        assertEquals("الرياض", app.session.place!!.cityName)
        router.select(WaqarTab.MORE)
        compose.setContent { key(app.languages.current) { WaqarTheme(Look.LIGHT) { WaqarRoot(router) } } }
        compose.onNodeWithText("لغات أخرى").performScrollTo()
        again("language-card-ar")
        compose.onNodeWithText("لغات أخرى").performClick(); compose.waitForIdle()
        compose.onNodeWithText("الإنجليزية").assertIsDisplayed()
        again("language-list-ar")
        compose.onNodeWithText("الإنجليزية").performClick(); compose.waitForIdle()
        compose.onNodeWithText("Language · اللغة").assertIsDisplayed()
        again("language-card-en")
        assertEquals("Riyadh", app.session.place!!.cityName)
        assertEquals("en", app.getSystemService(android.app.LocaleManager::class.java).applicationLocales.toLanguageTags())
        val notices = app.getSystemService(android.app.NotificationManager::class.java).notificationChannels.map { it.name.toString() }
        assertEquals(emptyList<String>(), notices.filter { arabic in it })
        compose.onNodeWithText("العربية").performClick(); compose.waitForIdle()
        assertEquals("الرياض", app.session.place!!.cityName)
        compose.onNodeWithText("اللغة · Language").assertIsDisplayed()
    }

    // Every page in English. What is sacred text stays in Arabic; the page says which words it allows.

    private fun english(name: String, look: Look = Look.LIGHT, allowed: (String) -> Boolean = { false }, content: @Composable () -> Unit) {
        app.choose(Language.ENGLISH)
        shot("en-$name", look, content)
        assertEquals(emptyList<String>(), arabicLeft(allowed))
    }

    private fun arabicLeft(allowed: (String) -> Boolean) =
        compose.onAllNodes(isRoot(), useUnmergedTree = true).fetchSemanticsNodes().flatMap(::words).distinct().filter { arabic in it && !allowed(it) }

    private fun words(node: SemanticsNode): List<String> = node.config.let { c ->
        (c.getOrElseNullable(SemanticsProperties.Text) { null }?.map { it.text } ?: emptyList()) +
            (c.getOrElseNullable(SemanticsProperties.ContentDescription) { null } ?: emptyList()) +
            listOfNotNull(c.getOrElseNullable(SemanticsProperties.StateDescription) { null })
    } + node.children.flatMap(::words)

    /** D266: the names stay in their own letters, whatever the language. */
    private fun isNameOfAllah(text: String) = app.library.names!!.names.any { it.name == text }

    /** Verses and adhkar: with their vowel marks, or long and wholly Arabic as a screen reader gets them. */
    private val verse = { text: String ->
        text.count { it in '\u064B'..'\u0652' } * 5 > text.count { it in '\u0621'..'\u064A' } || text.length > 25 && text.none { it in 'a'..'z' } ||
            text.startsWith("Counter for") || "اللهم أنت السلام" in text || text == "بسم الله الرحمن الرحيم"
    }

    private val date = LocalDate.of(2026, 12, 19)
    private fun days() = (0L..2L).map { app.session.prayerDay(date.plusDays(it))!! }
    private fun after(prayer: Prayer, minutes: Long) = days().first().time(prayer).plusSeconds(minutes * 60)

    /** Who narrated the hadith is part of its published text (D289). */
    private fun isAttribution(text: String) = app.library.hadiths!!.hadiths.any { it.attribution == text }

    @Test @Config(qualifiers = TALL) fun home() = english("home", allowed = { it == "وقار" || verse(it) || isNameOfAllah(it) || isAttribution(it) }) { Home(app.session, days()) { after(Prayer.ASR, -40) } }
    @Test @Config(qualifiers = TALL) fun times() = english("times") { PrayerTimes(app.session, days()) { after(Prayer.ASR, -40) } }
    @Test fun root() = english("root", allowed = { it == "وقار" || verse(it) || isNameOfAllah(it) || isAttribution(it) }) { WaqarRoot(router) }
    @Test @Config(qualifiers = TALL) fun more() = english("more", allowed = { "اللغة" in it || it == "العربية" || verse(it) }) { MoreScreen() }
    @Test @Config(qualifiers = TALL) fun moreOlive() = english("more-olive", Look.OLIVE, { "اللغة" in it || it == "العربية" || verse(it) }) { MoreScreen() }
    @Test fun adhkar() = english("adhkar", allowed = verse) { AdhkarScreen() }
    @Test fun qibla() = english("qibla") { QiblaScreen() }
    @Test @Config(qualifiers = TALL) fun quran() = english("quran", allowed = verse) { QuranScreen() }
    @Test fun reader() = english("reader", allowed = verse) { ReaderScreen(42, VerseKey(2, 255), isTabHome = false) }
    @Test fun khatma() = english("khatma") { KhatmaBook(app.library.quran!!, app.session) }
    @Test fun search() = english("search") { QuranSearchScreen() }
    @Test @Config(qualifiers = TALL) fun ramadanBefore() = english("ramadan-before", allowed = verse) { RamadanScreen() }
    @Test @Config(qualifiers = TALL) fun ramadanDay() = english("ramadan-day", allowed = verse) { RamadanScreen(previewDay = 12) }
    @Test fun umrah() = english("umrah", allowed = verse) { UmrahScreen() }
    @Test @Config(qualifiers = TALL) fun calendar() = english("calendar") { HijriCalendarScreen() }
    @Test @Config(qualifiers = TALL) fun share() {
        await { for (t in ShareTemplates.all) SharePhotos.load(app, t, small = true); SharePhotos.load(app, ShareTemplates.all[0], small = false) }
        english("share", allowed = { true }) { ShareScreen(ShareKind.DHIKR, null) }
    }
    @Test fun notifications() = english("notifications") { NotificationSettingsScreen() }
    @Test fun iqama() = english("iqama") { IqamaSettingsScreen() }
    @Test @Config(qualifiers = TALL) fun advanced() = english("advanced") { PrayerAdvancedScreen() }
    @Test fun location() {
        // The map and the sky card never stand still, so the test moves the clock itself.
        compose.mainClock.autoAdvance = false
        english("location") { PrayerLocationScreen() }
        compose.onNodeWithText("My location").performClick()
        compose.mainClock.advanceTimeBy(1_000)
        again("en-location-automatic")
        assertEquals(emptyList<String>(), arabicLeft { false })
    }
    @Test fun cities() = english("cities") { CityPickerScreen() }
    @Test fun sound() = english("sound") { PrayerSoundScreen() }
    @Test @Config(qualifiers = TALL) fun focus() = english("focus") { FocusGuideScreen() }
    @Test @Config(qualifiers = TALL) fun sources() = english("sources") { SourcesScreen() }
    @Test fun libraries() = english("source-recitations") { SourceDetailScreen("recitations") }
    @Test fun notes() = english("notes") { MyFeedbackScreen() }
    @Test fun reciters() = english("reciters") { RecitersScreen() }
    @Test fun recitations() = english("recitations") { RecitationsScreen(false) }
    @Test fun favorites() = english("favorites") { FavoriteRecitationsScreen() }
    @Test fun listening() = english("listening", allowed = verse) { Box(Modifier.padding(16.dp)) { ListeningHome() } }
    @Test @Config(qualifiers = TALL) fun widgets() = english("widgets") { WidgetsScreen() }
    @Test fun widgetEditor() {
        // «أبج» on the «Text only» chip and «أ» on the text-size bar are pictures of letters, not words to read; the
        // words beside them are in English.
        val glyph = { text: String -> text == "أبج" || text == "أ" }
        english("widget-editor", allowed = glyph) { WidgetEditorScreen("summary") }
        compose.onNodeWithText("Time's sky").performScrollTo().performClick(); compose.waitForIdle()
        compose.onNodeWithText("Edit").performScrollTo().performClick(); compose.waitForIdle()
        for (tab in listOf("Colours", "Font & digits", "Content")) {
            compose.onNodeWithText(tab).performClick(); again("en-widget-editor-${tab.substringBefore(' ').lowercase()}")
            assertEquals(tab, emptyList<String>(), arabicLeft(glyph))
        }
    }

    /** The settings sheet of every reminder, and the day itself with all of them on. */
    @Test fun reminderSheets() {
        val kinds = listOf(NoticeKind.MORNING_ADHKAR, NoticeKind.EVENING_ADHKAR, NoticeKind.DAILY_QURAN, NoticeKind.LAST_THIRD, NoticeKind.BEFORE_PRAYER, NoticeKind.FRIDAY, NoticeKind.IFTAR)
        app.session.readPermissions()
        for (kind in kinds) if (kind !in app.session.enabledKinds) app.session.toggleNotice(kind)
        var kind by mutableStateOf<NoticeKind?>(null)
        english("reminders-on") {
            kind?.let { Box(Modifier.fillMaxSize(), Alignment.BottomCenter) { ReminderKindSettings(it) {} } } ?: NotificationSettingsScreen()
        }
        for (next in kinds) { kind = next; again("en-sheet-${next.id}"); assertEquals(next.id, emptyList<String>(), arabicLeft { false }) }
    }

    @Test fun juzAndVerseTools() {
        english("juz", allowed = verse) { QuranSearchScreen() }
        compose.onNodeWithText("Juz").performClick(); again("en-juz")
        assertEquals(emptyList<String>(), arabicLeft(verse))
    }

    @Test fun afterPrayer() {
        router.adhkarSection = TimedAdhkar.AFTER_PRAYER
        english("after-prayer", allowed = verse) { AdhkarScreen() }
    }

    @Test fun everyPassageTitleHasItsEnglish() {
        app.choose(Language.ENGLISH)
        val titles = app.library.adhkar.entries.filter { it.quranRef != null || it.segments.orEmpty().any { s -> s.quran != null } }.map { it.titleAr }.distinct()
        assertEquals(emptyList<String>(), titles.filter { arabic in tr(it) })
    }

    @Test fun player() {
        app.listening.makePlayer = { SilentPlayer() }
        try { app.listening.play(app.library.audio.track(Reciter.YASSER, 67)!!); english("player", allowed = verse) { FullPlayer() } } finally { app.listening.stop() }
    }

    @Test fun widgetsInEnglish() {
        app.choose(Language.ENGLISH)
        await { app.session.load() }
        val snapshot = com.saudux.waqar.core.WidgetSnapshot.parse(app.prefs.widgetSnapshot.value)
        val sizes = listOf("small" to DpSize(158.dp, 158.dp), "medium" to DpSize(338.dp, 158.dp), "large" to DpSize(338.dp, 354.dp))
        val left = mutableListOf<String>()
        for (kind in WidgetKind.entries) for ((name, size) in sizes) {
            val drawn = drawWidget(app, kind, snapshot, java.time.Instant.now(), size, false, 2f)
            File("build/shots").mkdirs()
            File("build/shots/en-widget-${kind.name.lowercase()}-$name.png").outputStream().use { drawn.bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
            if (arabic in drawn.description && kind !in setOf(WidgetKind.DAILY_DUA, WidgetKind.DAILY_VERSE, WidgetKind.ADHKAR_COUNT, WidgetKind.ADHKAR_COUNT_MEDIUM, WidgetKind.PANEL, WidgetKind.NAME_DAY, WidgetKind.HADITH_DAY)) left += "$kind: ${drawn.description}"
        }
        assertEquals(emptyList<String>(), left)
        // D268: every name with how it is said.
        val zone = java.time.ZoneId.of("Asia/Riyadh")
        for ((name, size, across) in listOf(Triple("small", sizes[0].second, 11), Triple("medium", sizes[1].second, 6))) {
            val (w, h) = size.width.value.toInt() to size.height.value.toInt()
            val sheet = android.graphics.Bitmap.createBitmap((w + 6) * across, (h + 6) * ((app.library.names!!.names.size + across - 1) / across), android.graphics.Bitmap.Config.ARGB_8888)
            for (i in 0 until app.library.names!!.names.size) {
                val drawn = drawWidget(app, WidgetKind.NAME_DAY, snapshot, java.time.LocalDate.of(2026, 12, 28).plusDays(i.toLong()).atTime(9, 0).atZone(zone).toInstant(), size, false, 1f)
                assertTrue(drawn.description, Regex("A[lntrsz]h?(-|lah)").containsMatchIn(drawn.description))
                android.graphics.Canvas(sheet).drawBitmap(drawn.bitmap, (i % across) * (w + 6f), (i / across) * (h + 6f), null)
            }
            File("build/shots/en-names-$name.png").outputStream().use { sheet.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
        }
    }
}
