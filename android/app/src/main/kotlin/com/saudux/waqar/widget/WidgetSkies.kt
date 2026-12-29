package com.saudux.waqar.widget

import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material.icons.rounded.WbSunny
import androidx.compose.material.icons.rounded.WbTwilight
import androidx.compose.ui.graphics.vector.ImageVector
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.SkyClock
import com.saudux.waqar.core.tr
import java.time.Instant
import java.time.ZoneId

// The drawn scenes behind the widgets. Sizes are the iPhone's points; x = 0 is the left edge of the screen.

internal object Ink {
    val forest = rgb(0x294936)
    val sage = rgb(0x799481)
    val sageSoft = rgb(0xE4EDE5)
    val ivory = rgb(0xF8F6EF)
    val sand = rgb(0xD9C9AA)
    val ink = rgb(0x243F31)
    val muted = rgb(0x718573)
    /** Text and gold on a sky. */
    const val CREAM = 0xFBF3E4
    val cream = rgb(CREAM)
    val skyGold = rgb(0xF3D29A)
    /** The reading ribbon and ayah mark. */
    val ribbon = rgb(0xC9A25A)
    val onGold = rgb(0x1A1407)
    // `WidgetHero`
    val heroTop = rgb(0x2C6A5B)
    val heroBottom = rgb(0x173B32)
    val heroCream = rgb(0xFFF9EC)
    val gold = rgb(0xB5873F)
    val lightGold = rgb(0xD9B56E)
    val paper = rgb(0xFBF6EA)
    val arch = rgb(0xFFFDF7)
    const val GOLD_SOFT = 0xF3EAD6
    val goldSoft = rgb(GOLD_SOFT)
    val goldInk = rgb(0x6E5530)
    /** Gold words on ivory or white (D275): the gold of the icons and bars is too pale to read there. */
    val goldText = rgb(0x7E5A1E)
}

private fun colors(vararg values: Int) = IntArray(values.size) { rgb(values[it]) }

/** The sky of each coming prayer (D158); Isha's is also the sky without data. */
internal class PrayerSky(val colors: IntArray, val stars: Float, val icon: ImageVector)

internal fun skyOf(prayer: Prayer?) = when (prayer) {
    Prayer.FAJR -> PrayerSky(colors(0x0F1A38, 0x36396A, 0x9A7896, 0xE6B097), 1f, Icons.Rounded.NightsStay)
    Prayer.DHUHR -> PrayerSky(colors(0x225E8C, 0x3F80B0, 0x6FA7CF), 0f, Icons.Rounded.WbSunny)
    Prayer.ASR -> PrayerSky(colors(0x2A6A99, 0x5E97BE, 0xC9A469), 0f, Icons.Rounded.LightMode)
    Prayer.MAGHRIB -> PrayerSky(colors(0x2A2A4E, 0x7A4A64, 0xD7775A, 0xF2B36E), 0f, Icons.Rounded.WbTwilight)
    Prayer.ISHA, null -> PrayerSky(colors(0x1B2B4A, 0x3B3F6E, 0x8E6A86), 0.6f, Icons.Rounded.Bedtime)
}

/** A tile's sky in «مواقيت الصلاة» (D161); null is sunrise. */
internal fun tileSky(prayer: Prayer?) = when (prayer) {
    Prayer.FAJR -> colors(0x0F1A38, 0x36396A, 0x9A7896)
    null -> colors(0x24305E, 0xC98C8C, 0xF2C29A)
    Prayer.MAGHRIB -> colors(0x2A2A4E, 0xD7775A, 0xF2B36E)
    else -> skyOf(prayer).colors
}

/** Dark mode behind the tiles and the wird cards: the coming prayer's sky, deeper (D168, D169). */
private fun nightSky(prayer: Prayer?) = when (prayer) {
    Prayer.FAJR -> colors(0x0B1228, 0x1F2245, 0x3A2E48)
    Prayer.DHUHR -> colors(0x0F2A42, 0x183B57, 0x23496A)
    Prayer.ASR -> colors(0x12304A, 0x1F4560, 0x4A402E)
    Prayer.MAGHRIB -> colors(0x1A1A33, 0x45283A, 0x5E3A26)
    Prayer.ISHA, null -> colors(0x121B33, 0x232849, 0x3A2F4C)
}

