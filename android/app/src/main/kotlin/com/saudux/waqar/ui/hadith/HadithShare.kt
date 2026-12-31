package com.saudux.waqar.ui.hadith

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.text.Layout
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.min
import com.saudux.waqar.core.Hadith
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.share.CardArt
import com.saudux.waqar.ui.share.Choice
import com.saudux.waqar.ui.share.Notice
import com.saudux.waqar.ui.share.ShareDock
import com.saudux.waqar.ui.share.ShareFont
import com.saudux.waqar.waqar
import kotlin.math.max
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * A hadith's story card (D289), laid out once at 1080 x 1920 and drawn at any size. Nothing is ever cut: long words get
 * smaller, and an explanation with no room for it is not offered.
 */
internal class HadithCardArt(context: Context, hadith: Hadith, explained: Boolean, private val logo: Boolean, private val word: Boolean) {
    private class Line(val text: StaticLayout, val above: Float)

    private val face: Typeface = ShareFont.AMIRI.typeface(context)
    private val plex: Typeface = ShareFont.IBM_PLEX.typeface(context)
    private val width = CardArt.WIDTH - w(18f)
    private val top = w(20f)
    private val foot = CardArt.HEIGHT - w(if (logo || word) 32f else 20f)
    private val length = hadith.quote.length + if (explained) hadith.explanation.length else 0
    private val lines: List<Line>
    private val height: Float
    private val photo: Bitmap = context.assets.open(HADITH_PHOTO).use(BitmapFactory::decodeStream)
    private val mark: Bitmap? = if (logo) context.assets.open(CardArt.LOGO).use(BitmapFactory::decodeStream) else null

    init {
        fun build(scale: Float): List<Line> {
            val size = (when { length <= 110 -> 7.4f; length <= 190 -> 6.6f; length <= 330 -> 5.6f; length <= 600 -> 4.8f; else -> 4.1f }) * scale
            return buildList {
                if (hadith.intro.isNotBlank()) add(Line(lay(hadith.intro.trim(), paint(face, size * 0.62f, CREAM, 217), size * 0.15f), 0f))
                add(Line(lay(hadith.quote + hadith.after.trim(), paint(face, size), size * 0.2f), w(1.6f)))
                add(Line(lay("${hadith.attribution} · ${hadith.grade}", paint(plex, 3f, GOLD)), w(2.4f)))
                if (explained) add(Line(lay(hadith.explanation, paint(plex, max(2.9f, size * 0.64f) * if (scale < 1) scale else 1f), 1.2f), w(6f)))
                add(Line(lay("المصدر: HadeethEnc.com", paint(plex, 2.5f, CREAM, 190)), w(3f)))
            }
        }
        var scale = 1f
        var list = build(scale)
        while (list.tall() > foot - top && scale > 0.4f) { scale -= 0.04f; list = build(scale) }
        lines = list
        height = list.tall()
    }

    /** True when every word is on the card, above the logo. */
    val fits: Boolean get() = height <= foot - top

    private fun List<Line>.tall() = sumOf { (it.above + it.text.height).toDouble() }.toFloat()

    fun draw(canvas: Canvas) {
        val (cardWidth, cardHeight) = CardArt.WIDTH.toFloat() to CardArt.HEIGHT.toFloat()
        canvas.drawColor(0xFF151614.toInt())
        val scale = max(cardWidth / photo.width, cardHeight / photo.height)
        val (x, y) = (cardWidth - photo.width * scale) / 2 to (cardHeight - photo.height * scale) / 2
        canvas.drawBitmap(photo, null, RectF(x, y, x + photo.width * scale, y + photo.height * scale), Paint(Paint.FILTER_BITMAP_FLAG))
        val (a, b) = if (length > 330) 0.7f to 0.75f else 0.5f to 0.45f
        canvas.drawRect(0f, 0f, cardWidth, cardHeight, Paint().apply {
            shader = LinearGradient(0f, 0f, 0f, cardHeight, 0x0D1216 or ((a * 255).roundToInt() shl 24), 0x0D1216 or ((b * 255).roundToInt() shl 24), Shader.TileMode.CLAMP)
        })
        var at = top + (foot - top - height) / 2
        for (line in lines) {
            at += line.above
            canvas.at(w(9f), at) { line.text.draw(canvas) }
            at += line.text.height
        }
        val name = if (word) lay("وقار", paint(plex, 3.4f, CREAM, 230)) else null
        val side = w(7.5f)
        var under = cardHeight - w(14f) - (name?.height ?: 0) - if (mark != null) side + w(1.2f) else 0f
        mark?.let { canvas.drawBitmap(it, null, RectF((cardWidth - side) / 2, under, (cardWidth + side) / 2, under + side), Paint(Paint.FILTER_BITMAP_FLAG)); under += side + w(1.2f) }
        name?.let { canvas.at(w(9f), under) { it.draw(canvas) } }
    }

