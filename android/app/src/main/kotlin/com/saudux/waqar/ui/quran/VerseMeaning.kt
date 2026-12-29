package com.saudux.waqar.ui.quran

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.EncKind
import com.saudux.waqar.core.Meaning
import com.saudux.waqar.core.QuranMeanings
import com.saudux.waqar.core.Verse
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.ownHex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private val shade = ownHex(0x3C2A12)

/** The meanings in the chosen language (D281: the app's own until another is chosen), read off the main thread; null in Arabic or until read. */
@Composable
fun rememberMeanings(): QuranMeanings? {
    return rememberPublished(EncKind.MEANINGS, LocalContext.current.waqar.texts.meaningId)
}

/**
 * D234: under a verse whose tools are open, its meaning in the app's language, word for word as QuranEnc publishes
 * it, with its footnotes and who translated it. It stands on the half of the page away from the finger, so the
 * circles stay free. Nothing at all in Arabic.
 */
@Composable
fun VerseMeaningCard(verse: Verse, meanings: QuranMeanings?, fingerY: Float, height: Float) {
    val meaning = meanings?.meaning(verse.key) ?: return
    val atTop = fingerY > height / 2
    // Below, it stays clear of the page number.
    val padding = Modifier.padding(start = 12.dp, end = 12.dp, top = 10.dp, bottom = if (atTop) 10.dp else (MushafPages.BAND + 4).dp)
    Box(Modifier.fillMaxSize().then(padding), if (atTop) Alignment.TopCenter else Alignment.BottomCenter) {
        MeaningPanel(verse, meaning, meanings, Modifier.fillMaxWidth().heightIn(max = (height * 0.36f).dp))
    }
}

@Composable
private fun MeaningPanel(verse: Verse, meaning: Meaning, meanings: QuranMeanings, modifier: Modifier) {
    val quran = LocalContext.current.waqar.library.quran
    val shape = RoundedCornerShape(18.dp)
    val colours = ReaderInk.current
    // The translation reads from its own side, whichever way the app does.
    CompositionLocalProvider(LocalLayoutDirection provides meanings.side) {
        Column(
            modifier.shadow(10.dp, shape, ambientColor = shade, spotColor = shade).background(colours.card, shape).border(1.dp, colours.edge, shape)
                // A tap on the meaning stays on it rather than choosing the verse under it.
                .pointerInput(Unit) { detectTapGestures { } }
                .padding(horizontal = 16.dp, vertical = 12.dp),
            Arrangement.spacedBy(6.dp),
        ) {
            val name = quran?.surah(verse.key.surah)?.shownName.orEmpty()
            Text(tr("المعنى · {} {}", name, verse.key.ayah), Modifier.semantics { heading() }, style = Type.footnote.semibold(), color = colours.mark,
                maxLines = 1, overflow = TextOverflow.Ellipsis)
            // A long meaning scrolls; the title and who translated it stay in view.
            Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState()), Arrangement.spacedBy(6.dp)) {
                MeaningText(meaning.text, Type.callout.of(meanings, meaning.text), colours.title)
                if (meaning.notes.isNotEmpty()) MeaningText(meaning.notes, Type.caption.of(meanings, meaning.text + meaning.notes), colours.muted)
            }
            MeaningText(meanings.credit, Type.caption2.of(meanings, meanings.credit), colours.muted)
        }
    }
}

@Composable
private fun MeaningText(text: String, style: TextStyle, color: Color) =
    Text(text, Modifier.fillMaxWidth(), style = style, color = color)

private val QuranMeanings.side get() = if (isRtl) LayoutDirection.Rtl else LayoutDirection.Ltr

/** In the translation's own letters and direction. */
internal fun TextStyle.of(meanings: QuranMeanings, text: String) =
    copy(fontFamily = WaqarFonts.wordsOf(meanings.language, text), textDirection = if (meanings.isRtl) TextDirection.Rtl else TextDirection.Ltr)

/** A verse's meaning under its start in a list: three lines at most, and the full one in the mushaf. */
@Composable
fun MeaningPreview(meanings: QuranMeanings, meaning: Meaning, color: Color, modifier: Modifier = Modifier) =
    CompositionLocalProvider(LocalLayoutDirection provides meanings.side) {
        Text(meaning.text, modifier.fillMaxWidth(), style = Type.footnote.of(meanings, meaning.text), color = color,
            maxLines = 3, overflow = TextOverflow.Ellipsis)
    }
