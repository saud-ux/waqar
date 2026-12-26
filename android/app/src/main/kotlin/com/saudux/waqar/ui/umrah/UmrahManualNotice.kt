package com.saudux.waqar.ui.umrah

import android.Manifest
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.saudux.waqar.MainActivity
import com.saudux.waqar.R
import com.saudux.waqar.core.CountMode
import com.saudux.waqar.core.UmrahProgress
import com.saudux.waqar.core.UmrahRun
import com.saudux.waqar.core.UmrahStep
import com.saudux.waqar.core.tr

/**
 * D238 «الزر الكبير»: in «أعدّ بنفسي» nothing reads the location, so no service runs; a plain notification on the lock
 * screen shows the rounds and «أنهيت شوطًا». Like «نعم، أنهيته», Android asks to unlock before the button acts, so a
 * pocket cannot count. After the seventh it says what comes next until the next step starts in the app.
 */
object UmrahManualNotice {
    const val NOTIFICATION_ID = 7_008
    internal const val ACTION_PLUS = "com.saudux.waqar.umrah.MANUAL_PLUS"
    private var shown: String? = null

    /** For tests, with [UmrahLive.forget]. */
    internal fun forget() { shown = null }

    /** The step this notice is about, or null when it has nothing to show. */
    private fun stepOf(run: UmrahRun): UmrahStep? {
        val p = run.progress
        if (p.mode != CountMode.MANUAL || p.finished) return null
        return when {
            p.isCounting -> p.step
            p.step == UmrahStep.PRAYER && p.tawafRounds == UmrahProgress.ROUNDS && !p.toSafa -> UmrahStep.TAWAF
            p.step == UmrahStep.TRIM && p.saiRounds == UmrahProgress.ROUNDS -> UmrahStep.SAI
            else -> null
        }
    }

    fun follow(context: Context, run: UmrahRun) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        val step = stepOf(run)
        if (step == null) {
            if (shown != null) { shown = null; manager.cancel(NOTIFICATION_ID) }
            return
        }
        val key = "${run.progress.stored()}/${run.progress.step}"
        if (key == shown) return
        if (Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        shown = key
        UmrahService.createChannel(context)
        runCatching { manager.notify(NOTIFICATION_ID, notification(context, run)) }
    }

    private fun counted(run: UmrahRun, step: UmrahStep) =
        if (step == UmrahStep.TAWAF) run.counter?.count ?: run.progress.tawafRounds else run.counter?.count ?: run.progress.saiRounds

    private fun isDone(run: UmrahRun, step: UmrahStep) = run.progress.step != step || run.progress.roundsComplete

    /** «بقيت 4 أشواط»، «بقي شوطان»، «بقي شوط واحد» */
    internal fun left(rounds: Int): String = when (rounds) {
        1 -> tr("بقي شوط واحد")
        2 -> tr("بقي شوطان")
        else -> tr("بقيت {} أشواط", rounds)
    }

    fun notification(context: Context, run: UmrahRun): Notification {
        val step = stepOf(run) ?: run.progress.step
        val open = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java).setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val done = isDone(run, step)
        val view = card(context, run)
        val count = counted(run, step)
        val builder = NotificationCompat.Builder(context, "umrah.v1")
            .setSmallIcon(R.drawable.ic_notice)
            .setContentTitle(if (done) doneTitle(step) else step.shortName)
            .setContentText(if (done) doneDetail(step) else tr("{} من 7", count))
            .setCustomContentView(view).setCustomBigContentView(view)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setColor(0xFF14201A.toInt()).setColorized(true)
            .setOngoing(!done).setOnlyAlertOnce(true).setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(open)
        if (done) builder.addAction(NotificationCompat.Action.Builder(0, tr("افتح وقار"), open).build())
        else builder.addAction(
            NotificationCompat.Action.Builder(0, tr("أنهيت شوطًا"), PendingIntent.getBroadcast(context, 4,
                Intent(context, UmrahManualReceiver::class.java).setAction(ACTION_PLUS), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT),
            ).setAuthenticationRequired(true).build(),
        )
        return builder.build()
    }

    private fun doneTitle(step: UmrahStep) = if (step == UmrahStep.TAWAF) tr("اكتمل الطواف") else tr("اكتمل السعي")
    private fun doneDetail(step: UmrahStep) = if (step == UmrahStep.TAWAF) tr("بعدها ركعتان خلف المقام") else tr("بقي الحلق أو التقصير")

    /** The card's own view, also drawn by the screenshot tests. */
    fun card(context: Context, run: UmrahRun): RemoteViews = RemoteViews(context.packageName, R.layout.umrah_manual).apply {
        val step = stepOf(run) ?: run.progress.step
        val done = isDone(run, step)
        val count = counted(run, step).coerceIn(0, UmrahProgress.ROUNDS)
        setTextViewText(R.id.umrah_manual_step, if (done) doneTitle(step) else step.shortName)
        setTextViewText(R.id.umrah_manual_left, if (done) "" else left(UmrahProgress.ROUNDS - count))
        setViewVisibility(R.id.umrah_manual_count, if (done) View.GONE else View.VISIBLE)
        setTextViewText(R.id.umrah_manual_number, "$count")
        setTextViewText(R.id.umrah_manual_of, tr("من 7"))
        setViewVisibility(R.id.umrah_manual_detail, if (done) View.VISIBLE else View.GONE)
        setTextViewText(R.id.umrah_manual_detail, doneDetail(step))
    }
}

/** «أنهيت شوطًا» on the lock screen: one round, as the big card in the app. */
class UmrahManualReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == UmrahManualNotice.ACTION_PLUS) UmrahLive.act(context.applicationContext) { plus() }
    }
}
