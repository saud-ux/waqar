package com.saudux.waqar.ui.quran

import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.ui.Horizon

/** The surah-name plaque: a rectangle with its four corners scooped inward, as on mushaf headings. */
object SurahPlaque : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline {
        val scoop = minOf(size.height * 0.3f, with(density) { 14.dp.toPx() })
        fun corner(x: Float, y: Float) = Rect(Offset(x, y), scoop)
        return Outline.Generic(Path().apply {
            moveTo(scoop, 0f)
            lineTo(size.width - scoop, 0f)
            arcTo(corner(size.width, 0f), 180f, -90f, false)
            lineTo(size.width, size.height - scoop)
            arcTo(corner(size.width, size.height), 270f, -90f, false)
            lineTo(scoop, size.height)
            arcTo(corner(0f, size.height), 0f, -90f, false)
            lineTo(0f, scoop)
            arcTo(corner(0f, 0f), 90f, -90f, false)
            close()
        })
    }
}

/** The Quran tab's header art: an arch with two minarets, a dome and a palm, fading into the page. Geometry, so never mirrored. */
@Composable
fun QuranHeroArt(modifier: Modifier = Modifier) {
    val ink = Horizon.gold
    Canvas(modifier.graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }) {
        val (w, h) = size
        fun path(build: Path.() -> Unit) = Path().apply(build)
        fun minaret(x: Float, top: Float, width: Float) {
            // One path, so the overlapping balcony is not darker.
            drawPath(path {
                addRect(Rect(x, top, x + width, h))
                moveTo(x, top); lineTo(x + width / 2, top - width * 2); lineTo(x + width, top); close()
                val balcony = top + (h - top) * 0.25f
                addRect(Rect(x - width * 0.3f, balcony, x + width * 1.3f, balcony + 3.dp.toPx()))
            }, ink.copy(alpha = 0.28f))
        }
        minaret(w * 0.5f, h * 0.28f, w * 0.045f)
        minaret(w * 0.64f, h * 0.38f, w * 0.04f)
        drawPath(path {
            moveTo(w * 0.3f, h); lineTo(w * 0.3f, h * 0.7f)
            quadraticTo(w * 0.43f, h * 0.42f, w * 0.56f, h * 0.7f)
            lineTo(w * 0.56f, h); close()
        }, ink.copy(alpha = 0.22f))
        val line = ink.copy(alpha = 0.3f)
        val crown = Offset(w * 0.22f, h * 0.52f)
        drawPath(path { moveTo(w * 0.17f, h); quadraticTo(w * 0.17f, h * 0.75f, crown.x, crown.y) }, line, style = Stroke(2.5f.dp.toPx()))
        for ((dx, dy) in listOf(-0.16f to 0.08f, -0.12f to -0.08f, 0.02f to -0.12f, 0.14f to -0.06f, 0.17f to 0.07f)) {
            drawPath(path {
                moveTo(crown.x, crown.y)
                quadraticTo(crown.x + w * dx * 0.5f, crown.y + h * dy - h * 0.04f, crown.x + w * dx, crown.y + h * dy + h * 0.06f)
            }, line, style = Stroke(2.dp.toPx()))
        }
        drawPath(path {
            moveTo(w * 0.08f, h); lineTo(w * 0.08f, h * 0.42f)
            quadraticTo(w * 0.5f, -h * 0.25f, w * 0.92f, h * 0.42f)
            lineTo(w * 0.92f, h)
        }, line, style = Stroke(5.dp.toPx()))
        drawRect(Brush.horizontalGradient(listOf(Color.Black, Color.Black.copy(alpha = 0.6f), Color.Transparent)), blendMode = BlendMode.DstIn)
        drawRect(Brush.verticalGradient(listOf(Color.Black, Color.Black, Color.Transparent)), blendMode = BlendMode.DstIn)
    }
}
