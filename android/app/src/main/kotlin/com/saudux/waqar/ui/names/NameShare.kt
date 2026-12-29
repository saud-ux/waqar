package com.saudux.waqar.ui.names

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.drag
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import com.saudux.waqar.data.Prefs
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.ui.share.Fonts
import com.saudux.waqar.ui.share.SizeBar
import com.saudux.waqar.ui.share.ToolsButton
import kotlin.math.abs
import androidx.compose.foundation.Image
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
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.min
import com.saudux.waqar.core.NameCardText
import com.saudux.waqar.core.NameOfAllah
import com.saudux.waqar.core.PanelNames
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.NamesStore
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.listening.plainArabic
import com.saudux.waqar.ui.rememberAssetImage
import com.saudux.waqar.ui.share.CardArt
import com.saudux.waqar.ui.share.Choice
import com.saudux.waqar.ui.share.Notice
import com.saudux.waqar.ui.share.ShareDock
import com.saudux.waqar.ui.share.ShareFont
import com.saudux.waqar.waqar
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** The words of a name's card, ready to draw. */
internal data class NameCard(
    val name: NameOfAllah, val ayah: String?, val place: String?, val tafsir: String?, val source: String?, val logo: Boolean, val word: Boolean,
)

/**
 * A name's story card (D266), laid out once at 1080 x 1920 and drawn at any size: the whole photo, the name, then
 * what the user chose under it. Nothing is ever cut: long words get smaller, over a darker photo.
 */
