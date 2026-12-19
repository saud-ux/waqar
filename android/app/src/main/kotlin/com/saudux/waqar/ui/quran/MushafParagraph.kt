package com.saudux.waqar.ui.quran

import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.Verse
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.ui.Type

/** Verses that follow each other on a page. A surah's first verse starts a new block, under its heading. */
class MushafBlock(val verses: List<Verse>) {
    val heading: Int? = verses.first().key.takeIf { it.ayah == 1 }?.surah
    private val starts = IntArray(verses.size)

    /** The official text as published, with only the invisible joiner of `displayText` added, and a space between verses. */
    val text: String = buildString {
        verses.forEachIndexed { index, verse ->
            if (index > 0) append(' ')
            starts[index] = length
            append(QuranStore.displayText(verse.uthmani))
        }
    }

    /** What a screen reader says: everyday spelling, as on the iPhone. */
    val spoken: String = verses.joinToString("، ") { it.imlaei }

    fun verseAt(offset: Int): Verse = verses[starts.indexOfLast { it <= offset }]
    fun startsIn(offsets: IntRange): List<Int> = starts.filter { it in offsets }

    /** Where the verse is in [text]; null when it is not in this block. */
    fun range(key: VerseKey?): IntRange? {
        val index = verses.indexOfFirst { it.key == key }
        return if (index < 0) null else starts[index] until if (index < starts.lastIndex) starts[index + 1] - 1 else text.length
    }

    companion object {
        fun of(page: List<Verse>): List<MushafBlock> = buildList {
            var run = mutableListOf<Verse>()
            for (verse in page) {
                if (verse.key.ayah == 1 && run.isNotEmpty()) { add(MushafBlock(run)); run = mutableListOf() }
                run.add(verse)
            }
            if (run.isNotEmpty()) add(MushafBlock(run))
        }
    }
}

/**
 * Where things are in a laid out block. Android stretches the spaces of a justified line but answers
 * with the places the letters had before that (seen in pictures, SDK 35), so the stretch is added here.
 */
class MushafLines(val block: MushafBlock, val layout: TextLayoutResult) {
    /** The right edge of the letter at [offset], which is the left edge of the one before it. */
    fun x(offset: Int, line: Int): Float {
        val start = layout.getLineStart(line)
        val end = layout.getLineEnd(line, visibleEnd = true)
        fun natural(at: Int) = layout.getHorizontalPosition(at, usePrimaryDirection = true)
        fun spaces(to: Int) = (start until to).count { block.text[it] == ' ' }
        val stretch = if (spaces(end) == 0) 0f else (natural(end) - layout.getLineLeft(line)) / spaces(end)
        return natural(offset) - stretch * spaces(offset)
    }

    /** The verse under a finger, or null beside the text. */
    fun verseAt(point: Offset, reach: Float): Verse? {
        val line = layout.getLineForVerticalPosition(point.y)
        if (point.x < layout.getLineLeft(line) - reach || point.x > layout.getLineRight(line) + reach) return null
        val start = layout.getLineStart(line)
        val offset = block.startsIn(start until layout.getLineEnd(line)).lastOrNull { x(it, line) >= point.x } ?: start
        return block.verseAt(offset)
    }

    /** One box for each line [range] is on. */
    fun boxes(range: IntRange): List<Rect> = (layout.getLineForOffset(range.first)..layout.getLineForOffset(range.last)).map { line ->
        val right = if (range.first > layout.getLineStart(line)) x(range.first, line) else layout.getLineRight(line)
        val left = if (range.last + 1 < layout.getLineEnd(line, visibleEnd = true)) x(range.last + 1, line) else layout.getLineLeft(line)
        Rect(left, layout.getLineTop(line), right, layout.getLineBottom(line))
    }
}

/** Ascent and descent of the mushaf font (3600 of 2048 units): the line height it asks for. */
private const val NATURAL_LINE = 1.758f

/** The mushaf font with [spacing] between lines, both in text sizes. Lines never touch, whatever the size. */
fun mushafStyle(size: Float, spacing: Float = 0f): TextStyle = Type.mushaf(22).copy(
    fontSize = size.sp, lineHeight = (NATURAL_LINE + spacing).em,
    lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Top, LineHeightStyle.Trim.LastLineBottom),
)

/** The reader's paragraph at the user's own text size. */
fun readerStyle(fontScale: Float): TextStyle = mushafStyle(22 * fontScale, spacing = 0.55f).copy(textAlign = TextAlign.Justify)

/**
 * Verses as one justified paragraph, the way a printed page reads (D17). Lines follow the screen's width;
 * they are not the printed page's fifteen. The highlight is drawn behind, so it never touches the text.
 */
@Composable
fun MushafParagraph(
    block: MushafBlock, focus: VerseKey?, fontScale: Float, detail: String, modifier: Modifier = Modifier,
    /** The top of the focused verse's first line and the bottom of its last, inside this paragraph. */
    onFocusPlaced: (LayoutCoordinates, Float, Float) -> Unit,
    onTap: (Verse) -> Unit, onLongPress: (Verse) -> Unit,
) {
    var lines by remember(block) { mutableStateOf<MushafLines?>(null) }
    val marked = block.range(focus)?.let { lines?.boxes(it) }.orEmpty()
    val tap by rememberUpdatedState(onTap)
    val press by rememberUpdatedState(onLongPress)
    Text(
        block.text,
        modifier.fillMaxWidth()
            .onGloballyPositioned { if (marked.isNotEmpty()) onFocusPlaced(it, marked.first().top, marked.last().bottom) }
            .drawBehind { for (box in marked) drawRect(highlight, box.topLeft, box.size) }
            .pointerInput(block) {
                fun verse(at: Offset) = lines?.verseAt(at, reach = 10.dp.toPx())
                detectTapGestures(onLongPress = { verse(it)?.let(press) }) { verse(it)?.let(tap) }
            }
            .semantics { contentDescription = block.spoken; stateDescription = detail },
        style = readerStyle(fontScale), color = ink, onTextLayout = { lines = MushafLines(block, it) },
    )
}

private val ink = Color(0.11f, 0.16f, 0.14f)
private val highlight = Color(0.71f, 0.53f, 0.25f, 0.22f)

/**
 * The start of a verse in at most three lines. Lines end where the words do, so no word of the Quran is
 * cut; a longer verse is followed by «…» on a line of its own.
 */
@Composable
fun VersePreview(verse: Verse, style: TextStyle, color: Color, modifier: Modifier = Modifier) {
    var isLonger by remember(verse) { mutableStateOf(false) }
    Text(QuranStore.displayText(verse.uthmani), modifier.fillMaxWidth().semantics { contentDescription = verse.imlaei }, style = style, color = color, maxLines = 3,
        onTextLayout = { isLonger = it.hasVisualOverflow })
    if (isLonger) Text("…", Modifier.fillMaxWidth(), style = Type.caption.copy(textAlign = style.textAlign), color = color)
}
