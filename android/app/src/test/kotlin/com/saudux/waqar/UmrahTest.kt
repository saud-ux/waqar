package com.saudux.waqar

import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Looper
import android.view.View
import android.widget.FrameLayout
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import com.github.takahirom.roborazzi.captureRoboImage
import com.saudux.waqar.core.CountMode
import com.saudux.waqar.core.Haram
import com.saudux.waqar.core.TawafCounter
import com.saudux.waqar.core.UmrahFix
import com.saudux.waqar.core.UmrahProgress
import com.saudux.waqar.core.UmrahReading
import com.saudux.waqar.core.UmrahRun
import com.saudux.waqar.core.UmrahStep
import com.saudux.waqar.ui.umrah.UmrahLive
import com.saudux.waqar.ui.umrah.UmrahManualNotice
import com.saudux.waqar.ui.umrah.UmrahManualReceiver
import com.saudux.waqar.ui.umrah.UmrahScreen
import com.saudux.waqar.ui.umrah.UmrahService
import java.io.File
import java.time.Duration
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

/** «عمرتي» (D61, D228): the start, the counting by hand and by the phone, the question, the late start, and the lock-screen card. */
class UmrahTest : Shots() {
    /** The big card's spoken label; in the phone's counting it ends with the pill. */
    private fun says(label: String) = compose.onNodeWithContentDescription(label, substring = true)
    private val saved get() = app.prefs.umrah.value
    private val run: UmrahRun get() = UmrahLive.run(app)

    @Before fun freshUmrah() { UmrahLive.forget(); UmrahLive.signal = 0 }
    @After fun forget() = UmrahLive.forget()

    /** Walks [rounds] rounds of tawaf at 28 m, starting [from] radians from the Black Stone line, with fixes of [accuracy] metres every second. */
    private var angle = 0.0
    private fun walk(rounds: Double, from: Double? = null, accuracy: Double = 5.0) {
        val r = 28.0
        if (from != null) angle = Haram.lineAngle(r) + from
        val step = .55; val turn = step / r
        val ticks = (rounds * 2 * PI / turn).toInt()
        compose.runOnIdle {
            repeat(ticks) { t ->
                angle += turn
                val fix = if (t % 2 == 0) UmrahFix(r * cos(angle), r * sin(angle), accuracy) else null
                UmrahLive.act(app) { tick(.5, UmrahReading(step, turn, fix)) }
            }
        }
        compose.waitForIdle()
    }

