package com.saudux.waqar

import com.saudux.waqar.widget.plainDuaReference
import com.saudux.waqar.data.RemoteConfig
import android.app.AlarmManager
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.appwidget.AppWidgetProviderInfo
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import android.widget.Chronometer
import android.widget.FrameLayout
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.glance.appwidget.ExperimentalGlanceRemoteViewsApi
import androidx.glance.appwidget.GlanceRemoteViews
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.TimedAdhkar
import com.saudux.waqar.core.WidgetAdhkarCount
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WidgetDay
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.widget.Align
import com.saudux.waqar.widget.ApprovedPrayerWidget
import com.saudux.waqar.widget.NextPrayerWidget
import com.saudux.waqar.widget.WidgetClock
import com.saudux.waqar.widget.WidgetContent
import com.saudux.waqar.widget.WidgetExtras
import com.saudux.waqar.widget.WidgetListening
import com.saudux.waqar.widget.WidgetKind
import com.saudux.waqar.widget.WidgetPicture
import com.saudux.waqar.widget.Widgets
import com.saudux.waqar.widget.drawWidget
import java.io.File
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.shadows.ShadowBroadcastPendingResult
import org.robolectric.util.ReflectionHelpers
import org.robolectric.util.ReflectionHelpers.ClassParameter.from

@OptIn(ExperimentalGlanceRemoteViewsApi::class)
class WidgetsTest : Shots() {
    private val riyadh = ZoneId.of("Asia/Riyadh")
    private val small = DpSize(158.dp, 158.dp)
    private val medium = DpSize(338.dp, 158.dp)
    private val large = DpSize(338.dp, 354.dp)

    /** The app's own snapshot, with round times on Friday 23 October 2026 and the day after. */
    private val snapshot by lazy {
        val saved = WidgetSnapshot.parse(app.prefs.widgetSnapshot.value)!!
        fun day(date: LocalDate) = WidgetDay(date.toString(), Prayer.entries.zip(listOf(LocalTime.of(4, 43), LocalTime.of(11, 38), LocalTime.of(14, 56),
            LocalTime.of(17, 21), LocalTime.of(18, 51))).associate { (p, t) -> p to date.at(t) }, date.at(LocalTime.of(6, 0)))
        val friday = LocalDate.of(2026, 10, 23)
        saved.copy(days = listOf(day(friday), day(friday.plusDays(1))), khatmaPages = 147,
            dailyTexts = saved.dailyTexts.take(2).mapIndexed { i, t -> t.copy(localDay = friday.plusDays(i.toLong()).toString()) })
    }
    private fun LocalDate.at(time: LocalTime) = atTime(time).atZone(riyadh).toInstant().toEpochMilli()
    private fun at(hour: Int, minute: Int = 0, day: Int = 23): Instant = LocalDate.of(2026, 10, day).atTime(hour, minute).atZone(riyadh).toInstant()

    private fun picture(kind: WidgetKind, now: Instant, from: WidgetSnapshot? = snapshot, size: DpSize = small, dark: Boolean = false): WidgetPicture =
        drawWidget(app, kind, from, now, size, dark, 1f)
    private fun words(kind: WidgetKind, now: Instant, from: WidgetSnapshot? = snapshot) = picture(kind, now, from).description

    // The timeline

    @Test fun theNextPrayerFollowsTheStoredTimes() {
        fun next(now: Instant) = words(WidgetKind.NEXT_PRAYER, now)
        assertEquals("الصلاة القادمة: الفجر، 4:43 ص، الرياض", next(at(3)))
        assertEquals("الصلاة القادمة: الظهر، 11:38 ص، الرياض", next(at(4, 43)))
        assertEquals("الصلاة القادمة: العصر، 2:56 م، الرياض", next(at(13)))
        assertEquals("after Isha it is tomorrow's Fajr", "الصلاة القادمة: الفجر، 4:43 ص، الرياض", next(at(21)))
        val live = picture(WidgetKind.NEXT_PRAYER, at(21)).times.single()
        assertEquals(at(4, 43, day = 24), live.at); assertTrue(live.countsDown)
    }