internal val WidgetPainter.all get() = RectF(0f, 0f, w, h)

internal fun WidgetPainter.stars(opacity: Float, box: RectF = all) {
    for ((x, y, r) in listOf(Triple(0.13f, 0.19f, 1.1f), Triple(0.88f, 0.14f, 1.3f), Triple(0.81f, 0.38f, 0.9f),
        Triple(0.19f, 0.5f, 0.9f), Triple(0.55f, 0.08f, 0.8f), Triple(0.95f, 0.55f, 0.7f))) {
        canvas.drawCircle(box.left + x * box.width(), box.top + y * box.height(), r, fill(rgb(0xFFFFFF, 0.85f * opacity)))
    }
}

internal fun WidgetPainter.prayerSky(prayer: Prayer?, dark: Boolean) {
    val sky = skyOf(prayer)
    canvas.drawRect(all, vertical(all, sky.colors))
    if (sky.stars > 0) stars(sky.stars)
    canvas.drawRect(all, vertical(all, intArrayOf(rgb(0, 0f), rgb(0, 0.22f)), floatArrayOf(0.45f, 1f)))
    if (dark) canvas.drawRect(all, fill(rgb(0, 0.32f)))
}

internal fun WidgetPainter.paperOrNight(prayer: Prayer?, dark: Boolean) =
    canvas.drawRect(all, if (dark) vertical(all, nightSky(prayer)) else fill(Ink.ivory))

/** «أذكار اليوم» by the clock of the prayer location (D80): morning to noon, evening from 3 pm, both in between. */
internal enum class AdhkarMoment(private val arabic: String, private val about: String, val text: Int, val button: Int, val buttonText: Int) {
    MORNING("أذكار الصباح", "اضغط لتبدأها في وقار", rgb(0x2B3A2E), rgb(0x294936), rgb(0xF8F6EF)),
    MIDDAY("أذكارك", "الصباح والمساء وبعد الصلاة", Ink.cream, Ink.cream, rgb(0x1F4E7A)),
    EVENING("أذكار المساء", "اضغط لتبدأها في وقار", Ink.cream, Ink.skyGold, Ink.onGold);

    val title get() = tr(arabic)
    val hint get() = tr(about)

    companion object {
        fun at(now: Instant, zone: ZoneId): AdhkarMoment = now.atZone(zone).hour.let { if (it < 12) MORNING else if (it >= 15) EVENING else MIDDAY }
    }
}

/** The sky of the moment over a green horizon (D160), or the smaller one inside a card (D162). */
internal fun WidgetPainter.adhkarSky(moment: AdhkarMoment, box: RectF, compact: Boolean) {
    val k = if (compact) 0.68f else 1f
    val sky = when (moment) {
        AdhkarMoment.MORNING -> colors(0x7FA7CF, 0xE9C7A4, 0xF4D9A8) to 0.62f
        AdhkarMoment.MIDDAY -> colors(0x2F78B8, 0x5C9CCF, 0xA9CDE6) to 0.58f
        AdhkarMoment.EVENING -> colors(0x1B2348, 0x3B3A6E, 0x8E6A86) to 0.55f
    }
    canvas.drawRect(box, vertical(box, sky.first, floatArrayOf(0f, sky.second, 1f)))
    when (moment) {
        AdhkarMoment.MORNING -> disc(box.left + (if (compact) 14 else 28) + 23 * k, box.bottom - (if (compact) 24 else 38) - 23 * k, 23 * k, rgb(0xFFD69A), 22 * k)
        AdhkarMoment.MIDDAY -> disc(box.left + (if (compact) 12 else 22) + 16 * k, box.top + (if (compact) 16 else 26) + 16 * k, 16 * k, rgb(0xFFF2C9), 20 * k)
        AdhkarMoment.EVENING -> {
            stars(1f, box)
            val (x, y) = box.left + (if (compact) 12 else 22) + 19 * k to box.top + (if (compact) 16 else 30) + 19 * k
            val crescent = Path().apply { addCircle(x, y, 19 * k, Path.Direction.CW) }
            crescent.op(Path().apply { addCircle(x - 9 * k, y - 6 * k, 19 * k, Path.Direction.CW) }, Path.Op.DIFFERENCE)
            canvas.drawPath(crescent, fill(Ink.skyGold))
        }
    }
    val hill = when (moment) {
        AdhkarMoment.MORNING -> rgb(0x294936, 0.55f)
        AdhkarMoment.MIDDAY -> rgb(0x1F4E3A, 0.45f)
        AdhkarMoment.EVENING -> rgb(0x0A0E1E, 0.55f)
    }
    canvas.drawOval(RectF(box.left - 20, box.bottom - 50 * k, box.right + 20, box.bottom + 60 * k), fill(hill))
}

