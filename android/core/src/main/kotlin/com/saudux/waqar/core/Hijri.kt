package com.saudux.waqar.core

import java.time.DayOfWeek
import java.time.chrono.IsoChronology
import java.time.format.DateTimeFormatter
import java.time.format.DateTimeFormatterBuilder
import java.time.format.FormatStyle
import java.time.format.TextStyle
import java.util.Locale
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.chrono.HijrahDate
import java.time.temporal.ChronoField
import java.time.temporal.ChronoUnit
import kotlin.math.roundToInt
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

/** A day in the Umm al-Qura calendar (D24). Every Hijri date follows it, with no correction (D72). */
data class HijriDay(val date: LocalDate) {
    private val hijri = HijrahDate.from(date)
    val day: Int = hijri.get(ChronoField.DAY_OF_MONTH)
    val month: Int = hijri.get(ChronoField.MONTH_OF_YEAR)
    val year: Int = hijri.get(ChronoField.YEAR)

    val monthName: String get() = tr(HijriCalendar.months[month - 1])
    val weekday: String get() = tr(HijriCalendar.weekdays[date.dayOfWeek.value % 7])
    /** «جمادى الأولى 1448 هـ» */
    val monthYear: String get() = tr("{} {} هـ", monthName, year)
    val isWhiteDay: Boolean get() = day in 13..15
    /** D243: the panel's occasions (key `occasions`), or the app's own six. */
    val occasion: String? get() = OccasionsPanel.now().name(month, day)
    /** «الاثنين 5 جمادى الأولى 1448 هـ» */
    val fullText: String get() = tr("{} {} {} {} هـ", weekday, day, monthName, year)
    val gregorianText: String get() = if (hasOwnPattern) gregorianDate else tr("{} {} م", date.dayOfMonth, "$gregorianMonth ${date.year}")
    /** Arabic and English keep the order they had; the languages of D281 have their locale's own: «29. Dezember», «29 de diciembre». */
    private val hasOwnPattern: Boolean get() = Words.language.code.let { it != "ar" && it != "en" && Language.OWN.any { own -> own.code == it } }
    /** «19 نوفمبر 2026» */
    val gregorianDate: String get() = if (hasOwnPattern) localDate(withYear = true) else "${date.dayOfMonth} $gregorianMonth ${date.year}"
    /** «19 نوفمبر» */
    val gregorianDayMonth: String get() = if (hasOwnPattern) localDate(withYear = false) else "${date.dayOfMonth} $gregorianMonth"
    private fun localDate(withYear: Boolean): String {
        val locale = Locale.forLanguageTag(Words.language.code)
        val long = DateTimeFormatterBuilder.getLocalizedDateTimePattern(FormatStyle.LONG, null, IsoChronology.INSTANCE, locale)
        // Without the year and what belongs to it: « 'de' y», « y 'г'.».
        return DateTimeFormatter.ofPattern(if (withYear) long else long.replace(Regex("[\\s,،]*('[^']*')?[\\s,،]*y.*$"), ""), locale).format(date)
    }
    val gregorianMonth: String get() = tr(HijriCalendar.gregorianMonths[date.monthValue - 1])
    /** The month's name by itself, for a heading: Russian says «ноябрь 2026», and «19 ноября» after a day (D281). */
    val gregorianMonthAlone: String get() = if (hasOwnPattern) localName { date.month.getDisplayName(TextStyle.FULL_STANDALONE, it) } ?: gregorianMonth else gregorianMonth
    val gregorianMonthYear: String get() = "$gregorianMonthAlone ${date.year}"
    /** D281: the weekday as each language shortens it, from the platform's own data: «Mon», «пн», «सोम». */
    val shortWeekday: String
        get() = if (Words.isArabic) weekday.removePrefix("ال") else localName { date.dayOfWeek.getDisplayName(TextStyle.SHORT_STANDALONE, it) } ?: weekday
}