internal class NameCardArt(
    context: Context, private val card: NameCard,
    /** D271: what the person chose for this card. */
    face: ShareFont = nameFace, nameSize: Float = 1f, wordsSize: Float = 1f,
) {
    private val left = w(9f)
    private val width = CardArt.WIDTH - left * 2
    private val top = w(20f)
    private val foot = CardArt.HEIGHT - w(if (card.logo || card.word) 32f else 22f)
    private val length = (card.ayah?.length ?: 0) + (card.tafsir?.length ?: 0)

    private class Line(val text: StaticLayout, val above: Float)

    private val plex = ShareFont.IBM_PLEX.typeface(context)
    private val name: StaticLayout
    private val under: List<Line>
    private val underHeight: Float
    /** The short line between the verse and its tafsir. */
    private val rule = card.ayah != null && card.tafsir != null

    init {
        val mushaf = Typeface.createFromAsset(context.assets, "Quran/kfgqpc_hafs_v30.ttf")
        fun build(scale: Float) = buildList {
            card.ayah?.let {
                val size = step(length, 60 to 5.8f, 120 to 5.2f, 260 to 4.6f, 420 to 4.1f, 700 to 3.7f, last = 3.3f) * scale * wordsSize
                add(Line(lines(it, paint(mushaf, size), size * 0.55f), 0f))
                add(Line(lines(card.place.orEmpty(), paint(plex, 2.8f, 217)), w(1f)))
            }
            card.tafsir?.let {
                val size = step(length, 80 to 4.3f, 250 to 3.7f, 420 to 3.3f, 700 to 3f, last = 2.7f) * scale * wordsSize
                add(Line(lines(it, paint(plex, size), size * 0.35f), if (rule) w(5f) else 0f))
                add(Line(lines(card.source.orEmpty(), paint(plex, 2.8f, 217)), w(1.2f)))
            }
        }
        val letters = face.typeface(context)
        var size = (if (length == 0) 25f else if (length > 600) 16f else if (length > 250) 18f else 21f) * nameSize
        while (paint(letters, size).measureText(card.name.name) > width) size -= 1f
        name = lines(card.name.name, paint(letters, size))
        var scale = 1f
        var list = build(scale)
        while (list.height() + name.height > foot - top && scale > 0.5f) { scale -= 0.04f; list = build(scale) }
        under = list
        underHeight = list.height()
    }

    /** True when every word is on the card, above the logo. */
    val fits: Boolean get() = underHeight + name.height <= foot - top

    private fun List<Line>.height() = sumOf { (it.above + it.text.height).toDouble() }.toFloat()

    /** Where the name and the words are, in the card's own pixels. */
    data class Places(val name: Float, val words: Float)

    /**
     * D271: the name and the words, moved by a share of the card's height from their places. The name stays on the card
     * and above the words, and the words never leave their foot downwards.
     */
    fun places(name: Float = 0f, words: Float = 0f): Places {
        val start = foot - underHeight
        val ceiling = minOf(w(12f), (top + start - this.name.height) / 2)
        val wordsTop = if (under.isEmpty()) start else (start + words * CardArt.HEIGHT).coerceIn(minOf(ceiling + this.name.height, start), start)
        val own = (top + start - this.name.height) / 2
        return Places((own + name * CardArt.HEIGHT).coerceIn(ceiling, maxOf(ceiling, wordsTop - this.name.height)), wordsTop)
    }

    /** The shifts that [places] really gave, so a drag past an edge comes back at once. */
    fun clamp(name: Float, words: Float): Pair<Float, Float> {
        val own = places()
        val at = places(name, words)
        return (at.name - own.name) / CardArt.HEIGHT to (at.words - own.words) / CardArt.HEIGHT
    }

    /** Whether a finger at [y] (a share of the height) takes the words rather than the name. */
    fun isWords(y: Float, name: Float, words: Float): Boolean =
        under.isNotEmpty() && places(name, words).let { y * CardArt.HEIGHT > (it.name + this.name.height + it.words) / 2 }

    fun draw(canvas: Canvas, photo: Bitmap?, nameShift: Float = 0f, wordsShift: Float = 0f) {
        val tint = card.name.tintRgb.toInt() or (0xFF shl 24)
        canvas.drawColor(tint)
        val height = CardArt.WIDTH / NamePhotos.SHAPE
        if (photo != null) canvas.drawBitmap(photo, null, RectF(0f, 0f, CardArt.WIDTH.toFloat(), height), Paint(Paint.FILTER_BITMAP_FLAG))
        val veil = when { length == 0 -> 0.18f; length > 600 -> 0.6f; length > 150 -> 0.42f; else -> 0.3f }
        canvas.drawRect(0f, 0f, CardArt.WIDTH.toFloat(), height, Paint().apply { color = 0x08120E or ((veil * 255).roundToInt() shl 24) })
        val (from, to) = when { length > 600 -> 0.08f to 0.72f; length > 150 -> 0.25f to 0.84f; else -> 0.52f to 1f }
        canvas.drawRect(0f, 0f, CardArt.WIDTH.toFloat(), height + 1, Paint().apply {
            shader = LinearGradient(0f, height * from, 0f, height * to, tint and 0xFFFFFF, tint, Shader.TileMode.CLAMP)
        })
        // The name in the middle of what the words leave, then the words down to the foot.
        val places = places(nameShift, wordsShift)
        canvas.at(left, places.name) { name.draw(canvas) }
        var y = places.words
        under.forEachIndexed { index, line ->
            if (rule && index == 2) canvas.drawRect((CardArt.WIDTH - w(14f)) / 2, y + w(2.5f), (CardArt.WIDTH + w(14f)) / 2, y + w(2.5f) + 3, Paint().apply { color = 0x66FFF9EC })
            y += line.above
            canvas.at(left, y) { line.text.draw(canvas) }
            y += line.text.height
        }
        drawBrand(canvas)
    }

    private val logo: Bitmap? = if (!card.logo) null else context.assets.open(CardArt.LOGO).use(BitmapFactory::decodeStream)
    private val word: StaticLayout? = if (!card.word) null else lines("وقار", paint(plex, 3.4f, 230))

    /** The logo over the name, as on the app's other cards (D120). */
    private fun drawBrand(canvas: Canvas) {
        val side = w(7.5f)
        var y = CardArt.HEIGHT - w(14f) - (word?.height ?: 0) - (if (logo != null) side else 0f) - (if (logo != null && word != null) w(1.2f) else 0f)
        if (logo != null) {
            val place = RectF((CardArt.WIDTH - side) / 2, y, (CardArt.WIDTH + side) / 2, y + side)
            canvas.drawRoundRect(place, w(1.7f), w(1.7f), Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                shader = BitmapShader(logo, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                    setLocalMatrix(Matrix().apply { setScale(side / logo.width, side / logo.height); postTranslate(place.left, place.top) })
                }
            })
            y += side + w(1.2f)
        }
        word?.let { canvas.at(left, y) { it.draw(canvas) } }
    }

    private inline fun Canvas.at(x: Float, y: Float, draw: () -> Unit) { val saved = save(); translate(x, y); draw(); restoreToCount(saved) }

    private fun paint(face: Typeface, size: Float, opacity: Int = 255) = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
        typeface = face; textSize = w(size); color = 0xFFF9EC or (opacity shl 24)
    }

    /** [spacing] is between lines, in percent of the card's width like the sizes. */
    private fun lines(text: String, paint: TextPaint, spacing: Float = 0f): StaticLayout =
        StaticLayout.Builder.obtain(text, 0, text.length, paint, width.roundToInt())
            .setAlignment(Layout.Alignment.ALIGN_CENTER).setTextDirection(TextDirectionHeuristics.RTL).setIncludePad(true)
            .setBreakStrategy(Layout.BREAK_STRATEGY_BALANCED).setLineSpacing(w(spacing), 1f)
            .apply { if (Build.VERSION.SDK_INT >= 28) setUseLineSpacingFromFallbacks(true) }.build()

    companion object {
        private fun w(percent: Float) = percent * CardArt.WIDTH / 100
        private fun step(length: Int, vararg sizes: Pair<Int, Float>, last: Float) = sizes.firstOrNull { length <= it.first }?.second ?: last

        suspend fun picture(context: Context, card: NameCard, art: NameCardArt = NameCardArt(context, card), nameShift: Float = 0f, wordsShift: Float = 0f): Bitmap = withContext(Dispatchers.Default) {
            val photo = NamePhotos.load(context, card.name, small = false)
            Bitmap.createBitmap(CardArt.WIDTH, CardArt.HEIGHT, Bitmap.Config.ARGB_8888).also { art.draw(Canvas(it), photo, nameShift, wordsShift) }
        }

        /** The card of [name] with the verse at [at]. With a verse, the short meaning is used only when it is about that verse. */
        fun card(name: NameOfAllah, at: Int, choice: NameCardText, tafsirName: String, quran: QuranStore?, logo: Boolean, word: Boolean): NameCard {
            val verse = name.verses.getOrNull(at) ?: name.verses.firstOrNull()
            if (choice == NameCardText.MEANING) return NameCard(name, null, null, name.explanation, name.source?.let { "المصدر: $it" }, logo, word)
            if (verse == null) return NameCard(name, null, null, name.hadith?.takeIf { choice.hasTafsir }, name.hadithSource, logo, word)
            val kind = choice
            // A card is Arabic whatever the app's language is.
            fun arabicName(surah: Int) = quran?.surah(surah)?.let { plainArabic(it.name) }.orEmpty()
            fun place(surah: Int, ayah: Int) = "${arabicName(surah)} $ayah"
            val words = if (kind.hasAyah) quran?.verse(verse.key) else null
            val own = name.meaningSurah == verse.surah && name.meaningAyah == verse.ayah
            val short = name.shortMeaning?.takeIf { own || !kind.hasAyah }
            return NameCard(
                name, words?.let { QuranStore.displayText(it.uthmani) },
                words?.let { "سورة ${arabicName(it.key.surah)}، الآية ${it.key.ayah}" },
                if (kind.hasTafsir) short ?: verse.tafsir else null,
                when {
                    !kind.hasTafsir -> null
                    kind.hasAyah -> tafsirName
                    short != null && name.meaningSurah == null -> name.meaningSource ?: tafsirName
                    short != null -> "$tafsirName، ${place(name.meaningSurah ?: verse.surah, name.meaningAyah ?: verse.ayah)}"
                    else -> "$tafsirName، ${place(verse.surah, verse.ayah)}"
                },
                logo, word,
            )
        }
    }
}

