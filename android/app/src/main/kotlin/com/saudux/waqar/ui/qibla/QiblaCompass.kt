package com.saudux.waqar.ui.qibla

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlin.math.abs

/** The live compass. It listens only between [start] and [stop]. [quarters] gives the display's rotation. */
internal class QiblaCompass(context: Context, private val quarters: () -> Int) : SensorEventListener {
    private val sensors = context.getSystemService(SensorManager::class.java)
    private val magnet = sensors.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
    private val rotation = sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
    private val gravity = sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private val matrix = FloatArray(9)
    private var lastGravity: FloatArray? = null
    private var uncertainty: Double? = null
    private var status = -1
    private var smoothed: Double? = null

    /** Without a magnetometer a rotation vector has no north, so it is not a compass. */
    val isAvailable = magnet != null && (rotation != null || gravity != null)

    /** Degrees from magnetic north; null until there is a reading good enough to follow. */
    var heading by mutableStateOf<Double?>(null); private set

    fun start() {
        if (!isAvailable) return
        stop()
        listOfNotNull(magnet, rotation ?: gravity).forEach { sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_UI) }
    }

    fun stop() {
        sensors.unregisterListener(this)
        heading = null; smoothed = null; lastGravity = null; uncertainty = null; status = -1
    }

    override fun onSensorChanged(event: SensorEvent) {
        when (event.sensor.type) {
            Sensor.TYPE_ACCELEROMETER -> lastGravity = event.values.clone()
            Sensor.TYPE_MAGNETIC_FIELD -> {
                status = event.accuracy
                val down = lastGravity
                if (rotation == null && down != null && SensorManager.getRotationMatrix(matrix, null, down, event.values)) follow(share = 0.15)
            }
            Sensor.TYPE_ROTATION_VECTOR -> {
                // The fifth value is the phone's own estimate of its error, in radians, or −1.
                uncertainty = event.values.getOrNull(4)?.takeIf { it > 0 }?.let { Math.toDegrees(it.toDouble()) }
                // Some phones send more values than older Android versions accept.
                SensorManager.getRotationMatrixFromVector(matrix, if (event.values.size > 4) event.values.copyOf(4) else event.values)
                follow(share = 0.35)
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD) status = accuracy
    }

    private fun follow(share: Double) {
        val new = QiblaMath.smooth(smoothed, QiblaMath.heading(matrix, quarters()), share)
        smoothed = new
        if (!QiblaMath.isUsable(uncertainty, status)) heading = null
        else if (heading?.let { abs(QiblaMath.turn(new, it)) >= 0.5 } != false) heading = new
    }
}
