package com.saudux.waqar.widget

import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.NearMe
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.SkyClock
import com.saudux.waqar.core.TimedAdhkar
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.WidgetAdhkarCount
import com.saudux.waqar.core.WidgetCatalog
import com.saudux.waqar.core.WidgetDay
import com.saudux.waqar.core.WidgetEntry
import com.saudux.waqar.core.WidgetLook
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.WidgetStyle
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import java.time.Instant
import java.time.ZoneId
import kotlin.math.roundToInt

/**
 * D260: the 21 widgets in the look chosen in «الويدجت», laid out as the approved design (SPEC-ALL §3, §4.9) with
 * the real times, texts and recitation: the eight prayer widgets since phase 1, the other thirteen since phase 2.
 * Only a kind with a saved look comes here; one without is drawn by [WidgetDrawing] as before. Each part that
 * «المحتوى» can hide is left out when it is off, with its button, and its place is kept for the editor.
 * Android draws widgets as pictures: a clear ground is real transparency, and nothing can blur the wallpaper.
 */
internal class StyledDrawing(
    private val entry: WidgetEntry, private val look: WidgetLook, private val snapshot: WidgetSnapshot?, private val now: Instant,
    private val dark: Boolean, private val wide: Boolean, private val p: WidgetPainter, private val fonts: WidgetFonts,
    private val extras: WidgetExtras = WidgetExtras(), private val name: NameOfDay? = null,
    private val daily: DayWords? = null,
) {
    private val s = look.style
    private val next = snapshot?.next(now)
    private val previous = snapshot?.previous(now)
    private val today = snapshot?.today(now)
    private val zone = snapshot?.zone
    private val city = snapshot?.city
    /** «حجم النص». */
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
        else -> s.bg == "frame" || s.bg == "solid" && s.op > 50 && WidgetStyle.luminance(s.solid) > 0.55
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
    /** Adhkar and duas are Arabic in every language. */
    private val arabicHead: Typeface by lazy { if (s.font == "plex") Typeface.DEFAULT_BOLD else fonts.kufiFile }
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
            "resume" -> resumeQuran()
            "khatma" -> khatma()
            WidgetCatalog.VERSE -> dailyVerse()
            WidgetCatalog.HADITH -> dailyHadith()
            "wird" -> dailyWird()
            "adhkar" -> adhkar()
            "acount" -> adhkarCount(large = true)
            "acountm" -> adhkarCount(large = false)
            "dua" -> dailyDua()
            "listen" -> listening()
            "listens" -> listeningSmall()
            "hijri" -> hijriDate()
            "qibla" -> qibla()
            "panel" -> panel()
            WidgetCatalog.NAME -> nameOfDay()
        }
        edge()
        return p.finish()
    }

    // The shell

    /** «الخلفية» at «قوة الخلفية». The corners are the picture's own (drawWidget). */
    private fun ground() {
        val alpha = s.op / 100f
        when (s.bg) {
            "clear" -> Unit
            "frame" -> p.verseFrame()
            "sky" -> {
                val layer = p.canvas.saveLayerAlpha(p.all, (alpha * 255).roundToInt())
                if (entry.id == "ring") p.ringSky(if (zone != null) SkyClock.of(now, today, zone) else null, next?.prayer) else p.prayerSky(next?.prayer, dark)
                p.canvas.restoreToCount(layer)
            }
            "tint" -> p.canvas.drawRect(p.all, p.fill(if (darkText) rgb(0xFFFFFF, alpha * 0.8f) else rgb(0x0A1018, alpha * 0.8f)))
            "glass" -> p.canvas.drawRect(p.all, p.fill(rgb(0xFFFFFF, alpha * 0.55f)))
            else -> p.canvas.drawRect(p.all, p.fill(color(s.solid, alpha)))
        }
    }

    /**
     * «سمك الإطار»: [WidgetStyle.bw] points along the widget's outer edge, in the words' colour at 70%, over
     * everything else. Inset by half its width so the picture's round clip does not cut it, and following the
     * picture's corners («الزوايا», drawWidget). Nothing at 0, so a look without it draws as before.
     */
    private fun edge() {
        if (s.bw <= 0) return
        val half = s.bw / 2f
        val r = (s.radius - half).coerceAtLeast(0f)
        val color = if (darkText) rgb(0x1E2A25, 0.7f) else rgb(0xFFFFFF, 0.7f)
        p.canvas.drawRoundRect(RectF(half, half, p.w - half, p.h - half), r, r, p.line(color, s.bw.toFloat()))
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
     * A box of «الأجزاء التي داخلها» (fill, line or none), with the coming prayer's mark in «شكل تمييزها». [sky] is the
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

    /** From the last adhan to the next (or [done] of something else), filling from the right in «لون التمييز». */
    private fun bar(box: RectF, done: Float? = waited) {
        when (s.parts) {
            "fill" -> p.capsule(box, p.fill(lineColor))
            "line" -> p.capsule(box, p.line(lineColor, 1f))
        }
        done?.let { p.capsule(RectF(box.right - maxOf(box.height(), box.width() * it), box.top, box.right, box.bottom), p.fill(accent)) }
    }

    /**
     * The title at the right; at the left the city, then the Hijri day. Phase 2: the widget's own [extra] at the far
     * left (part id and words, or «شعار وقار» with [logo]). Returns where the content starts.
     */
    private fun header(title: String, hijri: Boolean = true, extra: Pair<String, String>? = null, logo: Boolean = false): Float {
        val size = 11.5f
        p.say(title)
        val shownExtra = extra?.takeIf { on(it.first) }
        val shownLogo = logo && on("logo")
        val roomy = on("city") || (hijri && on("hijri")) || shownExtra != null || shownLogo
        var end = right
        if (on("title")) {
            val box = text(title, if (roomy) left + (right - left) * 0.42f else left, right, pad, size, head = true)
            p.part("title", box)
            end = box.left - 8
        }
        var x = left
        if (shownLogo) {
            val side = 18f * k
            val box = RectF(left, pad + (high(size) - side) / 2, left + side, pad + (high(size) + side) / 2)
            p.canvas.drawRoundRect(box, 6f * k, 6f * k, p.fill(accent))
            p.part("logo", box)
            x = box.right + 6
        }
        if (shownExtra != null) {
            val box = text(shownExtra.second, x, end, pad + 1, 10.5f, quiet, align = Align.LEFT, min = 0.6f)
            p.part(shownExtra.first, box)
            p.say(shownExtra.second)
            x = box.right + 6
        }
        val name = city
        if (on("city") && name != null) {
            val box = text(name, x, minOf(end - 16, x + 130), pad + 1, 10.5f, quiet, align = Align.LEFT, min = 0.6f)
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

    /** A passed time at the design's .45, when «الصلوات التي مضت تخفت» is on. Returns the layer to restore. */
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
            val word = tr("متبقٍّ|ويدجت")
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
            val word = tr("متبقٍّ|ويدجت")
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
                val said = text(tr("متبقٍّ|ويدجت"), digits.right + 3, box.left + box.width() * 0.45f, middle + 1, small, words.faded(0.74f), align = Align.LEFT)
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
            val said = text(tr("متبقٍّ|ويدجت"), digits.right + 3, box.centerX(), ly, size, words.faded(0.74f), align = Align.LEFT)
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
        if (on("label")) { val b = text(tr("بقي على"), p.w / 2, right, ry, 12f, quiet); p.part("label", b); ry = b.bottom }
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
        val place = if (page == null) tr("القرآن") else tr("وقفت عند · {}", listOfNotNull(snapshot.plainSurah, digits("$page")).joinToString(" "))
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

    // Phase 2: the other thirteen

    /** The accent button at the right, where the design's buttons start, standing on [bottom]. */
    private fun goRight(label: String, r: Float, bottom: Float, size: Float = 11f): RectF {
        val padX = if (s.parts == "none") 0f else 10f
        return go(label, r - (width(label, size, bold = true) + padX * 2 + 2), bottom, size)
    }

    /** What to do when there is nothing to show yet. */
    private fun hint(words: String, top: Float, align: Align = Align.RIGHT) {
        p.say(words)
        p.paragraph(words, left, right, top, 12f * k, quiet, align)
    }

    /**
     * «دائرة العدّ» and the play button: filled with «لون التمييز», outlined in it, or with «نص فقط» nothing, and what
     * is on it in the accent, as the buttons' words are, so the accent still shows. Returns the colour on it.
     */
    private fun accentDisc(x: Float, y: Float, r: Float): Int = when (s.parts) {
        "fill" -> { p.disc(x, y, r, accent); onAccent }
        "line" -> { p.canvas.drawCircle(x, y, r - 1, p.line(accent, 2f)); ink }
        else -> accent
    }

    /** The reciter's photo in a circle, or the design's sand and sage without one. */
    private fun avatar(key: String, x: Float, y: Float, r: Float) {
        val box = RectF(x - r, y - r, x + r, y + r)
        p.photo(key)?.let { p.picture(it, box, r) } ?: p.canvas.drawOval(box, p.diagonal(box, rgb(0xC9A86A), rgb(0x748D7B)))
    }

    private val khatmaPages = (snapshot?.khatmaPages ?: 0).coerceIn(0, 604)
    private val khatmaPercent get() = digits(Arabic.progressPercent(khatmaPages / 604.0))
    /** The juz read to their last page. */
    private val juzDone = (0 until 30).count { khatmaPages >= JUZ_STARTS.getOrElse(it + 1) { 605 } - 1 }

    /** «متابعة القرآن»: the surah, the page and the juz where reading stopped, the khatma's bar and «تابع». */
    private fun resumeQuran() {
        val top = header(tr("متابعة القرآن"), hijri = false)
        val page = snapshot?.quranPage
        var y = bottom
        if (on("btn")) {
            val box = goRight(if (page == null) tr("ابدأ ←") else tr("تابع ←"), right, y)
            p.part("btn", box)
            y = box.top - 7
        }
        if (on("bar")) {
            val box = RectF(left, y - 4, right, y)
            bar(box, (khatmaPages / 604f).takeIf { it > 0 })
            p.part("bar", RectF(left, box.top - 5, right, box.bottom + 5))
            y = box.top - 7
        }
        if (on("page") && page != null) {
            val words = digits(tr("الصفحة {} · الجزء {}", page, juzOf(page)))
            val box = text(words, left, right, y - high(11f), 11f, quiet, min = 0.6f)
            p.part("page", box)
            p.say(words)
            y = box.top - 2
        }
        val name = if (page == null) tr("لم تبدأ القراءة بعد") else snapshot.plainSurah ?: digits(tr("الصفحة {}", page))
        p.say(name)
        if (on("surah")) {
            val size = if (page == null) 17f else 26f
            p.part("surah", text(name, left, right, maxOf(top, y - high(size)), size, head = true, min = 0.55f))
        }
    }

    /** «تقدّم الختمة»: how much is read, the thirty juz as dots, and how many are left. */
    private fun khatma() {
        val top = header(tr("تقدّم الختمة"), hijri = false)
        p.say(tr("الختمة {}", khatmaPercent))
        if (on("pct")) p.part("pct", text(khatmaPercent, left, right, top, 30f, head = true))
        var y = bottom
        if (on("left")) {
            val words = digits(if (juzDone == 30) tr("اكتملت الختمة") else tr("بقي {}", Arabic.count(30 - juzDone, "جزء", "جزءان", "أجزاء", one = "جزء")))
            val box = text(words, left, right, y - high(11f), 11f, quiet)
            p.part("left", box)
            p.say(words)
            y = box.top - 6
        }
        if (on("juz")) {
            val gap = 3f
            val dot = 8f * k
            val width = (right - left - gap * 9) / 10
            val area = RectF(left, y - dot * 3 - gap * 2, right, y)
            for (i in 0 until 30) {
                val x = right - (width + gap) * (i % 10) - width
                val box = RectF(x, area.top + (i / 10) * (dot + gap), x + width, area.top + (i / 10) * (dot + gap) + dot)
                when {
                    i < juzDone -> p.canvas.drawRoundRect(box, 3f, 3f, p.fill(accent))
                    s.parts == "fill" -> p.canvas.drawRoundRect(box, 3f, 3f, p.fill(cellColor))
                    s.parts == "line" -> p.canvas.drawRoundRect(inset(box, 0.5f), 3f, 3f, p.line(lineColor, 1f))
                    else -> p.canvas.drawRoundRect(box, 3f, 3f, p.fill(lineColor))
                }
            }
            p.part("juz", area)
        }
    }

    /** «آية اليوم» in the mushaf's face, its surah and number in the header, and «شارك» to the phone's share sheet. */
    private fun dailyVerse() {
        val today = snapshot?.dailyText(now)
        said(tr("آية اليوم"), today?.let { tr("سورة {}", it.plainVerseReference) }, share = true) { box, ink, glow, large ->
            when {
                today == null -> p.fitted(tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."), box, 13f * k, ink, bold = false, face = bodyFace, glow = glow)
                on("text") -> { p.sacred(today.verse, box, (if (large) 28f else if (wide) 21f else 18f) * k, ink, glow); p.part("text", box) }
            }
            p.say(today?.verse ?: tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."))
        }
    }

    /** «حديث اليوم» (D293): its words alone, whole. One too long to be read here says so, and its page has all of it. */
    private fun dailyHadith() {
        val hadith = daily?.hadith ?: return dailyVerse()
        said(tr("حديث اليوم"), null, share = false) { box, ink, glow, large ->
            val whole = p.hadith(hadith, box, (if (large) 29f else if (wide) 23f else 19f) * k, 13f, ink, glow)
            val long = tr("حديث طويل، اضغط لقراءته كاملًا مع شرحه")
            if (!whole) p.fitted(long, box, (if (large) 19f else 15f) * k, ink, bold = false, face = bodyFace, glow = glow)
            p.say(if (whole) hadith else long)
        }
    }

    /** What the verse and the hadith share: the photo or the ground, the title, the words in the middle, and [source] where there is room. */
    private fun said(title: String, source: String?, share: Boolean, words: (RectF, Int, Int?, Boolean) -> Unit) {
        val large = !wide && p.h > 240
        val photo = on("photo")
        val framed = !photo && s.bg == "frame"
        if (photo) {
            daily?.photo?.let { p.picture(it, p.all, 0f) }
            p.canvas.drawRect(p.all, p.vertical(p.all, intArrayOf(rgb(0x0B1822, 0.32f), rgb(0x0B1822, 0.46f))))
            p.part("photo", p.all, tappable = false)
        }
        // «تلقائي» over a photo is the approved cream with its shadow.
        val ink = if (photo && s.txt == "auto") rgb(0xFFF9EC) else ink
        val glow = if (photo && s.tsh == "auto") rgb(if (s.txt == "d") 0xFFFFFF else 0, 0.55f) else glow
        val edge = if (large) 21f else if (framed) 20f else 15f
        var top = if (large) 19f else if (framed) 15f else 12f
        var floor = p.h - top
        p.say(title)
        if (on("title")) {
            val size = if (large) 14f else 12f
            val width = p.widthOf(title, size * k, bold = true, face = bodyFace) + 26f
            if (framed) RectF((p.w - width) / 2, top - 1, (p.w + width) / 2, top + high(size) + 3).let { p.capsule(it, p.fill(Ink.goldSoft)); p.capsule(it, p.line(Ink.sand, 1f)) }
            val color = if (framed && s.txt == "auto") Ink.goldInk else ink
            p.part("title", p.line(title, edge, p.w - edge, top + (if (framed) 1f else 0f), size * k, color, bold = bodyFace == fonts.plex, align = if (framed) Align.CENTER else Align.RIGHT, face = bodyFace, glow = glow))
            top += high(size) + 5
        }
        if (share && on("share") && source != null) {
            val label = tr("شارك")
            val box = go(label, edge, floor, 11f)
            p.part("share", box)
            p.tap(DeepLink.Tab(WaqarTab.HOME), label, box, share = "${snapshot?.dailyText(now)?.verse}\n$source")
            floor = box.top - 4
        }
        // The small size has room for the verse alone.
        if (source != null && on("ref") && (wide || large)) {
            val size = if (large) 12.5f else 11f
            val y = p.h - (if (large) 19f else if (framed) 15f else 12f) - high(size)
            p.part("ref", p.line(digits(source), edge, p.w - edge, y, size * k, if (framed && s.txt == "auto") Ink.goldInk else ink.faded(0.9f), align = if (framed) Align.CENTER else Align.RIGHT, face = bodyFace, glow = glow))
            floor = minOf(floor, y - 3)
        }
        words(RectF(edge, top, p.w - edge, floor), ink, glow, large)
        if (source != null) p.say(source)
    }

    /** «ورد اليوم»: the Quran where reading stopped and the adhkar of the moment, each opening its own place. */
    private fun dailyWird() {
        val day = HijriDay(now.atZone(zone ?: ZoneId.systemDefault()).toLocalDate())
        val top = header(tr("ورد اليوم"), hijri = false, extra = "date" to digits("${day.day} ${day.monthName}"))
        val quran = on("quran")
        val adhkar = on("adhkar")
        val split = (left + right) / 2
        if (quran) quranCell(RectF(if (adhkar) split + 3 else left, top, right, bottom))
        if (adhkar) wirdAdhkarCell(RectF(left, top, if (quran) split - 3 else right, bottom))
    }

    /** The Quran's box: the surah, and the khatma's share in «علامة «تم»»: the phone does not know today's portion. */
    private fun quranCell(box: RectF) {
        val words = cell(box)
        val l = box.left + 10
        val r = box.right - 10
        val page = snapshot?.quranPage
        text(tr("القرآن"), l, r, box.top + 9, 11f, words.faded(0.74f))
        val name = if (page == null) tr("لم تبدأ القراءة بعد") else snapshot.plainSurah?.let { tr("سورة {}", it) } ?: digits(tr("الصفحة {}", page))
        text(name, l, r, box.top + 9 + high(11f) + 4, 16f, words, head = true, min = 0.55f)
        if (on("check")) {
            val said = tr("الختمة {}", khatmaPercent)
            val size = 11f
            val padX = if (s.parts == "none") 0f else 9f
            val chip = RectF(maxOf(l, r - width(said, size, bold = true) - padX * 2 - 2), box.bottom - 9 - high(size) - 2, r, box.bottom - 9)
            pill(chip)
            text(said, chip.left + padX, chip.right - padX, chip.top + 1, size, words, bold = true, align = Align.CENTER, min = 0.6f)
            p.part("check", chip)
            p.say(said)
        }
        p.part("quran", box)
        p.tap(DeepLink.QuranResume, if (page == null) tr("{}، ابدأ", tr("القرآن")) else tr("{}، تابع", name), box)
        p.say(name)
    }

    private fun wirdAdhkarCell(box: RectF) {
        val words = cell(box)
        val moment = AdhkarMoment.at(now, zone ?: ZoneId.systemDefault())
        val l = box.left + 10
        val r = box.right - 10
        text(tr("الأذكار"), l, r, box.top + 9, 11f, words.faded(0.74f))
        text(moment.title, l, r, box.top + 9 + high(11f) + 4, 16f, words, head = true, min = 0.55f)
        if (on("btn")) p.part("btn", goRight(tr("ابدأ"), r, box.bottom - 9))
        p.part("adhkar", box)
        p.tap(DeepLink.Tab(WaqarTab.ADHKAR), tr("{}، ابدأ", moment.title), box)
        p.say(moment.title)
    }

    /** «أذكار اليوم»: the adhkar of the moment, when they are said, and «ابدأ». */
    private fun adhkar() {
        val top = header(tr("أذكار اليوم"), hijri = false)
        val moment = AdhkarMoment.at(now, zone ?: ZoneId.systemDefault())
        p.say(moment.title)
        var y = bottom
        if (on("btn")) {
            val box = goRight(tr("ابدأ ←"), right, y)
            p.part("btn", box)
            y = box.top - 7
        }
        if (on("time")) {
            val words = when (moment) {
                AdhkarMoment.MORNING -> tr("بعد الفجر")
                AdhkarMoment.EVENING -> tr("بعد العصر")
                AdhkarMoment.MIDDAY -> moment.hint
            }
            val box = text(words, left, right, y - high(11f), 11f, quiet, min = 0.6f)
            p.part("time", box)
            p.say(words)
            y = box.top - 2
        }
        if (on("name")) p.part("name", text(moment.title, left, right, maxOf(top, y - high(22f)), 22f, head = true, min = 0.55f))
    }

    /** «عدّاد الأذكار»: the five of the morning or the evening, counted on the widget itself (D238). */
    private fun adhkarCount(large: Boolean) {
        val (timed, period) = WidgetAdhkarCount.section(now, snapshot)
        val list = snapshot?.widgetAdhkar?.get(timed)
        if (list == null || list.items.isEmpty()) return hint(tr("افتح وقار لتظهر الأذكار هنا."), header(timed.title, hijri = false))
        val count = WidgetAdhkarCount.current(extras.adhkarCount, period, list)
        val n = list.items.size
        val of = digits(tr("{} من {}", if (count.done) n else count.at + 1, n))
        val top = header(timed.title, hijri = false, extra = "step" to of)
        if (count.done) return adhkarDone(timed, list.rest, top)
        val dhikr = list.items[count.at]
        val remaining = count.left[count.at]
        p.say(dhikr.text); p.say(tr("بقي {}", remaining))
        val counted = (dhikr.count - remaining).coerceIn(0, dhikr.count)
        if (large) {
            val r = 55f * k
            val y = bottom - r
            val counts = on("count") || on("arrows")
            if (on("text")) {
                val box = RectF(left + 4, top + 4, right - 4, if (counts) y - r - 10 else bottom)
                p.fitted(dhikr.text, box, 24f * k, ink, face = arabicHead, glow = glow)
                p.part("text", box)
            }
            if (on("count")) countDisc(p.w / 2, y, r, counted, dhikr.count, 34f, 11f)
            if (on("arrows")) {
                val rtl = Words.language.isRtl
                val reach = (if (on("count")) r else 0f) + 16 + 17 * k
                for ((x, step) in listOf(p.w / 2 + reach to -1, p.w / 2 - reach to 1)) {
                    val key = RectF(x - 17 * k, y - 13 * k, x + 17 * k, y + 13 * k)
                    pill(key)
                    p.icon(if ((step < 0) == rtl) Icons.Rounded.ChevronRight else Icons.Rounded.ChevronLeft, x, y, 20f * k, ink)
                    p.part("arrows", key)
                    p.tap(DeepLink.Adhkar(timed), if (step < 0) tr("الذي قبله") else tr("الذي بعده"), RectF(x - 24, y - 24, x + 24, y + 24), "adhkar:move:$step")
                }
            }
        } else {
            val r = minOf(42f * k, (bottom - top) / 2)
            val x = left + r
            val y = (top + bottom) / 2
            if (on("count")) countDisc(x, y, r, counted, dhikr.count, 26f, 10f)
            if (on("text")) {
                val box = RectF(if (on("count")) x + r + 12 else left, top, right, bottom)
                p.fitted(dhikr.text, box, 19f * k, ink, align = Align.RIGHT, face = arabicHead, glow = glow)
                p.part("text", box)
            }
        }
    }

    /** «دائرة العدّ»: how many are said, and «العدد المطلوب» under it. A tap counts one. */
    private fun countDisc(x: Float, y: Float, r: Float, counted: Int, total: Int, size: Float, small: Float) {
        val words = accentDisc(x, y, r)
        val plain = s.parts == "fill"
        val goal = on("goal")
        var top = y - (high(size) + if (goal) high(small) else 0f) / 2
        text(digits("$counted"), x - r * 0.8f, x + r * 0.8f, top, size, words, bold = true, align = Align.CENTER, min = 0.5f, plain = plain)
        top += high(size)
        if (goal) p.part("goal", text(digits(tr("من {}", total)), x - r * 0.8f, x + r * 0.8f, top, small, words, align = Align.CENTER, min = 0.6f, plain = plain))
        p.part("count", RectF(x - r, y - r, x + r, y + r))
        p.tap(DeepLink.Tab(WaqarTab.ADHKAR), tr("عدّ"), RectF(x - r - 6, y - r - 6, x + r + 6, y + r + 6), "adhkar:count")
    }

    /** All five said: «تقبّل الله», and «أكملها في وقار» for the rest. */
    private fun adhkarDone(timed: TimedAdhkar, rest: Int, top: Float) {
        val title = tr("تقبّل الله")
        val detail = if (rest > 0) tr("أنهيت ما هنا، وبقي {} في التطبيق", digits("$rest")) else tr("أنهيتها كلها")
        val middle = (top + bottom) / 2
        text(title, left, right, middle - high(22f) - high(12f) / 2 - 4, 22f, head = true, align = Align.CENTER)
        text(detail, left, right, middle - high(12f) / 2, 12f, quiet, align = Align.CENTER, min = 0.6f)
        val label = tr("أكملها في وقار")
        val size = 12f
        val padX = if (s.parts == "none") 0f else 10f
        val box = go(label, (p.w - width(label, size, bold = true) - padX * 2 - 2) / 2, middle + high(12f) / 2 + 8 + high(size) + 8, size)
        p.tap(DeepLink.Adhkar(timed), label, box)
        p.say(title); p.say(detail)
    }

    /** «دعاء اليوم» in the mushaf's face, with where it is from. */
    private fun dailyDua() {
        val top = header(tr("دعاء اليوم"), hijri = false)
        val daily = snapshot?.dailyText(now) ?: return hint(tr("افتح وقار ليظهر دعاء اليوم."), top)
        var floor = bottom
        if (on("src")) {
            val box = text(daily.plainDuaReference, left, right, bottom - high(11f), 11f, quiet, min = 0.6f)
            p.part("src", box)
            floor = box.top - 4
        }
        if (on("text")) {
            val box = RectF(left, top, right, floor)
            p.sacred(daily.dua, box, (if (wide) 20f else 17f) * k, ink, glow)
            p.part("text", box)
        }
        p.say(daily.dua); p.say(daily.plainDuaReference)
    }

    /** D268: the approved widget with the chosen size, colour and face around the name, which keeps its own. */
    private fun nameOfDay() {
        val shown = name ?: return dailyVerse()
        val photo = on("photo")
        if (photo) p.canvas.drawRect(p.all, p.fill(shown.tint))
        // «تلقائي» over a photo is the approved cream with its shadow.
        shown.draw(p, wide, NameOfDay.Style(
            title = on("title"), photo = photo, verse = on("verse"), place = on("place"), k = k,
            ink = if (photo && s.txt == "auto") rgb(0xFFF9EC) else ink,
            glow = if (photo && s.tsh == "auto") rgb(if (s.txt == "d") 0xFFFFFF else 0, 0.5f) else glow,
            face = when (s.font) { "waqar" -> null; else -> bodyFace }, framed = !photo && s.bg == "frame",
        ))
    }

    private val recitation = extras.listening ?: WidgetListening.EMPTY

    private fun listeningLabel(rec: WidgetListening) = when {
        rec.playing -> tr("يتلو الآن")
        rec.started -> tr("أكمل الاستماع")
        else -> tr("ابدأ الاستماع")
    }

    /** The play button over «لون التمييز». A tap plays or pauses without opening the app. */
    private fun playButton(x: Float, y: Float, r: Float, playing: Boolean) {
        val words = accentDisc(x, y, r)
        p.icon(if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, x, y, r * 1.05f, words)
        p.tap(DeepLink.Tab(WaqarTab.QURAN), if (playing) tr("إيقاف") else tr("تشغيل"), RectF(x - r - 6, y - r - 6, x + r + 6, y + r + 6), "listen:toggle")
    }

    /** «الاستماع»: what plays, its progress and minutes, play with the surah before and after, and three favourites. */
    private fun listening() {
        val rec = recitation
        val top = header(tr("الاستماع"), hijri = false, extra = "status" to listeningLabel(rec))
        val surah = tr("سورة {}", rec.surahName)
        p.say(surah); p.say(rec.reciterName)
        val photo = 64f * k
        if (on("photo")) {
            avatar(rec.reciter, right - photo / 2, top + 4 + photo / 2, photo / 2)
            p.part("photo", RectF(right - photo, top + 4, right, top + 4 + photo))
        }
        val column = if (on("photo")) right - photo - 10 else right
        val names = (if (on("surah")) high(22f) else 0f) + if (on("reciter") && rec.reciterName.isNotBlank()) high(11f) + 2 else 0f
        var ty = top + 4 + (photo - names) / 2
        if (on("surah")) { p.part("surah", text(surah, left, column, ty, 22f, head = true, min = 0.55f)); ty += high(22f) }
        if (on("reciter") && rec.reciterName.isNotBlank()) p.part("reciter", text(rec.reciterName, left, column, ty + 2, 11f, quiet, min = 0.6f))
        var y = bottom
        if (on("fav")) {
            val favorites = rec.favorites
            val gap = 5f
            val height = high(10.5f) + 16
            val width = (right - left - gap * (favorites.size - 1).coerceAtLeast(0)) / favorites.size.coerceAtLeast(1)
            for ((i, favorite) in favorites.withIndex()) {
                val (number, name) = favorite
                val x = right - i * (width + gap) - width
                val box = RectF(x, y - height, x + width, y)
                val words = cell(box)
                text(name, box.left + 4, box.right - 4, box.centerY() - high(10.5f) / 2, 10.5f, words, head = true, align = Align.CENTER, min = 0.6f)
                p.tap(DeepLink.Tab(WaqarTab.QURAN), tr("سورة {}", name), box, "listen:surah:$number")
            }
            p.part("fav", RectF(left, y - height, right, y))
            y -= height + 8
        }
        if (on("controls")) {
            val r = 27f * k
            val cy = y - r
            playButton(p.w / 2, cy, r, rec.playing)
            // «السورة التالية» is at the right of the phone in either language, as on any player.
            val reach = r + 22 + 11 * k
            val after = if (Words.language.isRtl) p.w / 2 + reach else p.w / 2 - reach
            for ((x, step) in listOf(after to 1, p.w - after to -1)) {
                val surahNumber = (rec.surah - 1 + step).mod(114) + 1
                p.icon(if (step > 0) Icons.Rounded.SkipNext else Icons.Rounded.SkipPrevious, x, cy, 22f * k, ink)
                p.tap(DeepLink.Tab(WaqarTab.QURAN), if (step > 0) tr("السورة التالية") else tr("السورة السابقة"),
                    RectF(x - 20, cy - 20, x + 20, cy + 20), "listen:surah:$surahNumber")
            }
            p.part("controls", RectF(p.w / 2 - reach - 12 * k, cy - r, p.w / 2 + reach + 12 * k, cy + r))
            y = cy - r - 8
        }
        if (on("times") && rec.duration > 0) {
            val size = 11f
            val at = y - high(size)
            text(digits(Arabic.countdownClock(rec.duration.toLong())), left, p.w / 2, at, size, quiet, bold = true, align = Align.LEFT)
            if (rec.playing) {
                val start = Instant.ofEpochMilli(rec.measuredAt - (rec.position * 1000).toLong())
                p.live(start, Instant.ofEpochMilli(rec.measuredAt), RectF(p.w / 2, at, right, at + high(size)), size * k, quiet, Align.RIGHT, countsDown = false)
            } else text(digits(Arabic.countdownClock(rec.position.toLong())), p.w / 2, right, at, size, quiet, bold = true)
            p.part("times", RectF(left, at, right, at + high(size)))
            y = at - 6
        }
        if (on("bar")) {
            val box = RectF(left, y - 4, right, y)
            bar(box, rec.fraction.takeIf { it > 0 })
            p.part("bar", RectF(left, box.top - 5, right, box.bottom + 5))
        }
    }

    /** «الاستماع — صغير»: the reciter and the play button, then the surah, the reciter's name and the progress. */
    private fun listeningSmall() {
        val rec = recitation
        val surah = tr("سورة {}", rec.surahName)
        p.say(listeningLabel(rec)); p.say(surah)
        val photo = 46f * k
        if (on("photo")) {
            avatar(rec.reciter, right - photo / 2, pad + photo / 2, photo / 2)
            p.part("photo", RectF(right - photo, pad, right, pad + photo))
        }
        if (on("play")) {
            val r = 19f * k
            playButton(left + r, pad + r, r, rec.playing)
            p.part("play", RectF(left, pad, left + r * 2, pad + r * 2))
        }
        var y = bottom
        if (on("bar")) {
            val box = RectF(left, y - 4, right, y)
            bar(box, rec.fraction.takeIf { it > 0 })
            p.part("bar", RectF(left, box.top - 5, right, box.bottom + 5))
            y = box.top - 7
        }
        if (on("reciter") && rec.reciterName.isNotBlank()) {
            val box = text(rec.reciterName, left, right, y - high(11f), 11f, quiet, min = 0.6f)
            p.part("reciter", box)
            y = box.top - 1
        }
        if (on("surah")) p.part("surah", text(surah, left, right, y - high(19f), 19f, head = true, min = 0.55f))
    }

    /** «التقويم الهجري»: the month in a band of «لون التمييز», the day, the weekday and the Gregorian date, then the nearest occasion. */
    private fun hijriDate() {
        val date = now.atZone(zone ?: ZoneId.systemDefault()).toLocalDate()
        val day = HijriDay(date)
        p.say(tr("{}، {}", day.fullText, day.gregorianDate))
        var top = pad
        if (on("band")) {
            val height = 6 + high(12f) + 6
            val band = RectF(0f, 0f, p.w, height)
            val words = when (s.parts) {
                "fill" -> { p.canvas.drawRect(band, p.fill(accent)); onAccent }
                "line" -> { p.canvas.drawRect(0f, height - 1, p.w, height, p.fill(lineColor)); ink }
                else -> accent
            }
            val year = text(digits("${day.year}"), left, left + 60, 6f, 12f, words, head = true, align = Align.LEFT, plain = s.parts == "fill")
            text(day.monthName, year.right + 6, right, 6f, 12f, words, head = true, min = 0.6f, plain = s.parts == "fill")
            p.part("band", band)
            top = height + 4
        }
        var floor = bottom
        if (on("occ")) {
            val words = digits(nearestOccasion(date))
            val size = 10.5f
            val padX = if (s.parts == "none") 0f else 9f
            val w = minOf(width(words, size, bold = true) + padX * 2 + 2, right - left)
            val chip = RectF((p.w - w) / 2, bottom - high(size) - 4, (p.w + w) / 2, bottom)
            pill(chip)
            text(words, chip.left + padX, chip.right - padX, chip.top + 2, size, ink, bold = true, align = Align.CENTER, min = 0.6f)
            p.part("occ", chip)
            p.say(words)
            floor = chip.top - 4
        }
        val weekday = day.weekday.takeIf { on("weekday") }
        val gregorian = digits(day.gregorianDayMonth).takeIf { on("greg") }
        val lower = if (weekday != null || gregorian != null) high(11f) else 0f
        var y = (top + floor - (if (on("day")) high(44f) else 0f) - lower) / 2
        if (on("day")) {
            p.part("day", text(digits("${day.day}"), left, right, y, 44f, head = true, align = Align.CENTER))
            y += high(44f)
        }
        if (lower == 0f) return
        // «اليوم · التاريخ الميلادي» as one line from the middle; the « · » only between the two.
        val dot = if (weekday != null && gregorian != null) " · " else ""
        val widths = listOf(weekday?.let { width(it, 11f) + 1 } ?: 0f, width(dot, 11f), gregorian?.let { width(it, 11f) + 1 } ?: 0f)
        var x = minOf(right, p.w / 2 + widths.sum() / 2)
        if (weekday != null) { p.part("weekday", text(weekday, maxOf(left, x - widths[0]), x, y, 11f, quiet, min = 0.6f)); x -= widths[0] }
        if (dot.isNotEmpty()) { text(dot, x - widths[1], x, y, 11f, quiet); x -= widths[1] }
        if (gregorian != null) p.part("greg", text(gregorian, maxOf(left, x - widths[2]), x, y, 11f, quiet, min = 0.6f))
    }

    /**
     * «القبلة»: a ring with the needle at the Qibla's bearing from true north, top of the widget as north. The widget
     * cannot know which way the phone faces; a tap opens the live compass.
     */
    private fun qibla() {
        val top = header(tr("القبلة"), hijri = false)
        val bearing = extras.qibla
        var floor = bottom
        if (on("label")) {
            val words = if (bearing != null) tr("اتجاه مكة") else tr("حدّد موقعك لتحديد القبلة")
            val box = text(words, left, right, bottom - high(11f), 11f, quiet, align = Align.CENTER, min = 0.6f)
            p.part("label", box)
            p.say(words)
            floor = box.top - 4
        }
        if (on("compass")) {
            val r = minOf(42f * k, (floor - top) / 2)
            val x = p.w / 2
            val y = (top + floor) / 2
            when (s.parts) {
                "fill" -> p.disc(x, y, r, cellColor)
                "line" -> p.canvas.drawCircle(x, y, r - 1, p.line(lineColor, 2f))
            }
            if (bearing != null) {
                // The picture is mirrored for a language read from the left; the needle must not be.
                p.canvas.save()
                p.canvas.rotate((if (Words.language.isRtl) bearing else -bearing).toFloat(), x, y)
                val half = 9f * k
                val tall = 36f * k
                p.canvas.drawPath(Path().apply {
                    moveTo(x, y - tall * 0.8f); lineTo(x + half, y + tall * 0.2f); lineTo(x - half, y + tall * 0.2f); close()
                }, p.fill(accent))
                p.canvas.restore()
            }
            p.part("compass", RectF(x - r, y - r, x + r, y + r))
        }
    }

    /** «من وقار»: the owner's words (D243), or the verse of the day without them, and «افتح». */
    private fun panel() {
        val top = header(tr("من وقار"), hijri = false, logo = true)
        val shown = snapshot?.panelWidget
        var floor = bottom
        if (on("btn")) {
            val box = goRight(tr("افتح"), right, bottom)
            p.part("btn", box)
            floor = box.top - 6
        }
        if (!on("text")) return
        val box = RectF(left, top, right, floor)
        if (shown != null) {
            val words = listOfNotNull(shown.number, shown.title, shown.body).filter { it.isNotBlank() }.joinToString("\n")
            if (words.isNotEmpty()) p.fitted(words, box, (if (wide) 17f else 15f) * k, ink, align = Align.RIGHT, face = arabicHead, glow = glow)
            p.say(words)
        } else snapshot?.dailyText(now)?.let {
            p.sacred(it.verse, box, (if (wide) 20f else 17f) * k, ink, glow)
            p.say(it.verse)
        }
        p.part("text", box)
    }
}
