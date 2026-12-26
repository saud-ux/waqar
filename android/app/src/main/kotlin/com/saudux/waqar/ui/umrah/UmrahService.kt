package com.saudux.waqar.ui.umrah

import android.Manifest
import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import androidx.core.location.LocationListenerCompat
import androidx.core.location.LocationManagerCompat
import androidx.core.location.LocationRequestCompat
import com.saudux.waqar.MainActivity
import com.saudux.waqar.R
import com.saudux.waqar.core.Haram
import com.saudux.waqar.core.MotionFeed
import com.saudux.waqar.core.UmrahFix
import com.saudux.waqar.core.UmrahProgress
import com.saudux.waqar.core.UmrahReading
import com.saudux.waqar.core.UmrahRun
import com.saudux.waqar.core.UmrahStep
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import kotlin.math.sqrt

/**
 * Counts the rounds with the phone locked or another app open (D228): a foreground service of type
 * «location», started from the open Umrah screen, so the location it reads is the «while using the app»
 * permission and no background permission is asked. It reads the fixes every second, the step detector
 * and the gyroscope around the gravity's axis, feeds the engine twice a second, and keeps an ongoing
 * notification with the seven boxes; a question shows «نعم، أنهيته» and «لا» there. It stops by itself
 * when the counted step is complete or the user counts by hand.
 */
class UmrahService : Service(), SensorEventListener {
    private val handler = Handler(Looper.getMainLooper())
    private val feed = MotionFeed()
    private var fix: UmrahFix? = null
    private var lastFixAt = -1e9
    private var lastLocation: Location? = null
    private var gravity: FloatArray? = null
    private var lastGyro = 0L
    private var wake: PowerManager.WakeLock? = null
    private var shown: String? = null
    private val listener = LocationListenerCompat { onLocation(it) }

