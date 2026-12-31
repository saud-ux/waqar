package com.saudux.waqar.core

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlin.math.roundToInt

/**
 * D260: how one Home Screen widget kind looks, as chosen in «الويدجت». The defaults are the approved design's
 * (`BASE`); they are only the editor's starting point: a kind with nothing saved is drawn exactly as before.
 * The values are the design's own words, so the iPhone and Android read the same JSON.
 */
@Serializable
data class WidgetStyle(
    /**
     * D270: what is changed. waqar: the widget as WAQAR draws it, with the size, face, numbers, ground, edge and parts
     * chosen; styled: the plainer drawing of D260, which every ready look and every look saved before D270 has.
     */
    val base: String = "styled",
    /** «الخلفية»: waqar (only with base = waqar, the widget's own), sky «سماء الوقت» (also behind WAQAR's own drawing, D287), clear «شفافة», tint «ظل خفيف», glass «زجاج», solid «لون», frame «إطار عاجي» (D293, the widgets on a photo only). */
    val bg: String = "sky",
    /** «قوة الخلفية», 0 to 100. */
    val op: Int = 92,
    /** «لون الخلفية», with bg = solid. */
    val solid: String = "#234F40",
    /** «الزوايا», 6 to 34 points. */
    val radius: Int = 24,
    /**
     * «سمك الإطار», 0 to 6 points; 0 is «بدون». It replaced «إطار رفيع» (`border`): an old look with
     * `"border": true` and no `bw` reads as 1 ([WidgetStyles.parse]).
     */
    val bw: Int = 0,
    /** «لون التمييز», for buttons and bars. */
    val acc: String = "#D7C49E",
    /** «لون النص»: auto, w (white) or d (dark). */
    val txt: String = "auto",
    /** «الخط»: waqar, plex («بسيط») or kufi. */
    val font: String = "waqar",
    /** «حجم النص», 85 to 118 percent. */
    val size: Int = 100,
    /** «الأرقام»: en «123» or ar «١٢٣», for the widget's own times only. */
    val dig: String = "en",
    /** «الساعة»: "12" or "24". */
    val h24: String = "12",
    /** Kept for the iPhone's JSON; it has no control (the countdown stays live). */
    val cd: String = "sec",
    /** «لون الصلاة القادمة»; empty is «مثل التمييز». */
    val mk: String = "",
    /** «شكل تمييزها»: line, thick or fill. */
    val mks: String = "line",
    /** «لون المربعات»: plain or sky (each prayer in its own time of day). */
    val cg: String = "plain",
    /** «الأجزاء التي داخلها»: fill, line or none («نص فقط»). */
    val parts: String = "fill",
    /** «ظل للنص»: auto, on or off. */
    val tsh: String = "auto",
) {
    /** The same style with every value the editor could not have made put back to its default. */
    fun checked(): WidgetStyle {
        val base = WidgetStyle()
        fun choice(value: String, allowed: Set<String>, default: String) = if (value in allowed) value else default
        fun color(value: String, default: String) = if (HEX.matches(value)) value.uppercase() else default
        val own = this.base == "waqar"
        return WidgetStyle(
            base = if (own) "waqar" else base.base,
            bg = if (own) choice(bg, setOf("waqar", "sky", "solid"), "waqar") else choice(bg, BACKGROUNDS, base.bg),
            op = op.coerceIn(0, 100),
            solid = color(solid, base.solid),
            radius = radius.coerceIn(RADIUS.first, RADIUS.last),
            bw = bw.coerceIn(BORDER.first, BORDER.last),
            acc = color(acc, base.acc),
            txt = choice(txt, setOf("auto", "w", "d"), base.txt),
            font = choice(font, setOf("waqar", "plex", "kufi"), base.font),
            size = (if (own) OWN_SIZE else SIZE).let { size.coerceIn(it.first, it.last) },
            dig = choice(dig, setOf("en", "ar"), base.dig),
            h24 = choice(h24, setOf("12", "24"), base.h24),
            cd = choice(cd, setOf("sec", "min"), base.cd),
            mk = if (mk.isEmpty()) "" else color(mk, ""),
            mks = choice(mks, setOf("line", "thick", "fill"), base.mks),
            cg = choice(cg, setOf("plain", "sky"), base.cg),
            parts = choice(parts, setOf("fill", "line", "none"), base.parts),
            tsh = choice(tsh, setOf("auto", "on", "off"), base.tsh),
        )
    }

    /**
     * A new background, as the design couples it (`applyPick`): clear leaves only the words; leaving clear brings
     * the boxes back and a ground that can be seen.
     */
    fun withBackground(value: String): WidgetStyle = when {
        base == "waqar" -> copy(bg = value)
        value == "clear" -> copy(bg = value, parts = "none")
        else -> copy(bg = value, parts = if (parts == "none") "fill" else parts, op = if (op < 10) 60 else op)
    }

    /** The colour of the coming prayer's mark: its own, or the accent («مثل التمييز»). */
    val markColor: String get() = mk.ifEmpty { acc }

    companion object {
        val BACKGROUNDS = setOf("sky", "clear", "tint", "glass", "solid", "frame")
        val RADIUS = 6..34
        /** «سمك الإطار», in points. */
        val BORDER = 0..6
        val SIZE = 85..118
        /** D270: WAQAR's own drawing grows as a whole, so only as far as nothing in it touches. */
        val OWN_SIZE = 85..104
        private val HEX = Regex("#[0-9A-Fa-f]{6}")

        /** The design's swatches. */
        val SOLIDS = listOf("#234F40", "#10161F", "#2B3F63", "#D7C49E", "#F8F6EF", "#6B3A3A")
        val ACCENTS = listOf("#D7C49E", "#8FD3A8", "#7FB8F0", "#F2A7B8", "#F5C451", "#FFFFFF", "#234F40")
        val MARKS = listOf("#D7C49E", "#F5C451", "#FFFFFF", "#8FD3A8", "#7FB8F0", "#F2A7B8")

        /** `lum(hex)`: .3 R + .59 G + .11 B, from 0 to 1. */
        fun luminance(hex: String): Double {
            val value = hex.removePrefix("#").toIntOrNull(16) ?: return 0.0
            return (0.3 * (value shr 16 and 0xFF) + 0.59 * (value shr 8 and 0xFF) + 0.11 * (value and 0xFF)) / 255
        }
    }
}