    private inline fun Canvas.at(x: Float, y: Float, draw: () -> Unit) { val saved = save(); translate(x, y); draw(); restoreToCount(saved) }

    private fun paint(face: Typeface, size: Float, color: Int = CREAM, opacity: Int = 255) = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
        typeface = face; textSize = w(size); this.color = color or (opacity shl 24)
        setShadowLayer(w(1.2f), 0f, w(0.3f), 0x80000000.toInt())
    }

    private fun lay(text: String, paint: TextPaint, spacing: Float = 0f): StaticLayout =
        StaticLayout.Builder.obtain(text, 0, text.length, paint, width.roundToInt()).setAlignment(Layout.Alignment.ALIGN_CENTER)
            .setTextDirection(TextDirectionHeuristics.RTL).setIncludePad(true).setBreakStrategy(Layout.BREAK_STRATEGY_BALANCED).setLineSpacing(w(spacing), 1f).build()

    companion object {
        private const val CREAM = 0xFFF9EC
        private const val GOLD = 0xEFD9A6
        private fun w(percent: Float) = percent * CardArt.WIDTH / 100

        /** The longest texts a card shows whole and readable. */
        fun offersExplanation(hadith: Hadith) = hadith.quote.length + hadith.explanation.length <= 900
    }
}

/** The card, «الحديث» or «الحديث والشرح», the logo and the name, and the same share buttons as every other card. */
@Composable
fun HadithShareScreen(id: Int) {
    val context = LocalContext.current
    val app = context.waqar
    val hadith = app.library.hadiths?.hadith(id) ?: return
    val prefs = app.prefs
    val offers = HadithCardArt.offersExplanation(hadith)
    val explained = offers && prefs.hadithCardExplained.value
    val art = remember(hadith, explained, prefs.shareLogo.value, prefs.shareName.value) { HadithCardArt(context, hadith, explained, prefs.shareLogo.value, prefs.shareName.value) }
    var notice by remember { mutableStateOf<String?>(null) }
    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        WaqarTopBar(tr("بطاقات للمشاركة"))
        Box(Modifier.weight(1f).fillMaxWidth()) {
            Column(Modifier.fillMaxSize(), Arrangement.spacedBy(10.dp)) {
                BoxWithConstraints(Modifier.weight(1f).fillMaxWidth().padding(vertical = 12.dp), Alignment.Center) {
                    val width = min(maxWidth * 0.76f, maxHeight * 9 / 16)
                    val spoken = listOfNotNull(hadith.quote, hadith.explanation.takeIf { explained }).joinToString("، ")
                    androidx.compose.foundation.Canvas(Modifier.size(width, width * 16 / 9).clip(corners(20.dp)).semantics { contentDescription = spoken }.testTag("hadith.card")) {
                        drawIntoCanvas {
                            val canvas = it.nativeCanvas
                            canvas.save()
                            canvas.scale(size.width / CardArt.WIDTH, size.height / CardArt.HEIGHT)
                            art.draw(canvas)
                            canvas.restore()
                        }
                    }
                }
                if (offers) Row(Modifier.padding(horizontal = 16.dp).fillMaxWidth().clip(CircleShape).background(Horizon.track).padding(3.dp).selectableGroup(), Arrangement.spacedBy(3.dp)) {
                    for ((title, value) in listOf(tr("الحديث") to false, tr("الحديث والشرح") to true)) {
                        val on = value == explained
                        Box(
                            Modifier.weight(1f).heightIn(min = 44.dp).clip(CircleShape).background(if (on) Horizon.accent else Horizon.track)
                                .selectable(on, role = Role.RadioButton) { prefs.hadithCardExplained.value = value }.padding(horizontal = 4.dp),
                            Alignment.Center,
                        ) { Text(title, style = Type.footnote.bold(), color = if (on) Horizon.onAccent else Horizon.muted, maxLines = 1) }
                    }
                }
                Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp).height(IntrinsicSize.Min), Arrangement.spacedBy(10.dp)) {
                    Choice(tr("شعار وقار"), prefs.shareLogo, Modifier.weight(1f).fillMaxHeight())
                    Choice(tr("اسم وقار"), prefs.shareName, Modifier.weight(1f).fillMaxHeight())
                }
                ShareDock(Modifier.navigationBarsPadding(), { notice = it }, {
                    withContext(Dispatchers.Default) { Bitmap.createBitmap(CardArt.WIDTH, CardArt.HEIGHT, Bitmap.Config.ARGB_8888).also { art.draw(Canvas(it)) } }
                })
            }
            Notice(notice, Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 96.dp)) { notice = null }
        }
    }
}
