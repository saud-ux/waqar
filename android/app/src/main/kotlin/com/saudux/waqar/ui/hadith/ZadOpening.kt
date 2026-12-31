package com.saudux.waqar.ui.hadith

import androidx.compose.animation.AnimatedVisibilityScope
import androidx.compose.animation.EnterExitState
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.State
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.util.lerp

/**
 * D291, the owner's «الصورة تبقى»: a card of «زاد اليوم» opens where it stands. Its frame grows to the whole screen over Home,
 * its photo becomes the page's, its words stay, and what is around them comes last. Going back is the same, the other way.
 */
internal class ZadOpening(val card: Rect?, private val progress: State<Float>) {
    /** 0 as the card, 1 as the page. Read it while drawing only. */
    val at: Float get() = progress.value
    /** What comes after the words. */
    val rest: Float get() = ((at - 0.6f) / 0.4f).coerceIn(0f, 1f)
}

internal val LocalZadOpening = compositionLocalOf { ZadOpening(null, mutableFloatStateOf(1f)) }
internal const val ZAD_OPENING = 620

@Composable
internal fun AnimatedVisibilityScope.ZadOpened(card: Rect, content: @Composable () -> Unit) {
    val progress = transition.animateFloat({ tween(ZAD_OPENING, easing = CubicBezierEasing(0.2f, 0.8f, 0.2f, 1f)) }, label = "zad opening") { if (it == EnterExitState.Visible) 1f else 0f }
    val opening = remember(card, progress) { ZadOpening(card, progress) }
    CompositionLocalProvider(LocalZadOpening provides opening) {
        Box(Modifier.fillMaxSize().graphicsLayer {
            val at = progress.value
            if (at < 1f) {
                clip = true
                shape = Frame(card, at)
                // The card's own words give way to the page's in the first moments.
                alpha = (at * 5).coerceAtMost(1f)
            }
        }) { content() }
    }
}

private class Frame(private val card: Rect, private val at: Float) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density) = Outline.Rounded(RoundRect(
        lerp(card.left, 0f, at), lerp(card.top, 0f, at), lerp(card.right, size.width, at), lerp(card.bottom, size.height, at),
        CornerRadius(with(density) { 22.dp.toPx() } * (1 - at)),
    ))
}
