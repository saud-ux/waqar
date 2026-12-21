package com.saudux.waqar.widget

import android.graphics.Path
import android.graphics.RectF
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.NearMe
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material.icons.rounded.NotificationsNone
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerMoment
import com.saudux.waqar.core.SkyClock
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.WidgetDay
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.tr
import java.time.Instant
import java.time.ZoneId

private val SMALL = 158f to 158f
private val MEDIUM = 338f to 158f
private val LARGE = 338f to 354f
private const val EDGE = 16f

/** The iPhone's Home Screen widgets. [base] is the iPhone's size in points; [wide] is the medium size of a kind that has two. */
enum class WidgetKind(internal val base: Pair<Float, Float>, internal val wide: Pair<Float, Float>? = null) {
    NEXT_PRAYER(SMALL), RESUME_QURAN(SMALL), ADHKAR(SMALL), QIBLA(SMALL), PRAYER_TIMES(MEDIUM), DAILY_WIRD(MEDIUM), DAILY_SUMMARY(LARGE),
    DAILY_DUA(SMALL, MEDIUM), PRAYER_RING(SMALL), HIJRI_DATE(SMALL), KHATMA(SMALL), DAILY_VERSE(MEDIUM), APPROVED_PRAYER(SMALL, MEDIUM);

    internal fun isWide(width: Float, height: Float) = wide != null && width >= height * 1.5f

    /** Where a tap opens. The dua widget points to the very text it shows. */
    fun link(snapshot: WidgetSnapshot?, now: Instant): DeepLink = when (this) {
        RESUME_QURAN, KHATMA, DAILY_WIRD -> DeepLink.QuranResume
        ADHKAR -> DeepLink.Tab(WaqarTab.ADHKAR)
        QIBLA -> DeepLink.Tab(WaqarTab.QIBLA)
        PRAYER_TIMES, APPROVED_PRAYER -> DeepLink.PrayerTimes
        DAILY_DUA -> snapshot?.dailyText(now)?.let { DeepLink.DailyDua(it.localDay) } ?: DeepLink.Tab(WaqarTab.HOME)
        NEXT_PRAYER, DAILY_SUMMARY, PRAYER_RING, DAILY_VERSE, HIJRI_DATE -> DeepLink.Tab(WaqarTab.HOME)
    }
}