/** The bookmark ribbon with its notched end. */
internal fun WidgetPainter.ribbon(left: Float, top: Float, width: Float, height: Float) = canvas.drawPath(Path().apply {
    moveTo(left, top); lineTo(left + width, top); lineTo(left + width, top + height)
    lineTo(left + width / 2, top + height * 0.78f); lineTo(left, top + height); close()
}, fill(Ink.ribbon))

/** The Waqar arch as a mihrab with the Kaaba inside (D88), on a 170-point grid. */
internal fun WidgetPainter.mihrab() {
    val (sx, sy) = w / 170 to h / 170
    fun arch(left: Float, right: Float, top: Float, shoulder: Float) = Path().apply {
        val mid = 85f
        val rise = shoulder - top
        moveTo(left * sx, 172 * sy); lineTo(left * sx, shoulder * sy)
        cubicTo(left * sx, (shoulder - rise * 0.43f) * sy, (left + (mid - left) * 0.42f) * sx, (top + rise * 0.24f) * sy, mid * sx, top * sy)
        cubicTo((right - (right - mid) * 0.42f) * sx, (top + rise * 0.24f) * sy, right * sx, (shoulder - rise * 0.43f) * sy, right * sx, shoulder * sy)
        lineTo(right * sx, 172 * sy)
    }
    val unit = minOf(sx, sy)
    canvas.drawRect(all, fill(Ink.ivory))
    val outer = arch(18f, 152f, 8f, 82f)
    val inner = arch(34f, 136f, 28f, 88f)
    canvas.drawPath(outer, fill(rgb(0xEFE8D8))); canvas.drawPath(outer, line(Ink.forest, 5 * unit))
    canvas.drawPath(inner, fill(Ink.ivory)); canvas.drawPath(inner, line(Ink.sage, 3 * unit))
    val (kw, kh) = 30 * unit to 28 * unit
    val (x, y) = w / 2 - kw / 2 to 74 * sy - kh / 2
    canvas.drawRoundRect(x, y, x + kw, y + kh, kw * 0.09f, kw * 0.09f, fill(rgb(0x1B1A18)))
    canvas.drawRect(x, y + kh * 0.24f, x + kw, y + kh * 0.41f, fill(rgb(0xD6AE5E)))
    canvas.drawRoundRect(x + kw * 0.64f, y + kh * 0.56f, x + kw * 0.83f, y + kh, kw * 0.04f, kw * 0.04f, fill(rgb(0x3A3832)))
    canvas.drawPath(Path().apply { moveTo(50 * sx, 100 * sy); quadTo(85 * sx, 94 * sy, 120 * sx, 100 * sy) }, line(Ink.sand, 2.4f * unit, round = true))
}

/** `ArchShape`: straight sides and a pointed top, open at the bottom. */
internal fun archPath(box: RectF, top: Float, side: Float) = Path().apply {
    val shoulder = box.top + top + box.height() * 0.28f
    moveTo(box.left + side, box.bottom + 2); lineTo(box.left + side, shoulder)
    quadTo(box.left + side, box.top + top + 6, box.centerX(), box.top + top)
    quadTo(box.right - side, box.top + top + 6, box.right - side, shoulder)
    lineTo(box.right - side, box.bottom + 2)
}

internal fun WidgetPainter.lantern(x: Float, y: Float, width: Float, height: Float) {
    fun shape(vararg points: Pair<Float, Float>) = Path().apply {
        points.forEachIndexed { i, (px, py) -> if (i == 0) moveTo(x + width * px, y + height * py) else lineTo(x + width * px, y + height * py) }
        close()
    }
    canvas.drawLine(x + width / 2, y, x + width / 2, y + height * 0.15f, line(Ink.lightGold, 1f))
    canvas.drawPath(shape(0.2f to 0.25f, 0.8f to 0.25f, 0.68f to 0.35f, 0.32f to 0.35f), fill(Ink.lightGold))
    canvas.drawPath(shape(0.25f to 0.35f, 0.75f to 0.35f, 0.85f to 0.6f, 0.5f to 0.78f, 0.15f to 0.6f), fill(rgb(0xD9B56E, 0.9f)))
    canvas.drawPath(shape(0.4f to 0.42f, 0.6f to 0.42f, 0.65f to 0.58f, 0.5f to 0.68f, 0.35f to 0.58f), fill(rgb(0xFFE7A8)))
    canvas.drawCircle(x + width / 2, y + height * 0.84f + 1.5f, 1.5f, fill(Ink.lightGold))
}

