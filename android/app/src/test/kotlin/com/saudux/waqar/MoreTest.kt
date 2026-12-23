package com.saudux.waqar

import android.os.Looper
import android.view.View
import android.view.ViewGroup
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.unit.Density
import com.saudux.waqar.core.TimedAdhkar
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.data.FeedbackAnswer
import com.saudux.waqar.data.FeedbackKind
import com.saudux.waqar.data.FeedbackNote
import com.saudux.waqar.data.FeedbackServer
import com.saudux.waqar.data.FeedbackStatus
import com.saudux.waqar.data.FeedbackStore
import com.saudux.waqar.data.SentNote
import com.saudux.waqar.data.SentNotes
import com.saudux.waqar.data.decode
import com.saudux.waqar.data.encode
import com.saudux.waqar.ui.Appearance
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.WaqarTheme
import com.saudux.waqar.ui.more.MoreScreen
import com.saudux.waqar.ui.more.MyFeedbackScreen
import com.saudux.waqar.ui.more.Source
import com.saudux.waqar.ui.more.SourceDetailScreen
import com.saudux.waqar.ui.more.SourcesScreen
import com.saudux.waqar.ui.more.WalletCardsScreen
import com.saudux.waqar.ui.more.WalletPasses
import com.saudux.waqar.ui.more.ramadanDetail
import com.saudux.waqar.ui.more.umrahDetail
import java.io.File
import java.io.IOException
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import java.util.UUID
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.robolectric.Shadows.shadowOf

/** The More tab. Every request goes to a fake: nothing here reaches a server. */
class MoreTest : Shots() {
    private val requests = CopyOnWriteArrayList<FeedbackServer.Request>()
    private var answer: (FeedbackServer.Request) -> FeedbackServer.Reply = { FeedbackServer.Reply(200, "[]") }

    @Before fun noNetwork() {
        FeedbackServer.transport = { requests += it; answer(it) }
        val site = File("../../docs/wallet/site/cards")
        WalletPasses.fetch = { url, _ -> WalletPasses.Picture(File(site, url.substringAfterLast('/')).readBytes(), "\"v1\"") }
    }

    private fun note(message: String = "الخط صغير", kind: FeedbackKind = FeedbackKind.PROBLEM) = FeedbackNote(kind, message, "1.0.0 (1)", "Android 15", "Pixel 9")
    private fun json(request: FeedbackServer.Request) = Json.parseToJsonElement(request.body).jsonObject

    /** Also lets the main thread do its waiting work, which `waitUntil` alone does not. */
    private fun until(done: () -> Boolean) = compose.waitUntil(20_000) { compose.waitForIdle(); done() }

    // What is sent

    @Test fun aNoteSendsOnlyTheAgreedFields() {
        val sent = note("  التنبيه لم يصل  \n")
        val request = FeedbackServer.noteRequest(sent)
        assertEquals("https://oirphxkoynjmqwaloexa.supabase.co/rest/v1/feedback", request.url)
        assertEquals(setOf("apikey", "Content-Type", "Prefer"), request.headers.keys)
        assertEquals("return=minimal", request.headers["Prefer"])
        assertTrue("never a secret key in the app", request.headers.getValue("apikey").startsWith("sb_publishable_"))
        assertEquals(setOf("kind", "message", "app_version", "os_version", "device", "client_ref"), json(request).keys)
        assertEquals("problem", json(request)["kind"]!!.jsonPrimitive.content)
        assertEquals("التنبيه لم يصل", json(request)["message"]!!.jsonPrimitive.content)
        assertEquals(sent.reference, json(request)["client_ref"]!!.jsonPrimitive.content)
        assertNotEquals("new for every note", note().reference, note().reference)
    }

    @Test fun theLengthIsCountedLikeTheServer() {
        val long = "و".repeat(FeedbackNote.MAX_LENGTH + 50)
        assertFalse(note(long).canSend); assertTrue(note(FeedbackNote.clamp(long)).canSend)
        val emoji = FeedbackNote.clamp("🌙".repeat(FeedbackNote.MAX_LENGTH + 1))
        assertEquals(FeedbackNote.MAX_LENGTH, emoji.codePointCount(0, emoji.length)); assertTrue(note(emoji).canSend)
        assertFalse(note(" \n\t ").canSend); assertTrue(runCatching { FeedbackServer.noteRequest(note(" ")) }.isFailure)
    }

