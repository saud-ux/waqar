package com.saudux.waqar.ui.more

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.vector.PathParser
import kotlin.math.pow

/**
 * The app's logo for the sent note (D227): two arches over a sand ground line, exactly as in
 * «48-send-all» number 7 «الشعار ينرسم». Its units are those of the 1024 icon, centred on 0.
 */
internal object SendMark {
    val outer = path("M-294 312V20Q-294 -164 0 -335Q294 -164 294 20V312")
    val inner = path("M-185 313V58Q-185 -67 0 -172Q185 -67 185 58V313")
    val ground = path("M-212 340Q0 310 211 340")
    val tick = path("M-84 118l58 58L88 46")

    /** How far below the centre the ground line stands. */
    const val GROUND = 332f
    val sand = Color(0xFFD7C49E)

    private fun path(d: String) = PathParser().parsePathString(d).toPath()
}

/** The logo's two greens; the check is drawn in the outer one, never gold (owner, D227). */
internal class MarkColors(val outer: Color, val inner: Color) {
    companion object {
        val light = MarkColors(Color(0xFF234F40), Color(0xFF748D7B))
        val dark = MarkColors(Color(0xFFB9D3C2), Color(0xFF7FA68E))
    }
}

/**
 * The logo at [center], [scale] pixels to a unit. [outer] and [inner] say how far each arch has grown
 * from its two feet (1 = they met at the top); [check] how much of the check is drawn inside it.
 */
internal fun DrawScope.drawSendMark(center: Offset, scale: Float, outer: Float, inner: Float, check: Float, colors: MarkColors) =
    withTransform({ translate(center.x, center.y); scale(scale, scale, Offset.Zero) }) {
        grow(SendMark.ground, 1f, SendMark.sand, 17f, 0.86f)
        grow(SendMark.outer, outer, colors.outer, 40f)
        grow(SendMark.inner, inner, colors.inner, 31f)
        if (check > 0f) {
            val measure = PathMeasure().apply { setPath(SendMark.tick, false) }
            val piece = Path().also { measure.getSegment(0f, measure.length * check.coerceAtMost(1f), it, true) }
            drawPath(piece, colors.outer, style = Stroke(40f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        }
    }

/** An arch grows from both its feet at once and meets itself at the top. */
private fun DrawScope.grow(path: Path, t: Float, color: Color, width: Float, alpha: Float = 1f) {
    if (t <= 0f) return
    val style = Stroke(width, cap = StrokeCap.Round, join = StrokeJoin.Round)
    if (t >= 1f) return drawPath(path, color, alpha, style)
    val measure = PathMeasure().apply { setPath(path, false) }
    val length = measure.length
    val piece = Path()
    measure.getSegment(0f, length * t / 2, piece, true)
    measure.getSegment(length * (1 - t / 2), length, piece, true)
    drawPath(piece, color, alpha, style)
}

/** The design's easings, both cubic. */
internal fun inOut(t: Float) = if (t < 0.5f) 4 * t * t * t else 1 - (-2 * t + 2).pow(3) / 2
internal fun easeOut(t: Float) = 1 - (1 - t).pow(3)
