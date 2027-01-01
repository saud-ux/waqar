package com.saudux.waqar.ui.quran

import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.text.TextRunShaper
import android.os.Build
import androidx.annotation.RequiresApi
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.MushafBox
import com.saudux.waqar.core.MushafFont
import com.saudux.waqar.core.MushafPiece
import com.saudux.waqar.core.MushafScreen
import com.saudux.waqar.core.MushafSheet
import com.saudux.waqar.core.PrintedLayout
import com.saudux.waqar.core.PrintedMushaf
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.MushafFonts

/** The official font, one word at a time: no word is ever stretched, so every mark stays on its letter. */
class MushafInk(face: Typeface) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG or Paint.LINEAR_TEXT_FLAG).apply { typeface = face }
    /** Widths at size 1. */
    val font = MushafFont(width(" "), ::width)

    fun width(text: String): Float { paint.textSize = 100f; return paint.measureText(text) / 100f }

    /** [middle] is the middle of the line; the script rises more above its baseline than it falls below it. */
    fun draw(scope: DrawScope, text: String, left: Float, middle: Float, size: Float, color: Color) {
        paint.textSize = size
        paint.color = color.toArgb()
        scope.drawContext.canvas.nativeCanvas.drawText(text, left, middle + RISE * size, paint)
    }

    /**
     * D273: the same word with its tajweed colours. It is shaped once, whole, so the letters join and climb as they always do,
     * and each glyph is drawn in its own colour. Before Android 12 a letter cannot be drawn alone: the word is drawn in ink
     * and each coloured stretch again over it.
     */
    internal fun draw(scope: DrawScope, text: String, left: Float, middle: Float, size: Float, ink: Color, word: Tajweed.Word, color: (Char) -> Color) {
        paint.textSize = size
        paint.fontFeatureSettings = if (word.apart) APART else null
        val canvas = scope.drawContext.canvas.nativeCanvas
        val y = middle + RISE * size
        if (Build.VERSION.SDK_INT < 31 || !glyphs(canvas, text, left, y, ink, word, color)) {
            paint.color = ink.toArgb()
            canvas.drawText(text, left, y, paint)
            val wide = paint.measureText(text)
            fun edge(offset: Int) = left + wide - paint.getRunAdvance(text, 0, text.length, 0, text.length, true, offset)
            var from = 0
            while (from < text.length) {
                var to = from + 1
                while (to < text.length && word.letters[to] == word.letters[from]) to++
                if (word.letters[from] != NONE) {
                    // A mark alone has no width of its own: it is coloured with its letter.
                    val right = edge(from)
                    val end = (to..text.length).firstOrNull { edge(it) < right - 0.5f } ?: text.length
                    canvas.save()
                    canvas.clipRect(edge(end), y - 2 * size, right, y + 2 * size)
                    paint.color = color(word.letters[from]).toArgb()
                    canvas.drawText(text, left, y, paint)
                    canvas.restore()
                }
                from = to
            }
        }
        paint.fontFeatureSettings = null
    }

    /** False when the phone's shaper gives other glyphs than the ones the colours were laid on. */
    @RequiresApi(31)
    private fun glyphs(canvas: android.graphics.Canvas, text: String, left: Float, y: Float, ink: Color, word: Tajweed.Word, color: (Char) -> Color): Boolean {
        val shaped = shape(text)
        val count = shaped.glyphCount()
        if (count != word.glyphs.length) return false
        val ids = IntArray(count) { shaped.getGlyphId(it) }
        val places = FloatArray(2 * count) { if (it % 2 == 0) left + shaped.getGlyphX(it / 2) else y + shaped.getGlyphY(it / 2) }
        // The ink first: a coloured mark may lie over its neighbour's letter.
        for (code in word.glyphs.toSet().sortedBy { it != NONE }) {
            paint.color = (if (code == NONE) ink else color(code)).toArgb()
            for (index in 0 until count) if (word.glyphs[index] == code) canvas.drawGlyphs(ids, index, places, 2 * index, 1, shaped.getFont(index), paint)
        }
        return true
    }

    @RequiresApi(31)
    private fun shape(text: String) = TextRunShaper.shapeTextRun(text, 0, text.length, 0, text.length, 0f, 0f, true, paint)

    /** For the tests: how many glyphs the phone's shaper gives. */
    @RequiresApi(31)
    internal fun glyphCount(text: String, apart: Boolean): Int {
        paint.textSize = 100f
        paint.fontFeatureSettings = if (apart) APART else null
        return shape(text).glyphCount().also { paint.fontFeatureSettings = null }
    }

    private companion object {
        const val RISE = 0.267f
        const val NONE = '.'
        /** The Name of Allah is one glyph in the font; apart, only its silent «ٱل» takes the colour. */
        const val APART = "'liga' 0, 'clig' 0, 'calt' 0"
    }
}

