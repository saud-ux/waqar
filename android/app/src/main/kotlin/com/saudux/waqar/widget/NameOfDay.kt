package com.saudux.waqar.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.RectF
import android.graphics.Typeface
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.NamesStore
import com.saudux.waqar.data.PanelFiles
import com.saudux.waqar.ui.listening.plainName
import com.saudux.waqar.ui.names.nameFace
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.ZoneId

/** D268: what «اسم اليوم» shows: today's name in its own face over its own photo, and the shortest of its verses. */
internal class NameOfDay(val name: String, val latin: String?, val verse: String?, val place: String?, val tint: Int, val photo: Bitmap?, val face: Typeface, val size: Float) {
    /** What «الويدجت» changes of it; the defaults are the approved widget. */
    class Style(
        val title: Boolean = true, val photo: Boolean = true, val verse: Boolean = true, val place: Boolean = true, val k: Float = 1f,
        val ink: Int = rgb(0xFFF9EC), val glow: Int? = rgb(0, 0.5f), val face: Typeface? = null,
    )

    /**
     * The name's photo fills the widget, and the name is at the bottom with its verse under it. A verse too long to be
     * read here is left out, never cut; the name's page has it. Without the photo the words stand on the ground drawn before.
     */
    fun draw(p: WidgetPainter, wide: Boolean, style: Style = Style()) {
        val large = !wide && p.h > 240
        val k = style.k
        val ink = style.ink
        val edge = 15f
        val y = p.h - 12f
        val verse = verse?.takeIf { style.verse && (wide || large) }?.let {
            p.verse(it, edge, p.w - edge, (if (large) 21f else 18f) * k, (if (large) 15f else 13.5f) * minOf(k, 1f), if (large) 118f else 50f, style.glow)
        }
        val foot = if (style.place && place != null) 15f * k else 2f
        val name = (if (large) 46f else if (wide) 31f else 34f) * size * k
        val verseTop = verse?.let { y - foot - it.height }
        // In a language read from the left, how the name is said: under it, or beside it in the medium size, which has no line to spare.
        val said = (if (large) 17f else if (wide) 15f else 13.5f) * k
        val under = if (latin != null && !wide) said * 1.2f + 6f else 0f
        val top = (verseTop ?: (y + 4)) - under - name * 1.42f
        if (style.photo) {
            photo?.let { p.picture(it, p.all, 0f, focus = 0.45f) }
            // The dark starts above the words, however many lines they take.
            p.canvas.drawRect(p.all, p.vertical(RectF(0f, top - 52f, p.w, p.h), intArrayOf(rgb(0, 0f), rgb(0, 0.46f), rgb(0, 0.68f)), floatArrayOf(0f, 0.45f, 1f)))
            // A tap above the words takes the photo away.
            p.part("photo", RectF(0f, 0f, p.w, (top - 22f).coerceAtLeast(12f)))
        }
        if (verse != null) {
            if (style.place) place?.let { p.part("place", p.line(it, edge, p.w - edge, y - 13f * k, 11.5f * k, ink.faded(0.85f), face = style.face, glow = style.glow)) }
            verse.draw(edge, verseTop!!, ink)
            p.part("verse", RectF(edge, verseTop, p.w - edge, verseTop + verse.height))
        }
        val drawn = p.line(this.name, edge, p.w - edge, top + name * 0.2f, name, ink, face = face, min = 0.5f, glow = style.glow)
        if (latin != null) {
            if (wide) p.line(latin, edge, drawn.left - 12f, top + name * 0.62f, said, ink, face = style.face, glow = style.glow)
            else p.line(latin, edge, p.w - edge, top + name * 1.42f + (if (verse == null) 3f else 0f), said, ink, face = style.face, glow = style.glow)
        }
        if (style.title) p.part("title", p.line(tr("اسم اليوم"), edge, p.w - edge, (top - (if (large) 21f else 19f)).coerceAtLeast(4f), 12f * k, ink, face = style.face, glow = style.glow))
        p.say(tr("اسم اليوم")); p.say(this.name); p.say(latin)
        if (verse != null) { p.say(this.verse); if (style.place) p.say(place) }
    }

    companion object {
        private var memo: Pair<List<Any?>, NameOfDay>? = null

        /** Null while the names are hidden; the widget then has the verse of the day. */
        @Synchronized fun of(context: Context, snapshot: WidgetSnapshot?, now: Instant): NameOfDay? {
            val names = context.waqar.library.names ?: return null
            val name = names.ofDay(now, snapshot?.zone ?: ZoneId.systemDefault())
            val quran = context.waqar.library.quran
            // The owner's photo once a page of the app has downloaded it; the app's own until then.
            val owners = name.image?.let { PanelFiles.file(context, it) }?.takeIf { it.isFile }
            val key = listOf(name, owners?.path, nameFace, NamesStore.panel.nameSize, quran != null, tr("اسم اليوم"))
            memo?.let { (at, kept) -> if (at == key) return kept }
            val verse = name.shortestVerse { quran?.verse(it.key)?.uthmani?.length }
            val photo = owners?.let { BitmapFactory.decodeFile(it.path) } ?: name.photo.ifEmpty { null }?.let {
                runCatching { context.assets.open("Names/$it.webp").use(BitmapFactory::decodeStream) }.getOrNull()
            }
            return NameOfDay(
                name.name, if (Words.language.isRtl) null else NamesStore.latin(name), verse?.let { quran?.verse(it.key)?.uthmani }, verse?.let { v -> quran?.surah(v.surah)?.let { "${it.plainName} ${v.ayah}" } },
                rgb(name.tintRgb.toInt()), photo, nameFace.typeface(context), NamesStore.panel.nameSize,
            ).also { memo = key to it }
        }
    }
}
