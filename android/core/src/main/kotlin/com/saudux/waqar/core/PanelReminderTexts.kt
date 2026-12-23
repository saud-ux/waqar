package com.saudux.waqar.core

import java.time.LocalTime
import kotlin.math.floor
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull

/**
 * D243 `reminders`: the panel's words and default timing for one kind of notice. A null field keeps the app's own.
 * The words are shown as written, in every language; their `{}` take the same values as the app's own text.
 */
data class PanelReminder(val title: String? = null, val body: String? = null, val minutes: Int? = null, val time: LocalTime? = null) {
    /** The panel's title with [args] in its `{}`, or null when it has none or not as many `{}` as this use of it. */
    fun title(vararg args: Any?): String? = fill(title, args)
    fun body(vararg args: Any?): String? = fill(body, args)

    private fun fill(text: String?, args: Array<out Any?>): String? =
        text?.takeIf { Words.slotCount(it) == args.size }?.let { Words.fill(it, args) }
}

object PanelReminderTexts {
    const val KEY = "reminders"
    private const val TITLE_MAX = 60
    private const val BODY_MAX = 400

    /** How many `{}` the app's own title of each kind has. */
    private val titleSlots = NoticeKind.entries.associateWith { kind ->
        if (kind in setOf(NoticeKind.ADHAN, NoticeKind.BEFORE_PRAYER, NoticeKind.IQAMA)) setOf(1) else setOf(0)
    }

    /** The same for the body; some kinds have two forms (with or without the city, the page). */
    private val bodySlots = mapOf(
        NoticeKind.ADHAN to setOf(1), NoticeKind.BEFORE_PRAYER to setOf(1), NoticeKind.IQAMA to setOf(0),
        NoticeKind.AFTER_PRAYER to setOf(1), NoticeKind.MORNING_ADHKAR to setOf(0), NoticeKind.EVENING_ADHKAR to setOf(0),
        NoticeKind.DAILY_QURAN to setOf(0, 2), NoticeKind.LAST_THIRD to setOf(0), NoticeKind.FRIDAY to setOf(0),
        NoticeKind.IFTAR to setOf(0, 1),
    )

    /** Where minutes mean something: the panel's 0–120 and what the app itself accepts there. */
    private val minuteRanges = mapOf(
        NoticeKind.BEFORE_PRAYER to 1..60, NoticeKind.IQAMA to 1..120, NoticeKind.AFTER_PRAYER to 1..90,
        NoticeKind.MORNING_ADHKAR to 0..120, NoticeKind.EVENING_ADHKAR to 0..120, NoticeKind.LAST_THIRD to 0..120,
    )

    /** Where a time of day means something. */
    private val timed = setOf(NoticeKind.DAILY_QURAN, NoticeKind.FRIDAY)

    private val clock = Regex("([01][0-9]|2[0-3]):([0-5][0-9])")

    /** Each kind alone; a field that is not right is dropped and the rest of that kind is used. */
    fun parse(value: JsonElement?): Map<NoticeKind, PanelReminder> {
        val fields = value as? JsonObject ?: return emptyMap()
        return fields.mapNotNull { (id, item) ->
            val kind = NoticeKind.fromId(id) ?: return@mapNotNull null
            val f = item as? JsonObject ?: return@mapNotNull null
            val title = f.text("title")?.trim()?.takeIf { it.isNotEmpty() && it.length <= TITLE_MAX && Words.slotCount(it) in titleSlots.getValue(kind) }
            val body = f.text("body")?.trim()?.takeIf { it.isNotEmpty() && it.length <= BODY_MAX && Words.slotCount(it) in bodySlots.getValue(kind) }
            val minutes = minuteRanges[kind]?.let { range -> f.whole("minutes")?.takeIf { it in range } }
            val time = if (kind in timed) f.text("time")?.let(clock::matchEntire)?.let { LocalTime.of(it.groupValues[1].toInt(), it.groupValues[2].toInt()) } else null
            PanelReminder(title, body, minutes, time).takeIf { it != PanelReminder() }?.let { kind to it }
        }.toMap()
    }

    private fun JsonObject.text(name: String): String? = (this[name] as? JsonPrimitive)?.takeIf { it.isString }?.content
    private fun JsonObject.whole(name: String): Int? =
        (this[name] as? JsonPrimitive)?.takeIf { !it.isString }?.doubleOrNull?.takeIf { it == floor(it) && it in -1e6..1e6 }?.toInt()
}