/**
 * D261: one page font of the 1421H print. Each glyph is drawn by itself, left to right as the font gives it, so no
 * shaping or mirroring touches it; the fonts have one colour, so the look's ink colours them.
 */
class PrintInk(val face: Typeface) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG or Paint.LINEAR_TEXT_FLAG).apply { typeface = face }
    private val widths = HashMap<Char, Float>()

    /** At size 1. */
    fun advance(glyph: Char): Float = widths.getOrPut(glyph) {
        paint.textSize = 100f
        val text = glyph.toString()
        paint.getRunAdvance(text, 0, text.length, 0, text.length, false, text.length) / 100f
    }

    /** [middle] is the middle of the line slot. */
    fun draw(scope: DrawScope, glyph: String, left: Float, middle: Float, size: Float, color: Color) {
        paint.textSize = size
        paint.color = color.toArgb()
        scope.drawContext.canvas.nativeCanvas.drawTextRun(glyph, 0, glyph.length, 0, glyph.length, left, middle + RISE * size, false, paint)
    }

    /** The middle of the print's glyphs is about this far above their baseline, in sizes. */
    private companion object { const val RISE = 0.36f }
}

/** D261: the print for the reader's «مصحف المدينة»: its lines and words, and the page fonts as they arrive. */
class PrintedSource(val mushaf: PrintedMushaf, val fonts: MushafFonts)

/** One screenful of a page: the page, and the number of the word it starts with. */
data class Leaf(val page: Int, val start: Int = 0)

/**
 * The pages laid out for one size of screen. [width] and [height] are in dp and include the margins. With [print]
 * (D261) a page whose font is on the phone is the 1421H print's fifteen lines; any other page is the Hafs page. With
 * [lines] (D299) the Hafs page keeps the print's lines and size, and its words' places once the page's font is here, for
 * the tajweed colours.
 */
class MushafPages(val quran: QuranStore, val ink: MushafInk, width: Float, height: Float, private val scale: Float, val print: PrintedSource? = null, val lines: PrintedSource? = null) {
    private val inside = Size(width - 2 * MARGIN, height - 2 * BAND)

    /** A page as it was laid out, and with which font: it is laid out again once its font arrives or goes. */
    private class Laid(val sheet: MushafSheet, val face: Typeface?, val ink: PrintInk?, val isPrinted: Boolean)
    private val laid = HashMap<Int, Laid>()

    private fun laid(page: Int): Laid {
        val print = print
        val face = (print ?: lines)?.fonts?.face(page)
        laid[page]?.let { if (it.face === face) return it }
        if (laid.size > 12) laid.clear()
        val printInk = face?.let(::PrintInk)
        val printed = if (print != null && printInk != null) runCatching {
            PrintedLayout.sheet(print.mushaf.page(page), printInk::advance, inside.width, inside.height)
        }.getOrNull() else null
        val lined = lines?.let { runCatching { PrintedLayout.hafs(it.mushaf.page(page), quran.page(page), ink.font, inside.width, inside.height, printInk?.let { ink -> ink::advance }) }.getOrNull() }
        val sheet = printed ?: lined ?: MushafSheet.of(quran.page(page), ink.font, quran::showsBasmalaBefore, inside.width, inside.height, scale)
        return Laid(sheet, face, printInk.takeIf { printed != null }, printed != null || lined != null).also { laid[page] = it }
    }