    @Test fun afterTheLastStoredDayEveryKindSaysSo() {
        val late = at(9, day = 25)
        val stale = "المواقيت غير محدّثة"
        for (kind in listOf(WidgetKind.NEXT_PRAYER, WidgetKind.PRAYER_TIMES, WidgetKind.DAILY_SUMMARY)) {
            for (from in listOf(snapshot, null)) assertTrue("$kind", stale in words(kind, late, from))
        }
        assertEquals("افتح وقار لتحديد مدينتك وتحديث المواقيت.", words(WidgetKind.PRAYER_RING, late))
        assertEquals("الصلاة القادمة، افتح وقار لتحديث المواقيت", words(WidgetKind.APPROVED_PRAYER, late))
        assertEquals("دعاء اليوم، افتح وقار ليظهر دعاء اليوم.", words(WidgetKind.DAILY_DUA, late))
        assertEquals("آية اليوم، افتح وقار لتظهر آية اليوم من المصحف الرسمي.", words(WidgetKind.DAILY_VERSE, late))
        assertTrue("لم تبدأ القراءة بعد" in words(WidgetKind.RESUME_QURAN, late, null))
        assertTrue("No running digits without a prayer", WidgetKind.entries.all { picture(it, late).times.isEmpty() })
        // After the last Isha there is a day but no next prayer.
        assertTrue(stale in words(WidgetKind.NEXT_PRAYER, at(21, day = 24))); assertFalse(stale in words(WidgetKind.PRAYER_TIMES, at(21, day = 24)))
    }

    @Test fun theApprovedWidgetShowsAnEnteredPrayerForHalfAnHour() {
        fun approved(now: Instant) = picture(WidgetKind.APPROVED_PRAYER, now)
        assertTrue(approved(at(11, 37)).description.startsWith("الصلاة القادمة: الظهر"))
        val entered = approved(at(11, 38))
        assertEquals("دخل وقت الصلاة: الظهر، منذ الأذان، التالية: العصر 2:56 م", entered.description)
        assertEquals(at(11, 38), entered.times.single().at); assertFalse(entered.times.single().countsDown)
        assertTrue(approved(at(12, 7)).description.startsWith("دخل")); assertTrue(approved(at(12, 8)).description.startsWith("الصلاة القادمة: العصر"))
    }

    @Test fun midnightAndFridayInThePrayerLocationsZone() {
        assertTrue(words(WidgetKind.HIJRI_DATE, at(23, 59)).startsWith("الجمعة 12 جمادى الأولى 1448 هـ"))
        assertTrue(words(WidgetKind.HIJRI_DATE, at(0, 0, day = 24)).startsWith("السبت 13 جمادى الأولى 1448 هـ"))
        assertTrue(snapshot.dailyTexts[0].dua in words(WidgetKind.DAILY_DUA, at(23, 59))); assertTrue(snapshot.dailyTexts[1].dua in words(WidgetKind.DAILY_DUA, at(0, 0, 24)))
        assertEquals("waqar://dua/2026-10-23", WidgetKind.DAILY_DUA.link(snapshot, at(23, 59)).url)
        assertEquals("waqar://dua/2026-10-24", WidgetKind.DAILY_DUA.link(snapshot, at(0, 0, 24)).url)
        assertEquals("waqar://home", WidgetKind.DAILY_DUA.link(null, at(9)).url)
        assertTrue(words(WidgetKind.ADHKAR, at(11, 59)).startsWith("أذكار الصباح"))
        assertTrue(words(WidgetKind.ADHKAR, at(12)).startsWith("أذكارك")); assertTrue(words(WidgetKind.ADHKAR, at(15)).startsWith("أذكار المساء"))
    }

    /** The phone is in New York and the prayers are in Riyadh. */
    @Test fun aPhoneInAnotherZoneChangesNothing() {
        val old = java.util.TimeZone.getDefault()
        val here = WidgetKind.entries.map { words(it, at(21)) }
        try {
            java.util.TimeZone.setDefault(java.util.TimeZone.getTimeZone("America/New_York"))
            assertEquals(here, WidgetKind.entries.map { words(it, at(21)) })
            assertEquals(at(0, 0, 24), snapshot.nextChange(at(23, 50)))
        } finally { java.util.TimeZone.setDefault(old) }
    }

    @Test fun eachKindOpensTheIPhonesLink() {
        val expected = mapOf("home" to "NEXT_PRAYER DAILY_SUMMARY PRAYER_RING DAILY_VERSE HIJRI_DATE PANEL", "quran/resume" to "RESUME_QURAN KHATMA DAILY_WIRD",
            "adhkar" to "ADHKAR", "qibla" to "QIBLA", "prayer/times" to "PRAYER_TIMES APPROVED_PRAYER PRAYER_LIST PRAYER_TIDY PRAYER_COUNT", "dua/2026-10-23" to "DAILY_DUA",
            "adhkar/morning" to "ADHKAR_COUNT ADHKAR_COUNT_MEDIUM", "quran" to "LISTENING LISTENING_SMALL", "name" to "NAME_DAY", "hadith" to "HADITH_DAY")
        assertEquals(expected.mapValues { it.value.split(' ').toSet() },
            WidgetKind.entries.groupBy({ it.link(snapshot, at(9)).url.removePrefix("waqar://") }, { it.name }).mapValues { it.value.toSet() })
        for (kind in listOf(WidgetKind.DAILY_WIRD, WidgetKind.DAILY_SUMMARY)) {
            assertEquals(listOf("waqar://quran/resume", "waqar://adhkar"), picture(kind, at(9)).taps.map { it.link.url })
        }
    }