/** D260: one kind's saved look: its [style] and which of its parts show (missing → the part's default). */
@Serializable
data class WidgetLook(val style: WidgetStyle = WidgetStyle(), val content: Map<String, Boolean> = emptyMap()) {
    fun shows(part: WidgetPart): Boolean = content[part.id] ?: part.on

    /** Whether [part] is drawn: it is on, and so is the part it sits in. */
    fun drawn(entry: WidgetEntry, id: String): Boolean {
        val part = entry.part(id) ?: return false
        if (!shows(part)) return false
        return part.needs?.let { drawn(entry, it) } ?: true
    }

    /** D270: this look changes WAQAR's own drawing. */
    val isWaqars: Boolean get() = style.base == "waqar"

    fun with(part: String, on: Boolean): WidgetLook = copy(content = content + (part to on))

    /** «أعِد كل الأجزاء». */
    fun allParts(entry: WidgetEntry): WidgetLook = copy(content = entry.parts.associate { it.id to true })

    /** Only what differs from the defaults counts: a look saved as it starts is not «معدّلة». */
    fun isDefault(entry: WidgetEntry): Boolean = style == WidgetStyle() && entry.parts.all { shows(it) == it.on }
}

/** D270: where «تعديل» starts on «تصميم وقار»: nothing of the widget differs until something is changed. */
fun WidgetEntry.waqarLook(): WidgetLook = if (waqar == null) WidgetLook() else WidgetLook(WidgetStyle(base = "waqar", bg = "waqar", op = 100))

/**
 * D269: the ready looks of the editor, after «تصميم وقار» (nothing saved, the widget as WAQAR draws it). The same list and
 * ids as the iPhone's `WaqarWidgetReady`.
 */
enum class WidgetReady(val id: String, val label: String, val about: String, private val style: WidgetStyle) {
    SKY("sky", "سماء الوقت", "تتغيّر مع وقت الصلاة", WidgetStyle(op = 100)),
    GREEN("green", "أخضر", "أخضر وقار", WidgetStyle(bg = "solid", solid = "#234F40", op = 100)),
    IVORY("ivory", "عاجي", "فاتح وهادئ", WidgetStyle(bg = "solid", solid = "#F8F6EF", op = 100, acc = "#234F40")),
    NIGHT("night", "ليلي", "داكن", WidgetStyle(bg = "solid", solid = "#10161F", op = 100)),
    SAND("sand", "رملي", "بلون الرمل", WidgetStyle(bg = "solid", solid = "#D7C49E", op = 100, acc = "#234F40")),
    // D293: for the widgets on a photo. The iPhone has no «شفاف»: it does not let a widget show the wallpaper.
    FRAME("frame", "إطار عاجي", "إطار مذهّب", WidgetStyle(bg = "frame", op = 100)),
    CLEAR("clear", "شفافة", "تظهر خلفية جوالك", WidgetStyle(bg = "clear", op = 0, parts = "none"));

