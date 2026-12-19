package com.saudux.waqar.core

import java.time.Instant
import java.time.ZoneId
import kotlin.math.abs
import kotlin.math.floor
import kotlin.math.roundToInt

/**
 * Visible numbers use Western digits everywhere (D46). The mushaf text and its ayah marks are never
 * touched. For text shown to people only: never for identifiers, storage keys or URLs.
 */
object Arabic {
    private const val ARABIC_INDIC = "٠١٢٣٤٥٦٧٨٩"

    /** [text] with Arabic-Indic digits and percent sign written the Western way; the rest is unchanged. */
    fun westernDigits(text: String): String = buildString(text.length) {
        for (c in text) {
            val index = ARABIC_INDIC.indexOf(c)
            append(if (index >= 0) '0' + index else if (c == '٪') '%' else c)
        }
    }

    /** Whole-number percentage, clamped to 0…100: 0.28 → "28%". */
    fun percent(fraction: Double): String =
        "${if (fraction.isFinite()) (fraction.coerceIn(0.0, 1.0) * 100).roundToInt() else 0}%"

    /**
     * Truthful progress that never exaggerates: "0%" only for no progress, "أقل من 1%" below one
     * percent, otherwise rounded down, and "100%" only when complete.
     */
    fun progressPercent(fraction: Double): String = when {
        !fraction.isFinite() || fraction <= 0 -> "0%"
        fraction >= 1 -> "100%"
        fraction < 0.01 -> "أقل من 1%"
        else -> "${floor(fraction * 100).toInt().coerceAtMost(99)}%"
    }

    /** 1514 → "25:14", 5114 → "1:25:14", 5 → "0:05". Negative values count as zero. */
    fun countdownClock(seconds: Long): String {
        val total = seconds.coerceAtLeast(0)
        val (h, m, s) = Triple(total / 3600, total / 60 % 60, total % 60)
        return if (h > 0) "$h:${two(m)}:${two(s)}" else "$m:${two(s)}"
    }

    /**
     * Counted noun in Arabic agreement: 1 singular, 2 dual, 3–10 plural, 11–99 singular; above 100
     * the last two digits decide (604 → plural, 611 → singular).
     */
    fun count(value: Int, singular: String, dual: String, plural: String, one: String? = null): String = when (value) {
        1 -> one ?: "$singular واحدة"
        2 -> dual
        else -> "$value ${if (abs(value) % 100 in 3..10) plural else singular}"
    }

    /** Whole minutes, seconds dropped: 8100 → "بعد ساعتين و15 دقيقة", -30 → "منذ أقل من دقيقة". */
    fun relativeTime(seconds: Long): String {
        val prefix = if (seconds >= 0) "بعد" else "منذ"
        val minutes = (abs(seconds) / 60).toInt()
        if (minutes == 0) return "$prefix أقل من دقيقة"
        val parts = buildList {
            if (minutes / 60 > 0) add(count(minutes / 60, "ساعة", "ساعتين", "ساعات", one = "ساعة"))
            if (minutes % 60 > 0) add(count(minutes % 60, "دقيقة", "دقيقتين", "دقائق", one = "دقيقة"))
        }
        return "$prefix ${parts.joinToString(" و")}"
    }

    fun pages(value: Int): String = count(value, "صفحة", "صفحتان", "صفحات")

    fun ayahs(value: Int): String = count(value, "آية", "آيتان", "آيات")

    /** Clock time in the prayer location's zone: "3:25 م". */
    fun time(at: Instant, zone: ZoneId): String = "${clock(at, zone)} ${if (at.atZone(zone).hour < 12) "ص" else "م"}"

    /** The same time without ص/م, for the Home strip: "3:25". */
    fun clock(at: Instant, zone: ZoneId): String {
        val local = at.atZone(zone)
        return "${(local.hour + 11) % 12 + 1}:${two(local.minute.toLong())}"
    }

    private fun two(value: Long): String = value.toString().padStart(2, '0')
}
