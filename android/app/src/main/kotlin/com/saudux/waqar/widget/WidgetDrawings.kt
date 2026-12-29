package com.saudux.waqar.widget

import android.graphics.Bitmap
import android.graphics.Path
import android.graphics.RectF
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.NearMe
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import com.saudux.waqar.ui.listening.plainArabic
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.PanelColors
import com.saudux.waqar.core.PanelWidget
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerMoment
import com.saudux.waqar.core.SkyClock
import com.saudux.waqar.core.TimedAdhkar
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.WidgetAdhkarCount
import com.saudux.waqar.core.WidgetDay
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.WidgetLook
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import java.time.Instant
import java.time.ZoneId

private val SMALL = 158f to 158f
private val MEDIUM = 338f to 158f
private val LARGE = 338f to 354f
private const val EDGE = 16f

/** The first page of each juz in the app's mushaf. */
internal val JUZ_STARTS = listOf(1, 22, 42, 62, 82, 102, 121, 142, 162, 182, 202, 222, 242, 262, 282, 302, 322, 342, 362, 382, 401, 422, 441, 462, 482, 502, 522, 542, 562, 582)

internal fun juzOf(page: Int) = JUZ_STARTS.indexOfLast { it <= page } + 1

/** The occasion nearest to [date] (today included), or the white days when they come first. */
internal fun nearestOccasion(date: java.time.LocalDate): String {
    val today = HijriDay(date)
    if (today.isWhiteDay && today.occasion == null) return tr("اليوم من الأيام البيض")
    val (occasionDay, occasionIn) = HijriCalendar.upcoming(date, 1).firstOrNull() ?: (null to Int.MAX_VALUE)
    val whiteIn = HijriCalendar.daysToWhiteDays(date).let { if (it < 0) Int.MAX_VALUE else it }
    val (name, days) = if (occasionDay != null && occasionIn <= whiteIn) occasionDay.occasion!! to occasionIn else tr("الأيام البيض") to whiteIn
    return when (days) {
        0 -> tr("اليوم {}", name)
        1 -> tr("غدًا {}", name)
        else -> "$name ${HijriCalendar.distance(days)}"
    }
}

/** The iPhone's Home Screen widgets. [base] is the iPhone's size in points; [wide] is the medium size of a kind that has two. */
enum class WidgetKind(internal val base: Pair<Float, Float>, internal val wide: Pair<Float, Float>? = null, internal val large: Pair<Float, Float>? = null) {
    NEXT_PRAYER(SMALL), RESUME_QURAN(SMALL), ADHKAR(SMALL), QIBLA(SMALL), PRAYER_TIMES(MEDIUM), DAILY_WIRD(MEDIUM), DAILY_SUMMARY(LARGE),
    DAILY_DUA(SMALL, MEDIUM), PRAYER_RING(SMALL), HIJRI_DATE(SMALL), KHATMA(SMALL), DAILY_VERSE(MEDIUM), APPROVED_PRAYER(SMALL, MEDIUM),
    // D238
    PRAYER_LIST(LARGE), ADHKAR_COUNT(LARGE), ADHKAR_COUNT_MEDIUM(MEDIUM), LISTENING(LARGE), LISTENING_SMALL(SMALL),
    // D243: «من وقار», what the owner writes on the panel
    PANEL(SMALL, MEDIUM),
    // Design 96 «١» and «٤» (owner, 2026-12-23), in the app's own look
    PRAYER_TIDY(LARGE), PRAYER_COUNT(LARGE),
    // D268: «اسم اليوم», the name of the day over its whole photo, in all three sizes
    NAME_DAY(SMALL, MEDIUM, LARGE);

    internal fun isWide(width: Float, height: Float) = wide != null && width >= height * 1.5f

    internal fun isLarge(width: Float, height: Float) = large != null && !isWide(width, height) && minOf(width, height) >= 240f

    /** Where a tap opens. The dua widget points to the very text it shows. */
    fun link(snapshot: WidgetSnapshot?, now: Instant): DeepLink = when (this) {
        RESUME_QURAN, KHATMA, DAILY_WIRD -> DeepLink.QuranResume
        ADHKAR -> DeepLink.Tab(WaqarTab.ADHKAR)
        QIBLA -> DeepLink.Tab(WaqarTab.QIBLA)
        PRAYER_TIMES, APPROVED_PRAYER, PRAYER_LIST, PRAYER_TIDY, PRAYER_COUNT -> DeepLink.PrayerTimes
        ADHKAR_COUNT, ADHKAR_COUNT_MEDIUM -> DeepLink.Adhkar(WidgetAdhkarCount.section(now, snapshot).first)
        LISTENING, LISTENING_SMALL -> DeepLink.Tab(WaqarTab.QURAN)
        DAILY_DUA -> snapshot?.dailyText(now)?.let { DeepLink.DailyDua(it.localDay) } ?: DeepLink.Tab(WaqarTab.HOME)
        NEXT_PRAYER, DAILY_SUMMARY, PRAYER_RING, DAILY_VERSE, HIJRI_DATE -> DeepLink.Tab(WaqarTab.HOME)
        NAME_DAY -> DeepLink.NameOfDay
        // An https page is opened by the widget itself (HomeWidget); here it is Home.
        PANEL -> snapshot?.panelWidget?.let { DeepLink.parse(it.link) } ?: DeepLink.Tab(WaqarTab.HOME)
    }
}

