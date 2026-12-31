package com.saudux.waqar.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.text.Layout
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import android.text.TextUtils
import androidx.compose.ui.graphics.asAndroidPath
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.VectorPath
import androidx.compose.ui.graphics.vector.toPath
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import java.time.Duration
import java.time.Instant
import kotlin.math.ceil

/** Digits that Android keeps running over the picture, in the widget's own dp. */
data class LiveTime(val at: Instant, val countsDown: Boolean, val box: RectF, val size: Float, val color: Int, val align: Align)

/**
 * A part of the widget that opens its own place, or does [action] in the app without opening it (D238). D260: [share]
 * is text the phone's share sheet offers instead («شارك» on «آية اليوم»).
 */
data class WidgetTap(val link: DeepLink, val label: String, val box: RectF, val action: String? = null, val share: String? = null)

/** D260: where a part of a styled widget is, in the widget's own dp, for «اضغط أي جزء» in the editor and its tiles. */
data class WidgetPartBox(val id: String, val box: RectF, val tappable: Boolean)

class WidgetPicture(
    val bitmap: Bitmap, val times: List<LiveTime>, val taps: List<WidgetTap>, val description: String,
    val parts: List<WidgetPartBox> = emptyList(),
)

internal fun rgb(value: Int, alpha: Float = 1f): Int = (Math.round(alpha * 255) shl 24) or value

/** The same colour at [alpha]. */
internal fun Int.faded(alpha: Float): Int = rgb(this and 0xFFFFFF, alpha)

enum class Align {
    RIGHT, CENTER, LEFT;

    val mirrored get() = entries[2 - ordinal]
}

/** The app's own faces. A widget's native text can only use the phone's fonts, so these are drawn. */
internal class WidgetFonts(context: Context) {
    val arabic: Typeface = Typeface.createFromAsset(context.assets, "ShareFonts/IBMPlexSansArabic-Medium.ttf")
    /** D281: as in the app, the phone's own face for a language whose letters Plex lacks. */
    val plex: Typeface get() = if (Language.fitsPlex(Words.language.code)) arabic else Typeface.DEFAULT
    /** Adhkar and other Arabic words keep Plex in every language. */
    fun of(text: String): Typeface = if (text.any { it in '\u0621'..'\u064A' }) arabic else plex
    /** The hadiths' face, so that a hadith is never taken for the Quran. */
    val amiri: Typeface by lazy { Typeface.createFromAsset(app.assets, "ShareFonts/Amiri-Regular.ttf") }
    val mushaf: Typeface = Typeface.createFromAsset(context.assets, "Quran/kfgqpc_hafs_v30.ttf")
    /** D260: «كوفي» and the headings of «وقار» on a styled widget; read only when one is drawn. */
    val kufi: Typeface get() = if (Language.fitsKufi(Words.language.code)) kufiFile else Typeface.DEFAULT_BOLD
    /** For Arabic words, whatever the language on screen is. */
    val kufiFile: Typeface by lazy { Typeface.createFromAsset(app.assets, "NotoKufiArabic/NotoKufiArabic-Bold.ttf") }
    private val app = context.applicationContext
    private val photos = mutableMapOf<String, Bitmap?>()

    /** The owner's photo of a reciter (D35), or the panel's (D243), read once. */
    fun photo(key: String): Bitmap? = synchronized(photos) {
        photos.getOrPut(key) { runCatching { com.saudux.waqar.data.ReciterPhotos.bitmap(app, key) }.getOrNull() }
    }
}

/**
 * Draws in the iPhone's points: the sheet is never smaller than the iPhone's widget ([base]) and is scaled as a
 * whole to the widget's real size, so every launcher grid keeps the approved look. Places are written for Arabic,
 * from the right; a language read from the left gets the mirror image, with its words and icons the right way round.
 */
