package com.saudux.waqar

import android.content.Context
import android.os.Looper
import androidx.activity.ComponentActivity
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onRoot
import androidx.test.core.app.ApplicationProvider
import com.github.takahirom.roborazzi.captureRoboImage
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Router
import com.saudux.waqar.ui.WaqarTheme
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import com.saudux.waqar.data.AdhanSounds
import com.saudux.waqar.data.FeedbackServer
import com.saudux.waqar.data.LiveUpdates
import com.saudux.waqar.data.RemoteBackgrounds
import com.saudux.waqar.data.NamesStore
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.data.RemoteHomePhotos
import java.io.IOException
import java.time.Duration
import org.junit.Before
import org.junit.Rule
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/**
 * Draws real screens with Android's own text and graphics code and saves them as pictures in
 * `build/shots/`. Extend it, then call [shot]. The phone is 390 x 844 dp with Riyadh chosen.
 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [35], qualifiers = "ar-rSA-w390dp-h844dp-port-xhdpi")
@OptIn(ExperimentalCoroutinesApi::class)
abstract class Shots {
    @get:Rule val compose = createAndroidComposeRule<ComponentActivity>()
    protected val app: WaqarApp get() = ApplicationProvider.getApplicationContext<Context>().waqar
    protected val router = Router()

    /** No test may reach a real server by itself; those that need an answer put their own here. */
    @Before fun closeTheNetwork() {
        RemoteBackgrounds.fetch = { _, _ -> null }
        RemoteHomePhotos.fetch = { _, _ -> null }
        RemoteConfig.fetch = { _, _ -> null }
        RemoteConfig.reset()
        NamesStore.fetch = { _, _ -> null }
        NamesStore.reset(app)
        AdhanSounds.fetch = { _, _ -> null }
        AdhanSounds.reset()
        LiveUpdates.connects = false
        app.enc.allowsNetwork = false
        FeedbackServer.transport = { throw IOException("no network in tests") }
    }

    @Before fun chooseRiyadh() {
        app.prefs.didShowLocationChoice.value = true
        await { app.session.load() }
        app.session.selectCity(app.session.cities!!.search("الرياض").first())
        app.session.saveReadingPosition(VerseKey(2, 255), 42)
    }

    /**
     * Runs app work that switches to the main thread. The test itself is on that thread, so it must keep
     * the thread's queue moving; `runBlocking` would wait for itself for ever.
     */
    protected fun <T> await(work: suspend () -> T): T {
        val job = CoroutineScope(Dispatchers.Main).async { work() }
        val limit = System.nanoTime() + 60_000_000_000
        while (!job.isCompleted) {
            check(System.nanoTime() < limit) { "still not finished after a minute" }
            // The test clock stands still by itself, and then a `delay` in the work would never end.
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(2))
            Thread.sleep(2)
        }
        return job.getCompleted()
    }

    /** [name] becomes `build/shots/<name>.png`. */
    protected fun shot(name: String, look: Look = Look.LIGHT, content: @Composable () -> Unit) {
        compose.setContent {
            WaqarTheme(look) {
                CompositionLocalProvider(LocalRouter provides router) {
                    Box(Modifier.fillMaxSize().background(Horizon.page)) { content() }
                }
            }
        }
        again(name)
    }

    /** Another picture of the same screen, after the test has tapped or scrolled it. */
    protected fun again(name: String) {
        compose.waitForIdle()
        compose.onRoot().captureRoboImage("build/shots/$name.png")
    }
}