    private fun pause(ms: Long) { shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(ms)); compose.waitForIdle() }

    @Test fun startCountByHandAndGoThroughTheSteps() {
        shot("umrah-start") { UmrahScreen() }
        compose.onNodeWithText("اضغطه قبل أن تصل إلى الحجر الأسود").assertIsDisplayed()
        compose.onNodeWithText("يعدّ تلقائيًا").assertIsDisplayed()
        compose.onNodeWithText("أعدّ بنفسي").performClick()
        compose.onNodeWithText("ابدأ العمرة").performClick()
        assertEquals("1,0,0,0,2,0", saved)
        compose.onNodeWithText("تراجع").assertIsNotEnabled()
        for (round in 1..3) says("الطواف، الشوط $round من 7، حول الكعبة").performClick()
        again("umrah-tawaf-by-hand")
        assertEquals("1,3,0,0,2,0", saved)
        compose.onNodeWithText("تراجع").performClick()
        assertEquals(2, UmrahProgress.parse(saved)!!.tawafRounds)
        says("أضف شوطًا").performClick()
        for (round in 4..7) says("الطواف، الشوط $round من 7، حول الكعبة").performClick()
        says("اكتمل الطواف، 7 أشواط").assertIsDisplayed()
        again("umrah-tawaf-complete")
        // The seventh stays a moment, then the two rak'ahs.
        pause(UmrahLive.SEVEN_PAUSE_MS + 100)
        assertEquals(UmrahStep.PRAYER, UmrahProgress.parse(saved)!!.step)
        again("umrah-prayer")
        compose.onNodeWithText("امشِ إلى الصفا").performClick()
        compose.onNodeWithText("وصلت الصفا؟").assertIsDisplayed()
        again("umrah-to-safa")
        compose.onNodeWithText("لا").performClick()
        compose.onNodeWithText("تمام، نسألك لاحقًا").assertIsDisplayed()
        compose.onNodeWithText("نعم، ابدأ").performClick()
        assertEquals(UmrahStep.SAI, UmrahProgress.parse(saved)!!.step)
        says("السعي، الشوط 1 من 7، إلى المروة").assertIsDisplayed()
        again("umrah-sai")
        for (round in 1..7) says("السعي، الشوط $round من 7، ${if (round % 2 == 0) "إلى الصفا" else "إلى المروة"}").performClick()
        pause(UmrahLive.SEVEN_PAUSE_MS + 100)
        says("الحلق أو التقصير، وبه تتم العمرة").performClick()
        again("umrah-finished")
        assertEquals("4,7,7,1,2,0", saved)

        // A step marker goes back to it and keeps the rounds; starting again asks first.
        says("السعي، تمّت").performClick()
        assertEquals(UmrahProgress(UmrahStep.SAI, 7, 7, mode = CountMode.MANUAL), UmrahProgress.parse(saved))
        says("بدء من جديد").performClick()
        compose.onNode(isDialog()).captureRoboImage("build/shots/umrah-reset.png")
        compose.onNodeWithText("إلغاء").performClick()
        assertEquals(UmrahStep.SAI, UmrahProgress.parse(saved)!!.step)
        says("بدء من جديد").performClick()
        compose.onNodeWithText("ابدأ من جديد").performClick()
        assertEquals(UmrahProgress(mode = CountMode.MANUAL), UmrahProgress.parse(saved))
    }

    @Test fun theSevenBoxesMidTawaf() {
        shot("umrah-start-auto") { UmrahScreen() }
        compose.runOnIdle { UmrahLive.act(app) { start(CountMode.AUTO) } }
        // Pressed 60° before the line: the walk to it is not a round.
        walk(.1, from = -60 * PI / 180)
        says("العدّ يبدأ من خط الحجر الأسود").assertIsDisplayed()
        again("umrah-before-the-line")
        walk(3.55)
        assertEquals(3, run.counter!!.count)
        assertEquals("1,3,0,0,0,0", saved)
        says("الطواف، الشوط 4 من 7، حول الكعبة").assertIsDisplayed()
        says("يعدّ تلقائيًا · الإشارة قوية").assertIsDisplayed()
        again("umrah-seven-boxes")
        lockCard("umrah-lock-boxes")
    }

    @Test fun whenNotSureItAsks() {
        app.prefs.umrah.value = UmrahProgress(mode = CountMode.CONFIRM).stored()
        shot("umrah-start-confirm") { UmrahScreen() }
        compose.runOnIdle { UmrahLive.act(app) { start(CountMode.CONFIRM) } }
        // 60° to the line, a round, and the margin past it.
        walk(1.4, from = -60 * PI / 180)
        compose.onNodeWithText("أنهيت الشوط 1؟").assertIsDisplayed()
        compose.onNodeWithText("أكّد الشوط").assertIsDisplayed()
        compose.onNodeWithText("أي أنك تجاوزت خط الحجر الأسود").assertIsDisplayed()
        again("umrah-ask")
        lockCard("umrah-lock-ask")
        val notice = UmrahService.notification(app, run, 0)
        assertEquals(listOf("نعم، أنهيته", "لا"), notice.actions.map { it.title.toString() })
        compose.onNodeWithText("نعم، أنهيته").performClick()
        assertEquals(1, run.counter!!.count)
        walk(1.0)
        compose.onNodeWithText("أنهيت الشوط 2؟").assertIsDisplayed()
        compose.onNodeWithText("لا").performClick()
        assertEquals(1, run.counter!!.count); assertEquals(0, run.counter!!.pending)
        says("الطواف، الشوط 2 من 7، حول الكعبة").assertIsDisplayed()
    }

    @Test fun aPoorSignalAsksInsteadOfCounting() {
        shot("umrah-weak-start") { UmrahScreen() }
        compose.runOnIdle { UmrahLive.act(app) { start(CountMode.AUTO) } }
        UmrahLive.signal = 2
        walk(1.4, from = -60 * PI / 180, accuracy = 30.0)
        assertEquals(0, run.counter!!.count)
        compose.onNodeWithText("لم نتأكد من هذا الشوط").assertIsDisplayed()
        again("umrah-ask-weak")
    }

    @Test fun aStartAfterTheLineIsWarned() {
        shot("umrah-late-start") { UmrahScreen() }
        compose.runOnIdle { UmrahLive.act(app) { start(CountMode.AUTO) } }
        walk(.02, from = 60 * PI / 180)
        assertTrue(run.lateStart)
        compose.onNodeWithText("بدأت بعد خط الحجر الأسود").assertIsDisplayed()
        again("umrah-late")
        lockCard("umrah-lock-late")
        compose.onNodeWithText("تمام").performClick()
        assertFalse(run.lateStart)
        assertTrue((run.counter as TawafCounter).beforeFirstLine)
        says("العدّ يبدأ من خط الحجر الأسود").assertIsDisplayed()
    }

    @Test fun theScreenStaysOnOnlyWhileOpenAndADamagedRecordStartsClean() {
        app.prefs.umrah.value = "damaged"
        var open by mutableStateOf(true)
        shot("umrah-damaged-record") { if (open) UmrahScreen() }
        compose.onNodeWithText("ابدأ العمرة").assertIsDisplayed()
        val views = compose.activity.window.decorView.let { root -> generateSequence(listOf<View>(root)) { level -> level.flatMap { v -> (v as? android.view.ViewGroup)?.let { g -> (0 until g.childCount).map(g::getChildAt) }.orEmpty() }.ifEmpty { null } }.flatten().toList() }
        assertTrue(views.any { it.keepScreenOn })
        open = false
        compose.waitForIdle()
        assertFalse(views.any { it.keepScreenOn })
    }

    @Test fun aSavedCountFromBeforeD228StillReads() {
        app.prefs.umrah.value = "1,3,0,0"
        shot("umrah-old-record") { UmrahScreen() }
        says("الطواف، الشوط 4 من 7، حول الكعبة").assertIsDisplayed()
    }

    @Test @Config(fontScale = 1.6f) fun withLargeText() {
        app.prefs.umrah.value = UmrahProgress(UmrahStep.PRAYER, 7).stored()
        shot("umrah-prayer-large-text") { UmrahScreen() }
        compose.runOnIdle { app.prefs.umrah.value = UmrahProgress(UmrahStep.SAI, 7, 3).stored() }
        again("umrah-sai-large-text")
        compose.runOnIdle { app.prefs.umrah.value = UmrahProgress().stored() }
        again("umrah-start-large-text")
    }

    /** D238 «الزر الكبير»: in «أعدّ بنفسي» the lock screen counts with «أنهيت شوطًا», and says what is next after the seventh. */
    @Test fun countingByHandFromTheLockScreen() {
        shadowOf(app).grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS)
        app.prefs.umrah.value = UmrahProgress(mode = CountMode.MANUAL).stored()
        shot("umrah-manual-start") { UmrahScreen() }
        compose.runOnIdle { UmrahLive.act(app) { start(CountMode.MANUAL); repeat(3) { plus() } } }
        val notices = shadowOf(app.getSystemService(android.app.NotificationManager::class.java))
        val notice = notices.getNotification(UmrahManualNotice.NOTIFICATION_ID)!!
        assertEquals(listOf("أنهيت شوطًا"), notice.actions.map { it.title.toString() })
        assertEquals("3 من 7", notice.extras.getCharSequence(android.app.Notification.EXTRA_TEXT).toString())
        assertEquals("بقيت 4 أشواط", UmrahManualNotice.left(4)); assertEquals("بقي شوطان", UmrahManualNotice.left(2)); assertEquals("بقي شوط واحد", UmrahManualNotice.left(1))
        lockCard("umrah-lock-manual") { UmrahManualNotice.card(it, run) }
        compose.runOnIdle { UmrahManualReceiver().onReceive(app, android.content.Intent("com.saudux.waqar.umrah.MANUAL_PLUS")) }
        assertEquals(4, run.counter!!.count)
        compose.runOnIdle { UmrahLive.act(app) { repeat(3) { plus() } } }
        assertEquals("اكتمل الطواف", notices.getNotification(UmrahManualNotice.NOTIFICATION_ID)!!.extras.getCharSequence(android.app.Notification.EXTRA_TITLE).toString())
        lockCard("umrah-lock-manual-done") { UmrahManualNotice.card(it, run) }
        // Back to the phone's counting: the notice goes, the service's card takes over.
        compose.runOnIdle { UmrahLive.act(app) { choose(CountMode.AUTO) } }
        compose.runOnIdle { app.prefs.umrah.value = UmrahProgress(UmrahStep.SAI, 7, 2, mode = CountMode.AUTO).stored() }
        compose.runOnIdle { UmrahLive.act(app) { } }
        assertEquals(null, notices.getNotification(UmrahManualNotice.NOTIFICATION_ID))
        lockCard("umrah-lock-sai")
    }

    /** The lock-screen card as Android draws it, on the notification's own dark colour. */
    private fun lockCard(name: String, card: (android.content.Context) -> android.widget.RemoteViews = { UmrahService.card(it, run, UmrahLive.signal) }) {
        val context = compose.activity
        val frame = FrameLayout(context).apply { setBackgroundColor(0xFF14201A.toInt()); setPadding(48, 32, 48, 32) }
        frame.addView(card(context).apply(context, frame))
        val width = (360 * context.resources.displayMetrics.density).toInt()
        frame.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        frame.layout(0, 0, frame.measuredWidth, frame.measuredHeight)
        val bitmap = Bitmap.createBitmap(frame.measuredWidth, frame.measuredHeight, Bitmap.Config.ARGB_8888)
        frame.draw(Canvas(bitmap))
        File("build/shots").mkdirs()
        File("build/shots/$name.png").outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }
}
