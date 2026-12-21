package com.saudux.waqar

import android.animation.ValueAnimator
import android.os.Looper
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import com.saudux.waqar.data.FeedbackServer
import com.saudux.waqar.data.FeedbackStore
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.more.MoreScreen
import java.io.IOException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.Shadows.shadowOf

/** D227: the sent note draws the logo («الشعار ينرسم», 48-send-all number 7). Nothing here reaches a server. */
class FeedbackSendTest : Shots() {
    private val thanks = "وصلتنا ملاحظتك، جزاك الله خيرًا"
    private val error = "لم تُرسل، تأكد من الإنترنت وجرّب مرة أخرى"

    private fun until(done: () -> Boolean) = compose.waitUntil(20_000) { compose.waitForIdle(); done() }
    private fun shown(text: String) = compose.onAllNodes(hasText(text)).fetchSemanticsNodes().isNotEmpty()

    private fun write(name: String, look: Look, text: String = "التنبيه لم يصل اليوم") {
        shot(name, look) { MoreScreen() }
        compose.onNode(hasSetTextAction()).performScrollTo().performTextInput(text)
        compose.onNodeWithText("إرسال").performScrollTo()
        compose.waitForIdle()
    }

    /** Stops the clock [millis] after the tap. */
    private fun sendAndStopAt(millis: Long) {
        compose.mainClock.autoAdvance = false
        compose.onNodeWithText("إرسال").performClick()
        compose.mainClock.advanceTimeByFrame()
        compose.mainClock.advanceTimeBy(millis)
    }

    private fun finish() {
        compose.mainClock.autoAdvance = true
        compose.waitForIdle()
    }

    @Test fun theLogoDrawsAndLandsAboveTheThanks() {
        FeedbackServer.transport = { FeedbackServer.Reply(201, "") }
        write("feedback-send-before", Look.LIGHT)
        sendAndStopAt(200)
        again("feedback-send-squeeze")
        compose.mainClock.advanceTimeBy(1_100)
        again("feedback-send-drawing")
        finish()
        until { shown(thanks) }
        compose.mainClock.advanceTimeBy(1_500)
        again("feedback-send-thanks")
        assertTrue("the line was removed (owner, D227)", !shown("نقرأ كل ملاحظة بأنفسنا"))
        assertEquals(FeedbackStore.Phase.SENT, FeedbackStore.of(app).phase)
        assertEquals("التنبيه لم يصل اليوم", FeedbackStore.of(app).notes.single().message)
    }

    @Test fun byNightTheLogoIsInTheNightGreens() {
        FeedbackServer.transport = { FeedbackServer.Reply(201, "") }
        write("feedback-send-night-before", Look.CHARCOAL)
        sendAndStopAt(1_400)
        again("feedback-send-night-drawing")
        finish()
        until { shown(thanks) }
        compose.mainClock.advanceTimeBy(1_500)
        again("feedback-send-night-thanks")
    }

    @Test fun aFailedNoteRunsTheDrawingBack() {
        FeedbackServer.transport = { throw IOException("offline") }
        write("feedback-fail-before", Look.LIGHT, "فكرة")
        sendAndStopAt(0)
        // The answer comes back on the main thread, which the stopped clock does not move by itself.
        val limit = System.nanoTime() + 20_000_000_000
        while (FeedbackStore.of(app).phase != FeedbackStore.Phase.FAILED) {
            check(System.nanoTime() < limit) { "the note never failed" }
            shadowOf(Looper.getMainLooper()).idle()
            Thread.sleep(2)
        }
        // The drawing finishes (2020 ms), then runs back: here it is half way down the arches.
        compose.mainClock.advanceTimeBy(2_400)
        again("feedback-fail-going-back")
        assertTrue("no error while the logo goes back", !shown(error))
        finish()
        until { shown(error) }
        again("feedback-fail-done")
        assertEquals("فكرة", FeedbackStore.of(app).message)
        assertTrue(FeedbackStore.of(app).notes.isEmpty())
        assertTrue(!shown(thanks))
    }

    /** The phone's «remove animations» (the iPhone's Reduce Motion): a hidden switch, reached the way the system does. */
    private fun animations(scale: Float) {
        ValueAnimator::class.java.getDeclaredMethod("setDurationScale", Float::class.javaPrimitiveType).apply { isAccessible = true }.invoke(null, scale)
    }

    @Test fun withAnimationsOffTheThanksComesAtOnce() {
        FeedbackServer.transport = { FeedbackServer.Reply(201, "") }
        animations(0f)
        try {
            write("feedback-still-before", Look.LIGHT)
            compose.onNodeWithText("إرسال").performClick()
            until { shown(thanks) }
            again("feedback-still-thanks")
        } finally {
            animations(1f)
        }
    }
}