/** [leadingBlanks] are the empty cells before the 1st in a week that starts on Sunday. */
data class HijriMonth(val days: List<HijriDay>) {
    val leadingBlanks: Int get() = days.first().date.dayOfWeek.value % 7
    val title: String get() = days.first().monthYear
    val gregorianTitle: String
        get() {
            val (a, b) = days.first().gregorianMonthAlone to days.last().gregorianMonthAlone
            return tr("{} {} م", if (a == b) a else "$a – $b", days.last().date.year)
        }
}

/** A name from the platform in the language on screen; null when it only has a number for it, as some do. */
private fun localName(name: (Locale) -> String): String? = name(Locale.forLanguageTag(Words.language.code)).takeIf { text -> text.isNotBlank() && text.none { it.isDigit() } }

object HijriCalendar {
    internal val months = listOf("محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة")
    internal val gregorianMonths = listOf("يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر")
    /** Sunday first. */
    internal val weekdays = listOf("الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت")
    val weekdayLetters: List<String>
        get() = if (Words.isArabic) listOf("ح", "ن", "ث", "ر", "خ", "ج", "س") else DayOfWeek.entries.let { listOf(it.last()) + it.dropLast(1) }.mapIndexed { index, day ->
            // Urdu has no letters for the days, so its short names stand there.
            val style = if (Words.language.code == "ur") TextStyle.SHORT_STANDALONE else TextStyle.NARROW_STANDALONE
            localName { day.getDisplayName(style, it) } ?: tr(weekdays[index]).take(1)
        }

    /** Fixed Hijri dates only (month × 100 + day). */
    internal val occasions = mapOf(
        101 to "رأس السنة الهجرية", 110 to "يوم عاشوراء", 901 to "بداية شهر رمضان",
        1001 to "عيد الفطر", 1209 to "يوم عرفة", 1210 to "عيد الأضحى",
    )

    fun today(now: Instant, zone: ZoneId) = HijriDay(now.atZone(zone).toLocalDate())

    fun month(containing: LocalDate, offset: Int = 0): HijriMonth {
        val first = HijrahDate.from(containing).with(ChronoField.DAY_OF_MONTH, 1).plus(offset.toLong(), ChronoUnit.MONTHS)
        val start = LocalDate.from(first)
        return HijriMonth((0L until first.lengthOfMonth()).map { HijriDay(start.plusDays(it)) })
    }

    /** The Sunday-to-Saturday week around [date]. */
    fun week(date: LocalDate): List<HijriDay> {
        val sunday = date.minusDays(date.dayOfWeek.value % 7L)
        return (0L..6L).map { HijriDay(sunday.plusDays(it)) }
    }

    private fun daysFrom(date: LocalDate) = generateSequence(date) { it.plusDays(1) }.take(400).map(::HijriDay)

    /** The next occasions from [date], today included, each with how many days away it is. */
    fun upcoming(date: LocalDate, count: Int = 5): List<Pair<HijriDay, Int>> =
        daysFrom(date).withIndex().filter { it.value.occasion != null }.take(count).map { it.value to it.index }.toList()

    fun daysToWhiteDays(date: LocalDate): Int = daysFrom(date).indexOfFirst { it.day == 13 }

    /** «اليوم»، «غدًا»، «بعد يومين»، «بعد 5 أيام»، «بعد 97 يومًا» */
    fun distance(days: Int): String = when (days) {
        0 -> tr("اليوم")
        1 -> tr("غدًا")
        else -> tr("بعد {}", Arabic.days(days))
    }
}

/** Ramadan from the app's own prayer times and Hijri calendar (D30). No «إمساك» time is made up. */
object Ramadan {
    enum class Kind(private val arabic: String, private val label: String) {
        SUHOOR("وقت السحور", "تبقى على أذان الفجر"),
        FASTING("صائم", "تبقى على الإفطار"),
        AFTER_IFTAR("بعد الإفطار", "تبقى على أذان الفجر");