    // D238

    @Test fun theHijriLeafNamesTheNearestOccasion() {
        // 12 Jumada al-Ula: the white days start tomorrow.
        assertTrue(words(WidgetKind.HIJRI_DATE, at(13)), words(WidgetKind.HIJRI_DATE, at(13)).endsWith("غدًا الأيام البيض"))
        assertTrue(words(WidgetKind.HIJRI_DATE, at(13, day = 24)).endsWith("اليوم من الأيام البيض"))
        assertTrue(words(WidgetKind.HIJRI_DATE, at(13, day = 27)).endsWith("الأيام البيض بعد 27 يومًا"))
    }

    @Test fun theKhatmaShowsTheJuzAndWhatIsLeft() {
        val text = words(WidgetKind.KHATMA, at(13), snapshot.copy(quranPage = 238, quranSurah = "يوسف", khatmaPages = 237))
        assertEquals("الختمة 39%، سورة يوسف، الجزء 12 · صفحة 238، بقي 367 صفحة", text)
    }

    /** D275, D279: a surah's name has no mushaf mark in a widget's own face; the ayah and the dua keep theirs. */
    @Test fun surahNamesArePlainLetters() {
        fun name(surah: Int) = app.library.quran!!.surah(surah)!!.name
        val from = snapshot.copy(quranSurah = name(2), quranPage = 42)
        val plain = "البقرة"
        for (kind in listOf(WidgetKind.RESUME_QURAN, WidgetKind.DAILY_WIRD, WidgetKind.DAILY_SUMMARY)) {
            val drawn = picture(kind, at(13), from)
            val said = drawn.description + drawn.taps.joinToString { it.label }
            assertTrue("$kind: $said", plain in said); assertFalse("$kind: $said", name(2) in said)
        }
        val dua = snapshot.dailyTexts[0]
        // Whichever dua today's is.
        assertTrue(words(WidgetKind.DAILY_DUA, at(13)).endsWith("${dua.dua}، ${dua.plainDuaReference}")); assertTrue(dua.plainDuaReference.none { it in '\u064B'..'\u0652' })
        // The last heard, or Al-Kahf, and the three favourites.
        val heard = WidgetListening.of(app)
        assertEquals("الكهف", heard.surahName); assertEquals(listOf("الكهف", "يس", "الملك"), heard.favorites.map { it.second })
        val labels = picture(WidgetKind.LISTENING, at(13), size = large).taps.map { it.label }
        assertTrue("$labels", labels.containsAll(listOf("سورة الكهف", "سورة يس", "سورة الملك")))
    }

    /** Gold words are read on every light ground they stand on, at 4.5:1 or more. */
    @Test fun goldWordsAreReadable() {
        fun contrast(a: Int, b: Int) = androidx.core.graphics.ColorUtils.calculateContrast(a, b)
        for (ground in listOf(0xFFF5F0E8, 0xFFF8F6EF, 0xFFFFF9EE, 0xFFFFFFFF)) assertTrue(contrast(com.saudux.waqar.widget.Ink.goldText, ground.toInt()) >= 4.5)
        val from = snapshot.copy(panelWidget = com.saudux.waqar.core.PanelWidget(com.saudux.waqar.core.PanelWidget.BIG_TEXT, "عنوان من اللوحة", "نص للتجربة من اللوحة"))
        for (dark in listOf(false, true)) save(drawWidget(app, WidgetKind.PANEL, from, at(13), medium, dark, 3f).bitmap, "build/shots/widgets/panel-text-${if (dark) "dark" else "light"}.png")
    }

    @Test fun thePrayerListHasTheSixTimes() {
        val text = words(WidgetKind.PRAYER_LIST, at(13, 10))
        assertTrue(text, text.startsWith("الجمعة 12 جمادى الأولى، الصلاة القادمة: العصر، 2:56 م، الرياض، الفجر 4:43 ص، الشروق 6:00 ص"))
        assertEquals(at(14, 56), picture(WidgetKind.PRAYER_LIST, at(13, 10), size = large).times.single().at)
    }

