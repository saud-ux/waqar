package com.saudux.waqar.ui.share

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Dp
import com.saudux.waqar.core.ShareContent
import com.saudux.waqar.core.ShareItem
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.data.Prefs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Everything on a 9:16 story card. [logo] and [name] are added under the text by the user (D120). [note] is the
 * line under a Friday text, and [size] the text's size against the template's own (D224).
 */
data class ShareCard(
    val template: ShareTemplate,
    val item: ShareItem,
    val kind: ShareKind,
    val font: ShareFont = ShareFont.SYSTEM,
    val logo: Boolean = false,
    val name: Boolean = false,
    val note: Boolean = true,
    val size: Float = 1f,
    /** The Friday line's colour on «سماء المدينة»; other templates ignore it (2026-12-26). */
    val noteInk: NoteInk = NoteInk.BLACK,
)

/** The user's font, text size, logo, name and Friday line with its colour: the same for every card in the app. */
internal fun Prefs.card(template: ShareTemplate, item: ShareItem, kind: ShareKind) = ShareCard(
    template, item, kind, ShareFont.of(shareFont.value), shareLogo.value, shareName.value, shareFridayNote.value, cardTextSize,
    NoteInk.of(shareFridayNoteInk.value),
)

internal val textSizes = 0.8f..1.5f
internal val Prefs.cardTextSize get() = (shareTextSize.value.toFloatOrNull() ?: 1.15f).coerceIn(textSizes)

/**
 * A card laid out once at 1080 x 1920 and drawn at any size, so the preview, the small cards and the shared
 * picture are the same whatever the phone's text size and screen density are.
 */
class CardArt(context: Context, private val card: ShareCard) {
    private val template = card.template
    private val item = card.item

    // Cards are right to left, so the box's start is its right side.
    private val left = w(template.box.end)
    private val width = WIDTH - left - w(template.box.start)
    private val boxTop = w(template.box.top)
    /** The logo and the name never move or cover the text (D120). */
    private val boxHeight = HEIGHT - w(max(template.box.bottom, MIN_TEXT_BOTTOM)) - boxTop

    /** On «سماء المدينة» the user's black or white (2026-12-26); elsewhere the template's own colour. */
    private val chosenInk = NoteInk.offeredOn(template)
    private val noteInk = if (chosenInk) card.noteInk.rgb else template.noteInk
    /** White on the pale sky gets a soft dark shadow so it reads; black and the other templates keep theirs. */
    private val shadowsNote = chosenInk && card.noteInk == NoteInk.WHITE
    private val note = if (card.kind != ShareKind.FRIDAY || !card.note) null else
        // The note uses the brand colour, not faded ink, so it reads on every template (D116).
        lines(ShareContent.FRIDAY_NOTE, interfacePaint(context, 2.8f, noteInk).shadow(template.textShadow).noteShadow(), width, 0f)
    /** The note with its line and the spaces above it. */
    private val noteRoom = note?.let { w(3.2f) + w(1f) + w(2f) + it.height } ?: 0f
    internal val text: StaticLayout = fitText(context)
    private val blockHeight = text.height + noteRoom
    private val blockTop = boxTop + (boxHeight - blockHeight) / 2

