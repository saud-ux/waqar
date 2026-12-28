package com.saudux.waqar.core

import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.intOrNull

/**
 * D243 `custom_reminders`: a reminder the owner adds on the panel. [days] are 0 = Sunday … 6 = Saturday; empty is
 * every day. [active] false turns it off for everyone; each person can also switch it off on the phone.
 */
data class PanelCustomReminder(
    val id: String, val title: String, val body: String, val time: LocalTime, val days: Set<Int> = emptySet(), val active: Boolean = true,
    /** D267: this day only, in place of [days]. */
    val date: LocalDate? = null,
) {
    fun isOn(date: LocalDate): Boolean = if (this.date != null) date == this.date else days.isEmpty() || date.dayOfWeek.value % 7 in days

    /** «كل يوم», or the days in the week's order. */
    val daysText: String get() = if (date != null) "${date.dayOfMonth}/${date.monthValue}/${date.year}" else if (days.isEmpty() || days.size == 7) tr("كل يوم")
        else days.sorted().joinToString(tr("، ")) { tr(HijriCalendar.weekdays[it]) }
}

/** One coming notice of a panel reminder; [id] is also the alarm's name. */
data class PlannedCustomNotice(val id: String, val reminderId: String, val date: Instant, val title: String, val body: String)

object PanelCustomReminders {
    const val KEY = "custom_reminders"
    const val MAX = 10
    /** A week and a day, so a reminder of one day a week always has its next one set. */
    const val DAYS_AHEAD = 8
    const val NOTICE_PART = ".custom."

    private val idPattern = Regex("c-[a-z0-9-]{1,40}")
    private val clock = Regex("([01][0-9]|2[0-3]):([0-5][0-9])")

    /** A bad item is left out and the rest are used; the first [MAX] good ones, in order. */
    fun parse(value: JsonElement?): List<PanelCustomReminder> {
        val list = value as? JsonArray ?: return emptyList()
        val seen = HashSet<String>()
        return list.asSequence().mapNotNull { item ->
            val f = item as? JsonObject ?: return@mapNotNull null
            val id = f.text("id")?.takeIf { idPattern.matches(it) } ?: return@mapNotNull null
            val title = f.text("title")?.trim()?.takeIf { it.isNotEmpty() && it.length <= 60 } ?: return@mapNotNull null
            val body = f.text("body")?.trim()?.takeIf { it.isNotEmpty() && it.length <= 400 } ?: return@mapNotNull null
            val time = f.text("time")?.let(clock::matchEntire)?.let { LocalTime.of(it.groupValues[1].toInt(), it.groupValues[2].toInt()) }
                ?: return@mapNotNull null
            val days = when (val d = f["days"]) {
                null -> emptySet()
                is JsonArray -> d.map { (it as? JsonPrimitive)?.takeIf { p -> !p.isString }?.intOrNull?.takeIf { n -> n in 0..6 } ?: return@mapNotNull null }.toSet()
                else -> return@mapNotNull null
            }
            val active = (f["active"] as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull ?: true
            if (!seen.add(id)) return@mapNotNull null
            // A day that cannot be read is a mistake, not «every day».
            val date = f.text("date")?.let { runCatching { LocalDate.parse(it) }.getOrNull() ?: return@mapNotNull null }
            PanelCustomReminder(id, title, body, time, days, active, date)
        }.take(MAX).toList()
    }

    /**
     * The coming notices of the reminders that are on: active on the panel and not in [off] on this phone.
     * In [zone], the prayer place's, like the app's other reminders.
     */
    fun plan(reminders: List<PanelCustomReminder>, off: Set<String>, zone: ZoneId, now: Instant, days: Int = DAYS_AHEAD): List<PlannedCustomNotice> {
        val today = now.atZone(zone).toLocalDate()
        return reminders.filter { it.active && it.id !in off }.flatMap { r ->
            (0 until days).map { today.plusDays(it.toLong()) }.filter(r::isOn).mapNotNull { date ->
                val at = date.atTime(r.time).atZone(zone).toInstant()
                if (at <= now) null else PlannedCustomNotice("${NoticePlanner.OWNED_PREFIX}$date$NOTICE_PART${r.id}", r.id, at, r.title, r.body)
            }
        }.sortedWith(compareBy({ it.date }, { it.id }))
    }

    /** The reminder's id from an alarm's name, or null when the alarm is not one of these. */
    fun reminderId(noticeId: String): String? = noticeId.substringAfter(NOTICE_PART, "").takeIf { idPattern.matches(it) }

    private fun JsonObject.text(name: String): String? = (this[name] as? JsonPrimitive)?.takeIf { it.isString }?.content
}