/**
 * The card, what it says, and the same share buttons as every other card. D271 (owner, 2026-12-29: «تعطيه الخاصيات كلها
 * اني انزله وارقيه واغير خط اسم الله»): the name is dragged up and down, and so are the words under it; «الخط والشعار»
 * has the name's face, both sizes, «شعار وقار» and «اسم وقار».
 */
@Composable
fun NameShareScreen(id: Int, verse: Int) {
    val context = LocalContext.current
    val app = context.waqar
    val names = app.library.names ?: return
    val name = names.names.firstOrNull { it.id == id } ?: return
    val prefs = app.prefs
    val panel = NamesStore.panel
    val choices = panel.cardTexts(name)
    val choice = NameCardText.entries.firstOrNull { it.id == prefs.nameCardText.value && it in choices } ?: panel.firstCardText?.takeIf { it in choices } ?: choices.first()
    val card = NameCardArt.card(name, verse, choice, names.tafsirCredit, app.library.quran, prefs.shareLogo.value, prefs.shareName.value)
    val face = ShareFont.entries.firstOrNull { it.id == prefs.nameCardFont.value } ?: nameFace
    val nameSize = (prefs.nameCardNameSize.value.toFloatOrNull() ?: 1f).coerceIn(NAME_SIZES)
    val wordsSize = (prefs.nameCardWordsSize.value.toFloatOrNull() ?: 1f).coerceIn(WORDS_SIZES)
    val art = remember(card, face, nameSize, wordsSize) { NameCardArt(context, card, face, nameSize, wordsSize) }
    val current by rememberUpdatedState(art)
    // Where the name and the words were dragged to; a card opened again starts in its own places.
    var nameShift by remember { mutableFloatStateOf(0f) }
    var wordsShift by remember { mutableFloatStateOf(0f) }
    fun move(name: Float, words: Float) { val (n, t) = current.clamp(name, words); nameShift = n; wordsShift = t }
    var tools by remember { mutableStateOf(false) }
    BackHandler(tools) { tools = false }
    val photo = rememberNamePhoto(name)
    var notice by remember { mutableStateOf<String?>(null) }
    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        WaqarTopBar(tr("بطاقات للمشاركة"))
        Box(Modifier.weight(1f).fillMaxWidth()) {
            Column(Modifier.fillMaxSize()) {
                BoxWithConstraints(Modifier.weight(1f).fillMaxWidth().padding(vertical = 12.dp), Alignment.Center) {
                    val width = min(maxWidth * 0.76f, maxHeight * 9 / 16)
                    val spoken = listOfNotNull(name.name, card.ayah, card.tafsir).joinToString("، ")
                    androidx.compose.foundation.Canvas(
                        Modifier.size(width, width * 16 / 9).clip(corners(20.dp))
                            .pointerInput(Unit) {
                                awaitEachGesture {
                                    val down = awaitFirstDown(requireUnconsumed = false)
                                    val start = current.clamp(nameShift, wordsShift)
                                    val words = current.isWords(down.position.y / size.height, start.first, start.second)
                                    drag(down.id) { change ->
                                        val by = (change.position.y - down.position.y) / size.height
                                        move(start.first + if (words) 0f else by, start.second + if (words) by else 0f)
                                        change.consume()
                                    }
                                }
                            }
                            .semantics {
                                contentDescription = spoken
                                customActions = listOf(
                                    CustomAccessibilityAction(tr("رفع الاسم")) { move(nameShift - 0.05f, wordsShift); true },
                                    CustomAccessibilityAction(tr("إنزال الاسم")) { move(nameShift + 0.05f, wordsShift); true },
                                )
                            }.testTag("names.card"),
                    ) {
                        drawIntoCanvas {
                            val canvas = it.nativeCanvas
                            canvas.save()
                            canvas.scale(size.width / CardArt.WIDTH, size.height / CardArt.HEIGHT)
                            art.draw(canvas, photo, nameShift, wordsShift)
                            canvas.restore()
                        }
                    }
                }
                // One line under the card: what can be done with it, or the way back once it was.
                Box(Modifier.fillMaxWidth().height(34.dp), Alignment.Center) {
                    if (abs(nameShift) > 0.004f || abs(wordsShift) > 0.004f) Text(
                        tr("إعادته إلى مكانه"), Modifier.clip(CircleShape).clickable(role = Role.Button) { nameShift = 0f; wordsShift = 0f }.padding(horizontal = 14.dp, vertical = 6.dp),
                        style = Type.footnote.semibold(), color = Horizon.accent, maxLines = 1,
                    ) else Text(tr("اسحب الاسم إلى الأعلى أو الأسفل"), style = Type.footnote, color = Horizon.muted, maxLines = 1)
                }
                if (tools) NameTools(prefs, face, nameSize, wordsSize.takeIf { card.ayah != null || card.tafsir != null }, panel.shows(PanelNames.Part.BRAND)) { tools = false }
                else {
                    if (choices.size > 1) Row(
                        Modifier.padding(horizontal = 16.dp).fillMaxWidth().height(IntrinsicSize.Min).clip(CircleShape).background(Horizon.track).padding(3.dp).selectableGroup(),
                        Arrangement.spacedBy(3.dp),
                    ) {
                        choices.forEach { option ->
                            val on = option == choice
                            Box(
                                Modifier.weight(if (option == NameCardText.BOTH) 1.5f else 1f).fillMaxHeight().heightIn(min = 44.dp).clip(CircleShape).background(if (on) Horizon.accent else Horizon.track)
                                    .selectable(on, role = Role.RadioButton) { prefs.nameCardText.value = option.id }.padding(horizontal = 4.dp),
                                Alignment.Center,
                            ) { Text(option.titleFor(name), style = Type.footnote.bold(), color = if (on) Horizon.onAccent else Horizon.muted, maxLines = 1) }
                        }
                    }
                    Row(Modifier.fillMaxWidth().padding(top = 8.dp), Arrangement.Center) { ToolsButton { tools = true } }
                    ShareDock(Modifier.navigationBarsPadding(), { notice = it }, { NameCardArt.picture(context, card, art, nameShift, wordsShift) })
                }
            }
            Notice(notice, Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 96.dp)) { notice = null }
        }
    }
}