internal class WidgetPainter(
    private val fonts: WidgetFonts, widthDp: Float, heightDp: Float, base: Pair<Float, Float>, pixelsPerDp: Float, radiusDp: Float,
    /** D270: the face the person chose in place of Plex; null keeps it. */
    private val chosen: Typeface? = null,
) {
    private val mirrored = !Words.language.isRtl
    private val scale = minOf(widthDp / base.first, heightDp / base.second)
    val w = widthDp / scale
    val h = heightDp / scale
    private val bitmap = Bitmap.createBitmap(ceil(widthDp * pixelsPerDp).toInt(), ceil(heightDp * pixelsPerDp).toInt(), Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bitmap).apply {
        clipPath(Path().apply { addRoundRect(0f, 0f, width.toFloat(), height.toFloat(), radiusDp * pixelsPerDp, radiusDp * pixelsPerDp, Path.Direction.CW) })
        scale(pixelsPerDp * scale, pixelsPerDp * scale)
        if (mirrored) { translate(w, 0f); scale(-1f, 1f) }
    }
    private val times = mutableListOf<LiveTime>()
    private val taps = mutableListOf<WidgetTap>()
    private val words = mutableListOf<String>()
    private val parts = mutableListOf<WidgetPartBox>()

    /** What TalkBack reads; the running digits read themselves. */
    fun say(text: String?) { if (!text.isNullOrBlank()) words += text }
    fun tap(link: DeepLink, label: String, box: RectF, action: String? = null, share: String? = null) { taps += WidgetTap(link, label, box.inDp(), action, share) }
    fun photo(key: String): Bitmap? = fonts.photo(key)
    /** D260: a styled widget's part, kept for the editor. */
    fun part(id: String, box: RectF, tappable: Boolean = true) { parts += WidgetPartBox(id, box.inDp(), tappable) }
    fun finish() = WidgetPicture(bitmap, times, taps, words.joinToString(tr("، ")), parts)

    private fun RectF.inDp() =
        if (mirrored) RectF((w - right) * scale, top * scale, (w - left) * scale, bottom * scale)
        else RectF(left * scale, top * scale, right * scale, bottom * scale)

    /** Draws at [x], [y] something [width] wide that must not be mirrored. */
    private fun upright(x: Float, y: Float, width: Float, draw: () -> Unit) {
        canvas.save()
        canvas.translate(x, y)
        if (mirrored) { canvas.translate(width, 0f); canvas.scale(-1f, 1f) }
        draw()
        canvas.restore()
    }

    // Shapes

    fun fill(color: Int) = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
    fun line(color: Int, width: Float, round: Boolean = false) = fill(color).apply {
        style = Paint.Style.STROKE; strokeWidth = width; if (round) strokeCap = Paint.Cap.ROUND
    }

    /** Even steps from top to bottom unless [stops] says otherwise. */
    fun vertical(box: RectF, colors: IntArray, stops: FloatArray? = null) = Paint(Paint.ANTI_ALIAS_FLAG or Paint.DITHER_FLAG).apply {
        shader = LinearGradient(0f, box.top, 0f, box.bottom, colors, stops, Shader.TileMode.CLAMP)
    }
    fun diagonal(box: RectF, from: Int, to: Int) = Paint(Paint.ANTI_ALIAS_FLAG or Paint.DITHER_FLAG).apply {
        shader = LinearGradient(box.left, box.top, box.right, box.bottom, from, to, Shader.TileMode.CLAMP)
    }

    fun disc(x: Float, y: Float, r: Float, color: Int, glow: Float = 0f) {
        if (glow > 0) canvas.drawCircle(x, y, r + glow, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(x, y, r + glow, intArrayOf(color, color and 0xFFFFFF), floatArrayOf(r / (r + glow), 1f), Shader.TileMode.CLAMP)
            alpha = 150
        })
        canvas.drawCircle(x, y, r, fill(color))
    }

    /** D270 «سمك الإطار», along the picture's own edge; [radius] is the picture's corner. */
    fun edge(width: Float, radius: Float, color: Int) {
        val half = width / 2
        val r = (radius - half).coerceAtLeast(0f)
        canvas.drawRoundRect(RectF(half, half, w - half, h - half), r, r, line(color, width))
    }

    fun capsule(box: RectF, paint: Paint) = canvas.drawRoundRect(box, box.height() / 2, box.height() / 2, paint)

    /** An SF Symbol's closest Material icon, [size] tall and centred on a point. */
    fun icon(icon: ImageVector, x: Float, y: Float, size: Float, color: Int) {
        val unit = size / icon.viewportHeight
        upright(x - size / 2, y - size / 2, size) {
            canvas.scale(unit, unit)
            icon.root.filterIsInstance<VectorPath>().forEach { canvas.drawPath(it.pathData.toPath().asAndroidPath(), fill(color)) }
        }
    }

    // Text

    private fun paint(size: Float, color: Int, bold: Boolean, face: Typeface) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        val other = chosen.takeIf { face === fonts.plex || face === fonts.arabic }
        // Kufi is bold already, and the phone's own face has a bold of its own.
        val shown = other ?: face
        typeface = if (shown === Typeface.DEFAULT && bold) Typeface.DEFAULT_BOLD else shown
        textSize = size; this.color = color; isFakeBoldText = bold && other == null && shown !== Typeface.DEFAULT && shown !== Typeface.DEFAULT_BOLD
        isSubpixelText = true; isLinearText = true
    }

    private fun layout(text: CharSequence, paint: TextPaint, width: Float, align: Align, extra: Float = 0f): StaticLayout =
        StaticLayout.Builder.obtain(text, 0, text.length, paint, ceil(width).toInt().coerceAtLeast(1))
            .setTextDirection(if (mirrored) TextDirectionHeuristics.FIRSTSTRONG_LTR else TextDirectionHeuristics.RTL).setIncludePad(false).setLineSpacing(extra, 1f)
            .setAlignment(when (align) {
                Align.RIGHT -> Layout.Alignment.ALIGN_NORMAL; Align.CENTER -> Layout.Alignment.ALIGN_CENTER; Align.LEFT -> Layout.Alignment.ALIGN_OPPOSITE
            }).build()

    fun widthOf(text: String, size: Float, bold: Boolean = false, face: Typeface? = null) = Layout.getDesiredWidth(text, paint(size, 0, bold, face ?: fonts.of(text)))

    /**
     * One line between [left] and [right], 1.2 × [size] tall as on the iPhone. It shrinks down to [min], then ends in «…».
     * Returns the box the text takes. D260: a styled widget passes its own [face] and the colour of its [glow].
     */
    fun line(
        text: String, left: Float, right: Float, top: Float, size: Float, color: Int, bold: Boolean = false, align: Align = Align.RIGHT,
        min: Float = 0.7f, mushaf: Boolean = false, shadow: Boolean = false, face: Typeface? = null, glow: Int? = null,
    ): RectF {
        // The mushaf's face has Arabic letters only.
        val sacred = mushaf && (!mirrored || text.any { it in '\u0600'..'\u06FF' })
        val paint = paint(size, color, bold, if (sacred) fonts.mushaf else face ?: fonts.of(text))
        if (shadow) paint.setShadowLayer(2f, 0f, 1f, rgb(0, 0.35f))
        else if (glow != null) paint.setShadowLayer(2.5f, 0f, 1f, glow)
        val room = (right - left).coerceAtLeast(1f)
        val natural = Layout.getDesiredWidth(text, paint)
        if (natural > room) paint.textSize = size * (room / natural * 0.99f).coerceAtLeast(min)
        val shown = TextUtils.ellipsize(text, paint, room, TextUtils.TruncateAt.END)
        val width = minOf(Layout.getDesiredWidth(shown, paint), room)
        val built = layout(shown, paint, width + 1, Align.RIGHT)
        val x = when (align) { Align.RIGHT -> right - built.width; Align.LEFT -> left; Align.CENTER -> (left + right - built.width) / 2 }
        val height = size * 1.2f
        upright(x, top + size * (if (sacred) 1f else 0.93f) - built.getLineBaseline(0), built.width.toFloat()) { built.draw(canvas) }
        return RectF(x, top, x + built.width, top + height)
    }

    /** A wrapped interface text. Returns its bottom, or where its top must be when [bottom] is given. */
    fun paragraph(text: String, left: Float, right: Float, top: Float, size: Float, color: Int, align: Align = Align.RIGHT, bottom: Float? = null): Float {
        val paint = paint(size, color, false, fonts.of(text))
        val built = layout(text, paint, right - left, align, size * 1.3f - paint.fontSpacing)
        val y = bottom?.let { it - built.height } ?: top
        upright(left, y, built.width.toFloat()) { built.draw(canvas) }
        return if (bottom == null) y + built.height else y
    }

    inner class Verse(private val built: StaticLayout) {
        val height get() = built.height.toFloat()
        fun draw(left: Float, top: Float, color: Int) {
            built.paint.color = color
            upright(left, top, built.width.toFloat()) { built.draw(canvas) }
        }
    }

    /** D268: a whole verse from the side the name starts on, in the largest size from [size] down to [least] that fits [height]; null when none does. */
    fun verse(verse: String, left: Float, right: Float, size: Float, least: Float, height: Float, glow: Int? = rgb(0, 0.5f)): Verse? {
        // The mark with the verse's number stays on the line of its last word.
        val text = verse.trim().let { v -> v.lastIndexOf(' ').takeIf { it > 0 }?.let { v.replaceRange(it, it + 1, "\u00A0") } ?: v }
        return generateSequence(size) { it - 0.5f }.takeWhile { it >= least }.map { at ->
            layout(text, paint(at, 0, false, fonts.mushaf).apply { if (glow != null) setShadowLayer(2.5f, 0f, 1f, glow) }, right - left, if (mirrored) Align.LEFT else Align.RIGHT, 1f)
        }.firstOrNull { it.height <= height }?.let(::Verse)
    }

    /** D293: a whole hadith in [box], in the largest size from [size] down to [least]; false, and nothing drawn, when it cannot be whole. */
    fun hadith(text: String, box: RectF, size: Float, least: Float, color: Int, glow: Int?): Boolean {
        val built = generateSequence(size) { it - 0.5f }.takeWhile { it >= least }.map { at ->
            val paint = paint(at, color, false, fonts.amiri).apply { if (glow != null) setShadowLayer(2.5f, 0f, 1f, glow) }
            layout(text, paint, box.width(), Align.CENTER, at * 1.62f - paint.fontSpacing)
        }.firstOrNull { it.height <= box.height() } ?: return false
        upright(box.left, box.centerY() - built.height / 2f, built.width.toFloat()) { built.draw(canvas) }
        return true
    }

    /** A whole dua or verse in the mushaf font, made smaller until all of it fits. It is never cut. D260: [glow] as in [line]. */
    fun sacred(text: String, box: RectF, size: Float, color: Int, glow: Int? = null) {
        fun of(at: Float) = paint(at, color, false, fonts.mushaf).apply { if (glow != null) setShadowLayer(2.5f, 0f, 1f, glow) }
        var paint = of(size)
        var built = layout(text, paint, box.width(), Align.CENTER, 4f)
        while (built.height > box.height() && paint.textSize > 5) {
            paint = of(paint.textSize * 0.96f)
            built = layout(text, paint, box.width(), Align.CENTER, 4f * paint.textSize / size)
        }
        upright(box.left, box.centerY() - built.height / 2f, built.width.toFloat()) { built.draw(canvas) }
    }

    /**
     * A whole dhikr in the app's face, centred and made smaller until all of it fits. It is never cut. D260: a styled
     * widget passes its own [face] and the colour of its [glow].
     */
    fun fitted(
        text: String, box: RectF, size: Float, color: Int, bold: Boolean = true, align: Align = Align.CENTER, spacing: Float = 1.6f,
        face: Typeface? = null, glow: Int? = null,
    ) {
        fun paintAt(at: Float) = paint(at, color, bold && face == null, face ?: fonts.of(text)).apply { if (glow != null) setShadowLayer(2.5f, 0f, 1f, glow) }
        fun built(at: Float) = layout(text, paintAt(at), box.width(), align, at * spacing - paintAt(at).fontSpacing)
        var at = size
        var shown = built(at)
        while (shown.height > box.height() && at > 6) { at *= 0.95f; shown = built(at) }
        upright(box.left, box.centerY() - shown.height / 2f, shown.width.toFloat()) { shown.draw(canvas) }
    }

    /** A picture filling [box] from its middle ([focus] is how far down it), with round corners. Never mirrored. */
    fun picture(bitmap: Bitmap, box: RectF, radius: Float, focus: Float = 0.5f) {
        val side = minOf(bitmap.width / box.width(), bitmap.height / box.height())
        val w = box.width() * side
        val h = box.height() * side
        val from = android.graphics.Rect(((bitmap.width - w) / 2).toInt(), ((bitmap.height - h) * focus).toInt(), ((bitmap.width + w) / 2).toInt(), ((bitmap.height - h) * focus + h).toInt())
        canvas.save()
        canvas.clipPath(Path().apply { addRoundRect(box, radius, radius, Path.Direction.CW) })
        upright(box.left, box.top, box.width()) {
            canvas.drawBitmap(bitmap, from, RectF(0f, 0f, box.width(), box.height()), Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
        }
        canvas.restore()
    }

    /** How the saved ayah opens: at most two lines, stopping after a whole word with «…». */
    fun opening(text: String, left: Float, right: Float, top: Float, size: Float, color: Int, extra: Float) {
        val paint = paint(size, color, false, fonts.mushaf)
        val words = text.split(' ')
        val built = (words.size downTo 1).firstNotNullOf { n ->
            val part = words.take(n).joinToString(" ") + if (n < words.size) "…" else ""
            layout(part, paint, right - left, Align.RIGHT, extra).takeIf { it.lineCount <= 2 || n == 1 }
        }
        upright(left, top, built.width.toFloat()) { built.draw(canvas) }
    }

    /** «تابع ←» and «ابدأ ←». Returns the capsule. */
    fun button(text: String, size: Float, color: Int, ground: Int, left: Float?, right: Float?, bottom: Float, padX: Float, padY: Float): RectF {
        val width = widthOf(text, size, bold = true) + padX * 2
        val x = left ?: (right!! - width)
        val box = RectF(x, bottom - size * 1.2f - padY * 2, x + width, bottom)
        capsule(box, fill(ground))
        line(text, box.left, box.right, box.top + padY, size, color, bold = true, align = Align.CENTER)
        return box
    }

    /** Room for digits that Android will run. [size] shrinks when the longest value they will show is wider than [box]. */
    fun live(at: Instant, now: Instant, box: RectF, size: Float, color: Int, align: Align = Align.CENTER, countsDown: Boolean = true) {
        val longest = Duration.between(now, at).abs().seconds.let { if (countsDown) it else maxOf(it, 1_800) }
        val digits = Arabic.countdownClock(longest).replace(Regex("[0-9]"), "0")
        val wide = Paint().apply { typeface = Typeface.DEFAULT_BOLD; textSize = size }.measureText(digits) * 1.08f
        val fitted = if (wide > box.width()) size * box.width() / wide else size
        times += LiveTime(at, countsDown, box.inDp(), fitted * scale, color, if (mirrored) align.mirrored else align)
    }
}