/** One widget at one moment, in one look. [sample] adds «معاينة» for the pictures in Android's widget list. */
internal class WidgetDrawing(
    private val kind: WidgetKind, private val snapshot: WidgetSnapshot?, private val now: Instant,
    private val dark: Boolean, private val wide: Boolean, private val p: WidgetPainter, private val sample: Boolean = false,
    private val extras: WidgetExtras = WidgetExtras(),
    /** D243: the panel widget's picture, once it is on the phone. */
    private val panelImage: Bitmap? = null,
    /** «زيتوني» in the app: the olive night instead of warm charcoal, where a widget has it. */
    private val olive: Boolean = false,
    private val name: NameOfDay? = null,
    /** D270: what the person changed of this drawing; null draws it as it is. */
    private val look: WidgetLook? = null,
) {
    private val entry = look?.let { WidgetLooks.entry(kind)?.of(it) }
    private fun on(id: String) = look == null || entry?.part(id) == null || look.drawn(entry, id)

    /** [draw]s a part that can be taken away and keeps its place for the editor; [gone] stands for it when it is off. */
    private fun part(id: String, gone: RectF = RectF(), draw: () -> RectF): RectF {
        if (!on(id)) return gone
        return draw().also { if (entry?.part(id) != null) p.part(id, it) }
    }

    /** The running digits, as a part. */
    private fun counting(at: Instant, box: RectF, size: Float, color: Int, align: Align = Align.CENTER) {
        part("cd") { p.live(at, now, box, size, color, align = align); box }
    }

    /** The colour the person chose for a plain ground. */
    private val ground: Int? = look?.style?.takeIf { it.bg == "solid" }?.let { rgb(it.solid.removePrefix("#").toInt(16)) }
    /** On a dark colour of the person's, what the dark look draws in charcoal is a light veil instead. */
    private val veiled = ground != null && dark
    private fun veil(alpha: Float, own: Int) = if (veiled) rgb(0xFFFFFF, alpha) else own

    private val next = snapshot?.next(now)
    private val previous = snapshot?.previous(now)
    private val today = snapshot?.today(now)
    private val zone = snapshot?.zone
    private val city = snapshot?.city
    private val text = snapshot?.dailyText(now)
    private val left = EDGE
    private val right = p.w - EDGE
    private val bottom = p.h - EDGE
    private val creamQuiet = rgb(Ink.CREAM, 0.85f)

    /** In the prayer location's zone; without one, no time is shown at all. */
    private fun clock(at: Instant) = zone?.let {
        val time = if (look?.style?.h24 == "24") Arabic.clock24(at, it) else Arabic.time(at, it)
        if (look?.style?.dig == "ar") Arabic.indicDigits(time) else time
    }

    /** How much of the wait for the next prayer has passed. */
    private val waited: Float? = if (next == null || previous == null) null else {
        val start = previous.time.toEpochMilli()
        ((now.toEpochMilli() - start).toFloat() / (next.time.toEpochMilli() - start)).coerceIn(0f, 1f)
    }

    fun draw(): WidgetPicture {
        when (kind) {
            WidgetKind.NEXT_PRAYER -> nextPrayer()
            WidgetKind.RESUME_QURAN -> resumeQuran()
            WidgetKind.ADHKAR -> adhkar()
            WidgetKind.QIBLA -> qibla()
            WidgetKind.PRAYER_TIMES -> prayerTimes()
            WidgetKind.DAILY_WIRD -> dailyWird()
            WidgetKind.DAILY_SUMMARY -> dailySummary()
            WidgetKind.DAILY_DUA -> if (wide) dailyDuaWide() else dailyDua()
            WidgetKind.PRAYER_RING -> prayerRing()
            WidgetKind.HIJRI_DATE -> hijriDate()
            WidgetKind.KHATMA -> khatma()
            WidgetKind.DAILY_VERSE -> dailyVerse()
            WidgetKind.APPROVED_PRAYER -> approvedPrayer()
            WidgetKind.PRAYER_LIST -> prayerList()
            WidgetKind.ADHKAR_COUNT -> adhkarCount(large = true)
            WidgetKind.ADHKAR_COUNT_MEDIUM -> adhkarCount(large = false)
            WidgetKind.LISTENING -> listening()
            WidgetKind.LISTENING_SMALL -> listeningSmall()
            WidgetKind.PANEL -> panel()
            WidgetKind.PRAYER_TIDY -> prayerTidy()
            WidgetKind.PRAYER_COUNT -> prayerCount()
            WidgetKind.NAME_DAY -> nameOfDay()
        }
        look?.style?.bw?.takeIf { it > 0 }?.let { p.edge(it.toFloat(), look.style.radius.toFloat(), rgb(if (dark || kind !in lightKinds) 0xFFFFFF else 0x1E2A25, 0.7f)) }
        return p.finish()
    }

    /** The kinds with dark words on a light ground, in the light look. */
    private val lightKinds = WidgetKind.entries - setOf(WidgetKind.NEXT_PRAYER, WidgetKind.PRAYER_RING, WidgetKind.DAILY_SUMMARY, WidgetKind.ADHKAR, WidgetKind.NAME_DAY)

    // Shared pieces

    /** D243: a widget's own copy of a central colour follows the panel's (light or dark set) on the next refresh. */
    private fun token(name: String, own: Int, dark: Boolean): Int =
        PanelSettings.colors.of(dark)[name]?.let { rgb(it.toInt()) } ?: rgb(own)

    private fun badge(left: Float, top: Float) {
        if (!sample) return
        val width = p.widthOf(tr("معاينة"), 9f, bold = true) + 10
        p.capsule(RectF(left, top, left + width, top + 14), p.fill(Ink.sand))
        p.line(tr("معاينة"), left, left + width, top + 1.5f, 9f, Ink.ink, bold = true, align = Align.CENTER)
    }

    private fun sayNext() {
        next?.let { p.say(listOfNotNull(tr("الصلاة القادمة: {}", it.prayer.title), clock(it.time), city).joinToString(tr("، "))) }
    }

    /** «المواقيت غير محدّثة» and what to do, with its first line at [top] or its last at the bottom edge. Returns its end. */
    private fun stale(hint: String, title: Int, body: Int, top: Float? = null): Float {
        p.say(tr("المواقيت غير محدّثة")); p.say(hint)
        val at = p.paragraph(hint, left, right, (top ?: 0f) + 21, 12f, body, bottom = if (top == null) bottom else null)
        p.line(tr("المواقيت غير محدّثة"), left, right, top ?: (at - 21), 15f, title, bold = true)
        return at
    }

    /** The city and its arrow, starting at the left edge. Returns where it ends. */
    private fun cityLabel(size: Float, color: Int): Float {
        val name = city?.takeIf { on("city") } ?: return left
        val box = p.line(name, left, left + 130, EDGE, size, color, align = Align.LEFT)
        if (look != null) p.part("city", RectF(box.left, box.top, box.right + size * 1.4f, box.bottom))
        p.icon(Icons.Rounded.NearMe, box.right + size * 0.75f, box.centerY(), size * 1.15f, color)
        return box.right + size * 1.5f
    }

    /** The gold bar from the previous prayer to the next, filling from the right. */
    private fun waitBar(top: Float) {
        val fraction = waited?.takeIf { on("bar") } ?: return
        if (look != null) p.part("bar", RectF(left, top - 4, right, top + 8))
        p.capsule(RectF(left, top, right, top + 4), p.fill(rgb(0xFFFFFF, 0.25f)))
        p.capsule(RectF(right - maxOf(4f, (right - left) * fraction), top, right, top + 4), p.fill(Ink.skyGold))
    }

    /** The saved ayah without its end mark, and the mark with its number, exactly as stored. */
    private fun ayahParts(): Pair<String?, String?> {
        val built = snapshot?.quranAyah?.let { n -> "\u06DD" + n.toString().map { '٠' + (it - '0') }.joinToString("") }
        val stored = snapshot?.quranAyahText ?: return null to built
        val mark = stored.lastIndexOf('\u06DD')
        if (mark < 0) return stored to built
        // The word joiner before the mark only held the two together on one line.
        return stored.substring(0, mark).trim { it.isWhitespace() || it == '\u2060' }.ifEmpty { null } to stored.substring(mark).trim()
    }

    // Small

    /** D158: the sky of the coming prayer, with a large countdown. */
    private fun nextPrayer() {
        p.prayerSky(next?.prayer, dark)
        part("title") { p.line(tr("الصلاة القادمة"), left, right, EDGE, 11f, rgb(Ink.CREAM, 0.8f), bold = true) }
        part("icon") { p.icon(skyOf(next?.prayer).icon, left + 8, EDGE + 7, 16f, creamQuiet); RectF(left, EDGE - 1, left + 16, EDGE + 15) }
        badge(left + 20, EDGE)
        if (next == null) { stale(tr("افتح وقار لتحديد مدينتك وتحديث المواقيت."), Ink.cream, creamQuiet); return }
        sayNext()
        p.line(next.prayer.title, left, right, EDGE + 17, 26f, Ink.cream, bold = true)
        part("time") { p.line(listOfNotNull(clock(next.time), city).joinToString(" · "), left, right, EDGE + 50, 12.5f, rgb(Ink.CREAM, 0.88f), min = 0.75f) }
        counting(next.time, RectF(left, bottom - 46, right, bottom - 10), 30f, Ink.cream, Align.RIGHT)
        waitBar(bottom - 4)
    }

    /** D159: a reading bookmark. */
    private fun resumeQuran() {
        val forest = if (dark) rgb(0xCFE3CF) else Ink.forest
        val ink = if (dark) rgb(0xF2EEE3) else Ink.ink
        val muted = if (dark) rgb(0xA9BBA9) else Ink.muted
        p.canvas.drawRect(p.all, p.fill(ground ?: if (dark) rgb(0x1E3528) else Ink.ivory))
        p.ribbon(EDGE, 0f, 15f, 44f)
        // The header stays clear of the ribbon.
        val title = part("title", RectF(right, EDGE, right, EDGE)) { p.line(tr("وقفت عند"), left + 22, right, EDGE, 10.5f, muted, bold = true) }
        val page = snapshot?.quranPage
        if (page == null) {
            p.line(tr("لم تبدأ القراءة بعد"), left, right, p.h / 2 - 18, 15f, ink, bold = true)
            p.paragraph(tr("افتح القرآن في وقار لتبدأ."), left, right, p.h / 2 + 3, 12f, muted)
            p.say(tr("لم تبدأ القراءة بعد")); p.say(tr("افتح القرآن في وقار لتبدأ."))
            return
        }
        val place = listOfNotNull(snapshot.quranSurah, "$page").joinToString(" · ")
        part("surah") { p.line(place, left + 22, title.left - 4, EDGE, 10.5f, muted, bold = true, align = Align.LEFT) }
        p.say(tr("وقفت عند {}", place))
        val (words, mark) = ayahParts()
        if (words != null) p.opening(words, left, right, EDGE + 19, 16f, forest, 2f)
        else snapshot.quranSurah?.let {
            // An older snapshot has no ayah text: the surah and the page instead.
            p.line(tr("سورة {}", it), left, right, EDGE + 21, 18f, forest, min = 0.8f, mushaf = true)
            p.line(tr("الصفحة {}", page), left, right, EDGE + 46, 12f, ink)
        }
        val button = part("btn", RectF(left, bottom - 21, left, bottom)) { p.button(tr("تابع ←"), 11f, if (dark) Ink.onGold else Ink.ivory, if (dark) Ink.ribbon else Ink.forest, left, null, bottom, 11f, 4f) }
        badge(left, button.top - 18)
        if (mark != null) p.line(mark, button.right + 4, right, button.centerY() - 14, 24f, Ink.ribbon, mushaf = true)
        snapshot.quranAyah?.let { p.say(tr("الآية {}", it)) }
        p.say(tr("تابع"))
    }

    /** D160: the sky of the moment. No count is shown: the app does not keep one for the day. */
    private fun adhkar() {
        val moment = AdhkarMoment.at(now, zone ?: ZoneId.systemDefault())
        p.adhkarSky(moment, p.all, compact = false)
        if (dark) p.canvas.drawRect(p.all, p.fill(rgb(0, 0.28f)))
        part("title") { p.line(tr("أذكار اليوم"), left, right, EDGE, 10.5f, moment.text.faded(0.78f), bold = true) }
        badge(left, EDGE)
        val button = part("btn", RectF(left, bottom, right, bottom)) { p.button(tr("ابدأ ←"), 11f, moment.buttonText, moment.button, null, right, bottom, 11f, 3f) }
        p.line(moment.title, left, right, button.top - 32, 21f, moment.text, bold = true, min = 0.75f)
        p.say(moment.title); p.say(moment.hint)
    }

    /** D88: a shortcut only; no compass and no direction is drawn. The same paper in light and dark (D80). */
    private fun qibla() {
        p.mihrab()
        badge(left - 10, EDGE - 10)
        part("label") { p.line(tr("اضغط لفتح البوصلة"), left + 18, right - 18, bottom - 13, 11f, Ink.muted, align = Align.CENTER) }
        part("title") { p.line(tr("وجّهني للقبلة"), left + 18, right - 18, bottom - 33, 15f, Ink.ink, bold = true, align = Align.CENTER) }
        p.say(tr("القبلة")); p.say(tr("يفتح بوصلة القبلة في وقار"))
    }

    private fun ornateHeader(title: String, top: Float, color: Int) {
        if (!on("title")) return
        val box = part("title") { p.line(title, left, right, top, 11f, color, bold = true, align = Align.CENTER) }
        p.diamond(box.left - 8, box.centerY()); p.diamond(box.right + 8, box.centerY())
        p.say(title)
    }

    /** D146, D164, D208. */
    private fun dailyDua() {
        p.canvas.drawRect(p.all, p.fill(Ink.paper))
        val arch = archPath(p.all, 34f, 20f)
        p.canvas.drawPath(arch, p.fill(Ink.arch)); p.canvas.drawPath(arch, p.line(Ink.sand, 1.4f))
        ornateHeader(tr("دعاء اليوم"), EDGE - 6, Ink.goldInk)
        badge(8f, EDGE + 8)
        if (text == null) {
            p.paragraph(tr("افتح وقار ليظهر دعاء اليوم."), left + 10, right - 10, p.h / 2, 12f, Ink.muted, Align.CENTER)
            p.say(tr("افتح وقار ليظهر دعاء اليوم."))
            return
        }
        val chip = part("src", RectF(left, bottom, right, bottom)) { chip(text.duaReference, 10f, 9f, bottom - 14) }
        p.sacred(text.dua, RectF(left + 10, EDGE + 22, right - 10, chip.top - 2), 22f, Ink.forest)
        p.say(text.dua); p.say(text.duaReference)
    }

    private fun dailyDuaWide() {
        p.canvas.drawRect(p.all, p.diagonal(p.all, Ink.heroTop, Ink.heroBottom))
        p.canvas.drawPath(archPath(p.all, 42f, 34f), p.line(Ink.lightGold.faded(0.45f), 1.3f))
        p.canvas.drawPath(archPath(p.all, 51f, 44f), p.line(Ink.lightGold.faded(0.2f), 1f))
        p.lantern(p.w / 2 - 8, 43f, 16f, 24f)
        ornateHeader(tr("دعاء اليوم"), EDGE, Ink.lightGold)
        badge(left, EDGE)
        if (text == null) {
            p.paragraph(tr("افتح وقار ليظهر دعاء اليوم."), left, right, p.h / 2, 12f, Ink.heroCream.faded(0.8f), Align.CENTER)
            p.say(tr("افتح وقار ليظهر دعاء اليوم."))
            return
        }
        p.sacred(text.dua, RectF(left + 22, EDGE + 44, right - 22, bottom - 14), 23f, Ink.heroCream)
        part("src") { p.line(text.duaReference, left, right, bottom - 12, 10.5f, Ink.goldSoft.faded(0.8f), align = Align.CENTER) }
        p.say(text.dua); p.say(text.duaReference)
    }

    /** A centred gold label. Returns its capsule. */
    private fun chip(title: String, size: Float, padding: Float, top: Float): RectF {
        val width = p.widthOf(title, size, bold = size > 10) + padding * 2
        val box = RectF((p.w - width) / 2, top, (p.w + width) / 2, top + size * 1.2f + 2)
        p.capsule(box, p.fill(Ink.goldSoft)); p.capsule(box, p.line(Ink.sand, 1f))
        p.line(title, box.left, box.right, box.top + 1, size, Ink.goldInk, bold = size > 10, align = Align.CENTER)
        return box
    }

    /** D121: the sky and the sun follow the clock. */
    private fun prayerRing() {
        val ring = p.ringSky(if (zone != null) SkyClock.of(now, today, zone) else null, next?.prayer)
        part("title") { p.line(tr("الصلاة القادمة"), left, right, EDGE, 11f, Ink.heroCream.faded(0.85f), bold = true, shadow = true) }
        if (next == null) {
            p.paragraph(tr("افتح وقار لتحديد مدينتك وتحديث المواقيت."), left, right, p.h / 2 - 12, 12f, Ink.heroCream, Align.CENTER)
            p.say(tr("افتح وقار لتحديد مدينتك وتحديث المواقيت."))
            return
        }
        sayNext()
        if (sample) badge(left, EDGE)
        else clock(next.time)?.let { part("time") { p.line(it, left, right, EDGE, 11f, Ink.heroCream, bold = true, align = Align.LEFT, shadow = true) } }
        val size = 92f
        val x = p.w / 2
        val y = EDGE + 17 + size / 2 + (p.h - 158) * 0.4f
        p.timeRing(x, y, size, 6f, waited, ring, ring.faded(0.3f))
        p.line(next.prayer.title, x - 34, x + 34, y - 20, 20f, Ink.heroCream, bold = true, align = Align.CENTER, shadow = true)
        counting(next.time, RectF(x - 34, y + 4, x + 34, y + 19), 11f, Ink.heroCream.faded(0.85f))
    }

    /**
     * D238 «د»: the leaf of the app's own Hijri calendar, with the nearest occasion under it. Umm al-Qura on the
     * phone, in the prayer location's zone; it needs no stored data. The leaf stays paper in the dark too.
     */
    private fun hijriDate() {
        val date = now.atZone(zone ?: ZoneId.systemDefault()).toLocalDate()
        val day = HijriDay(date)
        p.canvas.drawRect(p.all, p.fill(rgb(if (dark) 0x24211D else 0xE9DDC6)))
        val leaf = RectF(10f, 14f, p.w - 10, p.h - 12)
        fun sheet(box: RectF, color: Int) = p.canvas.drawPath(Path().apply {
            addRoundRect(box, floatArrayOf(5f, 5f, 5f, 5f, 14f, 14f, 14f, 14f), Path.Direction.CW)
        }, p.fill(color))
        sheet(RectF(leaf.left + 2, leaf.top + 7, leaf.right - 2, leaf.bottom + 7), rgb(if (dark) 0xA79F8E else 0xE4D8C0))
        sheet(RectF(leaf.left + 1, leaf.top + 4, leaf.right - 1, leaf.bottom + 4), rgb(if (dark) 0xC9C1B0 else 0xF3EBDA))
        sheet(leaf, rgb(if (dark) 0xEAE4D7 else 0xFFFDF6))
        p.canvas.save()
        p.canvas.clipPath(Path().apply { addRoundRect(leaf, floatArrayOf(5f, 5f, 5f, 5f, 14f, 14f, 14f, 14f), Path.Direction.CW) })
        p.canvas.drawRect(leaf.left, leaf.top, leaf.right, leaf.top + 28, p.fill(token(PanelColors.ACCENT, 0x254D32, false)))
        p.canvas.restore()
        val cream = rgb(0xFFF9EE)
        p.line(day.monthName, leaf.left + 10, leaf.right - 10, leaf.top + 6, 12.5f, cream, bold = true)
        p.line("${day.year}", leaf.left + 10, leaf.right - 10, leaf.top + 7.5f, 10.5f, cream.faded(0.85f), align = Align.LEFT)
        for (x in listOf(p.w / 2 - 30, p.w / 2 + 30)) {
            val ring = RectF(x - 4, 8f, x + 4, 24f)
            p.canvas.drawRoundRect(RectF(ring.left, ring.top + 1, ring.right, ring.bottom + 1), 4f, 4f, p.fill(rgb(0, 0.3f)))
            p.canvas.drawRoundRect(ring, 4f, 4f, android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
                shader = android.graphics.LinearGradient(ring.left, 0f, ring.right, 0f, intArrayOf(rgb(0x8E8A80), rgb(0xD9D5CC), rgb(0x8E8A80)), null, android.graphics.Shader.TileMode.CLAMP)
            })
        }
        badge(leaf.left + 6, leaf.top + 32)
        val forest = token(PanelColors.ACCENT, 0x254D32, false)
        val room = leaf.bottom - leaf.top - 28
        val top = leaf.top + 28 + (room - 100) * 0.25f
        p.line("${day.day}", leaf.left, leaf.right, top, 46f, forest, bold = true, align = Align.CENTER)
        part("weekday") { p.line(day.weekday, leaf.left + 6, leaf.right - 6, top + 49, 13f, rgb(0x25372B), bold = true, align = Align.CENTER) }
        val gregorian = "${date.dayOfMonth} ${day.gregorianMonthYear}"
        part("greg") { p.line(gregorian, leaf.left + 6, leaf.right - 6, top + 66, 10.5f, rgb(0x6B6459), align = Align.CENTER) }
        p.say(tr("{}، {}", day.fullText, gregorian))
        val coming = nearestOccasion(date)
        val gold = rgb(0x8A6224)
        val width = minOf(p.widthOf(coming, 10.5f, bold = true), leaf.width() - 34)
        val y = leaf.bottom - 19
        val x = (p.w + width + 16) / 2
        if (!on("occ")) return
        crescent(x - 6, y + 6.5f, 6f, rgb(0xB5873F))
        part("occ") { p.line(coming, leaf.left + 6, x - 16, y, 10.5f, gold, bold = true, align = Align.RIGHT, min = 0.6f) }
        p.say(coming)
    }

    private fun crescent(x: Float, y: Float, r: Float, color: Int) {
        val disc = Path().apply { addCircle(x, y, r, Path.Direction.CW) }
        disc.op(Path().apply { addCircle(x - r * 0.55f, y - r * 0.3f, r * 0.95f, Path.Direction.CW) }, Path.Op.DIFFERENCE)
        p.canvas.drawPath(disc, p.fill(color))
    }

    private val khatmaPages = snapshot?.khatmaPages ?: 0
    private val khatmaPercent = Arabic.progressPercent(khatmaPages / 604.0)

    /** D238 «هـ»: the surah, the juz and the page, the thirty juz in two rows, and what is left. */
    private fun khatma() {
        val paper = ground ?: rgb(if (dark) 0x1C1A17 else 0xFFF9EE)
        val ink = token(PanelColors.INK, if (dark) 0xEEE8DF else 0x25372B, dark)
        val muted = rgb(if (dark) 0xABA294 else 0x766E63)
        val done = if (dark) rgb(0x9FC2A3) else token(PanelColors.ACCENT, 0x254D32, false)
        val track = veil(0.18f, rgb(if (dark) 0x35302A else 0xE8DEC9))
        val gold = rgb(if (dark) 0xD9B56E else 0xCEAA62)
        p.canvas.drawRect(p.all, p.fill(paper))
        val l = 14f
        val r = p.w - 14
        val title = part("title", RectF(r, 13f, r, 13f)) { p.line(tr("الختمة"), l, r, 13f, 11.5f, muted, bold = true) }
        part("pct") { p.line(khatmaPercent, l, title.left - 6, 10.5f, 15f, done, bold = true, align = Align.LEFT) }
        badge(l + 44, 13f)
        val page = snapshot?.quranPage
        val surah = snapshot?.quranSurah?.let { tr("سورة {}", plainArabic(it)) } ?: tr("لم تبدأ القراءة بعد")
        part("surah") { p.line(surah, l, r, 34f, if (page == null) 15f else 19f, ink, bold = true, min = 0.6f) }
        val place = page?.let { tr("الجزء {} · صفحة {}", juzOf(it), it) }
        place?.let { part("page") { p.line(it, l, r, 59f, 11.5f, muted) } }
        val left = 604 - khatmaPages.coerceIn(0, 604)
        val footer = if (left == 0) tr("اكتملت الختمة") else tr("بقي {}", Arabic.pages(left))
        part("left") { p.line(footer, l, r, p.h - 13 - 13.5f, 11f, muted) }
        val gap = 2.5f
        val cell = (r - l - gap * 14) / 15
        val gridTop = p.h - 13 - 13.5f - 5 - 26.5f
        val pages = khatmaPages.coerceIn(0, 604)
        if (on("juz")) part("juz") { RectF(l, gridTop, r, gridTop + 26.5f) }
        for (i in 0 until if (on("juz")) 30 else 0) {
            val start = JUZ_STARTS[i]
            val end = JUZ_STARTS.getOrElse(i + 1) { 605 } - 1
            val x = r - (cell + gap) * (i % 15) - cell
            val box = RectF(x, gridTop + (i / 15) * (12 + gap), x + cell, gridTop + (i / 15) * (12 + gap) + 12)
            val color = if (pages >= end) done else track
            p.canvas.drawRoundRect(box, 2f, 2f, p.fill(color))
            if (pages in start until end) {
                val part = (pages - start + 1f) / (end - start + 1)
                p.canvas.save()
                p.canvas.clipRect(box.right - box.width() * part, box.top, box.right, box.bottom)
                p.canvas.drawRoundRect(box, 2f, 2f, p.fill(gold))
                p.canvas.restore()
            }
        }
        p.say(tr("الختمة {}", khatmaPercent)); p.say(surah); place?.let(p::say); p.say(footer)
    }

    // «الصلاة القادمة» in ivory and forest, small and medium (D43, D157)

    private val warmInk = rgb(if (dark) 0xF7F6EF else 0x294936)
    private val warmMuted = rgb(if (dark) 0xD4E3D1 else 0x5C755E)
    private val warmPill = veil(0.16f, rgb(if (dark) 0x456B4F else 0xE6EBDE))
    private val inset = if (wide) 24f else 21f

    private fun approvedPrayer() {
        p.canvas.drawRect(p.all, p.fill(ground ?: rgb(if (dark) 0x294936 else 0xFBFAF5)))
        p.canvas.drawPath(archPath(RectF(p.w - 86, p.h - 73, p.w - 2, p.h + 32), 28f, 19f), p.line(if (dark) rgb(0xFFFFFF, 0.08f) else rgb(0x5C755E, 0.10f), 1f))
        val entered = if (today != null) snapshot?.entered(now) else null
        val l = inset
        val r = p.w - inset
        part("title") { p.line(if (entered != null) tr("دخل وقت الصلاة") else tr("الصلاة القادمة"), l, r, inset, if (wide) 14f else 11f, warmMuted, bold = true) }
        p.icon(Icons.Rounded.NotificationsNone, l + 7, inset + if (wide) 8 else 6, if (wide) 16f else 13f, warmMuted)
        badge(l + 18, inset)
        when {
            entered != null -> enteredPrayer(entered, l, r)
            // Without today's times this kind asks for an update, as on the iPhone.
            today == null || next == null -> {
                p.paragraph(tr("افتح وقار لتحديث المواقيت"), l, r, inset + 26, 15f, warmInk)
                p.say(tr("الصلاة القادمة")); p.say(tr("افتح وقار لتحديث المواقيت"))
            }
            wide -> comingWide(next, l, r)
            else -> {
                sayNext()
                p.line(next.prayer.title, l, r, inset + 17, 24f, warmInk, bold = true)
                clock(next.time)?.let { part("time") { p.line(it, l, r, inset + 47, 12f, warmInk, bold = true) } }
                part("left") { p.line(tr("متبقٍّ على الأذان"), l, r, inset + 68, 10f, warmMuted) }
                pill(next, RectF(l, inset + 84, r, inset + 112), 15f)
            }
        }
    }

    /** The first thirty minutes after an adhan. */
    private fun enteredPrayer(entered: PrayerMoment, l: Float, r: Float) {
        val name = if (wide) 31f else 26f
        val small = if (wide) 13f else 11f
        val gap = if (wide) 8f else 7f
        var y = inset + if (wide) 23 else 18
        p.line(entered.prayer.title, l, r, y, name, warmInk, bold = true)
        y += name * 1.2f + gap
        val since = p.line(tr("منذ الأذان"), l, r, y, small, warmMuted)
        p.live(entered.time, now, RectF(l, y, since.left - 4, y + small * 1.3f), small, warmMuted, align = Align.RIGHT, countsDown = false)
        p.say(tr("دخل وقت الصلاة: {}", entered.prayer.title)); p.say(tr("منذ الأذان"))
        next?.let {
            val line = tr("التالية: {} {}", it.prayer.title, clock(it.time).orEmpty())
            p.line(line, l, r, y + small * 1.2f + gap, if (wide) 12f else 10f, warmMuted)
            p.say(line)
        }
    }

    /** The ring, the prayer and its time at the right; the time left and the city at the left. */
    private fun comingWide(next: PrayerMoment, l: Float, r: Float) {
        sayNext()
        val middle = (inset + 22 + p.h - inset) / 2
        p.timeRing(r - 28, middle, 56f, 5f, waited, warmInk, if (waited == null) warmPill else warmInk.faded(0.18f))
        p.icon(Icons.Rounded.NightsStay, r - 28, middle, 25f, warmMuted)
        val column = l + 128
        p.line(next.prayer.title, column + 6, r - 68, middle - 26, 28f, warmInk, bold = true)
        clock(next.time)?.let { part("time") { p.line(it, column + 6, r - 68, middle + 9, 15f, warmMuted, bold = true) } }
        val top = middle - if (city != null) 38 else 30
        part("left") { p.line(tr("متبقٍّ على الأذان"), l, column, top, 11f, warmMuted, align = Align.CENTER, min = 0.8f) }
        pill(next, RectF(l, top + 18, column, top + 59), 23f)
        city?.let {
            val box = p.line(it, l + 14, column - 14, top + 63, 11f, warmMuted, align = Align.CENTER, min = 0.8f)
            p.icon(Icons.Rounded.NearMe, box.right + 8, box.centerY(), 12f, warmMuted)
        }
    }

    private fun pill(next: PrayerMoment, box: RectF, size: Float) {
        if (!on("cd")) return
        if (look != null) p.part("cd", box)
        p.capsule(box, p.fill(warmPill))
        p.live(next.time, now, RectF(box.left + 8, box.top, box.right - 8, box.bottom), size, warmInk)
    }

    // Medium

    /** The six times in order; sunrise (null) marks a time, it is not a prayer. */
    private fun times(day: WidgetDay): List<Pair<Prayer?, Instant>> = buildList {
        day.moments.forEachIndexed { i, moment ->
            add(moment.prayer to moment.time)
            if (i == 0 && on("sun")) day.sunrise?.let { add(null to Instant.ofEpochMilli(it)) }
        }
    }

    /** [large] tiles have the countdown inside the coming prayer's tile. [ground] paints a tile's back. Passed times fade. */
    private fun tiles(day: WidgetDay, top: Float, floor: Float, large: Boolean, ground: (Prayer?, RectF) -> Unit) {
        val times = times(day)
        val width = (right - left - 4 * (times.size - 1)) / times.size
        for ((i, time) in times.withIndex()) {
            val (prayer, at) = time
            val name = prayer?.title ?: tr("الشروق")
            p.say("$name ${clock(at).orEmpty()}")
            val coming = at == next?.time
            val box = RectF(right - (width + 4) * i - width, top, right - (width + 4) * i, floor)
            if (coming && large) box.inset(-width * 0.02f, -(floor - top) * 0.02f)
            val layer = if (!coming && at < now) p.canvas.saveLayerAlpha(box, if (large) 107 else 115) else p.canvas.save()
            ground(prayer, box)
            if (coming) p.canvas.drawRoundRect(box, 12f, 12f, p.line(Ink.skyGold, 2f))
            val counts = coming && large && on("cd")
            var y = box.centerY() - if (counts) 29 else 22
            if (on("icons")) p.icon(skyOf(prayer ?: Prayer.MAGHRIB).icon, box.centerX(), y + 7, 13f, Ink.skyGold)
            y += 15
            p.line(name, box.left + 2, box.right - 2, y, 9.5f, creamQuiet, bold = coming, align = Align.CENTER)
            y += 13
            p.line(clock(at) ?: "—", box.left + 2, box.right - 2, y, 12f, Ink.cream, bold = true, align = Align.CENTER, min = 0.6f)
            if (counts) {
                val pill = RectF(box.left + 4, y + 17, box.right - 4, y + 30)
                p.capsule(pill, p.fill(rgb(0, 0.25f)))
                if (look != null) p.part("cd", pill)
                p.live(at, now, RectF(pill.left + 2, pill.top, pill.right - 2, pill.bottom), 9f, Ink.cream)
            }
            p.canvas.restoreToCount(layer)
        }
    }

    /** D161, D168: each time is a tile in its own sky. */
    private fun prayerTimes() {
        ground?.let { p.canvas.drawRect(p.all, p.fill(it)) } ?: p.paperOrNight(next?.prayer, dark)
        val muted = if (dark) rgb(Ink.CREAM, 0.72f) else Ink.muted
        part("title") { p.line(tr("مواقيت الصلاة"), left, right, EDGE, 11f, muted, bold = true) }
        badge(cityLabel(10.5f, muted) + 4, EDGE)
        p.say(tr("مواقيت الصلاة"))
        if (today == null) { stale(tr("افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم."), if (dark) Ink.cream else Ink.ink, Ink.muted); return }
        sayNext()
        tiles(today, EDGE + 21, bottom, large = true) { prayer, box -> p.canvas.drawRoundRect(box, 12f, 12f, p.vertical(box, tileSky(prayer))) }
    }

    private class CardLook(val text: Int, val quiet: Int, val ground: Int, val edge: Int?, val button: Int, val buttonText: Int, val mark: Int)

    private fun inCard(box: RectF, edge: Int?, draw: () -> Unit) {
        p.canvas.save()
        p.canvas.clipPath(Path().apply { addRoundRect(box, 14f, 14f, Path.Direction.CW) })
        draw()
        p.canvas.restore()
        edge?.let { p.canvas.drawRoundRect(box, 14f, 14f, p.line(it, 1f)) }
    }

    /** The reading bookmark as a card (D159, D162). */
    private fun quranCard(box: RectF, look: CardLook, ayahSize: Float) {
        inCard(box, look.edge) {
            p.canvas.drawRect(box, p.fill(look.ground))
            p.ribbon(box.left + 8, box.top, 12f, 30f)
        }
        val l = box.left + 10
        val r = box.right - 10
        val page = snapshot?.quranPage
        val place = if (page == null) tr("القرآن") else tr("وقفت عند · {}", listOfNotNull(snapshot.quranSurah, "$page").joinToString(" "))
        p.line(place, l + 18, r, box.top + 10, 10f, look.quiet, bold = true)
        val (words, mark) = ayahParts()
        when {
            page == null -> p.paragraph(tr("افتح القرآن لتبدأ وردك."), l, r, box.top + 28, 12f, look.text)
            words != null -> p.opening(words, l, r, box.top + 23, ayahSize, look.text, 1f)
            else -> snapshot.quranSurah?.let { p.line(tr("سورة {}", it), l, r, box.top + 25, ayahSize + 2, look.text, min = 0.8f, mushaf = true) }
        }
        val button = p.button(if (page == null) tr("ابدأ ←") else tr("تابع ←"), 10.5f, look.buttonText, look.button, l, null, box.bottom - 8, 10f, 2f)
        if (page != null && mark != null) p.line(mark, button.right + 4, r, button.centerY() - 12, 20f, look.mark, mushaf = true)
        p.tap(DeepLink.QuranResume, if (page == null) tr("{}، ابدأ", place) else tr("{}، تابع", place), box)
    }

    private fun adhkarCard(box: RectF, shade: Boolean, edge: Int?) {
        val moment = AdhkarMoment.at(now, zone ?: ZoneId.systemDefault())
        inCard(box, edge) {
            p.adhkarSky(moment, box, compact = true)
            if (shade) p.canvas.drawRect(box, p.fill(rgb(0, 0.26f)))
        }
        val l = box.left + 10
        val r = box.right - 10
        p.line(tr("الأذكار"), l, r, box.top + 10, 10f, moment.text.faded(0.8f), bold = true)
        val button = p.button(tr("ابدأ ←"), 10.5f, moment.buttonText, moment.button, null, r, box.bottom - 10, 10f, 2f)
        p.line(moment.title, l, r, button.top - 23, 15f, moment.text, bold = true)
        p.tap(DeepLink.Tab(WaqarTab.ADHKAR), tr("{}، ابدأ", moment.title), box)
    }

    /** D162, D169: the Quran bookmark and the adhkar of the moment, each opening its own place. */
    private fun dailyWird() {
        ground?.let { p.canvas.drawRect(p.all, p.fill(it)) } ?: p.paperOrNight(next?.prayer, dark)
        val muted = if (dark) rgb(Ink.CREAM, 0.72f) else Ink.muted
        part("title") { p.line(tr("ورد اليوم"), left, right, EDGE, 10.5f, muted, bold = true) }
        val share = part("pct") { p.line(tr("الختمة {}", khatmaPercent), left, right - 70, EDGE, 10.5f, muted, bold = true, align = Align.LEFT) }
        badge(share.right + 4, EDGE)
        p.say(tr("ورد اليوم")); p.say(tr("الختمة {}", khatmaPercent))
        val top = EDGE + 19
        val card = if (dark) CardLook(Ink.cream, muted, rgb(0xFFFFFF, 0.10f), null, Ink.ribbon, Ink.onGold, Ink.ribbon)
            else CardLook(Ink.forest, muted, Ink.sageSoft, null, Ink.forest, Ink.ivory, Ink.ribbon)
        // One card alone takes the whole width.
        val both = on("quran") && on("adhkar")
        part("quran") { RectF(if (both) left + 130 else left, top, right, bottom).also { quranCard(it, card, 14f) } }
        part("adhkar") { RectF(left, top, if (both) left + 124 else right, bottom).also { adhkarCard(it, shade = dark, edge = if (dark) Ink.skyGold.faded(0.35f) else null) } }
    }

    private fun dailyVerse() {
        p.verseFrame()
        p.say(tr("آية اليوم"))
        val chip = part("title", RectF(left, EDGE, right, EDGE)) { chip(tr("آية اليوم"), 11f, 14f, EDGE + 2) }
        badge(left + 8, EDGE + 2)
        if (text == null) {
            p.paragraph(tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."), left, right, p.h / 2, 12f, Ink.muted, Align.CENTER)
            p.say(tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."))
            return
        }
        p.sacred(text.verse, RectF(left + 8, chip.bottom + 2, right - 8, bottom - 17), 19f, Ink.forest)
        val source = tr("سورة {}", plainArabic(text.verseReference.orEmpty()))
        p.say(text.verse); p.say(source)
        if (!on("ref")) return
        val box = part("ref") { p.line(source, left + 40, right - 40, bottom - 15, 10.5f, Ink.goldInk, align = Align.CENTER) }
        for (x in listOf(box.left - 32, box.right + 6)) p.canvas.drawRect(x, box.centerY() - 0.5f, x + 26, box.centerY() + 0.5f, p.fill(Ink.sand))
    }

    /** D243 «من وقار»: the owner's words in one of three styles; without them, the verse of the day. */
    private fun panel() {
        val shown = snapshot?.panelWidget ?: return dailyVerse()
        val page = token(PanelColors.PAGE, if (dark) 0x121110 else 0xF5F0E8, dark)
        val ink = token(PanelColors.INK, if (dark) 0xEEE8DF else 0x25372B, dark)
        val accent = token(PanelColors.ACCENT, if (dark) 0xD9B56E else 0x254D32, dark)
        val gold = token(PanelColors.GOLD, if (dark) 0xD9B56E else 0xB5873F, dark)
        val title = shown.title
        val body = shown.body
        when (shown.style) {
            PanelWidget.PHOTO_TEXT -> {
                val photo = panelImage
                if (photo != null) p.picture(photo, p.all, 0f) else p.canvas.drawRect(p.all, p.diagonal(p.all, Ink.heroTop, Ink.heroBottom))
                p.canvas.drawRect(p.all, p.vertical(p.all, intArrayOf(rgb(0, 0f), rgb(0, 0.12f), rgb(0, 0.62f)), floatArrayOf(0f, 0.35f, 1f)))
                badge(left, EDGE)
                val size = if (wide) 17f else 15f
                val top = if (body.isEmpty()) bottom - size * 1.2f else p.h * 0.45f
                if (title.isNotEmpty()) p.line(title, left, right, top, size, Ink.cream, bold = true, shadow = true)
                val below = if (title.isEmpty()) top else top + size * 1.2f + 3
                if (body.isNotEmpty()) p.fitted(body, RectF(left, below, right, bottom), if (wide) 12f else 11f, Ink.cream.faded(0.92f), bold = false, align = Align.RIGHT, spacing = 1.35f)
            }
            PanelWidget.NUMBER_TITLE -> {
                p.canvas.drawRect(p.all, p.fill(page))
                p.canvas.drawRoundRect(7f, 7f, p.w - 7, p.h - 7, 21f, 21f, p.line(gold.faded(0.45f), 1.2f))
                badge(left, EDGE)
                val number = shown.number.orEmpty()
                p.say(number)
                val box = p.line(number, left, right, EDGE + 2, if (wide) 50f else 44f, accent, bold = true, align = Align.CENTER, min = 0.4f)
                var y = box.bottom + 2
                if (title.isNotEmpty()) { p.line(title, left, right, y, 14f, ink, bold = true, align = Align.CENTER); y += 14f * 1.2f + 4 }
                if (body.isNotEmpty() && y < bottom - 12) p.fitted(body, RectF(left, y, right, bottom), 11f, ink.faded(0.75f), bold = false, spacing = 1.35f)
            }
            else -> {
                p.canvas.drawRect(p.all, p.fill(page))
                p.canvas.drawRoundRect(7f, 7f, p.w - 7, p.h - 7, 21f, 21f, p.line(gold.faded(0.45f), 1.2f))
                badge(left, EDGE)
                val head = if (title.isNotEmpty() && body.isNotEmpty()) p.line(title, left, right, EDGE, 11f, gold, bold = true, align = Align.CENTER) else null
                p.fitted(body.ifEmpty { title }, RectF(left + 4, (head?.bottom ?: EDGE) + 4, right - 4, bottom), if (wide) 22f else 18f, ink)
            }
        }
        p.say(title); p.say(body)
    }

    /** D268 «الصورة كاملة» (owner, 2026-12-28), as approved. */
    private fun nameOfDay() {
        val shown = name ?: return dailyVerse()
        p.canvas.drawRect(p.all, p.fill(shown.tint))
        shown.draw(p, wide)
        badge(15f, 12f)
    }

    // Large

    /** D163: the whole day on the coming prayer's sky. */
    private fun dailySummary() {
        p.prayerSky(next?.prayer, dark)
        part("title") { p.line(tr("ملخص اليوم"), left, right, EDGE, 11f, creamQuiet, bold = true) }
        badge(cityLabel(11f, creamQuiet) + 4, EDGE)
        p.say(tr("ملخص اليوم"))
        var y = EDGE + 23
        if (next != null) {
            sayNext()
            p.line(tr("الصلاة القادمة"), left, right, y, 10.5f, rgb(Ink.CREAM, 0.8f))
            val name = p.line(next.prayer.title, left + 145, right, y + 13, 24f, Ink.cream, bold = true)
            clock(next.time)?.let { p.line(it, left + 145, name.left - 5, y + 25, 12f, creamQuiet) }
            counting(next.time, RectF(left, y + 6, left + 140, y + 43), 28f, Ink.cream, Align.LEFT)
            waitBar(y + 49)
            y += 63
        }
        if (today != null && !on("mini")) Unit
        else if (today != null) {
            if (look != null) p.part("mini", RectF(left, y, right, y + 66))
            tiles(today, y, y + 66, large = false) { _, box ->
                p.canvas.drawRoundRect(box, 12f, 12f, p.fill(rgb(0xFFFFFF, 0.16f)))
                p.canvas.drawRoundRect(box, 12f, 12f, p.line(rgb(0xFFFFFF, 0.22f), 1f))
            }
            y += 76
        } else y = stale(tr("افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم."), Ink.cream, creamQuiet, top = y) + 10
        val glass = CardLook(Ink.cream, rgb(Ink.CREAM, 0.8f), rgb(0xFFFFFF, 0.16f), rgb(0xFFFFFF, 0.22f), Ink.skyGold, Ink.onGold, Ink.skyGold)
        val both = on("verse") && on("dhikr")
        part("verse") { RectF(if (both) left + 124 else left, y, right, bottom).also { quranCard(it, glass, 15f) } }
        part("dhikr") { RectF(left, y, if (both) left + 118 else right, bottom).also { adhkarCard(it, shade = false, edge = rgb(0xFFFFFF, 0.28f)) } }
    }

    // D238

    private val paper = ground ?: rgb(if (dark) 0x1C1A17 else 0xFFF9EE)
    private val paperInk = rgb(if (dark) 0xEEE8DF else 0x25372B)
    private val paperMuted = rgb(if (dark) 0xABA294 else 0x766E63)
    private val paperTrack = veil(0.18f, rgb(if (dark) 0x35302A else 0xE8DEC9))
    private val paperGold = rgb(if (dark) 0xE3C27E else 0xCEAA62)
    private val paperKey = veil(0.13f, rgb(if (dark) 0x2C2823 else 0xF1E6CF))

    /** «28»: the six times of the day as a list; the coming one is larger, on forest, with its countdown. */
    private fun prayerList() {
        p.canvas.drawRect(p.all, p.fill(paper))
        val l = 14f
        val r = p.w - 14
        val date = now.atZone(zone ?: ZoneId.systemDefault()).toLocalDate()
        val hijri = HijriDay(date)
        val title = tr("{} {} {}", hijri.weekday, hijri.day, hijri.monthName)
        val head = part("title", RectF(r - 6, 15f, r - 6, 15f)) { p.line(title, l + 6, r - 6, 15f, 19f, paperInk, bold = true) }
        city?.let { part("city") { p.line(it, l + 6, head.left - 8, 19f, 13f, paperMuted, align = Align.LEFT, min = 0.8f) } }
        badge(l + 6, 40f)
        p.say(title)
        if (today == null) { stale(tr("افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم."), paperInk, paperMuted, top = 60f); return }
        sayNext()
        val times = times(today)
        val top = 15f + 19 * 1.3f + 6
        val units = times.size - 1 + 1.35f
        val unit = (p.h - 12 - top) / units
        var y = top
        for ((prayer, at) in times) {
            val coming = at == next?.time
            val height = if (coming) unit * 1.35f else unit
            val box = RectF(l, y, r, y + height)
            y += height
            val name = prayer?.title ?: tr("الشروق")
            p.say("$name ${clock(at).orEmpty()}")
            val layer = if (!coming && at < now) p.canvas.saveLayerAlpha(box, 140) else p.canvas.save()
            val text = if (coming) rgb(0xFFF9EE) else paperInk
            if (coming) p.canvas.drawRoundRect(box, 15f, 15f, p.fill(veil(0.16f, rgb(0x254D32))))
            val icon = if (coming) 24f else 20f
            if (on("icons")) p.icon(skyOf(prayer ?: Prayer.MAGHRIB).icon, box.right - 12 - icon / 2, box.centerY(), icon, if (coming) Ink.skyGold else Ink.gold)
            val size = if (coming) 21f else 18f
            val shown = p.line(name, box.left + 100, box.right - 12 - icon - 11, box.centerY() - size * 0.62f, size, text, bold = coming)
            val time = clock(at) ?: "—"
            p.line(time, box.left + 12, box.left + 110, box.centerY() - 20 * 0.62f - (if (coming) 0.6f else 0f), if (coming) 21f else 20f, text, bold = true, align = Align.LEFT)
            if (coming) {
                val label = tr("بعد")
                val digits = p.widthOf("0:00:00", 13f, bold = true)
                val width = p.widthOf(label, 13f) + digits + 26
                val pill = RectF(shown.left - 11 - width, box.centerY() - 11, shown.left - 11, box.centerY() + 11)
                if (pill.left > box.left + 100 && on("cd")) {
                    if (look != null) p.part("cd", pill)
                    p.capsule(pill, p.fill(rgb(0xFFFFFF, 0.16f)))
                    val word = p.line(label, pill.left + 10, pill.right - 10, pill.top + 2.5f, 13f, text)
                    p.live(at, now, RectF(pill.left + 8, pill.top, word.left - 4, pill.bottom), 13f, text, align = Align.RIGHT)
                }
            }
            p.canvas.restoreToCount(layer)
        }
    }

    // Design 96 (owner, 2026-12-23): «١» and «٤», each its own widget, in the colours of the app's look.

    /** The app's three looks: ivory by day, warm charcoal, and the olive night. */
    private class LookColors(
        val card: Int, val ink: Int, val muted: Int, val soft: Int, val rule: Int, val gold: Int, val heroTop: Int, val heroBottom: Int, val heroGold: Int,
    )

    private val colors = when {
        olive -> LookColors(rgb(0x252F28), rgb(0xF1EBDD), rgb(0xB3AE9C), rgb(0x2F3A31), rgb(0xF1EBDD, 0.09f), rgb(0xD9B56E), rgb(0x33402F), rgb(0x18221C), rgb(0xD9B56E))
        veiled -> LookColors(rgb(0), rgb(0xF4EFE4), rgb(0xF4EFE4, 0.7f), rgb(0xFFFFFF, 0.12f), rgb(0xFFFFFF, 0.14f), rgb(0xE3C27E), rgb(0xFFFFFF, 0.16f), rgb(0xFFFFFF, 0.1f), rgb(0xE3C27E))
        dark -> LookColors(rgb(0x1C1A17), rgb(0xEEE8DF), rgb(0xABA294), rgb(0x2A2620), rgb(0xEEE8DF, 0.09f), rgb(0xD9B56E), rgb(0x3A3226), rgb(0x1E1B17), rgb(0xD9B56E))
        else -> LookColors(rgb(0xFFFAF3), rgb(0x25372B), rgb(0x6B6459), rgb(0xE1E5D5), rgb(0x25372B, 0.1f), rgb(0xB5873F), rgb(0x2B5A3C), rgb(0x183F29), rgb(0xE3C995))
    }
    private val onHero = rgb(0xFFF9EC)

    /** The Hijri day and the city on the card, then the coming prayer; null with «المواقيت غير محدّثة» when there is none. */
    private fun lookHead(): PrayerMoment? {
        val c = colors
        p.canvas.drawRect(p.all, p.fill(ground ?: c.card))
        val date = now.atZone(zone ?: ZoneId.systemDefault()).toLocalDate()
        val hijri = HijriDay(date)
        val title = tr("{} {} {}", hijri.weekday, hijri.day, hijri.monthName)
        val head = part("title", RectF(right, 14f, right, 14f)) { p.line(title, left + 90, right, 14f, 16f, c.ink, bold = true) }
        city?.let { part("city") { p.line(it, left, head.left - 8, 16f, 12.5f, c.muted, align = Align.LEFT, min = 0.8f) } }
        badge(left, 31f)
        p.say(title)
        if (today == null || next == null) { stale(tr("افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم."), c.ink, c.muted, top = 60f); return null }
        sayNext()
        return next
    }

    private fun hero(box: RectF) = p.canvas.drawRoundRect(box, 20f, 20f, p.vertical(box, intArrayOf(colors.heroTop, colors.heroBottom)))

    /** «١»: the coming prayer in a short band with how long is left and a bar that fills; the other five below, the times in one column. */
    private fun prayerTidy() {
        val coming = lookHead() ?: return
        val c = colors
        val band = RectF(left, 44f, right, 140f)
        hero(band)
        val icon = 20f
        if (on("icons")) p.icon(skyOf(coming.prayer).icon, band.right - 14 - icon / 2, band.top + 27, icon, c.heroGold)
        p.line(coming.prayer.title, band.left + 130, band.right - 14 - icon - 8, band.top + 13, 22f, onHero, bold = true)
        p.line(clock(coming.time) ?: "—", band.left + 14, band.left + 130, band.top + 13, 22f, onHero, bold = true, align = Align.LEFT)
        val bar = RectF(band.left + 14, band.top + 52, band.right - 14, band.top + 57)
        if (on("bar")) p.capsule(bar, p.fill(rgb(0xFFFFFF, 0.18f)))
        if (on("bar") && look != null) p.part("bar", RectF(bar.left, bar.top - 4, bar.right, bar.bottom + 4))
        waited?.takeIf { on("bar") }?.let { p.capsule(RectF(bar.right - maxOf(5f, bar.width() * it), bar.top, bar.right, bar.bottom), p.fill(c.heroGold)) }
        part("left") { p.line(tr("متبقٍّ|ويدجت"), band.left + 130, band.right - 14, band.top + 66, 12.5f, onHero.faded(0.85f)) }
        counting(coming.time, RectF(band.left + 14, band.top + 63, band.left + 130, band.top + 85), 15f, onHero, Align.LEFT)
        val rows = times(today!!).filter { it.first == null || it.first != coming.prayer }
        val top = band.bottom + 6
        val unit = (p.h - 10 - top) / rows.size
        rows.forEachIndexed { i, (prayer, at) ->
            val box = RectF(left, top + i * unit, right, top + (i + 1) * unit)
            val name = prayer?.title ?: tr("الشروق")
            p.say("$name ${clock(at).orEmpty()}")
            if (i < rows.size - 1) p.canvas.drawLine(box.left, box.bottom, box.right, box.bottom, p.line(c.rule, 1f))
            val layer = if (at < now) p.canvas.saveLayerAlpha(box, 115) else p.canvas.save()
            if (on("icons")) p.icon(skyOf(prayer ?: Prayer.MAGHRIB).icon, box.right - 4 - 9, box.centerY(), 18f, c.gold)
            p.line(name, box.left + 110, box.right - 4 - 18 - 9, box.centerY() - 15 * 0.62f, 15f, c.ink)
            p.line(clock(at) ?: "—", box.left + 4, box.left + 110, box.centerY() - 15 * 0.62f, 15f, c.ink, bold = true, align = Align.LEFT)
            p.canvas.restoreToCount(layer)
        }
    }

    /** «٤»: how long is left in large digits beside the coming prayer's name; the six below in two columns, the coming one ringed in gold. */
    private fun prayerCount() {
        val coming = lookHead() ?: return
        val c = colors
        val band = RectF(left, 44f, right, 128f)
        hero(band)
        p.line(tr("القادمة"), band.left + 160, band.right - 16, band.top + 14, 12f, onHero.faded(0.8f))
        p.line(coming.prayer.title, band.left + 160, band.right - 16, band.top + 33, 24f, onHero, bold = true)
        part("left") { p.line(tr("متبقٍّ|ويدجت"), band.left + 16, band.left + 160, band.top + 14, 12f, onHero.faded(0.8f), align = Align.LEFT) }
        counting(coming.time, RectF(band.left + 16, band.top + 30, band.left + 168, band.top + 72), 30f, onHero, Align.LEFT)
        val times = times(today!!)
        val gap = 7f
        val top = band.bottom + 10
        val width = (right - left - gap) / 2
        val rows = (times.size + 1) / 2
        val height = (p.h - 12 - top - gap * (rows - 1)) / rows
        times.forEachIndexed { i, (prayer, at) ->
            // The first of each pair on the right, where Arabic starts.
            val end = right - (i % 2) * (width + gap)
            val y = top + (i / 2) * (height + gap)
            val box = RectF(end - width, y, end, y + height)
            val name = prayer?.title ?: tr("الشروق")
            p.say("$name ${clock(at).orEmpty()}")
            val isNext = at == coming.time
            val layer = if (!isNext && at < now) p.canvas.saveLayerAlpha(box, 128) else p.canvas.save()
            p.canvas.drawRoundRect(box, 14f, 14f, p.fill(c.soft))
            if (isNext) p.canvas.drawRoundRect(RectF(box.left + 1, box.top + 1, box.right - 1, box.bottom - 1), 13f, 13f, p.line(c.gold, 2f))
            if (on("icons")) p.icon(skyOf(prayer ?: Prayer.MAGHRIB).icon, box.right - 10 - 8, box.centerY(), 16f, c.gold)
            p.line(name, box.left + 70, box.right - 10 - 16 - 6, box.centerY() - 14 * 0.62f, 14f, c.ink)
            p.line(clock(at) ?: "—", box.left + 10, box.left + 72, box.centerY() - 14 * 0.62f, 14f, c.ink, bold = true, align = Align.LEFT)
            p.canvas.restoreToCount(layer)
        }
    }

    /** «29» and «32» (D238): five adhkar of the morning or the evening, counted on the widget itself. */
    private fun adhkarCount(large: Boolean) {
        p.canvas.drawRect(p.all, p.fill(paper))
        val (timed, period) = WidgetAdhkarCount.section(now, snapshot)
        val list = snapshot?.widgetAdhkar?.get(timed)
        val l = if (large) 16f else 14f
        val r = p.w - l
        if (list == null || list.items.isEmpty()) {
            p.line(timed.title, l, r, 15f, 17f, paperInk, bold = true)
            badge(l, 15f)
            p.paragraph(tr("افتح وقار لتظهر الأذكار هنا."), l, r, p.h / 2 - 10, 14f, paperMuted, Align.CENTER)
            p.say(timed.title); p.say(tr("افتح وقار لتظهر الأذكار هنا."))
            return
        }
        val count = WidgetAdhkarCount.current(extras.adhkarCount, period, list)
        val n = list.items.size
        val shownAt = if (count.done) n else count.at + 1
        val of = tr("{} من {}", shownAt, n)
        val forest = if (dark) rgb(0x2F6244) else token(PanelColors.ACCENT, 0x254D32, false)
        val button = 98f
        if (large) {
            val head = part("title", RectF(r, 15f, r, 15f)) { p.line(timed.title, l, r, 15f, 17f, paperInk, bold = true) }
            part("step") { p.line(of, l, head.left - 8, 17.5f, 13f, paperMuted, align = Align.LEFT) }
            badge(l + 46, 17f)
            bars(count, list.items.map { it.count }, l, r, 15f + 17 * 1.2f + 10)
        } else {
            val column = l + button + 12
            part("title") { p.line(tr("{} · {}", timed.title, of), column, r, 13f, 12f, paperMuted, bold = true) }
            badge(column, 13f)
            bars(count, list.items.map { it.count }, column, r, p.h - 13 - 5)
        }
        p.say(timed.title); p.say(of)
        if (count.done) { adhkarDone(timed, list.rest, large); return }
        val dhikr = list.items[count.at]
        val left = count.left[count.at]
        p.say(dhikr.text); p.say(tr("بقي {}", left))
        if (large) {
            val y = p.h - 14 - button / 2
            p.fitted(dhikr.text, RectF(l + 4, 15f + 17 * 1.2f + 10 + 5 + 10, r - 4, y - button / 2 - 10), 23f, paperInk)
            countButton(p.w / 2, y, left, dhikr.count, forest)
            val rtl = Words.language.isRtl
            if (on("arrows")) for ((x, step) in listOf(r - 14 - 23 to -1, l + 14 + 23 to 1)) {
                if (look != null) p.part("arrows", RectF(x - 23, y - 23, x + 23, y + 23))
                p.disc(x, y, 23f, paperKey)
                val chevron = if ((step < 0) == rtl) Icons.Rounded.ChevronRight else Icons.Rounded.ChevronLeft
                p.icon(chevron, x, y, 26f, paperInk)
                p.tap(DeepLink.Adhkar(timed), if (step < 0) tr("الذي قبله") else tr("الذي بعده"), RectF(x - 27, y - 27, x + 27, y + 27), "adhkar:move:$step")
            }
        } else {
            val y = p.h / 2
            countButton(l + button / 2, y, left, dhikr.count, forest)
            p.fitted(dhikr.text, RectF(l + button + 12, 13f + 12 * 1.3f + 4, r, p.h - 13 - 5 - 6), 17f, paperInk, align = Align.RIGHT)
        }
    }

    private fun bars(count: WidgetAdhkarCount, counts: List<Int>, l: Float, r: Float, top: Float) {
        if (!on("bar")) return
        if (look != null) p.part("bar", RectF(l, top - 4, r, top + 9))
        val gap = 5f
        val width = (r - l - gap * (counts.size - 1)) / counts.size
        for (i in counts.indices) {
            val x = r - (width + gap) * i - width
            val box = RectF(x, top, x + width, top + 5)
            p.capsule(box, p.fill(paperTrack))
            val filled = (1 - count.left.getOrElse(i) { counts[i] }.toFloat() / counts[i]).coerceIn(0f, 1f)
            if (filled > 0) p.capsule(RectF(box.right - maxOf(5f, box.width() * filled), box.top, box.right, box.bottom), p.fill(paperGold))
        }
    }

    /** The big button: what is left of this dhikr in a ring that fills as it is said. */
    private fun countButton(x: Float, y: Float, left: Int, total: Int, forest: Int) {
        p.disc(x, y, 39f, forest)
        p.timeRing(x, y, 96f, 6f, (1 - left.toFloat() / total).coerceIn(0f, 1f), paperGold, paperTrack)
        val cream = rgb(0xFFF9EE)
        p.line("$left", x - 36, x + 36, y - 25, 33f, cream, bold = true, align = Align.CENTER, min = 0.5f)
        p.line(tr("متبقٍّ|ويدجت"), x - 36, x + 36, y + 13, 12f, cream, align = Align.CENTER)
        p.tap(DeepLink.Tab(WaqarTab.ADHKAR), tr("عدّ"), RectF(x - 49, y - 49, x + 49, y + 49), "adhkar:count")
    }

    private fun adhkarDone(timed: TimedAdhkar, rest: Int, large: Boolean) {
        val middle = if (large) (p.h + 50) / 2 else p.h / 2 + 4
        val title = tr("تقبّل الله")
        val detail = if (rest > 0) tr("أنهيت ما هنا، وبقي {} في التطبيق", rest) else tr("أنهيتها كلها")
        val scale = if (large) 1f else 0.82f
        p.line(title, 16f, p.w - 16, middle - 52 * scale, 25f * scale, paperInk, bold = true, align = Align.CENTER)
        p.line(detail, 16f, p.w - 16, middle - 16 * scale, 14f * scale, paperInk, align = Align.CENTER, min = 0.75f)
        val width = p.widthOf(tr("أكملها في وقار"), 15f * scale, bold = true) + 44 * scale
        val box = RectF((p.w - width) / 2, middle + 12 * scale, (p.w + width) / 2, middle + 12 * scale + 46 * scale)
        p.capsule(box, p.fill(rgb(if (dark) 0x9FC2A3 else 0x254D32)))
        p.line(tr("أكملها في وقار"), box.left, box.right, box.centerY() - 15f * scale * 0.6f, 15f * scale, rgb(if (dark) 0x14251B else 0xFFF9EE), bold = true, align = Align.CENTER)
        p.tap(DeepLink.Adhkar(timed), tr("أكملها في وقار"), box)
        p.say(title); p.say(detail)
    }

    private fun listeningLabel(l: WidgetListening) = when {
        l.playing -> tr("يتلو الآن")
        l.started -> tr("أكمل الاستماع")
        else -> tr("ابدأ الاستماع")
    }

    private fun playButton(x: Float, y: Float, r: Float, playing: Boolean, ground: Int, mark: Int, ring: Int? = null) {
        ring?.let { p.disc(x, y, r + 3, it) }
        p.disc(x, y, r, ground)
        p.icon(if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, x, y, r * 1.05f, mark)
        p.tap(DeepLink.Tab(WaqarTab.QURAN), if (playing) tr("إيقاف") else tr("تشغيل"), RectF(x - r - 6, y - r - 6, x + r + 6, y + r + 6), "listen:toggle")
    }

    /** «34» (D238): what plays, its progress, five reciters to change to and three favourite surahs. */
    private fun listening() {
        p.canvas.drawRect(p.all, p.fill(paper))
        val l = 14f
        val r = p.w - 14
        val rec = extras.listening ?: WidgetListening.EMPTY
        val forest = if (dark) rgb(0x9FC2A3) else token(PanelColors.ACCENT, 0x254D32, false)
        val onForest = rgb(if (dark) 0x14251B else 0xFFF9EE)
        val photo = RectF(r - 86, 14f, r, 100f)
        p.photo(rec.reciter)?.let { p.picture(it, photo, 18f) } ?: p.canvas.drawRoundRect(photo, 18f, 18f, p.fill(paperKey))
        val column = r - 86 - 13
        val label = listeningLabel(rec)
        part("status") { p.line(label, l + 58 + 10, column, 24f, 13.5f, paperMuted) }
        val surah = tr("سورة {}", rec.surahName)
        p.line(surah, l + 58 + 10, column, 42f, 22f, paperInk, bold = true, min = 0.6f)
        part("reciter") { p.line(rec.reciterName, l + 58 + 10, column, 72f, 13.5f, paperMuted, min = 0.7f) }
        badge(l, 14f)
        playButton(l + 29, 57f, 29f, rec.playing, forest, onForest)
        val bar = RectF(l, 112f, r, 117f)
        if (on("bar")) p.capsule(bar, p.fill(paperTrack))
        if (on("bar") && look != null) p.part("bar", RectF(bar.left, bar.top - 4, bar.right, bar.bottom + 4))
        if (rec.fraction > 0 && on("bar")) p.capsule(RectF(bar.right - maxOf(5f, bar.width() * rec.fraction), bar.top, bar.right, bar.bottom), p.fill(forest))
        p.say(label); p.say(surah); p.say(rec.reciterName)
        val free = (p.h - 14 - 284) / 2
        val first = 117 + free
        if (on("reciters")) p.line(tr("غيّر القارئ"), l + 2, r - 2, first, 12.5f, paperMuted)
        val circles = first + 23 + 5
        val gap = (r - l - 58 * 5) / 4
        val gold = rgb(if (dark) 0xE3C27E else 0xB5873F)
        if (on("reciters") && look != null) p.part("reciters", RectF(l, first, r, circles + 60))
        for ((i, key) in WidgetListening.shownReciters.withIndex()) {
            if (!on("reciters")) break
            val x = r - 29 - i * (58 + gap)
            val y = circles + 25
            if (key == rec.reciter) p.canvas.drawCircle(x, y, 28.75f, p.line(gold, 2.5f))
            val box = RectF(x - 25, y - 25, x + 25, y + 25)
            p.photo(key)?.let { p.picture(it, box, 25f) } ?: p.disc(x, y, 25f, paperKey)
            val short = WidgetListening.shortName(key)
            p.line(short, x - 31, x + 31, y + 32, 11.5f, paperInk, bold = true, align = Align.CENTER, min = 0.7f)
            p.tap(DeepLink.Tab(WaqarTab.QURAN), com.saudux.waqar.core.Reciter.of(key)?.title ?: short, RectF(x - 29, y - 30, x + 29, y + 48), "listen:reciter:$key")
        }
        val second = circles + 72 + free
        val favorites = if (on("fav")) rec.favorites else emptyList()
        if (on("fav")) part("fav") { p.line(tr("سورك المفضلة"), l + 2, r - 2, second, 12.5f, paperMuted); RectF(l, second, r, p.h - 14) }
        val width = (r - l - 8 * (favorites.size - 1).coerceAtLeast(0)) / favorites.size.coerceAtLeast(1)
        for ((i, favorite) in favorites.withIndex()) {
            val (number, name) = favorite
            val x = r - i * (width + 8) - width
            val box = RectF(x, p.h - 14 - 44, x + width, p.h - 14)
            val on = number == rec.surah
            p.canvas.drawRoundRect(box, 14f, 14f, p.fill(if (on) rgb(if (dark) 0x3F7D64 else 0x254D32) else paperKey))
            p.line(name, box.left + 6, box.right - 6, box.centerY() - 9, 15f, if (on) rgb(0xFFF9EE) else paperInk, bold = true, align = Align.CENTER, min = 0.6f)
            p.tap(DeepLink.Tab(WaqarTab.QURAN), tr("سورة {}", name), box, "listen:surah:$number")
        }
    }

    /** «36» (D238): the reciter in a ring of the surah's progress, with its play button. */
    private fun listeningSmall() {
        p.canvas.drawRect(p.all, p.fill(paper))
        val rec = extras.listening ?: WidgetListening.EMPTY
        val x = p.w / 2
        val y = 11f + 48
        p.timeRing(x, y, 96f, 5f, rec.fraction, paperGold, paperTrack)
        val photo = RectF(x - 39, y - 39, x + 39, y + 39)
        p.photo(rec.reciter)?.let { p.picture(it, photo, 39f) } ?: p.disc(x, y, 39f, paperKey)
        badge(8f, 8f)
        val forest = if (dark) rgb(0x9FC2A3) else token(PanelColors.ACCENT, 0x254D32, false)
        playButton(x - 48 + 16, y + 48 - 16, 19f, rec.playing, forest, rgb(if (dark) 0x14251B else 0xFFF9EE), ring = paper)
        val surah = tr("سورة {}", rec.surahName)
        part("surah") { p.line(surah, 8f, p.w - 8, p.h - 9 - 15.5f - 21f, 16f, paperInk, bold = true, align = Align.CENTER, min = 0.6f) }
        p.say(listeningLabel(rec)); p.say(surah)
        if (!on("times")) return
        if (look != null) p.part("times", RectF(20f, p.h - 24.5f, p.w - 20, p.h - 8))
        val remaining = rec.remaining
        val top = p.h - 9 - 15.5f
        when {
            rec.playing && rec.endsAt != null -> {
                val word = tr("متبقٍّ|ويدجت")
                val digits = p.widthOf(if (remaining >= 3600) "0:00:00" else "00:00", 11.5f) * 1.1f
                val wordWidth = p.widthOf(word, 11.5f)
                val start = (p.w + wordWidth + 4 + digits) / 2
                p.line(word, start - wordWidth - 1, start, top, 11.5f, paperMuted)
                p.live(rec.endsAt, Instant.ofEpochMilli(rec.measuredAt), RectF(start - wordWidth - 4 - digits, top, start - wordWidth - 4, top + 14), 11.5f, paperMuted, align = Align.RIGHT)
            }
            rec.duration > 0 -> {
                val text = tr("بقي {}", Arabic.countdownClock(remaining))
                p.line(text, 8f, p.w - 8, top, 11.5f, paperMuted, align = Align.CENTER)
                p.say(text)
            }
            else -> p.line(listeningLabel(rec), 8f, p.w - 8, top, 11.5f, paperMuted, align = Align.CENTER)
        }
    }
}