    private val name = if (!card.name) null else
        lines("وقار", interfacePaint(context, 3.4f, template.brandInk).apply { alpha = 230 }
            .shadow(template.brandShadow, opacity = 0.5f, radius = 1f), WIDTH.toFloat(), 0f)
    private val logo: Bitmap? = if (!card.logo) null else
        context.assets.open(LOGO).use { BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = 2 }) }
    private val logoSize = w(7.5f)
    private val brandTop = HEIGHT - w(template.brandBottom) - (name?.height ?: 0) -
        (if (logo != null) logoSize else 0f) - (if (logo != null && name != null) w(1.2f) else 0f)

    /** The largest size at which the whole text fits its box without breaking a word. */
    private fun fitText(context: Context): StaticLayout {
        val full = (ShareContent.textSize(item, template.base) * card.size * WIDTH).toFloat()
        val face = if (item.isQuran) Typeface.createFromAsset(context.assets, "Quran/kfgqpc_hafs_v30.ttf") else card.font.typeface(context)
        val room = boxHeight - noteRoom
        fun at(scale: Float): StaticLayout {
            val paint = paint(face, full * scale, template.ink).shadow(template.textShadow)
            return lines(item.text, paint, width, paint.textSize * (if (item.isQuran) 0.55f else 0.45f) + paint.fontMetrics.leading)
        }
        val measure = paint(face, full, 0)
        var high = min(1f, width / item.text.split(' ', '\n').maxOf(measure::measureText))
        at(high).let { if (it.height <= room) return it }
        var low = 0f
        repeat(10) {
            val middle = (low + high) / 2
            if (at(middle).height <= room) low = middle else high = middle
        }
        return at(low)
    }

    /**
     * How far the user moved the text up (−) or down (+), as a share of the card's height: at most a quarter,
     * and never off the card or over the logo and the name.
     */
    fun clampShift(shift: Float): Float {
        val branded = card.logo || card.name
        val highest = min(0f, w(EDGE) - blockTop) / HEIGHT
        val floor = if (branded) brandTop - w(1.5f) else HEIGHT - w(EDGE)
        val lowest = max(0f, floor - blockTop - blockHeight) / HEIGHT
        return shift.coerceIn(-0.25f, if (branded) 0.12f else 0.25f).coerceIn(highest, lowest)
    }

    /** Draws at 1080 x 1920; the caller scales the canvas. */
    fun draw(canvas: Canvas, photo: Bitmap?, shift: Float) {
        val start = canvas.save()
        canvas.clipRect(0, 0, WIDTH, HEIGHT)
        drawPhoto(canvas, photo)
        if (template.veil.isNotEmpty()) {
            fill(canvas, LinearGradient(0f, 0f, 0f, HEIGHT.toFloat(), template.veil.map { color(it.rgb, it.opacity) }.toIntArray(),
                template.veil.map { it.at }.toFloatArray(), Shader.TileMode.CLAMP))
        }
        template.glow?.let { glow ->
            val shader = RadialGradient(0f, 0f, 1f, color(glow.rgb, glow.opacity), color(glow.rgb, 0f), Shader.TileMode.CLAMP)
            shader.setLocalMatrix(Matrix().apply {
                setScale(glow.radiusX * WIDTH, glow.radiusY * HEIGHT)
                postTranslate(glow.x * WIDTH, glow.y * HEIGHT)
            })
            fill(canvas, shader)
        }
        drawText(canvas, shift)
        drawBrand(canvas)
        canvas.restoreToCount(start)
    }

    private fun drawPhoto(canvas: Canvas, photo: Bitmap?) {
        canvas.drawColor(opaque(template.top?.fill ?: 0x1E1B17))
        if (photo == null) return
        val top = template.top
        val scale = if (top != null) HEIGHT * top.height / photo.height else max(WIDTH / photo.width.toFloat(), HEIGHT / photo.height.toFloat())
        val (width, height) = photo.width * scale to photo.height * scale
        val x = (WIDTH - width) * template.coverX
        val y = if (top != null) 0f else (HEIGHT - height) / 2
        canvas.drawBitmap(photo, null, RectF(x, y, x + width, y + height), Paint(Paint.FILTER_BITMAP_FLAG))
    }

    private fun drawText(canvas: Canvas, shift: Float) {
        val start = canvas.save()
        canvas.translate(left, blockTop + clampShift(shift) * HEIGHT)
        text.draw(canvas)
        if (note != null) {
            canvas.translate(0f, text.height + w(4.2f))
            val half = (0 until note.lineCount).maxOf(note::getLineMax) / 2
            canvas.drawRect(width / 2 - half, 0f, width / 2 + half, w(0.25f), paint(null, 0f, noteInk).apply { alpha = 128 }.noteShadow())
            canvas.translate(0f, w(2f))
            note.draw(canvas)
        }
        canvas.restoreToCount(start)
    }

    private fun drawBrand(canvas: Canvas) {
        var y = brandTop
        if (logo != null) {
            val place = RectF((WIDTH - logoSize) / 2, y, (WIDTH + logoSize) / 2, y + logoSize)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
            paint.shader = BitmapShader(logo, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                setLocalMatrix(Matrix().apply { setScale(logoSize / logo.width, logoSize / logo.height); postTranslate(place.left, place.top) })
            }
            paint.setShadowLayer(blur(w(1.2f)), 0f, w(0.4f), color(0, 0.3f))
            canvas.drawRoundRect(place, w(1.7f), w(1.7f), paint)
            y += logoSize + w(1.2f)
        }
        if (name != null) {
            canvas.save()
            canvas.translate(0f, y)
            name.draw(canvas)
            canvas.restore()
        }
    }

    private fun fill(canvas: Canvas, shader: Shader) =
        canvas.drawRect(0f, 0f, WIDTH.toFloat(), HEIGHT.toFloat(), Paint().apply { this.shader = shader })

    private fun paint(face: Typeface?, size: Float, rgb: Int) = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
        typeface = face
        textSize = size
        color = opaque(rgb)
    }

    /** The app's own interface face, so «وقار» and the note look the same on every phone. */
    private fun interfacePaint(context: Context, size: Float, rgb: Int) =
        paint(ShareFont.IBM_PLEX.typeface(context), w(size), rgb)

    private fun TextPaint.shadow(on: Boolean, opacity: Float = 0.55f, radius: Float = 1.25f) = apply {
        if (on) setShadowLayer(blur(w(radius)), 0f, w(0.3f), color(0, opacity))
    }

    /** The white line's shadow on «سماء المدينة»: black at 45%, 0.8% of the width soft, 0.3% down. */
    private fun TextPaint.noteShadow() = apply { if (shadowsNote) setShadowLayer(blur(w(0.8f)), 0f, w(0.3f), color(0, 0.45f)) }

    private fun lines(text: String, paint: TextPaint, width: Float, spacing: Float): StaticLayout =
        StaticLayout.Builder.obtain(text, 0, text.length, paint, width.roundToInt())
            .setAlignment(Layout.Alignment.ALIGN_CENTER).setTextDirection(TextDirectionHeuristics.RTL)
            .setIncludePad(false).setLineSpacing(spacing, 1f)
            .apply { if (Build.VERSION.SDK_INT >= 28) setUseLineSpacingFromFallbacks(true) }.build()

    companion object {
        const val WIDTH = 1080
        const val HEIGHT = 1920
        const val LOGO = "WaqarAppIconSmall.imageset/waqar-app-icon-180.png"
        private const val MIN_TEXT_BOTTOM = 31f
        private const val EDGE = 4f

        /** A share of the card's width, in percent. */
        private fun w(percent: Float) = percent * WIDTH / 100
        private fun opaque(rgb: Int) = rgb or (0xFF shl 24)
        private fun color(rgb: Int, opacity: Float) = rgb or ((opacity * 255).roundToInt() shl 24)
        /** The iPhone's shadow radius on Android's own scale. */
        private fun blur(radius: Float) = (radius - 0.5f) / 0.57735f

        /** The 1080 x 1920 picture for stories, the share sheet and the phone's photos. */
        suspend fun picture(context: Context, card: ShareCard, shift: Float = 0f): Bitmap = withContext(Dispatchers.Default) {
            val photo = SharePhotos.load(context, card.template, small = false)
            Bitmap.createBitmap(WIDTH, HEIGHT, Bitmap.Config.ARGB_8888).also { CardArt(context, card).draw(Canvas(it), photo, shift) }
        }
    }
}

@Composable
fun rememberCardArt(card: ShareCard): CardArt {
    val context = LocalContext.current
    return remember(card) { CardArt(context, card) }
}

/** The card at [width]. The caller clips its corners. [small] reads the light copy of the photo, which also stands in until the full one is read. */
@Composable
fun ShareCardView(
    card: ShareCard, width: Dp, modifier: Modifier = Modifier, small: Boolean = true,
    art: CardArt = rememberCardArt(card), shift: () -> Float = { 0f },
) {
    val light = rememberSharePhoto(card.template, small = true)
    val photo = if (small) light else rememberSharePhoto(card.template, small = false) ?: light
    androidx.compose.foundation.Canvas(modifier.size(width, width * 16 / 9)) {
        drawIntoCanvas {
            val canvas = it.nativeCanvas
            canvas.save()
            canvas.scale(size.width / CardArt.WIDTH, size.height / CardArt.HEIGHT)
            art.draw(canvas, photo, shift())
            canvas.restore()
        }
    }
}
