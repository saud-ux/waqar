package com.saudux.waqar.ui.quran

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.Verse
import com.saudux.waqar.core.Words
import com.saudux.waqar.ui.Type
import kotlin.math.roundToInt

/** Ascent and descent of the mushaf font (3600 of 2048 units): the line height it asks for. */
private const val NATURAL_LINE = 1.758f

/** The mushaf font with [spacing] between lines, both in text sizes. Lines never touch, whatever the size. */
fun mushafStyle(size: Float, spacing: Float = 0f): TextStyle = Type.mushaf(22).copy(
    fontSize = size.sp, lineHeight = (NATURAL_LINE + spacing).em,
    lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Top, LineHeightStyle.Trim.LastLineBottom),
)

/** A surah's name outside the mushaf page: the mushaf font in Arabic only. */
fun surahNameStyle(size: Float): TextStyle = if (Words.isArabic) mushafStyle(size) else Type.surahName(size.roundToInt())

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
