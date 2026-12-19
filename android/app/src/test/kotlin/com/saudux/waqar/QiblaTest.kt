package com.saudux.waqar

import android.hardware.Sensor
import android.hardware.SensorManager
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import com.saudux.waqar.core.GeoPoint
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.qibla.QiblaMath
import com.saudux.waqar.ui.qibla.QiblaScreen
import com.saudux.waqar.ui.qibla.distance
import kotlin.math.cos
import kotlin.math.sin
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.Shadows.shadowOf
import org.robolectric.shadows.SensorEventBuilder
import org.robolectric.shadows.ShadowSensor

class QiblaTest : Shots() {
    private val sensors by lazy { shadowOf(app.getSystemService(SensorManager::class.java)) }

    private fun add(vararg types: Int) = types.forEach { sensors.addSensor(ShadowSensor.newInstance(it)) }

    private fun send(type: Int, status: Int, vararg values: Float) {
        val sensor = app.getSystemService(SensorManager::class.java).getDefaultSensor(type)
        sensors.sendSensorEventToListeners(SensorEventBuilder.newBuilder(sensor, values).setAccuracy(status).build())
    }

    /** The phone lies flat with its top [degrees] from magnetic north; enough readings for the smoothing to settle. */
    private fun point(degrees: Double, status: Int = 3) {
        val half = Math.toRadians(-degrees) / 2
        send(Sensor.TYPE_MAGNETIC_FIELD, status, 0f, 30f, -30f)
        repeat(40) { send(Sensor.TYPE_ROTATION_VECTOR, 3, 0f, 0f, sin(half).toFloat(), cos(half).toFloat(), -1f) }
        compose.waitForIdle()
    }

    private val riyadh get() = QiblaMath.bearing(app.session.place!!.point!!)!!

    @Test fun guidesToTheQiblaAndStopsWithTheScreen() {
        add(Sensor.TYPE_MAGNETIC_FIELD, Sensor.TYPE_ROTATION_VECTOR)
        router.select(WaqarTab.QIBLA)
        shot("qibla-waiting") { WaqarRoot(router) }
        compose.onNodeWithText("للمحاذاة الحية أبعد الهاتف عن المعادن وحرّكه بهدوء للمعايرة.").assertIsDisplayed()
        point(180.0)
        compose.onNodeWithText("الكعبة إلى يمينك").assertIsDisplayed()
        again("qibla-right")
        point(300.0)
        compose.onNodeWithText("الكعبة إلى يسارك").assertIsDisplayed()
        // Riyadh's declination is between 2 and 5 degrees east, so this is inside the tolerance.
        point(riyadh - 3.5)
        compose.onNodeWithText("أنت الآن باتجاه القبلة").assertIsDisplayed()
        again("qibla-aligned")
        point(riyadh - 3.5, status = 0)
        compose.onNodeWithText("أنت الآن باتجاه القبلة").assertDoesNotExist()
        router.select(WaqarTab.HOME); compose.waitForIdle()
        assertFalse("the sensors stop when the page is not shown", sensors.listeners.isNotEmpty())
    }

    @Test fun accelerometerAndMagnetAreEnough() {
        add(Sensor.TYPE_MAGNETIC_FIELD, Sensor.TYPE_ACCELEROMETER)
        shot("qibla-fallback-charcoal", Look.CHARCOAL) { QiblaScreen() }
        repeat(80) {
            send(Sensor.TYPE_ACCELEROMETER, 3, 0f, 0f, 9.81f)
            send(Sensor.TYPE_MAGNETIC_FIELD, 3, 30f, 0f, -30f) // north on the phone's right: its top points west
        }
        compose.waitForIdle()
        compose.onNodeWithText("الكعبة إلى يسارك").assertIsDisplayed()
        again("qibla-left-charcoal")
    }

    @Test fun withoutACompassTheBearingStays() {
        add(Sensor.TYPE_ACCELEROMETER, Sensor.TYPE_ROTATION_VECTOR) // no magnetometer, so no north
        shot("qibla-no-compass", Look.OLIVE) { QiblaScreen() }
        compose.onNodeWithText("حساس الاتجاه غير متاح. الزاوية محسوبة من المدينة، وليست توجيهًا حيًا.").assertIsDisplayed()
        assertFalse(sensors.listeners.isNotEmpty())
    }

