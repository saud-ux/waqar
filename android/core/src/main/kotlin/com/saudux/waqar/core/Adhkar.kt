package com.saudux.waqar.core

import java.net.URI
import java.time.Instant
import kotlinx.serialization.Serializable
import kotlinx.serialization.Transient
import kotlinx.serialization.json.Json

/** A Quran passage by reference only; its words always come from the official mushaf text. */
@Serializable
data class QuranPassage(
    val surah: Int,
    val fromAyah: Int,
    val toAyah: Int,
    /** 1-based word of [fromAyah] where the recited passage starts; null for the whole verse. */
    val fromWord: Int? = null,
)

/** One piece of a dhikr: the source's own words, or a Quran passage. */
@Serializable
data class DhikrSegment(val text: String? = null, val quran: QuranPassage? = null)

@Serializable
data class DhikrSource(
    val work: String,
    val author: String,
    val chapterNumber: Int,
    val governmentReference: String,
    val secondaryGovernmentReference: String,
    val onlineSource: String? = null,
    val onlineItemId: Int? = null,
)

@Serializable
data class EditorialReview(
    val textStatus: String,
    val repeatStatus: String,
    val reviewer: String? = null,
    val reviewDate: String? = null,
)

@Serializable
data class ContentRights(val status: String, val evidenceUrl: String? = null)

@Serializable
data class AdhkarItem(
    val id: String,
    val categoryId: String,
    val titleAr: String,
    val bodyAr: String? = null,
    val quranRef: QuranPassage? = null,
    /** Mixed text and Quran. Exactly one of [bodyAr], [quranRef] and [segments] is set. */
    val segments: List<DhikrSegment>? = null,
    val repeatCount: Int,
    val source: DhikrSource,
    val review: EditorialReview,
    val rights: ContentRights,
    val notes: String,
    val publishApproved: Boolean,
    /** D243: the source line the owner typed on the panel; never in the file. */
    @Transient val panelSource: String? = null,
) {
    /** The release gate: no unreviewed text, no uncleared rights, no Quran without the verified mushaf. */
    fun mayPublish(verifiedQuran: Boolean): Boolean {
        if (!publishApproved || review.textStatus != "approved" || review.repeatStatus != "approved") return false
        if (review.reviewer.isNullOrBlank() || review.reviewDate.isNullOrEmpty()) return false
        if (rights.status != "cleared_for_app_distribution" || !isHttps(rights.evidenceUrl)) return false
        if (repeatCount !in 1..1000) return false
        if (segments != null) {
            return bodyAr == null && quranRef == null && segments.isNotEmpty() && segments.all { segment ->
                when {
                    segment.text != null && segment.quran == null -> segment.text.isNotBlank()
                    segment.text == null && segment.quran != null -> verifiedQuran
                    else -> false
                }
            }
        }
        if (bodyAr != null) return bodyAr.isNotBlank() && quranRef == null
        return quranRef != null && verifiedQuran
    }

    private fun isHttps(url: String?): Boolean =
        runCatching { URI(url ?: return false) }.getOrNull()?.let { it.scheme == "https" && it.host != null } ?: false
}

@Serializable
data class AdhkarCategory(val id: String, val titleAr: String, val hisnChapterNumber: Int, val resetBucket: String)

/** The nine owner-approved sections (D16, D193, D254). Source categories are mapped explicitly, never guessed. */
enum class AdhkarSection(val id: String, private val arabic: String, val categories: Set<String>) {
    MORNING("morning", "أذكار الصباح", setOf("morning")),
    EVENING("evening", "أذكار المساء", setOf("evening")),
    AFTER_PRAYER("afterPrayer", "أذكار بعد الصلاة", setOf("after_prayer")),
    SLEEP_AND_WAKING("sleepAndWaking", "أذكار النوم والاستيقاظ", setOf("sleep", "wake")),
    MOSQUE("mosque", "أذكار المسجد", setOf("mosque_going", "mosque_entry", "mosque_exit")),
    VARIOUS("variousDuas", "أدعية متنوعة", setOf(
        "restroom_entry", "restroom_exit", "wudu_before", "wudu_after", "home_exit", "home_entry",
        "distress", "travel", "iftar", "rain", "food", "market",
    )),
    /**
     * D254: the talbiyah, the dua between the two corners, on as-Safa and al-Marwah, and on the day of Arafah.
     * D255: tawaf, Zamzam and sa'i, from two official Saudi pages («بوابة القاصد» and «نسك»).
     */
    HAJJ_UMRAH("hajjUmrah", "أدعية الحج والعمرة", setOf(
        "hajj_talbiyah", "hajj_tawaf_start", "hajj_tawaf", "hajj_corners", "hajj_zamzam",
        "hajj_safa_marwa", "hajj_sai", "hajj_arafah",
    )),
    RUQYAH("ruqyah", "الرقية الشرعية", setOf(
        "ruqyah_quran", "ruqyah_visit", "ruqyah_pain", "ruqyah_prophet", "ruqyah_sunnah",
        "ruqyah_stop", "ruqyah_fear", "ruqyah_shayatin", "ruqyah_sleep", "ruqyah_jibril",
    )),
    SICKNESS("sickness", "أدعية المرض", setOf(
        "sick_quran", "pain", "sick_wellbeing", "sick_distress", "sick_worry", "sick_hardship",
        "sick_trust", "sick_hawqala", "calamity",
    ));

