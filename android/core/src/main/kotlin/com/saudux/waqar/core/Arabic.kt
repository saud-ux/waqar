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

    /**
     * D260: [text] with Western digits as Arabic-Indic, the rest unchanged. Only for a styled widget whose owner chose
     * «١٢٣» for its own times; the app everywhere else keeps Western digits.
     */
    fun indicDigits(text: String): String = buildString(text.length) {
        for (c in text) append(if (c in '0'..'9') ARABIC_INDIC[c - '0'] else c)
    }

    /** D260: a 24-hour clock in the prayer location's zone: "15:27", "4:43". */
    fun clock24(at: Instant, zone: ZoneId): String {
        val local = at.atZone(zone)
        return "${local.hour}:${two(local.minute.toLong())}"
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
        fraction < 0.01 -> tr("أقل من 1%")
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
     * the last two digits decide (604 → plural, 611 → singular). Another language has the number and its
     * own singular or plural.
     */
    fun count(value: Int, singular: String, dual: String, plural: String, one: String? = null): String = when {
        !Words.isArabic -> "$value ${unit(value, singular, plural)}"
        value == 1 -> one ?: "$singular واحدة"
        value == 2 -> dual
        else -> "$value ${unit(value, singular, plural)}"
    }

    /** The word beside a number that is written apart. */
    fun unit(value: Int, singular: String, plural: String): String =
        if (Words.isArabic) (if (abs(value) % 100 in 3..10) plural else singular) else tr(if (value == 1) singular else plural)

    /** «يوم»، «يومين»، «5 أيام»، «97 يومًا»: the span after «بعد» or «قبل». */
    fun days(value: Int): String = when {
        !Words.isArabic || value <= 10 -> count(value, "يوم", "يومين", "أيام", one = "يوم")
        else -> "$value يومًا"
    }

    /** Whole minutes, seconds dropped: 8100 → "بعد ساعتين و15 دقيقة", -30 → "منذ أقل من دقيقة". */
    fun relativeTime(seconds: Long): String {
        val minutes = (abs(seconds) / 60).toInt()
        if (minutes == 0) return if (seconds >= 0) tr("بعد أقل من دقيقة") else tr("منذ أقل من دقيقة")
        val parts = buildList {
            if (minutes / 60 > 0) add(count(minutes / 60, "ساعة", "ساعتين", "ساعات", one = "ساعة"))
            if (minutes % 60 > 0) add(count(minutes % 60, "دقيقة", "دقيقتين", "دقائق", one = "دقيقة"))
        }
        val span = parts.joinToString(tr(" و"))
        return if (seconds >= 0) tr("بعد {}", span) else tr("منذ {}", span)
    }

    fun pages(value: Int): String = count(value, "صفحة", "صفحتان", "صفحات")

    fun ayahs(value: Int): String = count(value, "آية", "آيتان", "آيات")

    /** Clock time in the prayer location's zone: "3:25 م". */
    fun time(at: Instant, zone: ZoneId): String = "${clock(at, zone)} ${half(at.atZone(zone).hour)}"

    /** «ص» or «م», the 24-hour [hour]'s half of the day. */
    fun half(hour: Int): String = if (hour < 12) tr("ص") else tr("م")

    /** The same time without ص/م, for the Home strip: "3:25". */
    fun clock(at: Instant, zone: ZoneId): String {
        val local = at.atZone(zone)
        return "${(local.hour + 11) % 12 + 1}:${two(local.minute.toLong())}"
    }

    private fun two(value: Long): String = value.toString().padStart(2, '0')
}
