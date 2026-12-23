package com.saudux.waqar.core

import java.time.Instant
import java.time.LocalTime
import java.time.ZoneId
import kotlinx.serialization.Serializable

@Serializable
enum class NoticeKind(val id: String) {
    ADHAN("adhan"), BEFORE_PRAYER("before_prayer"), IQAMA("iqama"), AFTER_PRAYER("after_prayer"),
    MORNING_ADHKAR("morning_adhkar"), EVENING_ADHKAR("evening_adhkar"),
    DAILY_QURAN("daily_quran"), LAST_THIRD("last_third"), FRIDAY("friday"), IFTAR("iftar");

    companion object {
        fun fromId(id: String): NoticeKind? = entries.firstOrNull { it.id == id }

        /** D26: what starts enabled after the first notification permission grant. */
        val afterFirstGrant: Set<NoticeKind> = setOf(BEFORE_PRAYER, ADHAN, IQAMA)
    }
}

/** A user-entered iqama reminder, never a mosque's official schedule. */
@Serializable
sealed interface IqamaRule {
    @Serializable
    data class MinutesAfterAdhan(val minutes: Int) : IqamaRule

    @Serializable
    data class FixedTime(val hour: Int, val minute: Int) : IqamaRule

    val isValid: Boolean
        get() = when (this) {
            is MinutesAfterAdhan -> minutes in 1..180
            is FixedTime -> hour in 0..23 && minute in 0..59
        }

    /** null when invalid, or when a fixed time is not within the 3 hours after that day's adhan. */
    fun time(adhan: Instant, zone: ZoneId): Instant? {
        if (!isValid) return null
        return when (this) {
            is MinutesAfterAdhan -> adhan.plusSeconds(minutes * 60L)
            is FixedTime -> adhan.atZone(zone).toLocalDate().atTime(hour, minute).atZone(zone).toInstant()
                .takeIf { it > adhan && it.epochSecond - adhan.epochSecond <= 180 * 60 }
        }
    }
}

data class QuranResume(val surah: String, val page: Int)

data class ReminderPreferences(
    val enabledKinds: Set<NoticeKind> = emptySet(),
    val preAdhanMinutes: Int = 10,
    val preAdhanMinutesByPrayer: Map<Prayer, Int> = emptyMap(),
    val afterAdhanMinutes: Int = 10,
    val iqamaRules: Map<Prayer, IqamaRule> = emptyMap(),
    val morningAdhkarMinutesAfterFajr: Int = 15,
    val eveningAdhkarMinutesAfterAsr: Int = 15,
    val lastThirdMinutesAfterStart: Int = 0,
    val dailyQuran: LocalTime? = null,
    val friday: LocalTime? = null,
    val iftarEligibleLocalDays: Set<String> = emptySet(),
    val quranResume: QuranResume? = null,
    val includeCityName: Boolean = true,
    /** D243: the panel's words for each kind; a kind missing here keeps the app's own. */
    val panel: Map<NoticeKind, PanelReminder> = emptyMap(),
) {
    fun minutesBefore(prayer: Prayer?): Int = prayer?.let { preAdhanMinutesByPrayer[it] } ?: preAdhanMinutes
}

data class PlannedNotice(
    val id: String, val kind: NoticeKind, val date: Instant, val title: String, val body: String, val prayer: Prayer?,
)

/** Port of WaqarNoticePlanner: same kinds, same approved wording, earliest events first. */
object NoticePlanner {
    const val OWNED_PREFIX = "waqar.phase07."
    const val MAXIMUM_PENDING = 48

