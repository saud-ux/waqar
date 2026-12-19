package com.saudux.waqar.ui.adhkar

import kotlin.math.roundToInt

/**
 * D182: a dhikr that does not fit its page is drawn smaller, one step at a time, until all of it shows.
 * «أ+» / «أ−» choose a larger fixed size instead, kept for every dhikr; a long one then scrolls.
 */
object DhikrTextSize {
    /** Level 0 is no enlargement. */
    val levels = listOf(1f, 1.12f, 1.25f, 1.45f)
    /** Largest first. A dhikr that does not fit even at the last one scrolls at that size. */
    val fitScales = listOf(1f, 0.94f, 0.88f, 0.82f, 0.76f, 0.7f, 0.65f, 0.6f)

    fun level(saved: String): Int = (saved.toIntOrNull() ?: 0).coerceIn(levels.indices)
    /** 112 for «١١٢٪»; null for level 0, which reads «تكبير». */
    fun percent(level: Int): Int? = if (level == 0) null else (levels[level] * 100).roundToInt()
}

/**
 * D180, in dp: a dhikr that fits above the full counter keeps it (the large circle, with «السابق» and
 * «التالي» under it); a longer one gets the counter as one bar.
 */
object CounterLayout {
    const val FULL_RING = 140f
    const val FULL_HEIGHT = FULL_RING + 6 + 44
    const val BAR_RING = 68f
    /** Height each page keeps clear at the bottom: the dock with its padding, and a little air. */
    const val FULL_CLEARANCE = FULL_HEIGHT + 12 + 4
    const val BAR_CLEARANCE = BAR_RING + 12 + 4

    fun usesBar(contentHeight: Float, pageHeight: Float): Boolean = contentHeight > pageHeight - FULL_CLEARANCE + 0.5f
}