    /** D243: the panel's name for it, as written, or the app's own. */
    val title get() = AdhkarPanel.now().titles[this] ?: tr(arabic)

    companion object {
        fun ofCategory(id: String): AdhkarSection? = entries.firstOrNull { id in it.categories }

        /** D243: the sections offered, in the panel's order and without the hidden; all nine without the panel. */
        val shown: List<AdhkarSection> get() = AdhkarPanel.now().sections
    }
}

@Serializable
data class AdhkarCatalog(
    val schemaVersion: Int,
    val language: String,
    val categories: List<AdhkarCategory>,
    val entries: List<AdhkarItem>,
) {
    /** The only entries the app may show in [section]: in source order, then with the panel's changes (D243). */
    fun released(section: AdhkarSection, verifiedQuran: Boolean): List<AdhkarItem> =
        AdhkarPanel.now().apply(section, approved(section, verifiedQuran))

    /** The file's own released entries of [section], in source order, without the panel. */
    fun approved(section: AdhkarSection, verifiedQuran: Boolean): List<AdhkarItem> = entries.filter {
        it.categoryId in section.categories && it.mayPublish(verifiedQuran) && DhikrPresentation.isSuitable(it, section)
    }

    fun unmappedCategories(): List<String> = categories.map { it.id }.filter { AdhkarSection.ofCategory(it) == null }

    /** Structural problems in the data; empty for a sound file. */
    fun errors(): List<String> = buildList {
        if (schemaVersion !in 1..2 || language != "ar") add("invalid_dataset_version_or_locale")
        if (entries.distinctBy { it.id }.size != entries.size) add("duplicate_ids")
        val chapters = categories.associate { it.id to it.hisnChapterNumber }
        for (item in entries) {
            if (item.repeatCount !in 1..1000) add("bad_repeat_${item.id}")
            if (chapters[item.categoryId] != item.source.chapterNumber) add("bad_chapter_${item.id}")
            if (listOf(item.bodyAr, item.quranRef, item.segments).count { it != null } != 1) add("bad_text_mode_${item.id}")
            item.segments.orEmpty().filter { (it.text == null) == (it.quran == null) }.forEach { _ -> add("bad_segment_${item.id}") }
            (listOfNotNull(item.quranRef) + item.segments.orEmpty().mapNotNull { it.quran })
                .filter { it.surah !in 1..114 || it.fromAyah < 1 || it.toAyah < it.fromAyah || (it.fromWord ?: 1) < 1 }
                .forEach { _ -> add("bad_ayah_${item.id}") }
        }
    }

    companion object {
        private val json = Json { ignoreUnknownKeys = true }
        fun parse(text: String): AdhkarCatalog = json.decodeFromString(text)
    }
}

data class StagedDhikr(val text: String, val label: String, val step: Int, val target: Int)

/**
 * Chooses the words to recite from the approved source. The source, its review and its counts stay
 * unmodified in the data file, and Quran verses are never edited here.
 */
object DhikrPresentation {
    /** H93–H95 are morning-only by their own note, though the source repeats them in the evening chapter. */
    private val morningOnly = setOf("EVENING_H93", "EVENING_H94", "EVENING_H95")
    private val dawnOrSunset = setOf(Prayer.FAJR, Prayer.MAGHRIB)

    /** H66 is istighfar three times, then its separate dua once. */
    const val ISTIGHFAR_TARGET = 4

    fun isSuitable(item: AdhkarItem, section: AdhkarSection): Boolean =
        AdhkarSection.ofCategory(item.categoryId) == section && (section != AdhkarSection.EVENING || item.id !in morningOnly)

    fun title(item: AdhkarItem, section: AdhkarSection): String =
        if (section != AdhkarSection.EVENING) item.titleAr else when (item.id) {
            "EVENING_H77" -> "أمسينا وأمسى الملك لله"
            "EVENING_H78" -> "اللهم بك أمسينا وبك أصبحنا"
            "EVENING_H80" -> "اللهم إني أمسيت أشهدك"
            "EVENING_H81" -> "اللهم ما أمسى بي من نعمة"
            "EVENING_H89" -> "أمسينا وأمسى الملك لله رب العالمين"
            "EVENING_H90" -> "أمسينا على فطرة الإسلام"
            else -> item.titleAr
        }

