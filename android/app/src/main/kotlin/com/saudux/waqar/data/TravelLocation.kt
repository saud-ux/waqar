package com.saudux.waqar.data

import android.Manifest
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.location.Location
import android.location.LocationManager
import android.os.Build
import com.saudux.waqar.core.tr
import com.saudux.waqar.notify.runInBackground
import com.saudux.waqar.waqar
import java.time.Duration

/**
 * D233: «حدّث موقعي وأنا مسافر» with WAQAR closed. Android asks for the background in a second step, only once
 * the location itself is allowed: on Android 10 in its own question, from Android 11 on its settings page.
 * The card says why first, in one short line.
 */
object BackgroundLocation {
    const val PERMISSION = Manifest.permission.ACCESS_BACKGROUND_LOCATION
    /** Android sends at most one fix in this time, */
    val EVERY: Duration = Duration.ofMinutes(20)
    /** and only after the phone moved this far: a new city, not a new street. */
    const val METRES = 5_000f

    /** What the travel card shows under it. */
    enum class Step {
        /** The location itself first: the card's own tap asks for it. */
        ASK_LOCATION,
        /** The short line and its button. */
        EXPLAIN,
        /** «ليس الآن»: nothing, until the card is tapped again. */
        NOT_NOW,
        /** Nothing to ask: the location follows the trip. */
        READY,
    }

    /** How the button asks. */
    enum class Ask { SYSTEM_QUESTION, SYSTEM_PAGE, APP_SETTINGS }

    fun step(sdk: Int, location: Boolean, background: Boolean, declined: Boolean): Step = when {
        !location -> Step.ASK_LOCATION
        sdk < 29 || background -> Step.READY
        declined -> Step.NOT_NOW
        else -> Step.EXPLAIN
    }

    /** Once refused, Android may stop asking without a word, so the app's settings page is the way. */
    fun ask(sdk: Int, refused: Boolean): Ask = when {
        refused -> Ask.APP_SETTINGS
        sdk == 29 -> Ask.SYSTEM_QUESTION
        else -> Ask.SYSTEM_PAGE
    }

    fun line(ask: Ask): String = when (ask) {
        Ask.SYSTEM_QUESTION -> tr("ليُحدَّث موقعك وأنت مسافر حتى لو كان وقار مغلقًا، اختر «السماح طوال الوقت». الموقع لمواقيت الصلاة فقط، ويمكنك إيقافه متى أردت.")
        Ask.SYSTEM_PAGE -> tr("ليُحدَّث موقعك وأنت مسافر حتى لو كان وقار مغلقًا، ستُفتح صفحة الإذن: اختر فيها «السماح طوال الوقت». الموقع لمواقيت الصلاة فقط، ويمكنك إيقافه متى أردت.")
        Ask.APP_SETTINGS -> tr("من إعدادات التطبيق: الأذونات، ثم الموقع، ثم «السماح طوال الوقت».")
    }

    fun button(ask: Ask): String = when (ask) {
        Ask.SYSTEM_QUESTION -> tr("اسمح طوال الوقت")
        Ask.SYSTEM_PAGE -> tr("افتح صفحة الإذن")
        Ask.APP_SETTINGS -> tr("فتح إعدادات التطبيق في الجوال")
    }
}

/** Android's fix while travelling; the session works out the city, the times, the reminders and the widgets. */
class TravelFixReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val location = if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(LocationManager.KEY_LOCATION_CHANGED, Location::class.java)
        else @Suppress("DEPRECATION") intent.getParcelableExtra(LocationManager.KEY_LOCATION_CHANGED)
        if (location == null) return
        runInBackground { context.applicationContext.waqar.session.travelFix(location) }
    }

    companion object {
        const val ACTION = "com.saudux.waqar.TRAVEL_FIX"

        /** Android writes the fix into it, so from Android 12 it must stay open to change. */
        fun pending(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context, 0, Intent(context, TravelFixReceiver::class.java).setAction(ACTION),
            PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0),
        )
    }
}