internal fun WidgetPainter.diamond(x: Float, y: Float) {
    canvas.save(); canvas.rotate(45f, x, y)
    canvas.drawRect(x - 2.5f, y - 2.5f, x + 2.5f, y + 2.5f, fill(Ink.gold))
    canvas.restore()
}

private fun WidgetPainter.rosette(x: Float, y: Float) {
    val pen = line(Ink.gold, 1.1f)
    for (turn in listOf(0f, 45f)) {
        canvas.save(); canvas.rotate(turn, x, y); canvas.drawRect(x - 4.5f, y - 4.5f, x + 4.5f, y + 4.5f, pen); canvas.restore()
    }
    canvas.drawCircle(x, y, 2f, pen)
}

internal fun WidgetPainter.verseFrame() {
    canvas.drawRect(all, fill(Ink.paper))
    canvas.drawRoundRect(7f, 7f, w - 7, h - 7, 21f, 21f, line(Ink.sand, 1.5f))
    canvas.drawRoundRect(11f, 11f, w - 11, h - 11, 17f, 17f, line(rgb(0xD9C9AA, 0.55f), 1f))
    for (x in listOf(14f, w - 14)) for (y in listOf(14f, h - 14)) rosette(x, y)
}

/** Thin crescent at the start of the month, full in the middle, waning after. From the date only. */
internal fun WidgetPainter.moon(day: Int, x: Float, y: Float, r: Float) {
    val waxing = day <= 15
    val lit = (if (waxing) day else 30 - day) / 15f
    val disc = Path().apply { addCircle(x, y, r, Path.Direction.CW) }
    canvas.drawPath(disc, fill(rgb(0xFFF9EC, 0.18f)))
    val shadow = Path().apply { addCircle(x + lit * r * 2 * (if (waxing) -1 else 1), y, r, Path.Direction.CW) }
    disc.op(shadow, Path.Op.DIFFERENCE)
    canvas.drawPath(disc, fill(Ink.heroCream))
}

/** Thirty segments, filled by the confirmed khatma pages; the one in progress is gold. */
internal fun WidgetPainter.khatmaRing(x: Float, y: Float, size: Float, fraction: Float) {
    val r = size / 2 - 4
    val done = fraction * 30
    for (i in 0 until 30) {
        val color = if (i + 1 <= done) Ink.forest else if (i < done) Ink.gold else Ink.sageSoft
        canvas.drawArc(x - r, y - r, x + r, y + r, -90 + i * 12 + 2.5f, 7f, false, line(color, 8f))
    }
}

/** How much of the time between the two prayers has passed, clockwise from the top. */
internal fun WidgetPainter.timeRing(x: Float, y: Float, size: Float, width: Float, fraction: Float?, color: Int, track: Int) {
    val r = (size - width) / 2
    canvas.drawCircle(x, y, r, line(track, width))
    if (fraction != null) canvas.drawArc(x - r, y - r, x + r, y + r, -90f, 360 * fraction, false, line(color, width, round = true))
}

