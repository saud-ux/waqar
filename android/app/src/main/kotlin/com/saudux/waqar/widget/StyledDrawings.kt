package com.saudux.waqar.widget

import android.graphics.RectF
import android.graphics.Typeface
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.NearMe
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.SkyClock
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.WidgetDay
import com.saudux.waqar.core.WidgetEntry
import com.saudux.waqar.core.WidgetLook
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.WidgetStyle
import com.saudux.waqar.core.tr
import java.time.Instant
import java.time.ZoneId
import kotlin.math.roundToInt

/**
 * D260: the eight prayer widgets in the look chosen in «الويدجت», laid out as the approved design (SPEC-ALL §3,
 * §4.9) with the real times. Only a kind with a saved look comes here; one without is drawn by [WidgetDrawing] as
 * before. Each part that «المحتوى» can hide is left out when it is off, and its place is kept for the editor.
 * Android draws widgets as pictures: a clear ground is real transparency, and nothing can blur the wallpaper.
 */
internal class StyledDrawing(
    private val entry: WidgetEntry, private val look: WidgetLook, private val snapshot: WidgetSnapshot?, private val now: Instant,
    private val dark: Boolean, private val wide: Boolean, private val p: WidgetPainter, private val fonts: WidgetFonts,
) {
    private val s = look.style
    private val next = snapshot?.next(now)
    private val previous = snapshot?.previous(now)
    private val today = snapshot?.today(now)
    private val zone = snapshot?.zone
    private val city = snapshot?.city
    /** «حجم الكلام». */
    private val k = s.size / 100f
    private val pad = 13f
    private val left = pad
    private val right = p.w - pad
    private val bottom = p.h - pad

    private val waited: Float? = if (next == null || previous == null) null else {
        val start = previous.time.toEpochMilli()
        ((now.toEpochMilli() - start).toFloat() / (next.time.toEpochMilli() - start)).coerceIn(0f, 1f)
    }

    // The design's colours (`shell()`): the text is dark only when asked, or on a light colour that can be seen.
    private val darkText = when (s.txt) {
        "d" -> true
        "w" -> false
        else -> s.bg == "solid" && s.op > 50 && WidgetStyle.luminance(s.solid) > 0.55
    }
    private val ink = if (darkText) rgb(0x1E2A25) else rgb(0xFFFFFF)
    private val quiet = if (darkText) rgb(0x1E2A25, 0.68f) else rgb(0xFFFFFF, 0.74f)
    private val cellColor = if (darkText) rgb(0xFFFFFF, 0.4f) else rgb(0xFFFFFF, 0.12f)
    private val lineColor = if (darkText) rgb(0x1E2A25, 0.2f) else rgb(0xFFFFFF, 0.26f)
    private val pillColor = if (darkText) rgb(0x1E2A25, 0.1f) else rgb(0, 0.22f)
    private val accent = color(s.acc)
    private val onAccent = if (WidgetStyle.luminance(s.acc) > 0.5) rgb(0x2A2A22) else rgb(0xFFFFFF)
    private val mark = color(s.markColor)
    private val onMark = if (WidgetStyle.luminance(s.markColor) > 0.5) rgb(0x2A2A22) else rgb(0xFFFFFF)
    private val shadowed = s.tsh == "on" ||
        (s.tsh == "auto" && (s.bg == "clear" || (s.bg in setOf("tint", "glass") && s.op < 30) || s.op < 20))
    private val glow: Int? = if (!shadowed) null else if (darkText) rgb(0xFFFFFF, 0.6f) else rgb(0, 0.5f)

    // «الخط»: «وقار» is Kufi headings over Plex, «بسيط» the phone's own face, «كوفي» Kufi throughout.
    private val headFace: Typeface by lazy { if (s.font == "plex") Typeface.DEFAULT_BOLD else fonts.kufi }
    private val bodyFace: Typeface by lazy { when (s.font) { "kufi" -> fonts.kufi; "plex" -> Typeface.DEFAULT; else -> fonts.plex } }

    private fun color(hex: String, alpha: Float = 1f) = rgb(hex.removePrefix("#").toIntOrNull(16) ?: 0, alpha)

    private fun on(part: String) = look.drawn(entry, part)

    fun draw(): WidgetPicture {
        ground()
        when (entry.id) {
            "next" -> nextPrayer()
            "ring" -> ring()
            "approved" -> approved()
            "times" -> prayerTimes()
            "list" -> prayerList()
            "tidy" -> prayerTidy()
            "count" -> prayerCount()
            "summary" -> summary()
        }
        return p.finish()
    }

    // The shell

    /** «الخلفية» at «قوة الخلفية», and «إطار رفيع» where it shows. The corners are the picture's own (drawWidget). */
    private fun ground() {
        val alpha = s.op / 100f
        when (s.bg) {
            "clear" -> Unit
            "sky" -> {
                val layer = p.canvas.saveLayerAlpha(p.all, (alpha * 255).roundToInt())
                if (entry.id == "ring") p.ringSky(if (zone != null) SkyClock.of(now, today, zone) else null, next?.prayer) else p.prayerSky(next?.prayer, dark)
                p.canvas.restoreToCount(layer)
            }
            "tint" -> p.canvas.drawRect(p.all, p.fill(if (darkText) rgb(0xFFFFFF, alpha * 0.8f) else rgb(0x0A1018, alpha * 0.8f)))
            "glass" -> p.canvas.drawRect(p.all, p.fill(rgb(0xFFFFFF, alpha * 0.55f)))
            else -> p.canvas.drawRect(p.all, p.fill(color(s.solid, alpha)))
        }
        if (s.border && s.showsBorder) {
            val r = s.radius.toFloat()
            p.canvas.drawRoundRect(RectF(0.5f, 0.5f, p.w - 0.5f, p.h - 0.5f), r, r, p.line(lineColor, 1f))
        }
    }

    /** One line in the chosen face, size and colour, with the text shadow when it is on. */
    private fun text(
        value: String, l: Float, r: Float, top: Float, size: Float, color: Int = ink, head: Boolean = false, bold: Boolean = false,
        align: Align = Align.RIGHT, min: Float = 0.7f, plain: Boolean = false,
    ): RectF {
        val face = if (head) headFace else bodyFace
        // Kufi and the phone's bold are bold already; Plex is made bold as in every widget.
        val shown = if (bold && face == Typeface.DEFAULT) Typeface.DEFAULT_BOLD else face
        return p.line(value, l, r, top, size * k, color, bold = bold && face == fonts.plex, align = align, min = min, face = shown, glow = if (plain) null else glow)
    }

    private fun width(value: String, size: Float, bold: Boolean = false) = p.widthOf(value, size * k, bold, bodyFace)
    private fun high(size: Float) = size * k * 1.2f

    /** Room for running digits up to «0:00:00». */
    private fun digitsWidth(size: Float) = p.widthOf("0:00:00", size * k, bold = true) * 1.15f

    /** «الأرقام» and «الساعة», for this widget's own times only. */
    private fun digits(text: String) = if (s.dig == "ar") Arabic.indicDigits(text) else text
    private fun clock(at: Instant): String = zone?.let { digits(if (s.h24 == "24") Arabic.clock24(at, it) else Arabic.time(at, it)) } ?: "—"

    /** Android runs these digits itself, in its own face. */
    private fun countdown(at: Instant, box: RectF, size: Float, color: Int = ink, align: Align = Align.CENTER) = p.live(at, now, box, size * k, color, align)

    private fun inset(box: RectF, by: Float) = RectF(box.left + by, box.top + by, box.right - by, box.bottom - by)

    /**
     * A box of «الأجزاء اللي داخلها» (fill, line or none), with the coming prayer's mark in «شكل تمييزها». [sky] is the
     * prayer's own time of day («تدرّج وقت كل صلاة»). Returns the colour of the words inside it.
     */
    private fun cell(box: RectF, marked: Boolean = false, sky: IntArray? = null): Int {
        val r = s.radius * 0.5f
        val filledMark = marked && s.mks == "fill" && s.parts != "none"
        when {
            filledMark -> p.canvas.drawRoundRect(box, r, r, p.fill(mark))
            s.parts == "fill" -> p.canvas.drawRoundRect(box, r, r, if (sky != null) p.vertical(box, sky) else p.fill(cellColor))
            s.parts == "line" -> p.canvas.drawRoundRect(inset(box, 0.5f), r, r, p.line(lineColor, 1f))
        }
        if (marked && !filledMark && s.parts != "none") {
            val width = if (s.mks == "thick") 3.5f else 2f
            p.canvas.drawRoundRect(inset(box, width / 2), r, r, p.line(mark, width))
        }
        return when {
            filledMark -> onMark
            marked && s.parts == "none" -> mark
            sky != null && s.parts == "fill" -> rgb(0xFFFFFF)
            else -> ink
        }
    }

    private fun pill(box: RectF) {
        when (s.parts) {
            "fill" -> p.capsule(box, p.fill(pillColor))
            "line" -> p.capsule(inset(box, 0.5f), p.line(lineColor, 1f))
        }
    }

    /** The accent button: filled, outlined, or its word alone. */
    private fun go(label: String, l: Float, bottom: Float, size: Float): RectF {
        val padX = if (s.parts == "none") 0f else 10f
        val box = RectF(l, bottom - high(size) - 8, l + width(label, size, bold = true) + padX * 2 + 2, bottom)
        val words = when (s.parts) {
            "fill" -> { p.capsule(box, p.fill(accent)); onAccent }
            "line" -> { p.capsule(inset(box, 0.75f), p.line(accent, 1.5f)); accent }
            else -> accent
        }
        text(label, box.left, box.right, box.top + 4, size, words, bold = true, align = Align.CENTER, plain = s.parts == "fill")
        return box
    }

    /** From the last adhan to the next, filling from the right in «لون التمييز». */
    private fun bar(box: RectF) {
        when (s.parts) {
            "fill" -> p.capsule(box, p.fill(lineColor))
            "line" -> p.capsule(box, p.line(lineColor, 1f))
        }
        waited?.let { p.capsule(RectF(box.right - maxOf(box.height(), box.width() * it), box.top, box.right, box.bottom), p.fill(accent)) }
    }

    /** The title at the right; at the left the city, then the Hijri day. Returns where the content starts. */
    private fun header(title: String, hijri: Boolean = true): Float {
        val size = 11.5f
        p.say(title)
        val roomy = on("city") || (hijri && on("hijri"))
        var end = right
        if (on("title")) {
            val box = text(title, if (roomy) left + (right - left) * 0.42f else left, right, pad, size, head = true)
            p.part("title", box)
            end = box.left - 8
        }
        var x = left
        val name = city
        if (on("city") && name != null) {
            val box = text(name, left, minOf(end - 16, left + 130), pad + 1, 10.5f, quiet, align = Align.LEFT, min = 0.6f)
            p.icon(Icons.Rounded.NearMe, box.right + 7 * k, box.centerY(), 11f * k, quiet)
            p.part("city", RectF(box.left, box.top, box.right + 13 * k, box.bottom))
            x = box.right + 13 * k + 6
        }
        if (hijri && on("hijri") && x < end - 10) {
            val day = HijriDay(now.atZone(zone ?: ZoneId.systemDefault()).toLocalDate())
            val words = "${day.day} ${day.monthName}"
            p.part("hijri", text(words, x, end, pad + 1, 10.5f, quiet, align = Align.LEFT, min = 0.6f))
            p.say(words)
        }
        return pad + high(size) + 7
    }

    private fun stale(top: Float) {
        val title = tr("المواقيت غير محدّثة")
        val hint = tr("افتح وقار لتحديد مدينتك وتحديث المواقيت.")
        p.say(title); p.say(hint)
        text(title, left, right, top, 14f, head = true)
        p.paragraph(hint, left, right, top + high(14f) + 4, 11.5f * k, quiet)
    }

    private fun sayNext() {
        next?.let { p.say(listOfNotNull(tr("الصلاة القادمة: {}", it.prayer.title), clock(it.time), city).joinToString(tr("، "))) }
    }

    /** The six times in order with sunrise after Fajr, unless «الشروق» is off; sunrise is null. */
    private fun dayTimes(day: WidgetDay): List<Pair<Prayer?, Instant>> = buildList {
        day.moments.forEachIndexed { i, moment ->
            add(moment.prayer to moment.time)
            if (i == 0 && on("sun")) day.sunrise?.let { add(null to Instant.ofEpochMilli(it)) }
        }
    }

    private fun nameOf(prayer: Prayer?) = prayer?.title ?: tr("الشروق")

    /** A passed time at the design's .45, when «الصلوات اللي راحت تبهت» is on. Returns the layer to restore. */
    private fun faded(box: RectF, at: Instant, coming: Boolean): Int =
        if (!coming && at < now && on("fade")) { p.part("fade", box, tappable = false); p.canvas.saveLayerAlpha(box, 115) } else p.canvas.save()

    /** «تدرّج وقت كل صلاة», on filled boxes only. */
    private fun columnSky(prayer: Prayer?): IntArray? {
        if (s.cg != "sky" || s.parts != "fill") return null
        val (top, bottom) = when (prayer) {
            Prayer.FAJR -> 0x262A4E to 0x6A5478
            null -> 0x463C66 to 0xA08476
            Prayer.DHUHR -> 0x2F4F7C to 0x5C7499
            Prayer.ASR -> 0x34507A to 0x80765E
            Prayer.MAGHRIB -> 0x4A3758 to 0xA0705A
            Prayer.ISHA -> 0x262B50 to 0x5E4C70
        }
        return intArrayOf(rgb(top, 0.92f), rgb(bottom, 0.92f))
    }

    /** The day as columns of boxes from the right: icon, name, time, and the countdown in the coming one. [skip] leaves one out. */
    private fun columns(day: WidgetDay, top: Float, floor: Float, skip: Instant? = null) {
        val list = dayTimes(day).filter { it.second != skip }
        if (list.isEmpty()) return
        val gap = 4f
        val width = (right - left - gap * (list.size - 1)) / list.size
        val counts = on("cd") && list.any { it.second == next?.time }
        val icon = 15f * k
        val heights = listOfNotNull(
            if (on("icons")) icon + 3 else null, if (on("pnames")) high(11f) + 1 else null,
            if (on("ptimes")) high(10.5f) + 1 else null, if (counts) high(9.5f) + 7 else null,
        )
        val start = top + (floor - top - heights.sum()) / 2
        for ((i, time) in list.withIndex()) {
            val (prayer, at) = time
            p.say("${nameOf(prayer)} ${clock(at)}")
            val coming = at == next?.time
            val box = RectF(right - (width + gap) * i - width, top, right - (width + gap) * i, floor)
            if (prayer == null) p.part("sun", box, tappable = false)
            val layer = faded(box, at, coming)
            val marked = coming && on("mark")
            if (marked) p.part("mark", box, tappable = false)
            val words = cell(box, marked, columnSky(prayer))
            var y = start
            if (on("icons")) {
                p.icon(skyOf(prayer ?: Prayer.MAGHRIB).icon, box.centerX(), y + icon / 2, icon, words)
                p.part("icons", RectF(box.centerX() - icon / 2, y, box.centerX() + icon / 2, y + icon))
                y += icon + 3
            }
            if (on("pnames")) {
                p.part("pnames", text(nameOf(prayer), box.left + 2, box.right - 2, y, 11f, words, head = true, align = Align.CENTER, min = 0.55f))
                y += high(11f) + 1
            }
            if (on("ptimes")) {
                p.part("ptimes", text(clock(at), box.left + 2, box.right - 2, y, 10.5f, words, bold = true, align = Align.CENTER, min = 0.5f))
                y += high(10.5f) + 1
            }
            if (coming && counts) {
                val box2 = RectF(box.left + 3, y + 2, box.right - 3, y + 2 + high(9.5f) + 4)
                pill(box2)
                countdown(at, inset(box2, 2f), 9.5f, words)
                p.part("cd", box2)
            }
            p.canvas.restoreToCount(layer)
        }
    }

    // The eight widgets

    /** «الصلاة القادمة»: its icon, then from the bottom the countdown, the time and the name. */
    private fun nextPrayer() {
        val top = header(tr("الصلاة القادمة"), hijri = false)
        val coming = next ?: return stale(top)
        sayNext()
        if (on("icon")) {
            val size = 20f * k
            p.icon(skyOf(coming.prayer).icon, right - size / 2, top + size / 2, size, ink)
            p.part("icon", RectF(right - size, top, right, top + size))
        }
        var y = bottom
        if (on("cd")) {
            val size = 11.5f
            val inner = if (s.parts == "none") 0f else 9f
            val word = tr("باقي")
            val wordWidth = if (on("left")) width(word, size) + 5 else 0f
            val box = RectF(maxOf(left, right - wordWidth - digitsWidth(size) - inner * 2), y - high(size) - 8, right, y)
            pill(box)
            if (on("left")) text(word, box.right - inner - wordWidth, box.right - inner, box.top + 4, size)
            countdown(coming.time, RectF(box.left + inner, box.top, box.right - inner - wordWidth, box.bottom), size, ink, Align.RIGHT)
            p.part("cd", box)
            y = box.top - 6
        }
        if (on("time")) {
            val box = text(clock(coming.time), left, right, y - high(12.5f), 12.5f, quiet, bold = true)
            p.part("time", box)
            y = box.top - 1
        }
        if (on("name")) p.part("name", text(coming.prayer.title, left, right, y - high(26f), 26f, head = true))
    }

    /** «حلقة الصلاة القادمة»: the wait in a ring of «لون التمييز», the prayer and its countdown inside. */
    private fun ring() {
        val x = p.w / 2
        val y = p.h / 2
        val coming = next
        if (coming == null) {
            val hint = tr("افتح وقار لتحديد مدينتك وتحديث المواقيت.")
            p.paragraph(hint, left, right, y - 12, 12f * k, ink, Align.CENTER)
            p.say(hint)
            return
        }
        sayNext()
        val size = minOf(p.w, p.h) * 0.72f
        if (on("ring")) {
            val stroke = 7f
            val r = (size - stroke) / 2
            if (s.parts != "none") p.canvas.drawCircle(x, y, r, p.line(lineColor, stroke))
            waited?.let { p.canvas.drawArc(x - r, y - r, x + r, y + r, -90f, 360 * it, false, p.line(accent, stroke, round = true)) }
            p.part("ring", RectF(x - size / 2, y - size / 2, x + size / 2, y + size / 2))
        }
        val inner = size * 0.36f
        val heights = listOfNotNull(if (on("label")) high(10.5f) else null, if (on("name")) high(22f) else null, if (on("cd")) high(12f) + 2 else null)
        var top = y - heights.sum() / 2
        if (on("label")) { p.part("label", text(tr("القادمة"), x - inner, x + inner, top, 10.5f, quiet, align = Align.CENTER)); top += high(10.5f) }
        if (on("name")) { p.part("name", text(coming.prayer.title, x - inner, x + inner, top, 22f, head = true, align = Align.CENTER)); top += high(22f) }
        if (on("cd")) {
            val box = RectF(x - inner, top, x + inner, top + high(12f) + 2)
            countdown(coming.time, box, 12f)
            p.part("cd", box)
        }
    }

    /** «الصلاة القادمة — التصميم المعتمد»: the prayer, its time and what is left, with the three after it as boxes. */
    private fun approved() {
        val top = header(tr("القادمة"), hijri = false)
        val coming = next
        if (coming == null || today == null) return stale(top)
        sayNext()
        val after = snapshot!!.days.flatMap { it.moments }.filter { it.time > coming.time }.sortedBy { it.time }.take(3)
        // The medium size has the boxes in the left half, side by side.
        val textLeft = if (wide && on("rest")) p.w / 2 + 6 else left
        var y = top
        if (on("name")) { val box = text(coming.prayer.title, textLeft, right, y, if (wide) 30f else 24f, head = true); p.part("name", box); y = box.bottom }
        if (on("time")) { val box = text(clock(coming.time), textLeft, right, y, if (wide) 19f else 17f, bold = true); p.part("time", box); y = box.bottom + 2 }
        if (on("cd")) {
            val size = 11.5f
            val word = tr("باقي")
            val said = text(word, right - width(word, size) - 1, right, y, size, quiet)
            val box = RectF(maxOf(textLeft, said.left - 4 - digitsWidth(size)), y, said.left - 4, y + high(size) + 2)
            countdown(coming.time, box, size, ink, Align.RIGHT)
            p.part("cd", RectF(box.left, box.top, said.right, box.bottom))
        }
        if (!on("rest") || after.isEmpty()) return
        val gap = 5f
        val area = if (wide) RectF(left, top, p.w / 2 - 6, bottom) else RectF(left, bottom - high(10.5f) - 12, right, bottom)
        val width = (area.width() - gap * (after.size - 1)) / after.size
        for ((i, moment) in after.withIndex()) {
            val box = RectF(area.right - (width + gap) * i - width, area.top, area.right - (width + gap) * i, area.bottom)
            val words = cell(box)
            p.say("${moment.prayer.title} ${clock(moment.time)}")
            if (wide) {
                text(moment.prayer.title, box.left + 2, box.right - 2, box.centerY() - high(12f), 12f, words, head = true, align = Align.CENTER, min = 0.55f)
                text(clock(moment.time), box.left + 2, box.right - 2, box.centerY() + 2, 11f, words, bold = true, align = Align.CENTER, min = 0.5f)
            } else text(moment.prayer.title, box.left + 2, box.right - 2, box.centerY() - high(10.5f) / 2, 10.5f, words, head = true, align = Align.CENTER, min = 0.55f)
        }
        p.part("rest", area)
    }

    /** «مواقيت الصلاة»: the six as columns. */
    private fun prayerTimes() {
        val top = header(tr("مواقيت الصلاة"))
        val day = today ?: return stale(top)
        sayNext()
        columns(day, top, bottom)
    }

    /** «قائمة الصلوات»: one row each; the coming one is larger, in a box with its mark, with what is left. */
    private fun prayerList() {
        val top = header(tr("مواقيت الصلاة"))
        val day = today ?: return stale(top)
        sayNext()
        val list = dayTimes(day)
        val big = 1.6f
        val unit = (bottom - top) / (list.size - 1 + if (list.any { it.second == next?.time }) big else 1f)
        var y = top
        for ((prayer, at) in list) {
            val coming = at == next?.time
            val box = RectF(left, y, right, y + if (coming) unit * big else unit)
            y = box.bottom
            p.say("${nameOf(prayer)} ${clock(at)}")
            if (prayer == null) p.part("sun", box, tappable = false)
            val layer = faded(box, at, coming)
            val marked = coming && on("mark")
            val words = if (marked) { p.part("mark", box, tappable = false); cell(inset(box, 1f), marked = true) } else ink
            val size = if (coming) 17f else 12.5f
            val counts = coming && on("cd")
            val middle = box.centerY()
            if (on("pnames")) p.part("pnames", text(nameOf(prayer), box.left + box.width() * 0.45f, box.right - 10, middle - high(size) / 2, size, words, head = true))
            val timeSize = if (coming) 16f else 12.5f
            val timeTop = if (counts) middle - high(timeSize) - 1 else middle - high(timeSize) / 2
            if (on("ptimes")) p.part("ptimes", text(clock(at), box.left + 10, box.left + box.width() * 0.5f, timeTop, timeSize, words, head = true, align = Align.LEFT))
            if (counts) {
                val small = 10.5f
                val digits = RectF(box.left + 10, middle + 1, box.left + 10 + digitsWidth(small), middle + 1 + high(small) + 1)
                countdown(at, digits, small, words, Align.LEFT)
                val said = text(tr("باقي"), digits.right + 3, box.left + box.width() * 0.45f, middle + 1, small, words.faded(0.74f), align = Align.LEFT)
                p.part("cd", RectF(digits.left, digits.top, said.right, digits.bottom))
            }
            p.canvas.restoreToCount(layer)
        }
    }

    /** «مواقيت اليوم — مرتّبة»: the coming prayer in its box with a bar that fills; the others below as columns. */
    private fun prayerTidy() {
        val top = header(tr("مواقيت اليوم"))
        val day = today
        val coming = next
        if (day == null || coming == null) return stale(top)
        sayNext()
        val inner = 10f
        val box = RectF(left, top, right, top + inner * 2 + maxOf(high(10.5f) + high(22f), high(16f) + 2 + high(11.5f) + 2))
        val words = if (on("box")) cell(box) else ink
        p.part("box", box, tappable = false)
        var ry = box.top + inner
        if (on("label")) { val b = text(tr("القادمة"), box.centerX(), box.right - inner, ry, 10.5f, words.faded(0.74f)); p.part("label", b); ry = b.bottom }
        if (on("name")) p.part("name", text(coming.prayer.title, box.centerX(), box.right - inner, ry, 22f, words, head = true))
        var ly = box.top + inner
        if (on("time")) { val b = text(clock(coming.time), box.left + inner, box.centerX(), ly, 16f, words, bold = true, align = Align.LEFT); p.part("time", b); ly = b.bottom + 2 }
        if (on("cd")) {
            val size = 11.5f
            val digits = RectF(box.left + inner, ly, box.left + inner + digitsWidth(size), ly + high(size) + 2)
            countdown(coming.time, digits, size, words, Align.LEFT)
            val said = text(tr("باقي"), digits.right + 3, box.centerX(), ly, size, words.faded(0.74f), align = Align.LEFT)
            p.part("cd", RectF(digits.left, digits.top, said.right, digits.bottom))
        }
        var y = box.bottom + 9
        if (on("bar")) {
            bar(RectF(left, y, right, y + 4))
            p.part("bar", RectF(left, y - 5, right, y + 9))
            y += 13
        }
        if (on("others")) {
            columns(day, y, bottom, skip = coming.time)
            p.part("others", RectF(left, y, right, bottom))
        }
    }

    /** «العدّ للصلاة القادمة»: what is left in large digits beside the prayer; the six below in two columns. */
    private fun prayerCount() {
        val top = header(tr("العدّ للصلاة"))
        val day = today
        val coming = next
        if (day == null || coming == null) return stale(top)
        sayNext()
        var ry = top + 2
        if (on("label")) { val b = text(tr("باقي على"), p.w / 2, right, ry, 12f, quiet); p.part("label", b); ry = b.bottom }
        if (on("name")) { val b = text(coming.prayer.title, p.w / 2, right, ry, 24f, head = true); p.part("name", b); ry = b.bottom }
        var y = maxOf(ry, top + 2)
        if (on("cd")) {
            val box = RectF(left, top, p.w / 2 + 8, top + 44f * k * 1.2f)
            countdown(coming.time, box, 40f, ink, Align.LEFT)
            p.part("cd", box)
            y = maxOf(y, box.bottom)
        }
        if (!on("table")) return
        y += 10
        val list = dayTimes(day)
        val gap = 7f
        val width = (right - left - gap) / 2
        val rows = (list.size + 1) / 2
        val height = (bottom - y - gap * (rows - 1)) / rows
        for ((i, time) in list.withIndex()) {
            val (prayer, at) = time
            val end = right - (i % 2) * (width + gap)
            val box = RectF(end - width, y + (i / 2) * (height + gap), end, y + (i / 2) * (height + gap) + height)
            val coming2 = at == coming.time
            p.say("${nameOf(prayer)} ${clock(at)}")
            if (prayer == null) p.part("sun", box, tappable = false)
            val layer = faded(box, at, coming2)
            val marked = coming2 && on("mark")
            if (marked) p.part("mark", box, tappable = false)
            val words = cell(box, marked)
            val middle = box.centerY() - high(14f) / 2
            if (on("pnames")) p.part("pnames", text(nameOf(prayer), box.centerX() - 6, box.right - 10, middle, 14f, words, head = true))
            if (on("ptimes")) p.part("ptimes", text(clock(at), box.left + 10, box.centerX() + 6, middle, 14f, words, bold = true, align = Align.LEFT))
            p.canvas.restoreToCount(layer)
        }
        p.part("table", RectF(left, y, right, bottom))
    }

    /** «ملخص اليوم»: the coming prayer with its bar, the six small, then the last ayah read and the adhkar. */
    private fun summary() {
        val top = header(tr("ملخص اليوم"))
        var y = top
        val coming = next
        if (coming != null) {
            sayNext()
            val split = p.w * 0.45f
            var ry = y
            if (on("label")) { val b = text(tr("الصلاة القادمة"), split, right, ry, 10.5f, quiet); p.part("label", b); ry = b.bottom }
            var nameLeft = right
            if (on("name")) { val b = text(coming.prayer.title, split, right, ry, 22f, head = true); p.part("name", b); nameLeft = b.left - 6 }
            if (on("time")) p.part("time", text(clock(coming.time), split, nameLeft, ry + (if (on("name")) high(22f) - high(13f) - 2 else 0f), 13f, quiet, bold = true))
            ry += if (on("name")) high(22f) else high(13f)
            if (on("cd")) {
                val box = RectF(left, y + 2, split - 6, y + 2 + high(26f))
                countdown(coming.time, box, 24f, ink, Align.LEFT)
                p.part("cd", box)
                ry = maxOf(ry, box.bottom)
            }
            y = ry + 7
            if (on("bar")) {
                bar(RectF(left, y, right, y + 4))
                p.part("bar", RectF(left, y - 5, right, y + 9))
                y += 14
            }
        }
        val day = today
        if (day == null) { stale(y); y += 60 }
        else if (on("mini")) {
            val list = dayTimes(day)
            val gap = 4f
            val width = (right - left - gap * (list.size - 1)) / list.size
            val height = high(9.5f) + high(11f) + 12
            for ((i, time) in list.withIndex()) {
                val (prayer, at) = time
                val box = RectF(right - (width + gap) * i - width, y, right - (width + gap) * i, y + height)
                val coming2 = at == coming?.time
                p.say("${nameOf(prayer)} ${clock(at)}")
                if (prayer == null) p.part("sun", box, tappable = false)
                val layer = faded(box, at, coming2)
                val marked = coming2 && on("mark")
                if (marked) p.part("mark", box, tappable = false)
                val words = cell(box, marked)
                text(nameOf(prayer), box.left + 2, box.right - 2, box.top + 5, 9.5f, words, head = true, align = Align.CENTER, min = 0.55f)
                text(clock(at), box.left + 2, box.right - 2, box.top + 6 + high(9.5f), 11f, words, bold = true, align = Align.CENTER, min = 0.5f)
                p.canvas.restoreToCount(layer)
            }
            p.part("mini", RectF(left, y, right, y + height))
            y += height + 8
        }
        val showsVerse = on("verse")
        val showsDhikr = on("dhikr")
        if (!showsVerse && !showsDhikr) return
        val rowTop = maxOf(y, bottom - 112f)
        val split = left + (right - left) * 0.42f
        if (showsVerse) verseCard(RectF(if (showsDhikr) split + 6 else left, rowTop, right, bottom))
        if (showsDhikr) adhkarCard(RectF(left, rowTop, if (showsVerse) split else right, bottom))
    }

    /** «آخر آية وقفت عندها», in the mushaf's face whatever «الخط» is. */
    private fun verseCard(box: RectF) {
        val words = cell(box)
        val l = box.left + 10
        val r = box.right - 10
        val page = snapshot?.quranPage
        val place = if (page == null) tr("القرآن") else tr("وقفت عند · {}", listOfNotNull(snapshot.quranSurah, "$page").joinToString(" "))
        text(place, l, r, box.top + 9, 10f, words.faded(0.8f), bold = true)
        val stored = snapshot?.quranAyahText
        val ayah = stored?.let { t -> t.lastIndexOf('\u06DD').let { if (it < 0) t else t.substring(0, it) }.trim { it.isWhitespace() || it == '\u2060' } }
        when {
            page == null -> p.paragraph(tr("افتح القرآن لتبدأ وردك."), l, r, box.top + 28, 12f * k, words)
            !ayah.isNullOrEmpty() -> p.opening(ayah, l, r, box.top + 26, 15f, words, 1f)
            else -> snapshot.quranSurah?.let { p.line(tr("سورة {}", it), l, r, box.top + 28, 17f, words, min = 0.8f, mushaf = true) }
        }
        p.part("verse", box)
        p.tap(DeepLink.QuranResume, if (page == null) tr("{}، ابدأ", place) else tr("{}، تابع", place), box)
        p.say(place)
    }

    /** «الأذكار» of the moment, with «ابدأ». */
    private fun adhkarCard(box: RectF) {
        val words = cell(box)
        val moment = AdhkarMoment.at(now, zone ?: ZoneId.systemDefault())
        val l = box.left + 10
        val r = box.right - 10
        text(tr("الأذكار"), l, r, box.top + 9, 10f, words.faded(0.8f), bold = true)
        text(moment.title, l, r, box.top + 9 + high(10f) + 4, 15f, words, head = true, min = 0.6f)
        if (on("btn")) p.part("btn", go(tr("ابدأ"), l, box.bottom - 9, 11f))
        p.part("dhikr", box)
        p.tap(DeepLink.Tab(WaqarTab.ADHKAR), tr("{}، ابدأ", moment.title), box)
        p.say(moment.title)
    }
}