        val title get() = tr(arabic)
        val countdownLabel get() = tr(label)
    }

    /** [fastFraction] is how much of today's fast has passed; null outside it. */
    data class Phase(val kind: Kind, val target: Instant, val fastFraction: Double? = null)

    fun phase(now: Instant, days: List<PrayerDay>): Phase? {
        val today = PrayerTimeline.today(days, now) ?: return null
        val (fajr, maghrib) = today.time(Prayer.FAJR) to today.time(Prayer.MAGHRIB)
        if (now < fajr) return Phase(Kind.SUHOOR, fajr)
        if (now < maghrib) {
            val done = (now.toEpochMilli() - fajr.toEpochMilli()).toDouble() / (maghrib.toEpochMilli() - fajr.toEpochMilli())
            return Phase(Kind.FASTING, maghrib, done)
        }
        val next = days.firstOrNull { it.date == today.date.plusDays(1) } ?: return null
        return Phase(Kind.AFTER_IFTAR, next.time(Prayer.FAJR))
    }

    /** Today when it is in Ramadan, else null. */
    fun day(now: Instant, zone: ZoneId): HijriDay? = HijriCalendar.today(now, zone).takeIf { it.month == 9 }

    fun untilRamadan(now: Instant, zone: ZoneId): Pair<HijriDay, Int> {
        val today = now.atZone(zone).toLocalDate()
        return generateSequence(0) { it + 1 }.map { HijriDay(today.plusDays(it.toLong())) to it }.first { (d, _) -> d.month == 9 && d.day == 1 }
    }

    data class Wird(val from: Int, val to: Int, val count: Int)

    /** The day's mushaf pages for one, two or three khatmas in the month, starting over after page 604. */
    fun wird(day: Int, plan: Int): Wird {
        val perDay = 604.0 * plan / 30
        val start = (perDay * (day - 1)).roundToInt()
        val end = (perDay * day).roundToInt()
        return Wird(start % 604 + 1, (end - 1) % 604 + 1, end - start)
    }

    /** The iftar dua in the approved source's own words; null if it was not released. */
    fun iftarDua(adhkar: AdhkarCatalog): String? = PanelLists.of(PanelLists.Adhkar.IFTAR, listOf("IFTAR_H176"))
        .firstNotNullOfOrNull { id -> adhkar.entries.firstOrNull { it.id == id && it.mayPublish(verifiedQuran = false) } }?.segments.orEmpty().mapNotNull { it.text }.joinToString("").trim().ifEmpty { null }
}

/** Tarawih and finished wird days for each Hijri year, and the khatma plan. Kept on the phone only. */
@Serializable
data class RamadanLog(val plan: Int = 1, val tarawih: Map<Int, Set<Int>> = emptyMap(), val wird: Map<Int, Set<Int>> = emptyMap()) {
    fun prayedTarawih(year: Int, day: Int) = day in tarawih[year].orEmpty()
    fun finishedWird(year: Int, day: Int) = day in wird[year].orEmpty()
    fun wirdDays(year: Int) = wird[year].orEmpty().size
    fun toggleTarawih(year: Int, day: Int) = copy(tarawih = tarawih.toggled(year, day))
    fun toggleWird(year: Int, day: Int) = copy(wird = wird.toggled(year, day))
    fun withPlan(value: Int) = copy(plan = value.coerceIn(1, 3))
    fun toJson(): String = Json.encodeToString(this)

    private fun Map<Int, Set<Int>>.toggled(year: Int, day: Int): Map<Int, Set<Int>> {
        val days = this[year].orEmpty()
        return this + (year to if (day in days) days - day else days + day)
    }

    companion object {
        private val json = Json { ignoreUnknownKeys = true }
        fun parse(text: String?): RamadanLog =
            text?.let { runCatching { json.decodeFromString<RamadanLog>(it) }.getOrNull() }?.let { it.withPlan(it.plan) } ?: RamadanLog()
    }
}
