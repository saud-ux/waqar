package com.saudux.waqar.ui.prayer

import androidx.compose.animation.core.EaseOut
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.NearMe
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.vector.rememberVectorPainter
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.GeoPoint
import com.saudux.waqar.core.ResolvedPlace
import com.saudux.waqar.core.Words
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.hex
import kotlin.math.hypot

/** The border as longitude, latitude pairs (Natural Earth, public domain). */
private val outline = doubleArrayOf(
    42.779, 16.348, 42.65, 16.775, 42.348, 17.076, 42.271, 17.475, 41.754, 17.833, 41.221, 18.672, 40.939, 19.486,
    40.248, 20.175, 39.802, 20.339, 39.139, 21.292, 39.024, 21.987, 39.066, 22.58, 38.493, 23.688, 38.024, 24.079,
    37.484, 24.285, 37.155, 24.858, 37.209, 25.085, 36.932, 25.603, 36.64, 25.826, 36.249, 26.57, 35.64, 27.377,
    35.13, 28.063, 34.632, 28.059, 34.788, 28.607, 34.832, 28.957, 34.956, 29.357, 36.069, 29.197, 36.501, 29.505,
    36.741, 29.865, 37.504, 30.004, 37.668, 30.339, 37.999, 30.509, 37.002, 31.508, 39.005, 32.01, 39.195, 32.161,
    40.4, 31.89, 41.89, 31.19, 44.709, 29.179, 46.569, 29.099, 47.46, 29.003, 47.709, 28.526, 48.416, 28.552,
    48.808, 27.69, 49.3, 27.461, 49.471, 27.11, 50.152, 26.69, 50.213, 26.277, 50.113, 25.944, 50.24, 25.608,
    50.527, 25.328, 50.661, 25.0, 50.81, 24.755, 51.112, 24.556, 51.39, 24.627, 51.58, 24.245, 51.618, 24.014,
    52.001, 23.001, 55.007, 22.497, 55.208, 22.708, 55.667, 22.0, 55.0, 20.0, 52.0, 19.0, 49.117, 18.617,
    48.183, 18.167, 47.467, 17.117, 47.0, 16.95, 46.75, 17.283, 46.367, 17.233, 45.4, 17.333, 45.217, 17.433,
    44.063, 17.41, 43.792, 17.32, 43.381, 17.58, 43.116, 17.088, 43.218, 16.667,
)

private enum class Side { MIDDLE, LEFT, RIGHT }

/** A city the map names. [x] and [y] move its name from the dot, in map units; [y] is the line the letters stand on. */
private class MapCity(val arabic: String, val english: String, latitude: Double, longitude: Double, val side: Side, val x: Float, val y: Float) {
    val point = GeoPoint.of(latitude, longitude)!!
    val at = mapPoint(longitude, latitude)
    val name get() = if (Words.language.isRtl) arabic else english
}

private val mapCities = listOf(
    MapCity("تبوك", "Tabuk", 28.38, 36.57, Side.MIDDLE, 0f, -10f),
    MapCity("حائل", "Hail", 27.52, 41.69, Side.MIDDLE, 0f, -10f),
    MapCity("بريدة", "Buraydah", 26.33, 43.97, Side.MIDDLE, -4f, -10f),
    MapCity("المدينة", "Madinah", 24.47, 39.61, Side.MIDDLE, 0f, -10f),
    MapCity("جدة", "Jeddah", 21.54, 39.17, Side.LEFT, -8f, 4f),
    MapCity("مكة", "Makkah", 21.42, 39.83, Side.RIGHT, 10f, 5f),
    MapCity("الرياض", "Riyadh", 24.71, 46.67, Side.MIDDLE, 0f, 19f),
    MapCity("الدمام", "Dammam", 26.43, 50.10, Side.RIGHT, 12f, 4f),
    MapCity("أبها", "Abha", 18.22, 42.50, Side.RIGHT, 10f, -3f),
    MapCity("نجران", "Najran", 17.49, 44.13, Side.RIGHT, 4f, 17f),
    MapCity("جازان", "Jazan", 16.89, 42.55, Side.LEFT, -9f, 4f),
)

// The drawing is 408 by 312 units, and the country starts at (22, 8) in it.
private const val MAP_WIDTH = 408f
private const val MAP_HEIGHT = 312f
private const val MARK = 13f

private fun mapPoint(longitude: Double, latitude: Double) =
    Offset(22 + ((longitude - 34.5) * 0.9135 * 18.4).toFloat(), 8 + ((32.3 - latitude) * 18.4).toFloat())