    // Design 96

    @Test fun theTwoNewPrayerWidgetsShowEveryTime() {
        val tidy = words(WidgetKind.PRAYER_TIDY, at(13, 10))
        assertTrue(tidy, tidy.startsWith("الجمعة 12 جمادى الأولى، الصلاة القادمة: العصر، 2:56 م، الرياض، الفجر 4:43 ص، الشروق 6:00 ص، الظهر 11:38 ص، المغرب"))
        assertFalse("the coming one is in the band only", "العصر 2:56" in tidy)
        val count = words(WidgetKind.PRAYER_COUNT, at(13, 10))
        assertTrue(count, count.endsWith("الفجر 4:43 ص، الشروق 6:00 ص، الظهر 11:38 ص، العصر 2:56 م، المغرب 5:21 م، العشاء 6:51 م"))
        for (kind in listOf(WidgetKind.PRAYER_TIDY, WidgetKind.PRAYER_COUNT)) {
            assertEquals(at(14, 56), picture(kind, at(13, 10), size = large).times.single().at)
            // After Isha the band counts to tomorrow's Fajr.
            assertEquals(at(4, 43, day = 24), picture(kind, at(21), size = large).times.single().at)
        }
    }

    /** «فاتح», «داكن» and «زيتوني» in the app, whatever the phone is in. */
    @Test fun theNewPrayerWidgetsInTheAppsThreeLooks() {
        for (kind in listOf(WidgetKind.PRAYER_TIDY, WidgetKind.PRAYER_COUNT)) for ((look, now) in listOf("light" to at(13, 10), "dark" to at(3, 40), "olive" to at(21))) {
            val picture = drawWidget(app, kind, snapshot, now, large, dark = look != "light", pixelsPerDp = 3f, olive = look == "olive")
            save(picture.bitmap, "build/shots/widgets/look-${kind.name.lowercase()}-$look.png")
        }
    }

    @Test fun theAdhkarWidgetCountsByItself() {
        val evening = snapshot.widgetAdhkar.getValue(TimedAdhkar.EVENING)
        assertEquals(listOf("EVENING_H83", "EVENING_H86", "EVENING_H97", "EVENING_H98", "EVENING_H91"), evening.items.map { it.id })
        assertEquals(listOf(7, 3, 3, 10, 100), evening.items.map { it.count })
        assertTrue(evening.items.last().text.startsWith("سُبْحَانَ"))
        assertFalse("only the words to recite", evening.items.any { "((" in it.text || "مرّات" in it.text || "مرَّاتٍ" in it.text })
        assertTrue(evening.rest > 0)
        assertEquals(listOf(7, 3, 3, 10, 100), snapshot.widgetAdhkar.getValue(TimedAdhkar.MORNING).items.map { it.count })
        // The evening runs to the next Fajr; the morning from Fajr to Asr.
        assertEquals(TimedAdhkar.EVENING to "evening/2026-10-23", WidgetAdhkarCount.section(at(21), snapshot))
        assertEquals(TimedAdhkar.EVENING to "evening/2026-10-23", WidgetAdhkarCount.section(at(3, day = 24), snapshot))
        assertEquals(TimedAdhkar.MORNING to "morning/2026-10-24", WidgetAdhkarCount.section(at(14, day = 24), snapshot))
        val counts = evening.items.map { it.count }
        var count = WidgetAdhkarCount.current("", "evening/2026-10-23", evening)
        repeat(7) { count = count.counted() }
        assertEquals(1, count.at); assertEquals(0, count.left[0])
        count = count.moved(-1, counts)
        assertEquals("a finished one starts again", 0 to 7, count.at to count.left[0])
        count = WidgetAdhkarCount("p", listOf(0, 0, 0, 0, 1), 4).counted()
        assertTrue(count.done)
        assertEquals("another period starts again", counts, WidgetAdhkarCount.current(count.let { kotlinx.serialization.json.Json.encodeToString(WidgetAdhkarCount.serializer(), it) }, "q", evening).left)
        val done = drawWidget(app, WidgetKind.ADHKAR_COUNT, snapshot, at(21), large, false, 1f, extras = WidgetExtras(kotlinx.serialization.json.Json.encodeToString(WidgetAdhkarCount.serializer(), WidgetAdhkarCount("evening/2026-10-23", listOf(0, 0, 0, 0, 0), 0))))
        assertTrue(done.description, done.description.contains("أنهيت ما هنا، وبقي ${evening.rest} في التطبيق"))
        save(done.bitmap, "build/shots/widgets/d238-adhkar-done.png")
        val middle = WidgetExtras(kotlinx.serialization.json.Json.encodeToString(WidgetAdhkarCount.serializer(), WidgetAdhkarCount("evening/2026-10-23", listOf(0, 0, 2, 10, 100), 2)))
        for ((size, name) in listOf(large to "large", medium to "medium")) for (dark in listOf(false, true)) {
            val kind = if (size == large) WidgetKind.ADHKAR_COUNT else WidgetKind.ADHKAR_COUNT_MEDIUM
            val drawn = drawWidget(app, kind, snapshot, at(21), size, dark, 2f, extras = middle)
            assertEquals(listOf("adhkar:count", "adhkar:move:-1", "adhkar:move:1").take(if (size == large) 3 else 1), drawn.taps.map { it.action })
            save(drawn.bitmap, "build/shots/widgets/d238-adhkar-$name-${if (dark) "dark" else "light"}.png")
        }
        // A tap in the app's process.
        app.prefs.widgetSnapshot.value = snapshot.toJson()
        await { Widgets.act(app, "adhkar:count") }
        val (timed, period) = WidgetAdhkarCount.section(Instant.now(), snapshot)
        val saved = WidgetAdhkarCount.parse(app.prefs.widgetAdhkarCount.value)!!
        assertEquals(period, saved.period); assertEquals(snapshot.widgetAdhkar.getValue(timed).items[0].count - 1, saved.left[0])
    }

