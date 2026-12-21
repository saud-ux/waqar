package com.saudux.waqar.ui.quran

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp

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