    private val now get() = SystemClock.elapsedRealtime() / 1000.0

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createChannel(this)
        startForegroundNow()
        startSensors()
        wake = getSystemService(PowerManager::class.java)?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "waqar:umrah")?.apply {
            setReferenceCounted(false); acquire(4 * 60 * 60 * 1000L)
        }
        handler.post(tick)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_YES -> UmrahLive.act(this) { yes() }
            ACTION_NO -> UmrahLive.act(this) { no() }
            ACTION_LATE_OK -> UmrahLive.act(this) { dismissLate() }
        }
        val run = UmrahLive.run(this)
        if (!run.wantsSensors) stop() else refresh(run)
        return START_NOT_STICKY
    }

    private fun startForegroundNow() {
        val run = UmrahLive.run(this)
        val type = if (Build.VERSION.SDK_INT >= 29) ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION else 0
        runCatching { ServiceCompat.startForeground(this, NOTIFICATION_ID, notification(this, run, UmrahLive.signal), type) }
            .onFailure { stopSelf() }
    }

    @SuppressLint("MissingPermission")
    private fun startSensors() {
        val locations = getSystemService(LocationManager::class.java)
        if (hasLocation(this) && locations != null) {
            val request = LocationRequestCompat.Builder(1_000L).setQuality(LocationRequestCompat.QUALITY_HIGH_ACCURACY).setMinUpdateIntervalMillis(500L).build()
            val providers = (if (Build.VERSION.SDK_INT >= 31) listOf(LocationManager.FUSED_PROVIDER) else emptyList()) + LocationManager.GPS_PROVIDER
            val provider = providers.firstOrNull { runCatching { locations.isProviderEnabled(it) }.getOrDefault(false) }
            if (provider != null) runCatching { LocationManagerCompat.requestLocationUpdates(locations, provider, request, listener, Looper.getMainLooper()) }
        }
        val sensors = getSystemService(SensorManager::class.java)
        val steps = sensors?.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR)?.takeIf { hasMotion(this) }
        val gyro = sensors?.getDefaultSensor(Sensor.TYPE_GYROSCOPE)
        val down = sensors?.getDefaultSensor(Sensor.TYPE_GRAVITY)
        val motion = steps != null && gyro != null && down != null
        if (motion) {
            sensors.registerListener(this, steps, SensorManager.SENSOR_DELAY_NORMAL, 0)
            sensors.registerListener(this, gyro, SensorManager.SENSOR_DELAY_GAME)
            sensors.registerListener(this, down, SensorManager.SENSOR_DELAY_GAME)
        }
        UmrahLive.run(this).motion = motion
    }

    private fun onLocation(location: Location) {
        val run = UmrahLive.run(this)
        if (!location.hasAccuracy() || location.accuracy > MAX_ACCURACY) return
        val (x, y) = if (run.saiFrame) Haram.saiPoint(location.latitude, location.longitude) else Haram.tawafPoint(location.latitude, location.longitude)
        fix = UmrahFix(x, y, location.accuracy.toDouble())
        lastFixAt = now
        // Without motion readings the steps are the fixes' own movement.
        if (!run.motion) lastLocation?.let { feed.steps(it.distanceTo(location).toDouble(), now) }
        lastLocation = location
    }

    override fun onSensorChanged(event: SensorEvent) {
        when (event.sensor.type) {
            Sensor.TYPE_STEP_DETECTOR -> feed.steps(STRIDE, now)
            Sensor.TYPE_GRAVITY -> gravity = event.values.clone()
            Sensor.TYPE_GYROSCOPE -> {
                val g = gravity
                val last = lastGyro
                lastGyro = event.timestamp
                if (g == null || last == 0L) return
                val dt = (event.timestamp - last) / 1e9
                if (dt <= 0 || dt > .5) return
                // The turn around the up axis, whichever way the phone sits: positive is anticlockwise from above.
                val n = sqrt(g[0] * g[0] + g[1] * g[1] + g[2] * g[2]).takeIf { it > 1f } ?: return
                feed.turned((event.values[0] * g[0] + event.values[1] * g[1] + event.values[2] * g[2]) / n * dt)
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    private val tick = object : Runnable {
        override fun run() {
            val run = UmrahLive.run(this@UmrahService)
            val (step, turn) = feed.take(now, TICK)
            val reading = UmrahReading(step, turn, fix)
            fix = null
            UmrahLive.signal = when {
                now - lastFixAt > 10 -> 2
                else -> (lastLocation?.accuracy ?: 99f).let { if (it <= 8) 0 else if (it <= 20) 1 else 2 }
            }
            run.tick(TICK, reading)
            UmrahLive.after(this@UmrahService, run)
            if (run.wantsSensors) { refresh(run); handler.postDelayed(this, (TICK * 1000).toLong()) }
        }
    }

    private fun refresh(run: UmrahRun) {
        val key = "${run.version}/${UmrahLive.signal}/${(run.counter?.progress?.times(20))?.toInt()}"
        if (key == shown) return
        shown = key
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED || Build.VERSION.SDK_INT < 33)
            runCatching { getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, notification(this, run, UmrahLive.signal)) }
    }

    private fun stop() {
        handler.removeCallbacks(tick)
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacks(tick)
        getSystemService(LocationManager::class.java)?.let { runCatching { LocationManagerCompat.removeUpdates(it, listener) } }
        getSystemService(SensorManager::class.java)?.unregisterListener(this)
        wake?.takeIf { it.isHeld }?.release()
        running = false
        super.onDestroy()
    }

    /** When the app is swiped away the counting stops (as the mockup says); the saved rounds stay. */
    override fun onTaskRemoved(rootIntent: Intent?) { stop() }

    companion object {
        private const val CHANNEL = "umrah.v1"
        const val NOTIFICATION_ID = 7_007
        private const val ACTION_YES = "com.saudux.waqar.umrah.YES"
        private const val ACTION_NO = "com.saudux.waqar.umrah.NO"
        private const val ACTION_LATE_OK = "com.saudux.waqar.umrah.LATE_OK"
        private const val TICK = .5
        /** A step of an adult in a crowd, in metres; the engine compares it with the fixes only loosely. */
        private const val STRIDE = .7
        private const val MAX_ACCURACY = 80f

        fun hasLocation(context: Context) = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

        fun hasMotion(context: Context) = Build.VERSION.SDK_INT < 29 ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACTIVITY_RECOGNITION) == PackageManager.PERMISSION_GRANTED

        /** The permissions «ابدأ العمرة» asks for: the location, the steps, and the notification. */
        val permissions: Array<String>
            get() = listOfNotNull(
                Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION,
                if (Build.VERSION.SDK_INT >= 29) Manifest.permission.ACTIVITY_RECOGNITION else null,
                if (Build.VERSION.SDK_INT >= 33) Manifest.permission.POST_NOTIFICATIONS else null,
            ).toTypedArray()

        /** Starts the service while the run wants the phone's readings; when not, a running one is told, and stops. */
        fun follow(context: Context, run: UmrahRun) {
            if (run.wantsSensors && hasLocation(context)) {
                if (running) return
                running = true
                runCatching { ContextCompat.startForegroundService(context, Intent(context, UmrahService::class.java)) }.onFailure { running = false }
            } else if (running) runCatching { context.startService(Intent(context, UmrahService::class.java)) }
        }

        @Volatile private var running = false

        internal fun createChannel(context: Context) {
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, tr("عدّ العمرة"), NotificationManager.IMPORTANCE_LOW).apply {
                    setShowBadge(false); lockscreenVisibility = Notification.VISIBILITY_PUBLIC; enableVibration(false)
                },
            )
        }

        private fun action(context: Context, action: String, code: Int) = PendingIntent.getService(
            context, code, Intent(context, UmrahService::class.java).setAction(action), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        /**
         * The lock-screen card of option «أ» (seven boxes): the step and the signal on top, the round in
         * large gold figures with where it heads, and the seven boxes. A question shows its two answers;
         * Android asks to unlock before they act, so a pocket cannot answer.
         */
        fun notification(context: Context, run: UmrahRun, signal: Int): Notification {
            val open = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java).setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val view = card(context, run, signal)
            val builder = NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_notice)
                .setContentTitle(if (run.asking) run.question() else "${run.progress.step.shortName} · ${run.roundLine()}")
                .setContentText(if (run.asking) run.questionDetail() else run.headline())
                .setCustomContentView(view).setCustomBigContentView(view)
                .setStyle(NotificationCompat.DecoratedCustomViewStyle())
                .setColor(NIGHT_PAGE).setColorized(true)
                .setOngoing(true).setOnlyAlertOnce(true).setSilent(true)
                .setCategory(NotificationCompat.CATEGORY_PROGRESS)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setContentIntent(open)
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            if (run.asking) {
                builder.addAction(NotificationCompat.Action.Builder(0, tr("نعم، أنهيته"), action(context, ACTION_YES, 1)).setAuthenticationRequired(true).build())
                builder.addAction(NotificationCompat.Action.Builder(0, tr("لا"), action(context, ACTION_NO, 2)).setAuthenticationRequired(true).build())
            } else if (run.lateStart) {
                builder.addAction(NotificationCompat.Action.Builder(0, tr("تمام"), action(context, ACTION_LATE_OK, 3)).build())
            }
            return builder.build()
        }

        /**
         * The card's own view, also drawn by the screenshot tests. D238 «المسار»: the tawaf beside its round map, the
         * sa'i over its track from Safa to Marwa; other steps keep the seven boxes.
         */
        fun card(context: Context, run: UmrahRun, signal: Int): RemoteViews = RemoteViews(context.packageName, R.layout.umrah_lock).apply {
            val c = run.counter
            val asking = run.asking
            val done = c?.done == true || run.progress.roundsComplete
            val step = run.progress.step
            val walked = if (done) 1.0 else c?.progress ?: 0.0
            val mode = with(UmrahLive) { run.progress.mode.title }
            setViewVisibility(R.id.umrah_round, if (asking || run.lateStart) View.GONE else View.VISIBLE)
            setViewVisibility(R.id.umrah_message, if (asking || run.lateStart) View.VISIBLE else View.GONE)
            setTextViewText(R.id.umrah_step, step.shortName)
            setTextViewText(R.id.umrah_signal, run.signalLine(signal))
            setTextViewText(R.id.umrah_headline, run.headline())
            setTextViewText(R.id.umrah_question, if (asking) run.question() else lateTitle())
            setTextViewText(R.id.umrah_detail, if (asking) run.questionDetail() else lateDetail())
            when (step) {
                UmrahStep.TAWAF -> {
                    setViewVisibility(R.id.umrah_map, View.VISIBLE)
                    setImageViewBitmap(R.id.umrah_map, tawafMap(context, walked))
                    setViewVisibility(R.id.umrah_boxes, View.GONE)
                    setTextViewText(R.id.umrah_number, if (done) "✓" else tr("{} من 7", run.round))
                    setTextViewTextSize(R.id.umrah_number, TypedValue.COMPLEX_UNIT_SP, if (done) 44f else 36f)
                    setTextViewText(R.id.umrah_line, if (done) tr("بعدها ركعتان خلف المقام") else mode)
                }
                UmrahStep.SAI -> {
                    setViewVisibility(R.id.umrah_map, View.GONE)
                    setViewVisibility(R.id.umrah_boxes, View.VISIBLE)
                    val counted = c?.count ?: run.progress.saiRounds
                    setImageViewBitmap(R.id.umrah_boxes, saiTrack(context, counted % 2 == 0, if (done) 1.0 else walked, done))
                    setTextViewText(R.id.umrah_number, if (done) "✓" else "${run.round}")
                    setTextViewText(R.id.umrah_line, if (done) tr("بقي الحلق أو التقصير") else tr("{} · {}", run.roundLine(), mode))
                }
                else -> {
                    setViewVisibility(R.id.umrah_map, View.GONE)
                    setViewVisibility(R.id.umrah_boxes, View.VISIBLE)
                    setTextViewText(R.id.umrah_number, if (done) "✓" else "${run.round}")
                    setTextViewText(R.id.umrah_line, run.roundLine())
                    setImageViewBitmap(R.id.umrah_boxes, boxes(context, c?.count ?: (run.progress.completedRounds ?: 0), c?.pending ?: 0,
                        if (c?.done == true) 0.0 else c?.progress ?: 0.0))
                }
            }
        }

        /** The tawaf as seen from above: the round walked in gold from the Black Stone's line, the Kaaba in the middle. */
        fun tawafMap(context: Context, walked: Double): Bitmap {
            val density = context.resources.displayMetrics.density
            val size = (72 * density).toInt()
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val c = size / 2f
            val stroke = 7 * density
            val r = c - stroke / 2 - density
            paint.style = Paint.Style.STROKE; paint.strokeWidth = stroke; paint.color = NIGHT_LINE
            canvas.drawCircle(c, c, r, paint)
            // Anticlockwise from the bottom, as the pilgrims walk.
            val sweep = (360 * walked.coerceIn(0.0, 1.0)).toFloat()
            paint.color = NIGHT_GOLD; paint.strokeCap = Paint.Cap.ROUND
            if (sweep > 0) canvas.drawArc(RectF(c - r, c - r, c + r, c + r), 90f, -sweep, false, paint)
            val angle = Math.toRadians(90.0 - sweep)
            paint.style = Paint.Style.FILL; paint.color = NIGHT_TEXT
            canvas.drawCircle(c + (r * kotlin.math.cos(angle)).toFloat(), c + (r * kotlin.math.sin(angle)).toFloat(), 4.5f * density, paint)
            val k = 9 * density
            canvas.save(); canvas.rotate(45f, c, c)
            paint.color = 0xFF0B0F0C.toInt(); canvas.drawRect(c - k / 2, c - k / 2, c + k / 2, c + k / 2, paint)
            paint.style = Paint.Style.STROKE; paint.strokeWidth = 1.5f * density; paint.color = NIGHT_GOLD
            canvas.drawRect(c - k / 2, c - k / 2, c + k / 2, c + k / 2, paint)
            canvas.restore()
            return bitmap
        }

        /** The sa'i's track: Safa at the start (the right in Arabic), Marwa at the end, and how far this round has come. */
        fun saiTrack(context: Context, toMarwa: Boolean, walked: Double, done: Boolean): Bitmap {
            val density = context.resources.displayMetrics.density
            val w = (300 * density).toInt(); val h = (34 * density).toInt()
            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val rtl = Words.language.isRtl
            val safa = if (rtl) w - 22 * density else 22 * density
            val marwa = if (rtl) 22 * density else w - 22 * density
            val y = 11 * density
            paint.style = Paint.Style.STROKE; paint.strokeWidth = 4 * density; paint.strokeCap = Paint.Cap.ROUND; paint.color = NIGHT_LINE
            canvas.drawLine(safa, y, marwa, y, paint)
            val (from, to) = if (toMarwa) safa to marwa else marwa to safa
            val at = from + (to - from) * walked.coerceIn(0.0, 1.0).toFloat()
            paint.color = NIGHT_GOLD
            if (at != from) canvas.drawLine(from, y, at, y, paint)
            paint.style = Paint.Style.FILL
            for (x in listOf(safa, marwa)) {
                paint.color = 0xFF5C6B60.toInt()
                canvas.drawArc(RectF(x - 12 * density, y - 9 * density, x + 12 * density, y + 9 * density), 180f, 180f, true, paint)
            }
            if (!done) { paint.color = NIGHT_TEXT; canvas.drawCircle(at, y, 5 * density, paint); paint.color = NIGHT_GOLD; canvas.drawCircle(at, y, 3 * density, paint) }
            paint.color = 0xFFC9CDBE.toInt(); paint.textSize = 11 * density; paint.textAlign = Paint.Align.CENTER
            canvas.drawText(tr("الصفا"), safa, h - 3 * density, paint)
            canvas.drawText(tr("المروة"), marwa, h - 3 * density, paint)
            return bitmap
        }

        /** The seven boxes as a picture: gold for counted, a gold ring for asked, and the round being walked filling up. */
        fun boxes(context: Context, done: Int, pending: Int, progress: Double): Bitmap {
            val density = context.resources.displayMetrics.density
            val w = (300 * density).toInt(); val h = (9 * density).toInt()
            val gap = 6 * density
            val box = (w - gap * 6) / 7f
            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val rtl = Words.language.isRtl
            for (i in 0 until UmrahProgress.ROUNDS) {
                val left = if (rtl) w - (i + 1) * box - i * gap else i * (box + gap)
                val rect = RectF(left, 0f, left + box, h.toFloat())
                val r = h / 2f
                paint.style = Paint.Style.FILL
                paint.color = if (i < done) NIGHT_GOLD else NIGHT_LINE
                canvas.drawRoundRect(rect, r, r, paint)
                if (i >= done && i < done + pending) {
                    paint.style = Paint.Style.STROKE; paint.strokeWidth = 2 * density; paint.color = NIGHT_GOLD
                    canvas.drawRoundRect(RectF(rect.left + density, rect.top + density, rect.right - density, rect.bottom - density), r, r, paint)
                } else if (i == done && pending == 0 && done < UmrahProgress.ROUNDS) {
                    val part = (box * progress.coerceIn(.04, 1.0)).toFloat()
                    paint.color = NIGHT_TEXT
                    canvas.save(); canvas.clipRect(if (rtl) RectF(rect.right - part, 0f, rect.right, h.toFloat()) else RectF(rect.left, 0f, rect.left + part, h.toFloat()))
                    canvas.drawRoundRect(rect, r, r, paint); canvas.restore()
                }
            }
            return bitmap
        }

        private const val NIGHT_PAGE = 0xFF14201A.toInt()
        private const val NIGHT_LINE = 0xFF2F4337.toInt()
        private const val NIGHT_GOLD = 0xFFD9B56E.toInt()
        private const val NIGHT_TEXT = 0xFFF7F5EC.toInt()
    }
}