    fun plan(days: List<PrayerDay>, prefs: ReminderPreferences, notificationsAuthorized: Boolean, now: Instant): List<PlannedNotice> {
        if (!notificationsAuthorized || days.isEmpty()) return emptyList()
        val sorted = days.sortedBy { it.localDay }
        val notices = mutableListOf<PlannedNotice>()

        fun push(kind: NoticeKind, day: PrayerDay, at: Instant?, prayer: Prayer? = null) {
            if (kind !in prefs.enabledKinds || at == null || at <= now) return
            val (title, body) = render(kind, day, prayer, prefs)
            notices += PlannedNotice("$OWNED_PREFIX${day.localDay}.${kind.id}.${prayer?.id ?: "daily"}", kind, at, title, body, prayer)
        }

        fun PrayerDay.at(time: LocalTime?): Instant? = time?.let { date.atTime(it).atZone(zone).toInstant() }

        for (day in sorted) {
            for (prayer in Prayer.entries) {
                val time = day.time(prayer)
                push(NoticeKind.ADHAN, day, time, prayer)
                val before = prefs.minutesBefore(prayer)
                if (before in 1..60) push(NoticeKind.BEFORE_PRAYER, day, time.minusSeconds(before * 60L), prayer)
                prefs.iqamaRules[prayer]?.let { push(NoticeKind.IQAMA, day, it.time(time, day.zone), prayer) }
                if (prefs.afterAdhanMinutes in 1..90) {
                    push(NoticeKind.AFTER_PRAYER, day, time.plusSeconds(prefs.afterAdhanMinutes * 60L), prayer)
                }
            }
            if (prefs.morningAdhkarMinutesAfterFajr in 0..180) {
                push(NoticeKind.MORNING_ADHKAR, day, day.time(Prayer.FAJR).plusSeconds(prefs.morningAdhkarMinutesAfterFajr * 60L))
            }
            if (prefs.eveningAdhkarMinutesAfterAsr in 0..180) {
                push(NoticeKind.EVENING_ADHKAR, day, day.time(Prayer.ASR).plusSeconds(prefs.eveningAdhkarMinutesAfterAsr * 60L))
            }
            push(NoticeKind.DAILY_QURAN, day, day.at(prefs.dailyQuran))
            if (day.isFriday) push(NoticeKind.FRIDAY, day, day.at(prefs.friday))
            if (day.localDay in prefs.iftarEligibleLocalDays) push(NoticeKind.IFTAR, day, day.time(Prayer.MAGHRIB))
        }
        for ((current, following) in sorted.zipWithNext()) {
            if (current.zone != following.zone || prefs.lastThirdMinutesAfterStart !in 0..120) continue
            val start = Night.lastThirdStart(current.time(Prayer.MAGHRIB), following.time(Prayer.FAJR)) ?: continue
            push(NoticeKind.LAST_THIRD, following, start.plusSeconds(prefs.lastThirdMinutesAfterStart * 60L))
        }
        return notices.sortedWith(compareBy({ it.date }, { it.id })).distinctBy { it.id }.take(MAXIMUM_PENDING)
    }

    private fun render(kind: NoticeKind, day: PrayerDay, prayer: Prayer?, prefs: ReminderPreferences): Pair<String, String> {
        val p = if (prayer == Prayer.DHUHR && day.isFriday) tr("الجمعة") else prayer?.title.orEmpty()
        val city = day.cityName.takeIf { prefs.includeCityName }
        // D243: the panel's words come first when they have as many {} as the app's own.
        val o = prefs.panel[kind] ?: PanelReminder()
        return when (kind) {
            NoticeKind.ADHAN -> (o.title(p) ?: tr("حان وقت صلاة {}", p)) to
                (city?.let { o.body(it) ?: tr("دخل وقت الصلاة في {}. تقبّل الله طاعتك.", it) } ?: o.body(p) ?: tr("دخل وقت صلاة {}. تقبّل الله طاعتك.", p))
            NoticeKind.BEFORE_PRAYER -> (o.title(p) ?: tr("اقترب وقت صلاة {}", p)) to minutesLeft(prefs.minutesBefore(prayer), o)
            NoticeKind.IQAMA -> (o.title(p) ?: tr("إقامة صلاة {}", p)) to (o.body() ?: tr("حان موعد إقامة الصلاة"))
            NoticeKind.AFTER_PRAYER -> (o.title() ?: tr("أذكار بعد الصلاة")) to (o.body(p) ?: tr("تذكير بأذكار ما بعد صلاة {}.", p))
            NoticeKind.MORNING_ADHKAR -> (o.title() ?: tr("أذكار الصباح")) to (o.body() ?: tr("ابدأ يومك بذكر الله وقراءة أذكار الصباح."))
            NoticeKind.EVENING_ADHKAR -> (o.title() ?: tr("أذكار المساء")) to (o.body() ?: tr("خصّص وقتًا لذكر الله هذا المساء."))
            NoticeKind.DAILY_QURAN -> (o.title() ?: tr("وردك اليومي من القرآن")) to
                (prefs.quranResume?.takeIf { it.page in 1..604 && it.surah.isNotEmpty() }
                    ?.let { o.body(it.surah, it.page) ?: tr("تابع القراءة من سورة {}، صفحة {}.", it.surah, it.page) } ?: o.body() ?: tr("حان وقت وردك اليومي من القرآن."))
            NoticeKind.LAST_THIRD -> (o.title() ?: tr("الثلث الأخير من الليل")) to (o.body() ?: tr("وقت للدعاء والاستغفار."))
            NoticeKind.FRIDAY -> (o.title() ?: tr("يوم الجمعة")) to (o.body() ?: tr("اقرأ سورة الكهف، وأكثر من الصلاة على النبي ﷺ."))
            NoticeKind.IFTAR -> (o.title() ?: tr("حان وقت الإفطار")) to
                (city?.let { o.body(it) ?: tr("دخل وقت المغرب في {}. تقبّل الله صيامك.", it) } ?: o.body() ?: tr("دخل وقت المغرب. تقبّل الله صيامك."))
        }
    }

    /** «تبقّى … على الأذان.», or the panel's words (D243); the notice says it again when it comes late. */
    fun minutesLeft(minutes: Int, panel: PanelReminder? = null): String =
        duration(minutes).let { panel?.body(it) ?: tr("تبقّى {} على الأذان.", it) }

    private fun duration(m: Int): String = Arabic.count(m, "دقيقة", "دقيقتان", "دقائق")
}