    @Test fun theListeningWidgets() {
        val playing = WidgetListening("maher_almuaiqly", "ماهر المعيقلي", 12, "يوسف", true, true, 500.0, 1600.0,
            listOf(18 to "الكهف", 36 to "يس", 67 to "الملك"), Instant.now().toEpochMilli(), Instant.now().plusSeconds(1100))
        for (dark in listOf(false, true)) {
            val big = drawWidget(app, WidgetKind.LISTENING, snapshot, at(13), large, dark, 2f, extras = WidgetExtras(listening = playing))
            assertEquals(listOf("listen:toggle") + WidgetListening.RECITERS.map { "listen:reciter:$it" } + listOf(18, 36, 67).map { "listen:surah:$it" }, big.taps.map { it.action })
            save(big.bitmap, "build/shots/widgets/d238-listening-large-${if (dark) "dark" else "light"}.png")
            val small = drawWidget(app, WidgetKind.LISTENING_SMALL, snapshot, at(13), this.small, dark, 2f, extras = WidgetExtras(listening = playing.copy(playing = dark)))
            save(small.bitmap, "build/shots/widgets/d238-listening-small-${if (dark) "playing" else "paused"}.png")
            assertEquals(if (dark) 1 else 0, small.times.size)
        }
        assertTrue(words(WidgetKind.LISTENING, at(13)).startsWith("ابدأ الاستماع"))
    }

    // Alarms and Android's side

    private companion object { var started = false }

    /** Glance draws in a WorkManager job. On a phone WorkManager starts with the app; Robolectric leaves that out. Once for all tests. */
    @Before fun startWorkManager() {
        if (started) return
        started = true
        val starter = Class.forName("androidx.work.WorkManagerInitializer")
        ReflectionHelpers.callInstanceMethod<Any>(starter.getDeclaredConstructor().newInstance(), "create", from(Context::class.java, app))
    }

    private var placedId = 100
    private fun place(receiver: Class<out AppWidgetProvider>): Int = (++placedId).also { id ->
        shadowOf(AppWidgetManager.getInstance(app)).addBoundWidget(id, AppWidgetProviderInfo().apply { provider = ComponentName(app, receiver) })
    }
    private val alarms get() = shadowOf(app.getSystemService(AlarmManager::class.java)).scheduledAlarms
        .filter { shadowOf(it.operation).savedIntent.component?.className == WidgetClock::class.java.name }

    @Test fun oneAlarmForTheNextChangeThatNeverWakesThePhone() {
        Widgets.schedule(app); assertEquals(0, alarms.size)
        place(NextPrayerWidget::class.java); place(ApprovedPrayerWidget::class.java)
        repeat(3) { await { Widgets.refreshNow(app) } }
        val alarm = alarms.single()
        assertEquals(AlarmManager.RTC, alarm.type)
        val wait = Duration.between(Instant.now(), Instant.ofEpochMilli(alarm.triggerAtMs))
        assertTrue("$wait", !wait.isNegative && wait <= WidgetSnapshot.SKY_STEP)
    }

