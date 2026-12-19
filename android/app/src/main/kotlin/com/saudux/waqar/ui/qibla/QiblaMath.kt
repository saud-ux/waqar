package com.saudux.waqar.ui.qibla

import com.saudux.waqar.core.GeoPoint
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin

/** Angles of the Qibla page, in degrees clockwise. No angle is ever written down for a city. */
internal object QiblaMath {
    val kaaba = GeoPoint(21.422487, 39.826206)
    /** Within this of the Qibla the phone counts as aligned. */
    const val TOLERANCE = 5.0

    /** From true north, along the great circle; null at the Kaaba itself. */
    fun bearing(from: GeoPoint): Double? {
        val lat1 = Math.toRadians(from.latitude)
        val lat2 = Math.toRadians(kaaba.latitude)
        val delta = Math.toRadians(kaaba.longitude - from.longitude)
        val y = sin(delta) * cos(lat2)
        val x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(delta)
        return if (abs(x) + abs(y) > 1e-12) normalize(Math.toDegrees(atan2(y, x))) else null
    }

    /** 0 up to, but not including, 360. */
    fun normalize(degrees: Double): Double = (degrees % 360 + 360) % 360

    /** How far to turn from [heading] to [target]: above −180, up to 180, positive to the right. */
    fun turn(target: Double, heading: Double): Double = normalize(target - heading).let { if (it > 180) it - 360 else it }

    /** [share] of the way from [old] to [new] by the shorter side, so 359° to 1° never passes 180°. */
    fun smooth(old: Double?, new: Double, share: Double): Double = if (old == null) new else normalize(old + share * turn(new, old))

    /**
     * Where the top of the screen points, from magnetic north. [matrix] is Android's 3×3 rotation matrix
     * (phone to world: east, north, up) and [quarters] the display's rotation. Held nearly upright, the
     * top points at the sky, so the way the back of the phone faces is used instead.
     */
    fun heading(matrix: FloatArray, quarters: Int): Double {
        val right = sin(Math.PI / 2 * quarters)
        val up = cos(Math.PI / 2 * quarters)
        val east = matrix[0] * right + matrix[1] * up
        val north = matrix[3] * right + matrix[4] * up
        val flatEnough = hypot(east, north) > 0.35
        return normalize(Math.toDegrees(if (flatEnough) atan2(east, north) else atan2(-matrix[2].toDouble(), -matrix[5].toDouble())))
    }

    /**
     * The iPhone accepts up to 35° of reported uncertainty. Many Androids report no number ([uncertainty]
     * null), only the magnetometer's [status] from 0 (unreliable) to 3, where 1 already asks for calibration.
     */
    fun isUsable(uncertainty: Double?, status: Int): Boolean = status > 0 && if (uncertainty != null) uncertainty <= 35 else status > 1
}