private val NAME_SIZES = 0.6f..1.4f
private val WORDS_SIZES = 0.75f..1.25f

/** «الخط والشعار» of a name's card. [wordsSize] is null on a card of the name alone. */
@Composable
private fun NameTools(prefs: Prefs, face: ShareFont, nameSize: Float, wordsSize: Float?, brand: Boolean, onDone: () -> Unit) {
    val shape = corners(topStart = 30.dp, topEnd = 30.dp)
    @Composable
    fun label(text: String) = Text(text, Modifier.padding(horizontal = 20.dp), style = Type.footnote.semibold(), color = Horizon.muted)
    Column(
        Modifier.fillMaxWidth().shadow(14.dp, shape).background(Horizon.card, shape).navigationBarsPadding().padding(top = 12.dp, bottom = 14.dp),
        Arrangement.spacedBy(6.dp),
    ) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            Text(tr("الخط والشعار"), Modifier.semantics { heading() }, style = Type.headline.bold(), color = Horizon.ink)
            Box(
                Modifier.heightIn(min = 46.dp).clip(CircleShape).background(Horizon.accent).clickable(role = Role.Button, onClick = onDone).padding(horizontal = 20.dp),
                Alignment.Center,
            ) { Text(tr("تم"), style = Type.subheadline.bold(), color = Horizon.onAccent) }
        }
        label(tr("خط الاسم"))
        Fonts(face) { prefs.nameCardFont.value = it.id }
        label(tr("حجم الاسم"))
        SizeBar(nameSize, NAME_SIZES, tr("حجم الاسم")) { prefs.nameCardNameSize.value = it.toString() }
        if (wordsSize != null) {
            label(tr("حجم النص"))
            SizeBar(wordsSize, WORDS_SIZES, tr("حجم النص")) { prefs.nameCardWordsSize.value = it.toString() }
        }
        if (brand) Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 10.dp).height(IntrinsicSize.Min), Arrangement.spacedBy(10.dp)) {
                    Choice(tr("شعار وقار"), prefs.shareLogo, Modifier.weight(1f).fillMaxHeight()) {
                        Image(rememberAssetImage(CardArt.LOGO), null, Modifier.size(34.dp).clip(corners(9.dp)))
                    }
                    Choice(tr("اسم وقار"), prefs.shareName, Modifier.weight(1f).fillMaxHeight()) {
                        Box(Modifier.size(34.dp).background(Horizon.card, corners(9.dp)), Alignment.Center) {
                            val size = with(LocalDensity.current) { 12.dp.toSp() }
                            Text("وقار", Modifier.clearAndSetSemantics {}, style = Type.caption.bold().copy(fontSize = size), color = Horizon.accent, maxLines = 1)
                        }
                    }
                }
    }
}
