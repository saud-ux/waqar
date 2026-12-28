package com.saudux.waqar.core

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/**
 * «آية اليوم» and «دعاء اليوم», rotating by the day in the prayer location's zone. Only verse numbers
 * are written here; every text comes from the official mushaf.
 */
object DailyContent {
    /** D243: the panel's list (key `daily`) when it has one, else the app's own. */
    val verses: List<VerseKey> get() = DailyPanel.now().verses ?: ownVerses

    internal val ownVerses = listOf(
        VerseKey(13, 28), VerseKey(2, 152), VerseKey(94, 5), VerseKey(3, 139), VerseKey(51, 56), VerseKey(29, 69), VerseKey(16, 128),
    )

    /** D243: the panel's list when it has one, else the app's own. */
    internal val quranDuas: List<VerseKey> get() = DailyPanel.now().duas ?: ownQuranDuas

    /** Verses that are a dua from start to end. */
    internal val ownQuranDuas = listOf(
        VerseKey(37, 100), VerseKey(14, 41), VerseKey(3, 8), VerseKey(26, 83),
        VerseKey(14, 40), VerseKey(3, 53), VerseKey(60, 5), VerseKey(3, 194),
    )

    /** A widget cannot scroll, so only complete duas that fit are used; none is ever cut. */
    private const val MAX_DUA_LENGTH = 58

    /** [key] is the verse the dua is, for the «دعاء اليوم» sheet's own reference and its listening (D263). */
    data class Dua(val text: String, val reference: String, val key: VerseKey? = null)

    /** D263: a day of the «دعاء اليوم» sheet; [dua] is null when the mushaf has none to give. */
    data class DuaDay(val date: LocalDate, val dua: Dua?) {
        val hijriDay: Int get() = HijriDay(date).day
    }

    /** The same for every screen and widget on a given local day. */
    fun dayIndex(at: Instant, zone: ZoneId): Int = dayIndex(at.atZone(zone).toLocalDate())

    /** Day 1 is 1 January of year 1, as iOS counts, so both phones show the same verse on a day. */
    private fun dayIndex(date: LocalDate): Int = (date.toEpochDay() - LocalDate.of(1, 1, 1).toEpochDay()).toInt() + 1

    fun verseOfDay(at: Instant, zone: ZoneId, quran: QuranStore): Verse? = dailyAyat(quran).ifEmpty { null }?.let { it[dayIndex(at, zone).mod(it.size)] }

    /** The verses that exist in the mushaf; the app's own when none of the panel's does. */
    private fun dailyAyat(quran: QuranStore): List<Verse> {
        if (DailyPanel.now().verses == null) return ownVerses.mapNotNull { quran.verse(it) }
        return verses.mapNotNull { quran.verse(it) }.ifEmpty { ownVerses.mapNotNull { quran.verse(it) } }
    }

    fun duas(quran: QuranStore): List<Dua> {
        fun of(keys: List<VerseKey>) = keys.mapNotNull { key -> quran.verse(key)?.let { Dua(QuranStore.displayText(it.uthmani), reference(it, quran), it.key) } }
            .filter { visibleLength(it.text) <= MAX_DUA_LENGTH }
        // D243: a panel list with nothing that fits keeps the app's own.
        return of(quranDuas).ifEmpty { of(ownQuranDuas) }
    }

    /** One entry a day for the widgets, so they change at midnight without the app running. */
    fun widgetTexts(now: Instant, zone: ZoneId, quran: QuranStore, days: Int = 7): List<WidgetDailyText> {
        val duas = duas(quran)
        val ayat = dailyAyat(quran)
        return PrayerTimeline.localDays(now, days, zone).map { date ->
            val index = dayIndex(date)
            val dua = duas[index.mod(duas.size)]
            val ayah = ayat[index.mod(ayat.size)]
            WidgetDailyText(date.toString(), dua.text, dua.reference, QuranStore.displayText(ayah.uthmani), reference(ayah, quran))
        }
    }

    /**
     * D263: the [days] days that end at [last], oldest first, each with the dua the widget showed on it, by the
     * same rotation as [widgetTexts], so a past day keeps its own.
     */
    fun duaWeek(last: LocalDate, quran: QuranStore, days: Int = 7): List<DuaDay> {
        val duas = duas(quran)
        return (maxOf(0, days) - 1 downTo 0).map { back ->
            val date = last.minusDays(back.toLong())
            DuaDay(date, duas.ifEmpty { null }?.let { it[dayIndex(date).mod(it.size)] })
        }
    }

    /** D263: «سورة آل عمران · 53», for the sheet; the widget keeps its shorter one. */
    fun sheetReference(key: VerseKey, quran: QuranStore): String = tr("سورة {} · {}", quran.surah(key.surah)?.shownName.orEmpty(), key.ayah)

    /**
     * How each timed section opens: the first released dhikr made of the source's own words. After prayer only a
     * dhikr said after all five counts, so the card never names one meant for Fajr and Maghrib alone.
     */
    fun adhkarOpeners(adhkar: AdhkarCatalog?, verifiedQuran: Boolean): Map<TimedAdhkar, String> = buildMap {
        for (timed in TimedAdhkar.entries) {
            adhkar?.released(timed.section, verifiedQuran).orEmpty()
                .filter { item -> timed != TimedAdhkar.AFTER_PRAYER || Prayer.entries.all { DhikrPresentation.isSuitableAfter(item, it) } }
                .firstNotNullOfOrNull { item ->
                    val words = item.segments.orEmpty().map { it.text ?: return@firstNotNullOfOrNull null }
                    words.joinToString(" ") { DhikrPresentation.recitation(it, item.id, timed.section) }.trim().ifEmpty { null }
                }
                ?.let { put(timed, it) }
        }
    }

    /** The counting widget's five of each (D238), in the approved design's order; only released ones. */
    internal val widgetAdhkarIds = mapOf(
        TimedAdhkar.MORNING to listOf("MORNING_H83", "MORNING_H86", "MORNING_H87", "MORNING_H98", "MORNING_H91"),
        TimedAdhkar.EVENING to listOf("EVENING_H83", "EVENING_H86", "EVENING_H97", "EVENING_H98", "EVENING_H91"),
    )

    fun widgetAdhkar(adhkar: AdhkarCatalog?, verifiedQuran: Boolean): Map<TimedAdhkar, WidgetAdhkarList> = buildMap {
        for ((timed, own) in widgetAdhkarIds) {
            val ids = PanelLists.of(if (timed == TimedAdhkar.MORNING) PanelLists.Adhkar.WIDGET_MORNING else PanelLists.Adhkar.WIDGET_EVENING, own)
            val released = adhkar?.released(timed.section, verifiedQuran).orEmpty()
            val items = ids.mapNotNull { id -> released.firstOrNull { it.id == id } }.mapNotNull { item ->
                val words = item.segments.orEmpty().map { it.text ?: return@mapNotNull null }
                val text = words.joinToString(" ") { DhikrPresentation.recitation(it, item.id, timed.section) }.trim()
                if (text.isEmpty()) null else WidgetDhikr(item.id, text, item.repeatCount)
            }
            if (items.isNotEmpty()) put(timed, WidgetAdhkarList(items, released.size))
        }
    }

    private fun reference(verse: Verse, quran: QuranStore) = "${quran.surah(verse.key.surah)?.shownName.orEmpty()} ${verse.key.ayah}"

    /** Letters as a reader counts them: marks sit on their letter, and the ayah mark holds its number. */
    private fun visibleLength(text: String): Int =
        text.count { Character.getType(it) != Character.NON_SPACING_MARK.toInt() && it != '\u06DD' }
}