    fun sheet(page: Int): MushafSheet = laid(page).sheet

    /** The page's print font when the page is drawn from the print; null when it is the Hafs page. */
    fun printInk(page: Int): PrintInk? = laid(page).ink

    /** Whether the page has the print's lines, in its own font or in the Hafs one (D299). */
    fun isPrinted(page: Int): Boolean = laid(page).isPrinted

    fun screen(leaf: Leaf): MushafScreen = sheet(leaf.page).let { it.screens[it.screenAt(leaf.start)] }

    /** Where [key] is on the screen of [leaf], from its first line to its last; null when it is on another one. */
    fun verseBox(leaf: Leaf, key: VerseKey): MushafBox? = screen(leaf).let { it.boxes(key, it.pitch) }.takeIf { it.isNotEmpty() }?.let { lines ->
        MushafBox(MARGIN + lines.minOf { it.left }, BAND + lines.minOf { it.top }, MARGIN + lines.maxOf { it.right }, BAND + lines.maxOf { it.bottom })
    }

    /** The number under a page; «42 · 1/2» when the page takes more than one screen. */
    fun label(leaf: Leaf): String {
        val sheet = sheet(leaf.page)
        return if (sheet.screens.size == 1) "${leaf.page}" else "${leaf.page} · ${sheet.screenAt(leaf.start) + 1}/${sheet.screens.size}"
    }

    /** The screen after this one or before it, on this page or the next; null at the mushaf's ends. */
    fun beside(leaf: Leaf, forward: Boolean): Leaf? {
        val screens = sheet(leaf.page).screens
        val index = sheet(leaf.page).screenAt(leaf.start) + if (forward) 1 else -1
        if (index in screens.indices) return Leaf(leaf.page, screens[index].start)
        val page = leaf.page + if (forward) 1 else -1
        return if (page !in 1..604) null else Leaf(page, if (forward) 0 else sheet(page).screens.last().start)
    }

    companion object {
        /** In dp: beside the text, and above and below it. */
        const val MARGIN = 17f
        const val BAND = 34f
    }
}

/**
 * A page as in a mushaf in the hand: all of it on the paper, between the surah's name and its number
 * (owner, 2026-12-19). [onTap] gets null beside the verses. Both tell where the finger is, in dp.
 * [colours] are the reader's, by the look (D256).
 */
@Composable
fun MushafPageView(
    pages: MushafPages, leaf: Leaf, focus: VerseKey?, modifier: Modifier = Modifier, colours: ReaderInk = ReaderInk.Paper, tajweed: Boolean = false,
    onTap: (VerseKey?, Offset) -> Unit, onLongPress: (VerseKey, Offset) -> Unit,
) {
    // Read here so that a font that arrives lays the page out again (D261).
    (pages.print ?: pages.lines)?.fonts?.revision
    val sheet = pages.sheet(leaf.page)
    val index = sheet.screenAt(leaf.start)
    val screen = sheet.screens[index]
    val quran = pages.quran
    val tap by rememberUpdatedState(onTap)
    val press by rememberUpdatedState(onLongPress)
    Box(
        modifier.fillMaxSize().pointerInput(screen) {
            fun verse(at: Offset) = screen.verseAt(at.x.toDp().value - MushafPages.MARGIN, at.y.toDp().value - MushafPages.BAND, reach = 10f)
            fun place(at: Offset) = Offset(at.x.toDp().value, at.y.toDp().value)
            detectTapGestures(onLongPress = { at -> verse(at)?.let { press(it, place(at)) } }) { tap(verse(it), place(it)) }
        },
    ) {
        // A font that arrives draws the page again (D261).
        Canvas(Modifier.fillMaxSize()) { (pages.print ?: pages.lines)?.fonts?.revision; drawMushaf(pages, leaf, focus, size.width, colours, tajweed) }
        Spoken(quran, leaf.page, screen)
    }
}

