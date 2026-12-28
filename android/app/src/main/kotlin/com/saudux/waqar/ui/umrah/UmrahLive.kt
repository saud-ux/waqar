package com.saudux.waqar.ui.umrah

import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.compose.runtime.mutableIntStateOf
import com.saudux.waqar.core.CountMode
import com.saudux.waqar.core.UmrahCue
import com.saudux.waqar.core.UmrahProgress
import com.saudux.waqar.core.UmrahRun
import com.saudux.waqar.core.tr
import com.saudux.waqar.waqar

/**
 * The one Umrah of the app (D228), shared by the screen, the lock-screen notification and its service.
 * Every change is saved at once in `waqar.umrah.progress.v1`, so a closed app or a restarted phone
 * loses no round; the counter then asks about the round being walked.
 */
object UmrahLive {
    private val main = Handler(Looper.getMainLooper())
    private var context: Context? = null
    private var current: UmrahRun? = null
    private var lastSaved: String? = null
    private var lastCue = 0

    /** Changes with every change of the run; the screen reads it to draw again. */
    val version = mutableIntStateOf(0)

    /** The location signal as the service last saw it: 0 strong, 1 medium, 2 weak or none. */
    var signal = 0
        internal set

    /** The location was refused: the rounds are counted by the user's taps. */
    var noLocation = false
        internal set

    /** The run, read again when the saved value was changed outside it (another screen, a test). */
    fun run(context: Context): UmrahRun {
        val app = context.applicationContext
        val saved = app.waqar.prefs.umrah.value
        val run = current
        if (run != null && saved == lastSaved && app === this.context) return run
        this.context = app
        return UmrahRun(UmrahProgress.parse(saved) ?: UmrahProgress()) { progress ->
            lastSaved = progress.stored()
            app.waqar.prefs.umrah.value = progress.stored()
        }.also { current = it; lastSaved = saved; lastCue = it.cueSerial; changed() }
    }

    /** Every action goes through here, so the buzz, the saved value, the service and the screen follow it. */
    fun act(context: Context, action: UmrahRun.() -> Unit) {
        val run = run(context)
        run.action()
        after(context, run)
    }

    /** After a tick or an action: buzz for what happened, move on after the seventh, and start or stop the service. */
    internal fun after(context: Context, run: UmrahRun) {
        if (run.cueSerial != lastCue) {
            lastCue = run.cueSerial
            run.cue?.let { buzz(context, it) }
            if (run.cue == UmrahCue.SEVEN) main.postDelayed({ if (current === run) act(context) { completeStep() } }, SEVEN_PAUSE_MS)
        }
        changed()
        UmrahService.follow(context, run)
        UmrahManualNotice.follow(context, run)
    }

    private fun changed() { version.intValue++ }

    /** The mockup's buzzes: one for a round, two short for a question, a long pattern for the seventh. */
    private fun buzz(context: Context, cue: UmrahCue) {
        val pattern = when (cue) {
            UmrahCue.ROUND -> longArrayOf(0, 140)
            UmrahCue.ASK, UmrahCue.AT_SAFA, UmrahCue.LATE_START -> longArrayOf(0, 90, 80, 90)
            UmrahCue.SEVEN -> longArrayOf(0, 120, 90, 120, 90, 240)
        }
        val vibrator = if (Build.VERSION.SDK_INT >= 31) context.getSystemService(VibratorManager::class.java)?.defaultVibrator
        else @Suppress("DEPRECATION") context.getSystemService(Vibrator::class.java)
        runCatching { vibrator?.takeIf { it.hasVibrator() }?.vibrate(VibrationEffect.createWaveform(pattern, -1)) }
    }

    /** The seventh round stays on the screen this long before the next step shows. */
    const val SEVEN_PAUSE_MS = 2_800L

    /** For tests: forget the run, so the next read starts from the saved value. */
    internal fun forget() { current = null; lastSaved = null; main.removeCallbacksAndMessages(null); UmrahManualNotice.forget() }

    val CountMode.title get() = when (this) {
        CountMode.AUTO -> tr("يعدّ تلقائيًا")
        CountMode.CONFIRM -> tr("أكّد كل شوط بضغطة")
        CountMode.MANUAL -> tr("أعدّ بنفسي")
    }

    val CountMode.detail get() = when (this) {
        CountMode.AUTO -> tr("وإذا شكّ سألك")
        CountMode.CONFIRM -> tr("ينبّهك وأنت تؤكّد، وهذا الأضمن")
        CountMode.MANUAL -> tr("كما هو الآن، بدون موقع")
    }
}