    /**
     * Text segments only. Morning, evening and after-prayer show just the words to recite, because the
     * counter already says how many times; the other sections keep the source text.
     */
    fun recitation(raw: String, itemId: String, section: AdhkarSection): String {
        if (section != AdhkarSection.MORNING && section != AdhkarSection.EVENING && section != AdhkarSection.AFTER_PRAYER) return raw
        // H78 and H89 record their complete evening wording in the source itself.
        if (section == AdhkarSection.EVENING && (itemId == "EVENING_H78" || itemId == "EVENING_H89")) {
            eveningAlternative(raw)?.let { return it }
        }
        val open = raw.indexOf("((")
        val close = if (open >= 0) raw.indexOf("))", open + 2) else -1
        var result = (if (close >= 0) raw.substring(open + 2, close) else raw).trim()
        if (result == "." || result == "،" || isRepetitionNote(result)) return ""
        if (result.startsWith(". ") || result.startsWith("، ")) result = result.drop(2)
        if (result.startsWith("،")) result = result.drop(1)
        if (section == AdhkarSection.AFTER_PRAYER && itemId == "AFTER_PRAYER_H70" && "بسم" !in result) return ""
        if (section != AdhkarSection.EVENING) return result
        // Only the variants the same source notes spell out.
        return when (itemId) {
            "EVENING_H77" -> result.replace("أَصْبَحْنَا وَأَصْبَحَ", "أَمْسَيْنَا وَأَمْسَى")
                .replace("هَذَا الْيَوْمِ", "هَذِهِ اللَّيْلَةِ")
                .replace("بَعْدَهُ", "بَعْدَهَا")
            "EVENING_H80" -> result.replace("أَصْبَحْتُ أُشْهِدُكَ", "أَمْسَيْتُ أُشْهِدُكَ")
            "EVENING_H81" -> result.replace("مَا أَصْبَحَ بِي", "مَا أَمْسَى بِي")
            "EVENING_H90" -> result.replace("أَصْبَحْنا عَلَى", "أَمْسَيْنَا عَلَى")
            else -> result
        }
    }

    private val repetition = Regex("""^\(\s*(ثلاث|سبع|عشر|أربع|مائة|مئة)\s*مر(ات|ة|تين)\s*\)\.?$""")

    /** A piece that only says how many times, e.g. «(ثلاثَ مرَّاتٍ).». */
    fun isRepetitionNote(text: String): Boolean =
        repetition.matches(text.filterNot { it in '\u064B'..'\u0652' || it == '\u0670' })

    /** One daily target of 100 (H96) is shared by the morning and the evening pages. */
    fun sharedDailyIstighfar(morning: Int, evening: Int): Int = (morning.coerceAtLeast(0) + evening.coerceAtLeast(0)).coerceAtMost(100)

    fun isSharedDailyIstighfar(id: String): Boolean = id == "MORNING_H96" || id == "EVENING_H96"

    /** H92 allows one repetition when tired; ten stays the default. */
    fun permitsOneWhenTired(id: String): Boolean = id == "MORNING_H92" || id == "EVENING_H92"

    /** The last prayer whose adhan has passed. It never says the user prayed it. */
    fun lastEnteredPrayer(now: Instant, times: List<Pair<Prayer, Instant>>): Pair<Prayer, Instant>? =
        times.filter { it.second <= now }.maxByOrNull { it.second }

    fun isSuitableAfter(item: AdhkarItem, prayer: Prayer): Boolean = item.categoryId == "after_prayer" && when (item.id) {
        "AFTER_PRAYER_H72" -> prayer in dawnOrSunset
        "AFTER_PRAYER_H73" -> prayer == Prayer.FAJR
        else -> true
    }

    /** The Mu'awwidhat (H70): three times after Fajr and Maghrib, once after the others. */
    fun afterPrayerTarget(item: AdhkarItem, prayer: Prayer): Int =
        if (item.id == "AFTER_PRAYER_H70" && prayer in dawnOrSunset) 3 else item.repeatCount

    fun istighfarStep(completed: Int): StagedDhikr =
        if (completed < 3) StagedDhikr("أَسْتَغْفِرُ اللَّهَ", tr("الاستغفار"), completed.coerceAtLeast(0), 3)
        else StagedDhikr(
            "اللَّهُمَّ أَنْتَ السَّلَامُ، وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ",
            tr("دعاء ما بعد الاستغفار"), (completed - 3).coerceAtMost(1), 1,
        )

    fun usageNote(itemId: String): String? = when (itemId) {
        "AFTER_PRAYER_H66" -> tr("الاستغفار ثلاث مرات، ثم دعاء «اللهم أنت السلام».")
        "AFTER_PRAYER_H72" -> tr("خاص بما بعد صلاتَي الفجر والمغرب.")
        "AFTER_PRAYER_H73" -> tr("خاص بما بعد صلاة الفجر.")
        else -> null
    }

    private fun eveningAlternative(source: String): String? {
        val marker = "وإذا أمسى قال:"
        val start = source.indexOf(marker).takeIf { it >= 0 }?.plus(marker.length) ?: return null
        val end = source.indexOf(']', start).takeIf { it >= 0 } ?: return null
        return source.substring(start, end).trim().takeIf { it.isNotEmpty() && "..." !in it }
    }
}