/**
 * One screenful of a page, [full] wide with its margins: the same marks in the reader, on the shelf and in the khatma.
 * Only the reader gives [colours] (D256); the small pages stay on cream paper.
 */
internal fun DrawScope.drawMushaf(pages: MushafPages, leaf: Leaf, focus: VerseKey?, full: Float, colours: ReaderInk = ReaderInk.Paper, tajweed: Boolean = false) {
    val sheet = pages.sheet(leaf.page)
    val screen = pages.screen(leaf)
    val quran = pages.quran
    val print = pages.printInk(leaf.page)
    translate(MushafPages.MARGIN.dp.toPx(), MushafPages.BAND.dp.toPx()) {
        val width = full - 2 * MushafPages.MARGIN.dp.toPx()
        val text = sheet.size.dp.toPx()
        // D261: the print's surah names and basmalas are the Hafs ones, each inside its one line slot.
        val hafs = if (!pages.isPrinted(leaf.page)) text else minOf(text, screen.pitch.dp.toPx() / 1.9f)
        if (focus != null) drawPath(marked(screen.boxes(focus, screen.pitch).map {
            Rect(it.left.dp.toPx() - text * 0.13f, it.top.dp.toPx(), it.right.dp.toPx() + text * 0.13f, it.bottom.dp.toPx())
        }, CornerRadius(text * 0.35f)), colours.highlight)
        for (heading in screen.headings) surahPlaque(pages.ink, quran.surah(heading.surah)?.mushafTitle.orEmpty(), heading.middle.dp.toPx(), Size(width, heading.height.dp.toPx()), hafs * 0.98f, colours)
        for (middle in screen.basmalas) centred(pages.ink, quran.basmala, width, middle.dp.toPx(), hafs, width, colours.ink)
        // The print's ayah marks are in its one-colour glyphs, so they take the verses' ink.
        if (print != null) for (piece in screen.pieces) print.draw(this, piece.text, piece.left.dp.toPx(), piece.middle.dp.toPx(), text, colours.ink)
        else if (tajweed) {
            // On the print's lines the marks have the verses' ink, as in the print (D299).
            val mark = if (pages.isPrinted(leaf.page)) colours.ink else colours.mark
            coloured(pages, leaf.page, screen) { piece, word ->
                val (left, middle) = piece.left.dp.toPx() to piece.middle.dp.toPx()
                scale(piece.squeeze, 1f, Offset(left, middle)) {
                    if (word == null) pages.ink.draw(this, piece.text, left, middle, text, if (piece.isMark) mark else colours.ink)
                    else pages.ink.draw(this, piece.text, left, middle, text, colours.ink, word) { Tajweed.color(it, colours) }
                }
            }
        }
        else for (piece in screen.pieces) pages.ink.draw(this, piece.text, piece.left.dp.toPx(), piece.middle.dp.toPx(), text, if (piece.isMark) colours.mark else colours.ink)
    }
}

/** D273: each piece of the screen with its tajweed colours, or null when it has none. */
internal inline fun coloured(pages: MushafPages, page: Int, screen: MushafScreen, draw: (MushafPiece, Tajweed.Word?) -> Unit) {
    val verses = pages.quran.page(page)
    var key: VerseKey? = null
    var first = 0
    var words = emptyMap<Int, Tajweed.Word>()
    var index = screen.start
    for (piece in screen.pieces) {
        if (piece.key != key) { key = piece.key; first = MushafSheet.startOf(piece.key, verses); words = Tajweed.words(piece.key) }
        if (piece.isMark) draw(piece, null) else draw(piece, words[index++ - first]?.takeIf { it.letters.length == piece.text.length })
    }
}