    @Test fun theOtherCallsSendReferencesOnly() {
        val refs = List(120) { UUID.randomUUID().toString() }
        val status = FeedbackServer.statusRequest(refs)
        assertTrue(status.url.endsWith("/rpc/feedback_status"))
        assertEquals(setOf("refs"), json(status).keys); assertEquals(refs.take(100), json(status)["refs"]!!.jsonArray.map { it.jsonPrimitive.content })
        assertTrue(FeedbackServer.seenRequest(refs).url.endsWith("/rpc/feedback_reply_seen"))
        val push = FeedbackServer.pushRequest(refs.take(1), "address")
        assertTrue(push.url.endsWith("/rpc/feedback_register_push")); assertEquals(setOf("refs", "token"), json(push).keys)
    }

    @Test fun repliesAreReadAndBadRowsSkipped() {
        val (a, b, c) = List(3) { UUID.randomUUID().toString() }
        val answers = FeedbackServer.answers("""
            [{"client_ref":"$a","status":"done","reply":"  شكرًا لك \n","replied_at":"2026-12-03T05:12:44.123456+00:00"},
             {"client_ref":"$b","status":"new","reply":"   ","replied_at":null},
             {"client_ref":"$c","status":"archived"},{"client_ref":"not-a-uuid","status":"done"}]
        """)
        assertEquals(mapOf(a to FeedbackAnswer(FeedbackStatus.DONE, "شكرًا لك", 1_796_274_764_123), b to FeedbackAnswer(FeedbackStatus.NEW)), answers)
        assertEquals(emptyMap<String, FeedbackAnswer>(), FeedbackServer.answers("{}")); assertEquals(0, FeedbackServer.answers("<html>").size)
    }

    @Test fun aChangeIsNewUntilSeen() {
        val a = note("أ"); val b = note("ب")
        val list = SentNotes.adding(b, Instant.now(), SentNotes.adding(a, Instant.now(), emptyList()))
        assertEquals(listOf("ب", "أ"), list.map { it.message }); assertFalse(list.any { it.hasUpdate })
        assertEquals(2, SentNotes.adding(b, Instant.now(), list).size)
        val replied = SentNotes.applying(mapOf(a.reference to FeedbackAnswer(FeedbackStatus.NEW, "شكرًا")), list)
        assertEquals(listOf(a.reference), replied.filter { it.hasUpdate }.map { it.reference })
        val seen = SentNotes.markingSeen(replied)
        assertFalse(seen.any { it.hasUpdate })
        assertTrue("an edited reply is new again", SentNotes.applying(mapOf(a.reference to FeedbackAnswer(FeedbackStatus.NEW, "شكرًا لك")), seen).any { it.hasUpdate })
        assertFalse("a removed reply is not news", SentNotes.applying(mapOf(a.reference to FeedbackAnswer(FeedbackStatus.NEW)), seen).any { it.hasUpdate })
        assertEquals(SentNotes.LIMIT, (1..60).fold(emptyList<SentNote>()) { all, _ -> SentNotes.adding(note(), Instant.now(), all) }.size)
        app.prefs.feedbackNotes.encode(SentNotes.serializer, replied)
        assertEquals(replied, app.prefs.feedbackNotes.decode(SentNotes.serializer))
    }

    // The card

    private val field get() = compose.onNode(hasSetTextAction())

    @Test fun aNoteIsSentKeptAndThanked() {
        shot("more-top") { MoreScreen() }
        compose.onNodeWithText("إرسال").performScrollTo().assertIsNotEnabled()
        compose.onNodeWithText("مشكلة").performClick()
        field.performTextInput("التنبيه لم يصل اليوم")
        again("more-feedback-written")
        compose.onNodeWithText("إرسال").performClick()
        until { compose.onAllNodes(hasText("وصلتنا ملاحظتك، جزاك الله خيرًا")).fetchSemanticsNodes().isNotEmpty() }
        val posted = requests.single { it.url.endsWith("/feedback") }
        assertEquals("problem", json(posted)["kind"]!!.jsonPrimitive.content)
        assertEquals("التنبيه لم يصل اليوم", json(posted)["message"]!!.jsonPrimitive.content)
        assertTrue(json(posted)["os_version"]!!.jsonPrimitive.content.startsWith("Android "))
        assertEquals("التنبيه لم يصل اليوم", FeedbackStore.of(app).notes.single().message)
        compose.onNodeWithContentDescription("ملاحظاتي").performScrollTo()
        again("more-feedback-sent")
        compose.onNodeWithContentDescription("ملاحظاتي").performClick()
        assertEquals(listOf(Screen.MyFeedback), router.stack(WaqarTab.HOME).toList())
        compose.onNodeWithText("إرسال ملاحظة أخرى").performClick()
        compose.waitForIdle()
        compose.onNodeWithText("اقتراح").assertIsSelected()
        assertEquals("", FeedbackStore.of(app).message)
    }