    @Test fun aRestartBringsTheAlarmBack() {
        val id = place(NextPrayerWidget::class.java)
        app.getSystemService(AlarmManager::class.java).cancelAll()
        assertEquals(0, alarms.size)
        // What Android sends to each widget after it starts.
        val receiver = NextPrayerWidget()
        // Only a real broadcast gives a receiver the result it must finish.
        val result = ReflectionHelpers.callStaticMethod<BroadcastReceiver.PendingResult>(ShadowBroadcastPendingResult::class.java, "create",
            from(Int::class.java, 0), from(String::class.java, ""), from(Bundle::class.java, Bundle()), from(Boolean::class.java, false))
        ReflectionHelpers.callInstanceMethod<Unit>(receiver, "setPendingResult", from(BroadcastReceiver.PendingResult::class.java, result))
        receiver.onReceive(app, Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(id)))
        assertEquals(1, alarms.size)
    }

    @Test fun onTheLastStoredDayTheAppWorksOutTheNextOnes() {
        place(NextPrayerWidget::class.java)
        val saved = WidgetSnapshot.parse(app.prefs.widgetSnapshot.value)!!
        app.prefs.widgetSnapshot.value = saved.copy(days = saved.days.take(1)).toJson()
        await { Widgets.tick(app) }
        assertEquals(3, Widgets.snapshot(app)!!.days.size)
    }

    // Pictures

    /** What the launcher shows: the real RemoteViews, applied to a view. */
    private fun shoot(name: String, kind: WidgetKind, now: Instant, size: DpSize, dark: Boolean = false, from: WidgetSnapshot? = snapshot): View {
        RuntimeEnvironment.setQualifiers(if (dark) "+night" else "+notnight")
        // The app is light until the person chooses (D276), so the phone's dark is drawn for «تلقائي».
        app.prefs.appearance.value = "system"
        // The running digits count from the phone's clock, so the stored times move to around it.
        val shift = Instant.now().toEpochMilli() - now.toEpochMilli()
        val views = await { GlanceRemoteViews().compose(app, size) { WidgetContent(kind, from?.toJson().orEmpty(), now) } }.remoteViews
        val density = app.resources.displayMetrics.density
        val host = FrameLayout(app)
        val view = views.apply(app, host)
        host.addView(view)
        val (w, h) = (size.width.value * density).toInt() to (size.height.value * density).toInt()
        host.chronometers().forEach { it.base += shift; it.stop(); it.start() }
        host.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY))
        host.layout(0, 0, w, h)
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        host.draw(Canvas(bitmap))
        save(bitmap, "build/shots/widgets/$name.png")
        return host
    }

    private fun View.chronometers(): List<Chronometer> =
        if (this is Chronometer) listOf(this) else (this as? ViewGroup)?.let { g -> (0 until g.childCount).flatMap { g.getChildAt(it).chronometers() } }.orEmpty()

    private fun save(bitmap: Bitmap, path: String) =
        File(path).apply { parentFile!!.mkdirs() }.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }

    private fun sizes(kind: WidgetKind) = when (kind) {
        WidgetKind.PRAYER_TIMES, WidgetKind.DAILY_WIRD -> listOf(medium)
        WidgetKind.DAILY_SUMMARY, WidgetKind.PRAYER_LIST, WidgetKind.ADHKAR_COUNT, WidgetKind.LISTENING, WidgetKind.PRAYER_TIDY, WidgetKind.PRAYER_COUNT -> listOf(large)
        WidgetKind.ADHKAR_COUNT_MEDIUM -> listOf(medium)
        WidgetKind.NAME_DAY, WidgetKind.HADITH_DAY, WidgetKind.DAILY_VERSE -> listOf(small, medium, large)
        WidgetKind.DAILY_DUA, WidgetKind.APPROVED_PRAYER, WidgetKind.PANEL -> listOf(small, medium)
        else -> listOf(small)
    }

    @Test fun everyKindInBothLooks() {
        for (kind in WidgetKind.entries) for (size in sizes(kind)) for (dark in listOf(false, true)) {
            val name = "${kind.name.lowercase()}-${if (size == small) "small" else if (size == medium) "medium" else "large"}-${if (dark) "dark" else "light"}"
            val view = shoot(name, kind, at(13, 10), size, dark)
            assertNotNull(view.findViewById<View>(R.id.widget_picture).contentDescription)
        }
    }

    @Test fun everyKindWithoutData() {
        for (kind in WidgetKind.entries) for (size in sizes(kind)) shoot("empty-${kind.name.lowercase()}-${size.width.value.toInt()}", kind, at(21), size, from = null)
    }

    @Test fun momentsOfTheDay() {
        for ((name, now) in listOf("fajr" to at(3, 30), "sunrise" to at(5, 55), "entered" to at(14, 58), "maghrib" to at(17, 5), "isha" to at(21))) {
            for (kind in listOf(WidgetKind.NEXT_PRAYER, WidgetKind.PRAYER_RING, WidgetKind.ADHKAR, WidgetKind.APPROVED_PRAYER)) shoot("$name-${kind.name.lowercase()}", kind, now, small)
            for (kind in listOf(WidgetKind.PRAYER_TIMES, WidgetKind.APPROVED_PRAYER, WidgetKind.DAILY_WIRD)) shoot("$name-${kind.name.lowercase()}-medium", kind, now, medium, dark = true)
            shoot("$name-summary", WidgetKind.DAILY_SUMMARY, now, large)
        }
    }

    private val monday = LocalDate.of(2026, 12, 28)
    private fun nameOn(day: LocalDate, size: DpSize, scale: Float = 1f) = drawWidget(app, WidgetKind.NAME_DAY, snapshot, day.atTime(9, 0).atZone(riyadh).toInstant(), size, false, scale)

    /** D268: today's name, tomorrow's after midnight, its shortest verse whole where it can be read, and the page it opens. */
    @Test fun theNameOfTheDay() {
        val today = app.library.names!!.ofDay(monday)
        assertEquals("اسم اليوم، ${today.name}", nameOn(monday, small).description)
        val shown = app.library.quran!!.verse(today.shortestVerse { app.library.quran!!.verse(it.key)?.uthmani?.length }!!.key)!!
        for (size in listOf(medium, large)) nameOn(monday, size).description.let { said -> assertTrue(said, said.startsWith("اسم اليوم، ${today.name}، ${shown.uthmani}، ") && said.endsWith(" ${shown.key.ayah}")) }
        assertEquals("اسم اليوم، ${app.library.names!!.ofDay(monday.plusDays(1)).name}", nameOn(monday.plusDays(1), small).description)
        assertEquals(DeepLink.NameOfDay, WidgetKind.NAME_DAY.link(snapshot, at(9)))
        for ((name, size) in listOf("small" to small, "medium" to medium, "large" to large)) save(nameOn(monday, size, 3f).bitmap, "build/shots/widgets/name-$name.png")
    }

    /** D293: every hadith in every size, whole or not there at all, and without where it is from. */
    @Test fun theHadithOfTheDay() {
        val list = app.library.hadiths!!
        val long = "حديث طويل، اضغط لقراءته كاملًا مع شرحه"
        for ((label, size, across) in listOf(Triple("small", small, 12), Triple("medium", medium, 6), Triple("large", large, 10))) {
            val (w, h) = size.width.value.toInt() to size.height.value.toInt()
            val sheet = Bitmap.createBitmap((w + 6) * across, (h + 6) * 5, Bitmap.Config.ARGB_8888)
            var tooLong = 0
            for (i in 0 until 305) {
                val at = monday.plusDays(i.toLong()).atTime(9, 0).atZone(riyadh).toInstant()
                val picture = drawWidget(app, WidgetKind.HADITH_DAY, snapshot, at, size, i % 2 == 1, 1f)
                val quote = list.ofDay(at, riyadh).quote
                if (picture.description == "حديث اليوم، $long") tooLong++ else assertEquals("حديث اليوم، $quote", picture.description)
                if (i < across * 5) Canvas(sheet).drawBitmap(picture.bitmap, (i % across) * (w + 6f), (i / across) * (h + 6f), null)
            }
            println("HADITHS too long for the $label size: $tooLong of 305")
            save(sheet, "build/shots/widgets/hadiths-$label.png")
        }
        assertEquals(DeepLink.HadithOfDay, WidgetKind.HADITH_DAY.link(snapshot, at(9)))
    }

    /** Every name in every size, to be looked at together. */
    @Test fun everyNameOnItsPhoto() {
        var without = 0
        for ((label, size, across) in listOf(Triple("small", small, 11), Triple("medium", medium, 6), Triple("large", large, 11))) {
            val (w, h) = size.width.value.toInt() to size.height.value.toInt()
            val sheet = android.graphics.Bitmap.createBitmap((w + 6) * across, (h + 6) * ((app.library.names!!.names.size + across - 1) / across), android.graphics.Bitmap.Config.ARGB_8888)
            for (i in 0 until app.library.names!!.names.size) {
                val picture = nameOn(monday.plusDays(i.toLong()), size)
                Canvas(sheet).drawBitmap(picture.bitmap, (i % across) * (w + 6f), (i / across) * (h + 6f), null)
                val name = app.library.names!!.ofDay(monday.plusDays(i.toLong()))
                if (size == medium && name.verses.isNotEmpty() && picture.description.count { it == '،' } < 2) without++
            }
            save(sheet, "build/shots/widgets/names-$label.png")
        }
        println("NAMES without a verse in the medium size: $without")
    }

    /** A build from the store has it only once the names are shown, and a cold start never takes it away. */
    @Test fun theNameWidgetIsListedOnlyWithTheNames() {
        val part = ComponentName(app, com.saudux.waqar.widget.NameOfDayWidget::class.java)
        fun listed() = app.packageManager.getComponentEnabledSetting(part) == android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        Widgets.ofTheDay(app, mayHide = true); assertTrue(listed())
        val shown = app.library.names!!.ofDay(monday).name
        val info = app.applicationInfo
        info.flags = info.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE.inv()
        try {
            Widgets.ofTheDay(app, mayHide = true); assertTrue("the app's own list is reviewed (D281)", listed())
            RemoteConfig.fetch = { _, _ -> """[{"key":"names_of_allah","value":{"visible":false}}]""".toByteArray() }
            await { RemoteConfig.refresh(app, force = true) }
            // Listed from before, as at a cold start.
            app.packageManager.setComponentEnabledSetting(part, android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_ENABLED, android.content.pm.PackageManager.DONT_KILL_APP)
            Widgets.ofTheDay(app, mayHide = false); assertTrue("a start keeps it", listed())
            Widgets.ofTheDay(app, mayHide = true); assertFalse(listed())
            assertFalse("and one already placed says no name", shown in nameOn(monday, small).description)
        } finally { info.flags = info.flags or android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE }
    }

    /** Launcher grids are rarely the iPhone's sizes. */
    @Test fun otherGridSizes() {
        for (kind in WidgetKind.entries) {
            val (a, b) = when (sizes(kind).first()) { small -> DpSize(120.dp, 110.dp) to DpSize(172.dp, 214.dp); medium -> DpSize(270.dp, 112.dp) to DpSize(372.dp, 214.dp); else -> DpSize(270.dp, 260.dp) to DpSize(372.dp, 440.dp) }
            shoot("grid-${kind.name.lowercase()}-a", kind, at(13, 10), a); shoot("grid-${kind.name.lowercase()}-b", kind, at(13, 10), b)
        }
    }

    /** The whole text of every possible dua and verse fits; the longest ones are drawn to be looked at. */
    @Test fun longTexts() {
        val long = app.library.quran!!.verse(VerseKey(3, 194))!!.uthmani
        val from = snapshot.copy(quranSurah = app.library.quran!!.surah(58)!!.name, quranPage = 604, quranAyah = 286, khatmaPages = 3,
            dailyTexts = snapshot.dailyTexts.map { it.copy(dua = long, verse = long) })
        for (kind in listOf(WidgetKind.DAILY_DUA, WidgetKind.RESUME_QURAN, WidgetKind.KHATMA)) shoot("long-${kind.name.lowercase()}", kind, at(13), small, from = from)
        for (kind in listOf(WidgetKind.DAILY_DUA, WidgetKind.DAILY_VERSE, WidgetKind.DAILY_WIRD)) shoot("long-${kind.name.lowercase()}-medium", kind, at(13), medium, from = from)
    }

    /** Source of `res/drawable-nodpi/widget_preview_*`, shown in Android's widget list. */
    @Test fun previewsForTheWidgetList() {
        for (kind in WidgetKind.entries) {
            val picture = drawWidget(app, kind, snapshot, at(13, 10), if (kind in setOf(WidgetKind.PANEL, WidgetKind.HADITH_DAY, WidgetKind.DAILY_VERSE)) medium else sizes(kind).first(), dark = false, pixelsPerDp = 3f)
            val canvas = Canvas(picture.bitmap)
            for (time in picture.times) {
                val paint = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
                    typeface = android.graphics.Typeface.DEFAULT_BOLD; textSize = time.size * 3; color = time.color
                    textAlign = android.graphics.Paint.Align.valueOf(time.align.name)
                }
                val x = when (time.align) { Align.LEFT -> time.box.left; Align.CENTER -> time.box.centerX(); Align.RIGHT -> time.box.right }
                canvas.drawText("1:46:00", x * 3, time.box.centerY() * 3 - (paint.ascent() + paint.descent()) / 2, paint)
            }
            save(picture.bitmap, "build/shots/widgets/preview_${kind.name.lowercase()}.png")
        }
    }
}