/** Saudi Arabia with its main cities, and the place as a gold mark: a drawing, not a map service. It says nothing to TalkBack. */
@Composable
internal fun SaudiMap(place: ResolvedPlace?, automatic: Boolean, night: Boolean) {
    val measurer = rememberTextMeasurer()
    val shown = place?.takeIf { it.latitude in 16.0..33.0 && it.longitude in 34.0..56.0 }
    Box(Modifier.fillMaxWidth(), Alignment.Center) {
        Box(Modifier.widthIn(max = 480.dp).aspectRatio(MAP_WIDTH / MAP_HEIGHT).drawWithCache {
            val unit = size.width / MAP_WIDTH
            val border = Path().apply {
                for (i in outline.indices step 2) {
                    val at = mapPoint(outline[i], outline[i + 1]) * unit
                    if (i == 0) moveTo(at.x, at.y) else lineTo(at.x, at.y)
                }
                close()
            }
            // The names belong to the drawing, so they grow with it and not with the phone's text size.
            val plain = Density(density, 1f)
            val letters = Type.caption.copy(fontSize = with(plain) { (12.5f * unit).toSp() })
            val mark = shown?.let { mapPoint(it.longitude, it.latitude) }
            val names = mapCities.mapNotNull { city ->
                if (shown?.point?.let { it.distanceMeters(city.point) < 60_000 } == true) return@mapNotNull null
                val text = measurer.measure(city.name, letters, density = plain)
                val width = text.size.width / unit
                val left = city.at.x + city.x - when (city.side) { Side.LEFT -> width; Side.RIGHT -> 0f; Side.MIDDLE -> width / 2 }
                val base = city.at.y + city.y
                // A name under the gold mark cannot be read.
                val gap = mark?.let { hypot(it.x - it.x.coerceIn(left, left + width), it.y - it.y.coerceIn(base - 10, base + 3)) }
                if (gap != null && gap < MARK + 2) null
                else Triple(city.at * unit, text, Offset(left * unit, base * unit - text.firstBaseline))
            }
            val rim = Stroke(1.6f * unit, join = StrokeJoin.Round)
            val halo = Stroke(3.5f * unit, join = StrokeJoin.Round)
            onDrawBehind {
                drawPath(border, LocationSky.land(night))
                drawPath(border, LocationSky.edge(night), style = rim)
                names.forEach { (at) -> drawCircle(LocationSky.dot(night), 2.8f * unit, at) }
                names.forEach { (_, text, at) ->
                    drawText(text, LocationSky.page(night), at, drawStyle = halo)
                    drawText(text, LocationSky.label(night), at, drawStyle = Fill)
                }
            }
        }) { if (shown != null) PlaceMark(shown, automatic, night) }
    }
}

/** An arrow for the phone's own place and a dot for a chosen city. It pulses, and glides when the place changes. */
@Composable
private fun PlaceMark(place: ResolvedPlace, automatic: Boolean, night: Boolean) {
    // A stiffness of 80 is the iPhone spring's 0.7 second response.
    val longitude by animateFloatAsState(place.longitude.toFloat(), spring(0.8f, 80f), label = "longitude")
    val latitude by animateFloatAsState(place.latitude.toFloat(), spring(0.8f, 80f), label = "latitude")
    val pulse by rememberInfiniteTransition(label = "place").animateFloat(0f, 1f, infiniteRepeatable(tween(2400, easing = EaseOut)), label = "pulse")
    val arrow = rememberVectorPainter(Icons.Rounded.NearMe)
    val gold = LocationSky.gold(night)
    Canvas(Modifier.fillMaxSize()) {
        val unit = size.width / MAP_WIDTH
        val at = mapPoint(longitude.toDouble(), latitude.toDouble()) * unit
        val radius = MARK * unit
        drawCircle(gold.copy(alpha = 0.7f * (1 - pulse)), radius * 1.5f * (0.4f + 1.8f * pulse), at)
        drawCircle(gold, radius, at)
        if (automatic) {
            val side = radius * 1.15f
            translate(at.x - side / 2, at.y - side / 2) { with(arrow) { draw(Size(side, side), colorFilter = ColorFilter.tint(SettingsSky.onGold)) } }
        } else drawCircle(SettingsSky.onGold, radius * 0.36f, at)
        drawCircle(hex(0xFFF9EC), radius, at, style = Stroke(3 * unit))
    }
}