/** What a screen reader finds on the page: each surah's heading and its verses, in everyday spelling. */
@Composable
private fun Spoken(quran: QuranStore, page: Int, screen: MushafScreen) {
    val half = screen.pitch / 2
    val top = MushafPages.BAND
    for (heading in screen.headings) Box(Modifier.offset(y = (top + heading.middle - heading.height / 2).dp).fillMaxWidth().height(heading.height.dp)
        .semantics { heading(); contentDescription = quran.surahTitle(heading.surah) })
    for (middle in screen.basmalas) Box(Modifier.offset(y = (top + middle - half).dp).fillMaxWidth().height((2 * half).dp)
        .semantics { contentDescription = "بسم الله الرحمن الرحيم" })
    val verses = quran.page(page).associateBy { it.key }
    for ((surah, pieces) in screen.pieces.groupBy { it.key.surah }) {
        val from = pieces.first().middle - half
        val keys = pieces.map { it.key }.distinct()
        Box(Modifier.offset(y = (top + from).dp).fillMaxWidth().height((pieces.last().middle + half - from).dp).semantics {
            contentDescription = keys.joinToString(tr("، ")) { verses.getValue(it).imlaei }
            stateDescription = tr("{}، الآيات {} إلى {}", quran.surahTitle(surah), keys.first().ayah, keys.last().ayah)
        })
    }
}

/** One shape over a verse's lines: a corner is round only where the line above or below does not go on. */
private fun marked(lines: List<Rect>, round: CornerRadius) = Path().apply {
    lines.forEachIndexed { index, line ->
        fun corner(x: Float, next: Rect?) = if (next != null && x in next.left - 1..next.right + 1) CornerRadius.Zero else round
        val above = lines.getOrNull(index - 1)
        val below = lines.getOrNull(index + 1)
        addRoundRect(RoundRect(line, corner(line.left, above), corner(line.right, above), corner(line.right, below), corner(line.left, below)))
    }
}

/** In the middle of [width], and smaller when it would be wider than [room]. */
private fun DrawScope.centred(ink: MushafInk, text: String, width: Float, middle: Float, size: Float, room: Float, color: Color) {
    val wide = ink.width(text)
    val fitted = minOf(size, room / wide)
    ink.draw(this, text, (width - wide * fitted) / 2, middle, fitted, color)
}

/** The surah's name between two ornaments, as on mushaf headings. */
private fun DrawScope.surahPlaque(ink: MushafInk, title: String, middle: Float, size: Size, text: Float, colours: ReaderInk) {
    val gold = colours.gold
    translate(0f, middle - size.height / 2) {
        fun outline(inset: Float) = SurahPlaque.createOutline(Size(size.width - 2 * inset, size.height - 2 * inset), LayoutDirection.Ltr, this)
        val edge = outline(1.dp.toPx())
        translate(1.dp.toPx(), 1.dp.toPx()) {
            drawOutline(edge, colours.plaque)
            drawOutline(edge, gold, style = Stroke(1.5.dp.toPx()))
        }
        val inner = 5.dp.toPx()
        translate(inner, inner) { drawOutline(outline(inner), colours.plaqueInk.copy(alpha = 0.7f), style = Stroke(0.8.dp.toPx())) }
        val y = size.height / 2
        val unit = 1.dp.toPx()
        for ((x, way) in listOf(23 * unit to 1f, size.width - 23 * unit to -1f)) {
            for (angle in 0..3) rotate(90f * angle, Offset(x, y)) {
                drawPath(Path().apply { moveTo(x, y); quadraticTo(x + 3.4f * unit, y - 3.6f * unit, x, y - 9 * unit); quadraticTo(x - 3.4f * unit, y - 3.6f * unit, x, y) }, gold)
            }
            val from = x + way * 14 * unit
            drawPath(Path().apply { moveTo(from, y); lineTo(from + way * 3 * unit, y - 3 * unit); lineTo(from + way * 6 * unit, y); lineTo(from + way * 3 * unit, y + 3 * unit); close() }, gold)
            drawLine(gold, Offset(from + way * 8 * unit, y), Offset(from + way * 8 * unit + way * maxOf(6 * unit, size.width * 0.08f), y), unit)
        }
    }
    centred(ink, title, size.width, middle, text, size.width * 0.62f, colours.plaqueInk)
}
