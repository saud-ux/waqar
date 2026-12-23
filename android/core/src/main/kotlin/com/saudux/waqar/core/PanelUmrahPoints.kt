package com.saudux.waqar.core

import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull

/**
 * D243 `umrah_points`: the Black Stone, the green light, Safa and Marwa as the owner measured them. Each point
 * is used only within [MAX_METRES] of the app's own, so a typo on the panel can never move a counter far.
 */
object PanelUmrahPoints {
    const val KEY = "umrah_points"
    const val MAX_METRES = 5.0

    /** The points that pass, by name; [Haram.use] takes them. */
    fun parse(value: JsonElement?): Map<String, Pair<Double, Double>> {
        val f = value as? JsonObject ?: return emptyMap()
        return Haram.OWN_POINTS.mapNotNull { (name, own) ->
            val point = f[name] as? JsonObject ?: return@mapNotNull null
            val lat = point.number("lat") ?: return@mapNotNull null
            val lon = point.number("lon") ?: return@mapNotNull null
            val at = GeoPoint.of(lat, lon) ?: return@mapNotNull null
            if (at.distanceMeters(GeoPoint(own.first, own.second)) > MAX_METRES) return@mapNotNull null
            name to (lat to lon)
        }.toMap()
    }

    private fun JsonObject.number(name: String): Double? = (this[name] as? JsonPrimitive)?.takeIf { !it.isString }?.doubleOrNull
}