/** The ring's sky: by the clock and the day's own times (D121), or by the next prayer's name without them. Returns the ring's colour. */
internal fun WidgetPainter.ringSky(clock: SkyClock?, prayer: Prayer?): Int {
    val city: Int
    val ring: Int
    if (clock != null) {
        canvas.drawRect(all, vertical(all, clock.stops.map { it.argb }.toIntArray()))
        if (clock.stars > 0.02) stars(clock.stars.toFloat())
        clock.sun?.let { sun ->
            val unit = w / 158
            val (x, y) = sun.x.toFloat() * w to sun.y.toFloat() * h
            val glow = (28 + 20 * sun.height.toFloat()) * unit
            canvas.drawCircle(x, y, glow, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = RadialGradient(x, y, glow, sun.color.copy(a = 0.55).argb, sun.color.copy(a = 0.0).argb, Shader.TileMode.CLAMP)
            })
            canvas.drawCircle(x, y, (12 + 5 * (1 - sun.height.toFloat())) * unit, fill(sun.color.argb))
        }
        city = clock.city.argb
        ring = if (clock.creamRing) Ink.heroCream else Ink.lightGold
    } else {
        val day = prayer == Prayer.DHUHR || prayer == Prayer.ASR
        canvas.drawRect(all, vertical(all, if (day) colors(0x2A6896, 0x5B9AC3, 0xCFE3EA) else skyOf(prayer).colors))
        if (!day && prayer != Prayer.MAGHRIB) stars(1f)
        city = when (prayer) {
            Prayer.FAJR -> rgb(0x1E2440, 0.85f)
            Prayer.DHUHR, Prayer.ASR -> rgb(0x3A5A4A, 0.75f)
            Prayer.MAGHRIB -> rgb(0x3A2A3A, 0.85f)
            Prayer.ISHA, null -> rgb(0x0F1A2E, 0.85f)
        }
        ring = if (prayer == Prayer.MAGHRIB) Ink.heroCream else Ink.lightGold
    }
    skyline(city)
    return ring
}

/**
 * Dunes and palms (D249, owner 2026-12-25, in place of the city blocks): a far dune with a small domed mosque,
 * then a near dune with three palms. The two palms stand at the left and the mosque at the right, where the sun
 * sets, as on iOS. Units are the 158-dp small widget, measured up from the bottom edge.
 */
private fun WidgetPainter.skyline(color: Int) {
    val solid = color or (0xFF shl 24)
    val u = w / 158
    val v = minOf(u, h / 158)
    fun dune(vararg crests: Pair<Float, Float>) = Path().apply {
        moveTo(0f, h)
        lineTo(crests[0].first * u, h - crests[0].second * v)
        for (i in 1 until crests.size) {
            val (x0, y0) = crests[i - 1]
            val (x1, y1) = crests[i]
            val mid = (x0 + x1) / 2 * u
            cubicTo(mid, h - y0 * v, mid, h - y1 * v, x1 * u, h - y1 * v)
        }
        lineTo(w, h)
        close()
    }
    fun palm(x: Float, base: Float, height: Float, lean: Float) {
        val topX = x * u + lean * v
        val topY = h - (base + height) * v
        val trunk = Path().apply {
            moveTo(x * u, h - (base - 2) * v)
            quadTo(x * u + lean * 0.2f * v, h - (base + height * 0.5f) * v, topX, topY)
        }
        canvas.drawPath(trunk, line(solid, 1.5f * v, round = true))
        val leaves = Path()
        for ((dx, dy, lift) in listOf(Triple(-9f, 4f, -5f), Triple(9f, 4f, -5f), Triple(-8.5f, -1f, -6f), Triple(8.5f, -1f, -6f),
            Triple(-5f, -6f, -7f), Triple(5f, -6f, -7f), Triple(0.5f, -8f, -8f))) {
            leaves.moveTo(topX, topY)
            leaves.quadTo(topX + dx * 0.45f * v, topY + lift * v, topX + dx * v, topY + dy * v)
        }
        canvas.drawPath(leaves, line(solid, 1.25f * v, round = true))
    }
    // Each depth is drawn opaque into its own layer, so overlapping strokes do not darken each other.
    canvas.saveLayerAlpha(null, 77)
    canvas.drawPath(dune(0f to 30f, 44f to 22f, 96f to 34f, 158f to 24f), fill(solid))
    val centre = 109 * u
    canvas.drawRect(centre - 8 * v, h - 37 * v, centre + 8 * v, h - 29 * v, fill(solid))
    canvas.drawArc(centre - 5 * v, h - 42 * v, centre + 5 * v, h - 32 * v, 180f, 180f, true, fill(solid))
    canvas.restore()
    canvas.saveLayerAlpha(null, 235)
    palm(22f, 18f, 34f, 4f)
    palm(34f, 20f, 25f, -4f)
    palm(140f, 14f, 28f, -3f)
    canvas.drawPath(dune(0f to 14f, 38f to 22f, 84f to 12f, 126f to 19f, 158f to 13f), fill(solid))
    canvas.restore()
}