    /** On [entry], with every part as it starts; a widget on a photo without it, for it would cover the ground. */
    fun look(entry: WidgetEntry): WidgetLook = WidgetLook(style, if (entry.id in WidgetCatalog.ON_PHOTO) mapOf("photo" to false) else emptyMap())

    companion object {
        fun all(entry: WidgetEntry): List<WidgetReady> = if (entry.id in WidgetCatalog.ON_PHOTO) entries else entries - setOf(FRAME, CLEAR)

        /** The ready look [look] is, or null when the person made it. */
        fun of(entry: WidgetEntry, look: WidgetLook): WidgetReady? =
            all(entry).firstOrNull { ready -> ready.look(entry).let { it.style == look.style && entry.parts.all { p -> it.shows(p) == look.shows(p) } } }
    }
}

/** D260: every kind's look in one JSON map, `{kindId: {style, content}}`, Prefs "waqar.widget.styles.v1". */
object WidgetStyles {
    const val KEY = "waqar.widget.styles.v1"
    private val json = Json { ignoreUnknownKeys = true; encodeDefaults = true; coerceInputValues = true }

    /** Each kind on its own: a damaged one is left out, the others are kept. Not JSON at all → nothing saved. */
    fun parse(text: String): Map<String, WidgetLook> {
        if (text.isBlank()) return emptyMap()
        val all = runCatching { json.parseToJsonElement(text) }.getOrNull() as? JsonObject ?: return emptyMap()
        return buildMap {
            for ((id, value) in all) {
                if (WidgetCatalog.of(id) == null) continue
                val look = runCatching { json.decodeFromJsonElement(WidgetLook.serializer(), withBorderWidth(value)) }.getOrNull() ?: continue
                put(id, onPhoto(id, look).let { it.copy(style = it.style.checked()) })
            }
        }
    }

    /**
     * D293: «آية اليوم» is on a photo now. A look saved before that keeps the ground the person chose, and WAQAR's own drawing
     * of then, which they had changed, is the frame.
     */
    private fun onPhoto(id: String, look: WidgetLook): WidgetLook = if (id != WidgetCatalog.VERSE || "photo" in look.content) look else
        look.copy(style = if (look.isWaqars) look.style.copy(base = "styled", bg = if (look.style.bg == "waqar") "frame" else look.style.bg) else look.style, content = look.content + ("photo" to false))

    /**
     * «سمك الإطار» as a whole number of points: an old `"border": true` with no `bw` is 1, anything else that is
     * not a number is 0, and a number is rounded and clamped to 0…6. The old `border` is never written again.
     */
    private fun withBorderWidth(look: JsonElement): JsonElement {
        val obj = look as? JsonObject ?: return look
        val style = obj["style"] as? JsonObject ?: return look
        val saved = style["bw"]
        val number = (saved as? JsonPrimitive)?.takeIf { !it.isString }?.doubleOrNull
        val bw = when {
            saved == null -> if ((style["border"] as? JsonPrimitive)?.booleanOrNull == true) 1 else 0
            number == null || number.isNaN() -> 0
            else -> number.coerceIn(0.0, WidgetStyle.BORDER.last.toDouble()).roundToInt()
        }
        return JsonObject(obj + ("style" to JsonObject(style - "border" + ("bw" to JsonPrimitive(bw)))))
    }

    fun encode(looks: Map<String, WidgetLook>): String = json.encodeToString(looks)

    /** The saved map with [id]'s look replaced. */
    fun with(text: String, id: String, look: WidgetLook): String = encode(parse(text) + (id to if (id == WidgetCatalog.VERSE && "photo" !in look.content) look.with("photo", true) else look))

    /** The saved map without [id]: nothing saved for it. */
    fun without(text: String, id: String): String = parse(text).let { if (id in it) encode(it - id) else text }
}

/** D260: «تراجع», the last [limit] looks; a whole drag counts once. Cleared each time the editor opens. */
class UndoHistory<T>(private val limit: Int = 50) {
    private val past = ArrayDeque<T>()
    private var current: T? = null

    val canUndo: Boolean get() = past.isNotEmpty()

    /** Starts again from [state], with nothing to undo. */
    fun reset(state: T) { past.clear(); current = state }

    /** [state] is now on screen; the one before it can be undone. */
    fun record(state: T) {
        val before = current
        if (before != null && before != state) {
            past.addLast(before)
            if (past.size > limit) past.removeFirst()
        }
        current = state
    }

    /** The look before the last change, or null when there is none. */
    fun undo(): T? {
        val back = past.removeLastOrNull() ?: return null
        current = back
        return back
    }
}
