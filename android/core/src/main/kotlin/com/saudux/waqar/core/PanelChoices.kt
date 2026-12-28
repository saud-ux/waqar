package com.saudux.waqar.core

import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * D267 `defaults`: what a person has before choosing for themself, `{"appearance": "olive", "reciter": "…"}`. It never
 * changes a choice that was made. A value outside [Choice.accepts] is ignored.
 */
object PanelDefaults {
    const val KEY = "defaults"

    enum class Choice(val id: String, val accepts: (String) -> Boolean) {
        APPEARANCE("appearance", { it in setOf("system", "light", "dark", "olive") }),
        ADHAN_SOUND("adhan_sound", { it in setOf("first", "second", "system") }),
        RECITER("reciter", { Regex("[A-Za-z0-9_-]{1,60}").matches(it) }),
        /** The adjustable mushaf's text: small, medium, large, larger. */
        READER_TEXT("reader_text", { it in setOf("0.88", "1.0", "1.15", "1.3") }),
        /** How much larger the adhkar are: 0 (not at all) to 3. */
        ADHKAR_TEXT("adhkar_text", { it in setOf("0", "1", "2", "3") }),
        LOCK_NOTICE("lock_notice", ::isFlag), RAMADAN_NOTICE("ramadan_notice", ::isFlag), SETTINGS_NIGHT("settings_night", ::isFlag),
        SHARE_LOGO("share_logo", ::isFlag), SHARE_NAME("share_name", ::isFlag), SHARE_FRIDAY_NOTE("share_friday_note", ::isFlag),
        SHARE_FONT("share_font", { Regex("[A-Za-z]{1,20}").matches(it) }),
        SHARE_TEXT("share_text", { text -> text.toDoubleOrNull()?.let { it in 0.8..1.5 } == true }),
    }

    private fun isFlag(text: String) = text == "true" || text == "false"

    private val value = PanelValue(KEY, ::parse, emptyMap())

    fun of(choice: Choice): String? = value.now()[choice]

    /** Kinds of notice that start on after the first permission; null keeps the app's own (D26). */
    fun firstNotices(): Set<NoticeKind>? = notices.now()

    private val notices = PanelValue<Set<NoticeKind>?>(KEY, { v -> (v as? JsonObject)?.get("notices")?.d243Strings()?.mapNotNull(NoticeKind::fromId)?.toSet()?.ifEmpty { null } }, null)

    fun parse(value: JsonElement): Map<Choice, String>? {
        val fields = value as? JsonObject ?: return null
        return Choice.entries.mapNotNull { choice ->
            val text = fields.d243Text(choice.id) ?: fields.d243Flag(choice.id)?.toString() ?: fields.d243Number(choice.id)?.let(::plain)
            text?.takeIf(choice.accepts)?.let { choice to it }
        }.toMap()
    }

    /** 1 as "1.0" would not be one of the levels, and 1.15 must stay as written. */
    private fun plain(number: Double): String = if (number == Math.floor(number) && number != 1.0) number.toInt().toString() else number.toString()
}

/** D267 `numbers`: a few of the app's own numbers, `{"sleep_short": 20}`, each within what still works. */
object PanelNumbers {
    const val KEY = "numbers"

    enum class Number(val id: String, val own: Double, val range: ClosedFloatingPointRange<Double>) {
        /** Home names a prayer that has entered for this many minutes. */
        ENTERED_MINUTES("entered_minutes", 30.0, 5.0..60.0),
        SLEEP_SHORT("sleep_short", 15.0, 5.0..60.0), SLEEP_LONG("sleep_long", 30.0, 10.0..180.0),
        /** The mushaf's buttons go away after this many seconds. */
        CONTROLS_SECONDS("controls_seconds", 2.5, 1.0..15.0),
        /** After a dhikr is done, before the next one comes. */
        ADHKAR_NEXT_SECONDS("adhkar_next_seconds", 0.65, 0.2..5.0),
        IFTAR_MINUTES("iftar_minutes", 20.0, 5.0..60.0),
        /** The largest cities before anything is typed. */
        CITY_SUGGESTIONS("city_suggestions", 12.0, 4.0..40.0),
    }

    private val value = PanelValue(KEY, ::parse, emptyMap())

    fun of(number: Number): Double = value.now()[number] ?: number.own

    fun parse(value: JsonElement): Map<Number, Double>? {
        val fields = value as? JsonObject ?: return null
        return Number.entries.mapNotNull { n -> fields.d243Number(n.id)?.takeIf { it in n.range }?.let { n to it } }.toMap()
    }
}

/**
 * D267 `lists`: the app's own small lists. Lists of adhkar are ids of the approved file or of the owner's own entries,
 * `{"calendar_dhikr": ["MORNING_H91"]}`, and never text; the others are put in order and hidden,
 * `{"widgets": {"order": ["next"], "hide": ["ring"]}}`. Unknown ids are skipped.
 */
object PanelLists {
    const val KEY = "lists"
    const val MAX_ITEMS = 60

    enum class Adhkar(val id: String) {
        /** «ذكر اليوم» on the calendar's leaf. */
        CALENDAR("calendar_dhikr"),
        /** After Maghrib in Ramadan. */
        IFTAR("iftar_dua"),
        /** The quick tasbih. */
        TASBIH("tasbih"),
        WIDGET_MORNING("widget_morning"), WIDGET_EVENING("widget_evening"),
    }

    enum class Order(val id: String) { SHARE_TEMPLATES("share_templates"), SHARE_FONTS("share_fonts"), WIDGETS("widgets") }

    private class Lists(val adhkar: Map<Adhkar, List<String>>, val orders: Map<Order, Pair<List<String>, Set<String>>>)

    private val dhikrId = Regex("[A-Za-z0-9_-]{1,64}")
    private val value = PanelValue(KEY, ::parse, Lists(emptyMap(), emptyMap()))

    /** The owner's ids, or [own]. */
    fun of(list: Adhkar, own: List<String>): List<String> = value.now().adhkar[list] ?: own

    /** [items] in the owner's order without the hidden; all of them when nothing would be left. */
    fun <T> arranged(order: Order, items: List<T>, id: (T) -> String): List<T> {
        val (first, hidden) = value.now().orders[order] ?: return items
        val place = first.withIndex().associate { it.value to it.index }
        return items.filter { id(it) !in hidden }.sortedBy { place[id(it)] ?: Int.MAX_VALUE }.ifEmpty { items }
    }

    private fun parse(value: JsonElement): Lists? {
        val fields = value as? JsonObject ?: return null
        return Lists(
            Adhkar.entries.mapNotNull { list ->
                fields[list.id]?.d243Strings()?.filter(dhikrId::matches)?.distinct()?.take(MAX_ITEMS)?.ifEmpty { null }?.let { list to it }
            }.toMap(),
            Order.entries.mapNotNull { order ->
                (fields[order.id] as? JsonObject)?.let { f ->
                    order to (f["order"]?.d243Strings().orEmpty().distinct() to f["hide"]?.d243Strings().orEmpty().toSet())
                }
            }.toMap(),
        )
    }
}