/** One widget at one moment, in one look. [sample] adds «معاينة» for the pictures in Android's widget list. */
internal class WidgetDrawing(
    private val kind: WidgetKind, private val snapshot: WidgetSnapshot?, private val now: Instant,
    private val dark: Boolean, private val wide: Boolean, private val p: WidgetPainter, private val sample: Boolean = false,
) {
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
    private fun clock(at: Instant) = zone?.let { Arabic.time(at, it) }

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
        }
        return p.finish()
    }

    // Shared pieces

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
        val name = city ?: return left
        val box = p.line(name, left, left + 130, EDGE, size, color, align = Align.LEFT)
        p.icon(Icons.Rounded.NearMe, box.right + size * 0.75f, box.centerY(), size * 1.15f, color)
        return box.right + size * 1.5f
    }

    /** The gold bar from the previous prayer to the next, filling from the right. */
    private fun waitBar(top: Float) {
        val fraction = waited ?: return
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
        p.line(tr("الصلاة القادمة"), left, right, EDGE, 11f, rgb(Ink.CREAM, 0.8f), bold = true)
        p.icon(skyOf(next?.prayer).icon, left + 8, EDGE + 7, 16f, creamQuiet)
        badge(left + 20, EDGE)
        if (next == null) { stale(tr("افتح وقار لتحديد مدينتك وتحديث المواقيت."), Ink.cream, creamQuiet); return }
        sayNext()
        p.line(next.prayer.title, left, right, EDGE + 17, 26f, Ink.cream, bold = true)
        p.line(listOfNotNull(clock(next.time), city).joinToString(" · "), left, right, EDGE + 50, 12.5f, rgb(Ink.CREAM, 0.88f), min = 0.75f)
        p.live(next.time, now, RectF(left, bottom - 46, right, bottom - 10), 30f, Ink.cream, align = Align.RIGHT)
        waitBar(bottom - 4)
    }

    /** D159: a reading bookmark. */
    private fun resumeQuran() {
        val forest = if (dark) rgb(0xCFE3CF) else Ink.forest
        val ink = if (dark) rgb(0xF2EEE3) else Ink.ink
        val muted = if (dark) rgb(0xA9BBA9) else Ink.muted
        p.canvas.drawRect(p.all, p.fill(if (dark) rgb(0x1E3528) else Ink.ivory))
        p.ribbon(EDGE, 0f, 15f, 44f)
        // The header stays clear of the ribbon.
        val title = p.line(tr("وقفت عند"), left + 22, right, EDGE, 10.5f, muted, bold = true)
        val page = snapshot?.quranPage
        if (page == null) {
            p.line(tr("لم تبدأ القراءة بعد"), left, right, p.h / 2 - 18, 15f, ink, bold = true)
            p.paragraph(tr("افتح القرآن في وقار لتبدأ."), left, right, p.h / 2 + 3, 12f, muted)
            p.say(tr("لم تبدأ القراءة بعد")); p.say(tr("افتح القرآن في وقار لتبدأ."))
            return
        }
        val place = listOfNotNull(snapshot.quranSurah, "$page").joinToString(" · ")
        p.line(place, left + 22, title.left - 4, EDGE, 10.5f, muted, bold = true, align = Align.LEFT)
        p.say(tr("وقفت عند {}", place))
        val (words, mark) = ayahParts()
        if (words != null) p.opening(words, left, right, EDGE + 19, 16f, forest, 2f)
        else snapshot.quranSurah?.let {
            // An older snapshot has no ayah text: the surah and the page instead.
            p.line(tr("سورة {}", it), left, right, EDGE + 21, 18f, forest, min = 0.8f, mushaf = true)
            p.line(tr("الصفحة {}", page), left, right, EDGE + 46, 12f, ink)
        }
        val button = p.button(tr("تابع ←"), 11f, if (dark) Ink.onGold else Ink.ivory, if (dark) Ink.ribbon else Ink.forest, left, null, bottom, 11f, 4f)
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
        p.line(tr("أذكار اليوم"), left, right, EDGE, 10.5f, moment.text.faded(0.78f), bold = true)
        badge(left, EDGE)
        val button = p.button(tr("ابدأ ←"), 11f, moment.buttonText, moment.button, null, right, bottom, 11f, 3f)
        p.line(moment.title, left, right, button.top - 32, 21f, moment.text, bold = true, min = 0.75f)
        p.say(moment.title); p.say(moment.hint)
    }

    /** D88: a shortcut only; no compass and no direction is drawn. The same paper in light and dark (D80). */
    private fun qibla() {
        p.mihrab()
        badge(left - 10, EDGE - 10)
        p.line(tr("اضغط لفتح البوصلة"), left + 18, right - 18, bottom - 13, 11f, Ink.muted, align = Align.CENTER)
        p.line(tr("وجّهني للقبلة"), left + 18, right - 18, bottom - 33, 15f, Ink.ink, bold = true, align = Align.CENTER)
        p.say(tr("القبلة")); p.say(tr("يفتح بوصلة القبلة في وقار"))
    }

    private fun ornateHeader(title: String, top: Float, color: Int) {
        val box = p.line(title, left, right, top, 11f, color, bold = true, align = Align.CENTER)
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
        val chip = chip(text.duaReference, 10f, 9f, bottom - 14)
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
        p.line(text.duaReference, left, right, bottom - 12, 10.5f, Ink.goldSoft.faded(0.8f), align = Align.CENTER)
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
        p.line(tr("الصلاة القادمة"), left, right, EDGE, 11f, Ink.heroCream.faded(0.85f), bold = true, shadow = true)
        if (next == null) {
            p.paragraph(tr("افتح وقار لتحديد مدينتك وتحديث المواقيت."), left, right, p.h / 2 - 12, 12f, Ink.heroCream, Align.CENTER)
            p.say(tr("افتح وقار لتحديد مدينتك وتحديث المواقيت."))
            return
        }
        sayNext()
        if (sample) badge(left, EDGE)
        else clock(next.time)?.let { p.line(it, left, right, EDGE, 11f, Ink.heroCream, bold = true, align = Align.LEFT, shadow = true) }
        val size = 92f
        val x = p.w / 2
        val y = EDGE + 17 + size / 2 + (p.h - 158) * 0.4f
        p.timeRing(x, y, size, 6f, waited, ring, ring.faded(0.3f))
        p.line(next.prayer.title, x - 34, x + 34, y - 20, 20f, Ink.heroCream, bold = true, align = Align.CENTER, shadow = true)
        p.live(next.time, now, RectF(x - 34, y + 4, x + 34, y + 19), 11f, Ink.heroCream.faded(0.85f))
    }

    /** Umm al-Qura on the phone, in the prayer location's zone. It needs no stored data. */
    private fun hijriDate() {
        val date = now.atZone(zone ?: ZoneId.systemDefault()).toLocalDate()
        val day = HijriDay(date)
        p.canvas.drawRect(p.all, p.fill(Ink.paper))
        val band = RectF(0f, 0f, p.w, 40f)
        p.canvas.drawRect(band, p.diagonal(band, Ink.heroTop, Ink.heroBottom))
        p.line(day.monthName, left + 24, right, 19f, 13f, Ink.heroCream, bold = true)
        p.moon(day.day, left + 10, 27f, 10f)
        badge(left + 24, 20f)
        val top = 40 + (bottom - 40 - 84) / 2
        val number = "${day.day}"
        val numberWidth = p.widthOf(number, 40f, bold = true)
        val beside = maxOf(p.widthOf(day.weekday, 12f, bold = true), p.widthOf(tr("{} هـ", day.year), 10.5f))
        val start = (p.w + numberWidth + 8 + beside) / 2
        p.line(number, left, start, top, 40f, Ink.forest, bold = true)
        p.line(day.weekday, left, start - numberWidth - 8, top + 10, 12f, Ink.ink, bold = true)
        p.line(tr("{} هـ", day.year), left, start - numberWidth - 8, top + 25, 10.5f, Ink.muted)
        // Three days before to three after, the earliest at the right.
        val cell = (right - left) / 7
        for (i in 0..6) {
            val x = right - cell * (i + 1)
            if (i == 3) p.canvas.drawRoundRect(x, top + 52, x + cell, top + 66, 5f, 5f, p.fill(Ink.forest))
            p.line("${HijriDay(date.plusDays(i - 3L)).day}", x, x + cell, top + 53, 10f, if (i == 3) Ink.heroCream else Ink.muted, bold = true, align = Align.CENTER)
        }
        val gregorian = "${date.dayOfMonth} ${day.gregorianMonthYear}"
        p.line(gregorian, left, right, top + 70, 10f, Ink.muted, align = Align.CENTER)
        p.say(tr("{}، {}", day.fullText, gregorian))
    }

    private val khatmaPages = snapshot?.khatmaPages ?: 0
    private val khatmaPercent = Arabic.progressPercent(khatmaPages / 604.0)

    private fun khatma() {
        p.canvas.drawRect(p.all, p.fill(Ink.ivory))
        p.diamond(right - 4, EDGE + 7)
        p.line(tr("الختمة"), left, right - 12, EDGE, 11.5f, Ink.muted, bold = true)
        badge(left, EDGE)
        val pages = tr("{} من 604 صفحة", khatmaPages)
        val surah = snapshot?.quranSurah?.let { tr("سورة {}", it) } ?: tr("لم تبدأ القراءة بعد")
        p.line(pages, left, right, bottom - 11, 10.5f, Ink.muted, align = Align.CENTER)
        p.line(surah, left, right, bottom - 27, 12f, Ink.ink, bold = true, align = Align.CENTER)
        val top = EDGE + 14
        val size = minOf(bottom - 30 - top, p.w - 50)
        val x = p.w / 2
        val y = (top + bottom - 30) / 2
        p.khatmaRing(x, y, size, khatmaPages / 604f)
        p.line(khatmaPercent, x - size / 2 + 11, x + size / 2 - 11, y - 12, 19f, Ink.forest, bold = true, align = Align.CENTER, min = 0.5f)
        p.say(tr("الختمة {}", khatmaPercent)); p.say(pages); p.say(surah)
    }

    // «الصلاة القادمة» in ivory and forest, small and medium (D43, D157)

    private val warmInk = rgb(if (dark) 0xF7F6EF else 0x294936)
    private val warmMuted = rgb(if (dark) 0xD4E3D1 else 0x5C755E)
    private val warmPill = rgb(if (dark) 0x456B4F else 0xE6EBDE)
    private val inset = if (wide) 24f else 21f

    private fun approvedPrayer() {
        p.canvas.drawRect(p.all, p.fill(rgb(if (dark) 0x294936 else 0xFBFAF5)))
        p.canvas.drawPath(archPath(RectF(p.w - 86, p.h - 73, p.w - 2, p.h + 32), 28f, 19f), p.line(if (dark) rgb(0xFFFFFF, 0.08f) else rgb(0x5C755E, 0.10f), 1f))
        val entered = if (today != null) snapshot?.entered(now) else null
        val l = inset
        val r = p.w - inset
        p.line(if (entered != null) tr("دخل وقت الصلاة") else tr("الصلاة القادمة"), l, r, inset, if (wide) 14f else 11f, warmMuted, bold = true)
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
                clock(next.time)?.let { p.line(it, l, r, inset + 47, 12f, warmInk, bold = true) }
                p.line(tr("متبقي على الأذان"), l, r, inset + 68, 10f, warmMuted)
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
        clock(next.time)?.let { p.line(it, column + 6, r - 68, middle + 9, 15f, warmMuted, bold = true) }
        val top = middle - if (city != null) 38 else 30
        p.line(tr("متبقي على الأذان"), l, column, top, 11f, warmMuted, align = Align.CENTER, min = 0.8f)
        pill(next, RectF(l, top + 18, column, top + 59), 23f)
        city?.let {
            val box = p.line(it, l + 14, column - 14, top + 63, 11f, warmMuted, align = Align.CENTER, min = 0.8f)
            p.icon(Icons.Rounded.NearMe, box.right + 8, box.centerY(), 12f, warmMuted)
        }
    }

    private fun pill(next: PrayerMoment, box: RectF, size: Float) {
        p.capsule(box, p.fill(warmPill))
        p.live(next.time, now, RectF(box.left + 8, box.top, box.right - 8, box.bottom), size, warmInk)
    }

    // Medium

    /** The six times in order; sunrise (null) marks a time, it is not a prayer. */
    private fun times(day: WidgetDay): List<Pair<Prayer?, Instant>> = buildList {
        day.moments.forEachIndexed { i, moment ->
            add(moment.prayer to moment.time)
            if (i == 0) day.sunrise?.let { add(null to Instant.ofEpochMilli(it)) }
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
            val counts = coming && large
            var y = box.centerY() - if (counts) 29 else 22
            p.icon(skyOf(prayer ?: Prayer.MAGHRIB).icon, box.centerX(), y + 7, 13f, Ink.skyGold)
            y += 15
            p.line(name, box.left + 2, box.right - 2, y, 9.5f, creamQuiet, bold = coming, align = Align.CENTER)
            y += 13
            p.line(clock(at) ?: "—", box.left + 2, box.right - 2, y, 12f, Ink.cream, bold = true, align = Align.CENTER, min = 0.6f)
            if (counts) {
                val pill = RectF(box.left + 4, y + 17, box.right - 4, y + 30)
                p.capsule(pill, p.fill(rgb(0, 0.25f)))
                p.live(at, now, RectF(pill.left + 2, pill.top, pill.right - 2, pill.bottom), 9f, Ink.cream)
            }
            p.canvas.restoreToCount(layer)
        }
    }

    /** D161, D168: each time is a tile in its own sky. */
    private fun prayerTimes() {
        p.paperOrNight(next?.prayer, dark)
        val muted = if (dark) rgb(Ink.CREAM, 0.72f) else Ink.muted
        p.line(tr("مواقيت الصلاة"), left, right, EDGE, 11f, muted, bold = true)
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
        p.paperOrNight(next?.prayer, dark)
        val muted = if (dark) rgb(Ink.CREAM, 0.72f) else Ink.muted
        p.line(tr("ورد اليوم"), left, right, EDGE, 10.5f, muted, bold = true)
        val share = p.line(tr("الختمة {}", khatmaPercent), left, right - 70, EDGE, 10.5f, muted, bold = true, align = Align.LEFT)
        badge(share.right + 4, EDGE)
        p.say(tr("ورد اليوم")); p.say(tr("الختمة {}", khatmaPercent))
        val top = EDGE + 19
        val look = if (dark) CardLook(Ink.cream, muted, rgb(0xFFFFFF, 0.10f), null, Ink.ribbon, Ink.onGold, Ink.ribbon)
            else CardLook(Ink.forest, muted, Ink.sageSoft, null, Ink.forest, Ink.ivory, Ink.ribbon)
        quranCard(RectF(left + 130, top, right, bottom), look, 14f)
        adhkarCard(RectF(left, top, left + 124, bottom), shade = dark, edge = if (dark) Ink.skyGold.faded(0.35f) else null)
    }

    private fun dailyVerse() {
        p.verseFrame()
        p.say(tr("آية اليوم"))
        val chip = chip(tr("آية اليوم"), 11f, 14f, EDGE + 2)
        badge(left + 8, EDGE + 2)
        if (text == null) {
            p.paragraph(tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."), left, right, p.h / 2, 12f, Ink.muted, Align.CENTER)
            p.say(tr("افتح وقار لتظهر آية اليوم من المصحف الرسمي."))
            return
        }
        p.sacred(text.verse, RectF(left + 8, chip.bottom + 2, right - 8, bottom - 17), 19f, Ink.forest)
        val source = tr("سورة {}", text.verseReference)
        val box = p.line(source, left + 40, right - 40, bottom - 15, 10.5f, Ink.goldInk, align = Align.CENTER)
        for (x in listOf(box.left - 32, box.right + 6)) p.canvas.drawRect(x, box.centerY() - 0.5f, x + 26, box.centerY() + 0.5f, p.fill(Ink.sand))
        p.say(text.verse); p.say(source)
    }

    // Large

    /** D163: the whole day on the coming prayer's sky. */
    private fun dailySummary() {
        p.prayerSky(next?.prayer, dark)
        p.line(tr("ملخص اليوم"), left, right, EDGE, 11f, creamQuiet, bold = true)
        badge(cityLabel(11f, creamQuiet) + 4, EDGE)
        p.say(tr("ملخص اليوم"))
        var y = EDGE + 23
        if (next != null) {
            sayNext()
            p.line(tr("الصلاة القادمة"), left, right, y, 10.5f, rgb(Ink.CREAM, 0.8f))
            val name = p.line(next.prayer.title, left + 145, right, y + 13, 24f, Ink.cream, bold = true)
            clock(next.time)?.let { p.line(it, left + 145, name.left - 5, y + 25, 12f, creamQuiet) }
            p.live(next.time, now, RectF(left, y + 6, left + 140, y + 43), 28f, Ink.cream, align = Align.LEFT)
            waitBar(y + 49)
            y += 63
        }
        if (today != null) {
            tiles(today, y, y + 66, large = false) { _, box ->
                p.canvas.drawRoundRect(box, 12f, 12f, p.fill(rgb(0xFFFFFF, 0.16f)))
                p.canvas.drawRoundRect(box, 12f, 12f, p.line(rgb(0xFFFFFF, 0.22f), 1f))
            }
            y += 76
        } else y = stale(tr("افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم."), Ink.cream, creamQuiet, top = y) + 10
        val glass = CardLook(Ink.cream, rgb(Ink.CREAM, 0.8f), rgb(0xFFFFFF, 0.16f), rgb(0xFFFFFF, 0.22f), Ink.skyGold, Ink.onGold, Ink.skyGold)
        quranCard(RectF(left + 124, y, right, bottom), glass, 15f)
        adhkarCard(RectF(left, y, left + 118, bottom), shade = false, edge = rgb(0xFFFFFF, 0.28f))
    }
}