    @Test fun withoutAPlaceNoDirectionIsShown() {
        app.session.useCurrentLocation()
        shot("qibla-no-place") { QiblaScreen() }
        compose.onNodeWithText("حدّد موقعك لتحديد القبلة").assertIsDisplayed()
        compose.onNodeWithText("اختيار المدينة").performClick()
        assertEquals(Screen.CityPicker, router.stack(WaqarTab.HOME).last())
    }

    @Test fun bearingsMatchKnownValues() {
        fun check(expected: Double, latitude: Double, longitude: Double) = assertEquals(expected, QiblaMath.bearing(GeoPoint(latitude, longitude))!!, 0.2)
        check(243.8, 24.7136, 46.6753) // Riyadh
        check(119.0, 51.5074, -0.1278) // London
        check(295.1, -6.2088, 106.8456) // Jakarta
        check(58.5, 40.7128, -74.0060) // New York
        check(0.0, 10.0, QiblaMath.kaaba.longitude)
        check(180.0, 40.0, QiblaMath.kaaba.longitude)
        assertNull(QiblaMath.bearing(QiblaMath.kaaba))
        assertEquals(790.0, GeoPoint(24.7136, 46.6753).distanceMeters(QiblaMath.kaaba) / 1000, 5.0)
        assertEquals(listOf("790 كم", "100 كم", "99 كم", "0 كم"), listOf(789.6, 99.99 + 0.02, 99.4, 0.2).map(::distance))
    }

    @Test fun anglesCrossNorthTheShortWay() {
        assertEquals(0.0, QiblaMath.normalize(360.0), 0.0); assertEquals(359.0, QiblaMath.normalize(-1.0), 0.0); assertEquals(1.0, QiblaMath.normalize(721.0), 0.0)
        assertEquals(2.0, QiblaMath.turn(1.0, 359.0), 1e-9); assertEquals(-2.0, QiblaMath.turn(359.0, 1.0), 1e-9)
        assertEquals(180.0, QiblaMath.turn(180.0, 0.0), 0.0); assertEquals(180.0, QiblaMath.turn(0.0, 180.0), 0.0); assertEquals(-179.0, QiblaMath.turn(181.0, 0.0), 1e-9)
        assertEquals(0.0, QiblaMath.smooth(358.0, 2.0, 0.5), 1e-9); assertEquals(359.0, QiblaMath.smooth(1.0, 357.0, 0.5), 1e-9)
        assertEquals(90.0, QiblaMath.smooth(null, 90.0, 0.1), 0.0)
    }

    @Test fun headingFollowsTheScreenAndWorksUpright() {
        /** Turned clockwise by [degrees] lying flat: east, north and up of the phone's x, y and z. */
        fun flat(degrees: Double) = Math.toRadians(degrees).let { a ->
            floatArrayOf(cos(a).toFloat(), sin(a).toFloat(), 0f, -sin(a).toFloat(), cos(a).toFloat(), 0f, 0f, 0f, 1f)
        }
        assertEquals(350.0, QiblaMath.heading(flat(350.0), 0), 0.01)
        for (quarters in 0..3) assertEquals(QiblaMath.normalize(300.0 + 90 * quarters), QiblaMath.heading(flat(300.0), quarters), 0.01)
        // Upright, with its back to the east: x points south, y up and z west.
        val upright = floatArrayOf(0f, 0f, -1f, -1f, 0f, 0f, 0f, 1f, 0f)
        assertEquals(90.0, QiblaMath.heading(upright, 0), 0.01)
    }

    @Test fun onlyAGoodEnoughReadingIsFollowed() {
        assertTrue(QiblaMath.isUsable(35.0, 1)); assertFalse(QiblaMath.isUsable(36.0, 3)); assertFalse(QiblaMath.isUsable(5.0, 0))
        assertTrue(QiblaMath.isUsable(null, 2)); assertFalse(QiblaMath.isUsable(null, 1)); assertFalse(QiblaMath.isUsable(null, -1))
    }
}