    @Test fun aFailedNoteKeepsItsText() {
        answer = { throw IOException("offline") }
        shot("more-charcoal-top", Look.CHARCOAL) { MoreScreen() }
        field.performScrollTo().performTextInput("فكرة")
        compose.onNodeWithText("إرسال").performScrollTo().performClick()
        until { FeedbackStore.of(app).phase == FeedbackStore.Phase.FAILED }
        compose.onNodeWithText("الحقوق والتراخيص").performScrollTo()
        again("more-feedback-failed-charcoal")
        assertEquals("فكرة", FeedbackStore.of(app).message); assertTrue(FeedbackStore.of(app).notes.isEmpty())
        field.performTextInput("!")
        assertEquals(FeedbackStore.Phase.EDITING, FeedbackStore.of(app).phase)
    }

    // «ملاحظاتي»

    private fun keepNotes(): List<String> {
        val at = Instant.parse("2026-12-03T05:12:00Z")
        val notes = listOf(note("الخط صغير في صفحة الأذكار، وودي لو يكبر أكثر"), note("أضيفوا ورد الليل", FeedbackKind.SUGGESTION), note("التنبيه تأخر"), note("لون ثاني", FeedbackKind.SUGGESTION))
        app.prefs.feedbackNotes.encode(SentNotes.serializer, notes.fold(emptyList<SentNote>()) { all, n -> SentNotes.adding(n, at, all) }.reversed())
        return notes.map { it.reference }
    }

    private fun serveAnswers(refs: List<String>) {
        answer = { request ->
            FeedbackServer.Reply(200, if (!request.url.endsWith("feedback_status")) "" else """
                [{"client_ref":"${refs[0]}","status":"done","reply":"شكرًا لك، كبّرنا الخط في هذا الإصدار","replied_at":"2026-12-05T10:00:00+00:00"},
                 {"client_ref":"${refs[1]}","status":"in_progress"},{"client_ref":"${refs[2]}","status":"new"},{"client_ref":"${refs[3]}","status":"ignored"}]
            """)
        }
    }

    @Test fun myNotesShowStatusAndReply() {
        val refs = keepNotes(); serveAnswers(refs)
        compose.mainClock.autoAdvance = true
        shot("more-my-feedback") { MyFeedbackScreen() }
        until { requests.any { it.url.endsWith("feedback_reply_seen") } }
        again("more-my-feedback")
        val seen = requests.single { it.url.endsWith("feedback_reply_seen") }
        assertEquals("only the opened reply", listOf(refs[0]), json(seen)["refs"]!!.jsonArray.map { it.jsonPrimitive.content })
        assertFalse(FeedbackStore.of(app).hasUpdate)
        assertEquals("كل ما عُرض محفوظ", "شكرًا لك، كبّرنا الخط في هذا الإصدار", app.prefs.feedbackNotes.decode(SentNotes.serializer)!!.first().reply)
    }

    @Test fun theCardSaysWhenThereIsNews() {
        serveAnswers(keepNotes())
        shot("more-news-olive", Look.OLIVE) { MoreScreen() }
        until { FeedbackStore.of(app).hasUpdate }
        compose.onNodeWithContentDescription("ملاحظاتي، فيها جديد").performScrollTo()
        again("more-news-olive")
    }

    @Test fun myNotesInTheDarkWithLargeText() {
        serveAnswers(keepNotes())
        shot("more-my-feedback-large", Look.CHARCOAL) { Large { MyFeedbackScreen() } }
        until { requests.size >= 2 }
        again("more-my-feedback-large")
    }

    @Test fun noNotesYet() = shot("more-my-feedback-empty", Look.OLIVE) { MyFeedbackScreen() }

    // The page

    @androidx.compose.runtime.Composable
    private fun Large(content: @androidx.compose.runtime.Composable () -> Unit) =
        CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, 1.6f), content = content)

    @Test fun largeText() {
        shot("more-large") { Large { MoreScreen() } }
        compose.onNodeWithText("إرسال").performScrollTo()
        again("more-large-feedback")
    }

    @Test fun rowsOpenTheirPages() {
        shot("more-top") { MoreScreen() }
        val rows = listOf("مواقيت الصلاة" to Screen.PrayerTimes, "الموقع" to Screen.PrayerLocation, "التنبيهات" to Screen.NotificationSettings,
            "صوت الأذان" to Screen.PrayerSound, "رمضان" to Screen.Ramadan, "العمرة" to Screen.Umrah, "بطاقات للمشاركة" to Screen.Share(),
            "بطاقات المحفظة" to Screen.WalletCards, "الحقوق والتراخيص" to Screen.Sources)
        rows.forEach { (title, _) -> compose.onNodeWithText(title).performScrollTo().performClick() }
        assertEquals(rows.map { it.second }, router.stack(WaqarTab.HOME).toList())
        again("more-bottom")
        compose.onNodeWithText("المظهر").performScrollTo()
        again("more-middle")
    }

    @Test fun rowDetailsFollowTheSavedState() {
        assertEquals("خطوات العمرة وعدّاد أشواط الطواف والسعي", umrahDetail(""))
        assertEquals("الطواف · الشوط 4 من 7", umrahDetail("1,3,0,0"))
        assertEquals("متابعة: ركعتان خلف المقام", umrahDetail("2,7,0,0")); assertEquals("تمّت العمرة", umrahDetail("4,7,7,1"))
        val riyadh = ZoneId.of("Asia/Riyadh")
        assertEquals("اليوم 1 · عدّاد الإفطار وورد اليوم", ramadanDetail(Instant.parse("2026-02-18T09:00:00Z"), riyadh))
        assertEquals("رمضان غدًا · خطة الختمة", ramadanDetail(Instant.parse("2026-02-17T09:00:00Z"), riyadh))
    }

    @Test fun choicesAreSavedAndTheLookChanges() {
        app.prefs.appearance.value = "light"
        compose.setContent {
            WaqarTheme(Appearance.of(app.prefs.appearance.value).look(isSystemInDarkTheme())) {
                CompositionLocalProvider(LocalRouter provides router) { MoreScreen() }
            }
        }
        val root = compose.activity.window.decorView as ViewGroup
        val before = root.childCount
        // The test phone can play the whole motion in one go, so its two ends are noted as they happen.
        val seen = mutableListOf<String>()
        root.setOnHierarchyChangeListener(object : ViewGroup.OnHierarchyChangeListener {
            override fun onChildViewAdded(parent: View, child: View) { seen += "over ${app.prefs.appearance.value}, alpha ${child.alpha}" }
            override fun onChildViewRemoved(parent: View, child: View) { seen += "gone from ${app.prefs.appearance.value}, alpha ${child.alpha}, scale ${child.scaleX}" }
        })
        compose.onNodeWithText("زيتوني").performScrollTo().performClick()
        val looper = shadowOf(Looper.getMainLooper())
        compose.waitUntil(20_000) { looper.idleFor(Duration.ofMillis(16)); seen.size == 2 }
        // D231 «تلاشي هادئ»: the old look only fades away, it is never scaled.
        assertEquals(listOf("over light, alpha 1.0", "gone from olive, alpha 0.0, scale 1.0"), seen)
        assertEquals(before, root.childCount)
        looper.idleFor(Duration.ofSeconds(1))
        assertEquals(1f, root.findViewById<ViewGroup>(android.R.id.content).getChildAt(0).scaleX)
        compose.onNodeWithText("زيتوني").assertIsSelected()
        again("more-after-olive")
    }

    @Test fun insideTheApp() {
        router.select(WaqarTab.MORE)
        shot("more-in-app") { WaqarRoot(router) }
    }

    // Sources

    @Test fun sources() = shot("more-sources") { SourcesScreen() }
    @Test fun sourcesCharcoal() = shot("more-sources-charcoal", Look.CHARCOAL) { SourcesScreen() }
    @Test fun prayerSource() = shot("more-source-prayer") { SourceDetailScreen("prayerTimes") }
    @Test fun adhkarSource() = shot("more-source-adhkar") { SourceDetailScreen("adhkar") }
    @Test fun citiesSource() = shot("more-source-cities", Look.OLIVE) { SourceDetailScreen("cities") }

    @Test fun libraries() {
        shot("more-source-libraries") { SourceDetailScreen("libraries") }
        compose.onNodeWithText("Protocol Buffers").performClick()
        compose.onNodeWithText("Redistribution and use", substring = true).performScrollTo()
        again("more-source-libraries-open")
    }

    @Test fun everySourceIsListedOnceAndItsLicencesAreBundled() {
        assertEquals(Source.entries, Source.sections.flatMap { it.second })
        for (source in Source.entries) for ((name, file) in source.licenses) assertTrue(name, app.library.text(file).length > 900)
        assertEquals(File("../adhan2/LICENSE").readLines(), app.library.text("licenses/ADHAN_KOTLIN_MIT.txt").lines().dropLastWhile(String::isEmpty))
    }

    // The wallet

    /** ب٢: the open card under the pile is the only one that does not answer a tap. */
    private fun largeWalletCard() =
        WalletPasses.cards.single { SemanticsActions.OnClick !in compose.onNodeWithContentDescription(it.name).fetchSemanticsNode().config }

    private fun walletPictures() = File(app.cacheDir, "WalletPasses").let { folder -> until { WalletPasses.cards.all { File(folder, "${it.id}.etag").exists() } } }

    @Test fun walletStripOpensUnderThePile() {
        assertEquals("morning", WalletPasses.suggestion(TimedAdhkar.MORNING).id); assertEquals("evening", WalletPasses.suggestion(TimedAdhkar.EVENING).id)
        assertEquals("sleep", WalletPasses.suggestion(TimedAdhkar.SLEEP).id); assertEquals("kursi", WalletPasses.suggestion(null).id)
        shot("more-wallet") { WalletCardsScreen() }
        walletPictures()
        again("more-wallet")
        val first = largeWalletCard()
        assertTrue(first.id in setOf("kursi", "morning", "evening", "sleep"))
        compose.onNodeWithText("7 بطاقات من أذكار اليوم والليلة").assertExists()
        compose.onNodeWithText("الإضافة إلى محفظة Google قريبًا").assertExists()
        compose.onNodeWithContentDescription("دعاء السفر").performClick()
        again("more-wallet-opened")
        assertEquals("travel", largeWalletCard().id)
        compose.onNodeWithContentDescription(first.name).assertHasClickAction()
        compose.onNodeWithContentDescription("دعاء السفر").performClick()
        assertEquals("tapping the open card changes nothing", "travel", largeWalletCard().id)
    }

    @Test fun walletSpreadsAndStacksAgain() {
        shot("more-wallet-stacked") { WalletCardsScreen() }
        walletPictures()
        val first = largeWalletCard()
        compose.onNodeWithText("اعرضها كلها").performClick()
        again("more-wallet-spread")
        for (card in WalletPasses.cards) compose.onNodeWithContentDescription(card.name).assertHasClickAction()
        compose.onNodeWithText("رصّها").performScrollTo().performClick()
        assertEquals("stacked again with the same card open", first.id, largeWalletCard().id)
        compose.onNodeWithText("اعرضها كلها").performClick()
        compose.onNodeWithContentDescription("دعاء ليلة القدر").performScrollTo().performClick()
        assertEquals("a card tapped while spread opens under the pile", "qadr", largeWalletCard().id)
        compose.onNodeWithText("اعرضها كلها").assertExists()
        again("more-wallet-spread-picked")
    }

    @Test fun walletInTheDark() {
        shot("more-wallet-dark", Look.CHARCOAL) { WalletCardsScreen() }
        walletPictures()
        again("more-wallet-dark")
        compose.onNodeWithContentDescription("دعاء الخروج").performClick()
        assertEquals("home", largeWalletCard().id)
        again("more-wallet-dark-opened")
    }

    @Test fun walletPicturesAreKeptAndAskedForOnce() {
        val asked = mutableListOf<String?>()
        val fake = WalletPasses.fetch
        WalletPasses.fetch = { url, etag -> asked += etag; if (etag == null) fake(url, null) else null }
        val shown = mutableListOf<String>()
        repeat(2) { await { WalletPasses.pictures(app.cacheDir) { id, _ -> shown += id } } }
        assertEquals(List(7) { null } + List(7) { "\"v1\"" }, asked)
        assertEquals(WalletPasses.cards.map { it.id } + WalletPasses.cards.map { it.id }, shown)
    }

    @Test fun walletWithoutPictures() {
        WalletPasses.fetch = { _, _ -> throw IOException("offline") }
        shot("more-wallet-offline", Look.CHARCOAL) { WalletCardsScreen() }
        compose.onNodeWithContentDescription("دعاء ليلة القدر").performClick()
        assertEquals("qadr", largeWalletCard().id)
        again("more-wallet-offline-open")
        assertNull(File(app.cacheDir, "WalletPasses").listFiles())
    }
}
