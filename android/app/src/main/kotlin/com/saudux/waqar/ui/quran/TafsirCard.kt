package com.saudux.waqar.ui.quran

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.GenericShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.dismiss
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import com.saudux.waqar.core.EncKind
import com.saudux.waqar.core.MushafBox
import com.saudux.waqar.core.QuranMeanings
import com.saudux.waqar.core.Tafsir
import com.saudux.waqar.core.Verse
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PublishedTexts
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.inArabic
import com.saudux.waqar.ui.more.DownloadBlock
import com.saudux.waqar.ui.more.DownloadInk
import com.saudux.waqar.ui.more.shownName
import com.saudux.waqar.ui.ownHex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Where the tafsir card stands, in dp: on the side of the verse with more room. [most] is its height at the most, without the pointer. */
data class TafsirPlace(val isAbove: Boolean, val edge: Float, val most: Float, val coversVerse: Boolean) {
    /** The card's top on a page of [height], once it is known how high [card] is. */
    fun top(card: Float, height: Float): Float = when {
        coversVerse -> if (isAbove) KEEP else height - KEEP - card
        isAbove -> edge - card
        else -> edge
    }

    companion object {
        /** The most of the page's height that it takes. */
        const val SHARE = 0.55f
        /** The pointer's height, and the card's distance from the screen's edges. */
        const val POINTER = 10f
        const val KEEP = 8f
        /** Under this it could not be read. */
        private const val LEAST = 220f

        /** [verse] is from the top of its first line to the bottom of its last one. */
        fun of(verse: MushafBox, height: Float): TafsirPlace {
            val above = verse.top - KEEP - POINTER
            val below = height - verse.bottom - KEEP - POINTER
            val isAbove = above >= below
            val cap = height * SHARE
            val room = maxOf(above, below)
            // A verse that fills the page leaves no room beside it: then the card stands at the freer end of the page.
            val covers = room < minOf(LEAST, cap)
            return TafsirPlace(isAbove, if (isAbove) verse.top else verse.bottom, if (covers) cap else minOf(room, cap), covers)
        }
    }
}

/** A choice of the switch: one of the three tafsirs, or the translation shown now. */
private data class TafsirChoice(val id: String, val title: String, val kind: EncKind, val key: String)

private const val MEANING = "meaning"
private val shade = ownHex(0x3C2A12)

/** The text [id] as it is read now: null while it is being read, or when it is not on the phone. */
@Composable
internal fun rememberPublished(kind: EncKind, id: String?): QuranMeanings? {
    val texts = LocalContext.current.waqar.texts
    val stamp = texts.stamp(kind, id)
    val read by produceState<Pair<String, QuranMeanings?>?>(null, kind, id, stamp) {
        if (id == null || stamp == null) { value = null; return@produceState }
        value = withContext(Dispatchers.IO) { id to if (kind == EncKind.MEANINGS) texts.meanings(id) else Tafsir.of(id)?.let(texts::tafsir) }
    }
    return read?.takeIf { it.first == id }?.second
}

/**
 * D281 (owner, design 1 of `tafsir-designs`): the verse's tafsir on a card with a small pointer to it. It opens from
 * «التفسير» among the verse's circles; the verse stays marked, and a tap beside the card, on another verse or on Back is
 * the reader's own to answer. [verse] is where the verse is on the screen and [pointAt] where it was touched, in dp.
 */
@Composable
fun TafsirCard(verse: Verse, box: MushafBox, pointAt: Float, height: Float, onDismiss: () -> Unit) {
    val app = LocalContext.current.waqar
    val meaningId = app.texts.meaningId
    val meaning = meaningId?.let { id ->
        val item = app.enc.index?.item(EncKind.MEANINGS, id) ?: app.enc.installed(EncKind.MEANINGS, id)
        TafsirChoice(MEANING, item?.shownName ?: if (id == PublishedTexts.ENGLISH) "English" else id, EncKind.MEANINGS, id)
    }
    val choices = listOfNotNull(meaning) + Tafsir.entries.map { TafsirChoice(it.key, it.title, EncKind.TAFSIRS, it.key) }
    val chosen = choices.firstOrNull { it.id == app.prefs.tafsir.value } ?: choices.first()
    val place = TafsirPlace.of(box, height)
    val density = LocalDensity.current
    val surah = app.library.quran?.surah(verse.key.surah)?.shownName.orEmpty()
    val colours = ReaderInk.current
    val pane = tr("التفسير · {} {}", surah, verse.key.ayah)

    val pointer = if (place.coversVerse) 0f else TafsirPlace.POINTER
    val shape = remember(place, pointAt, density) { bubble(pointAt - TafsirPlace.KEEP, place.isAbove, pointer, density.density) }
    Column(
        Modifier.fillMaxSize().standing(place, height).padding(horizontal = TafsirPlace.KEEP.dp).fillMaxWidth()
            .shadow(12.dp, shape, ambientColor = shade, spotColor = shade).background(colours.card, shape).border(1.dp, colours.edge, shape)
            // A tap or a drag on the card stays on it: it neither chooses the verse under it nor turns the page.
            .pointerInput(Unit) { detectTapGestures { } }
            .semantics { paneTitle = pane; dismiss { onDismiss(); true } }.testTag("tafsir.card")
            .padding(top = if (place.isAbove) 0.dp else pointer.dp, bottom = if (place.isAbove) pointer.dp else 0.dp)
            .heightIn(max = place.most.dp).padding(horizontal = 16.dp, vertical = 14.dp),
        Arrangement.spacedBy(12.dp),
    ) {
        Switch(choices, chosen) { app.prefs.tafsir.value = it.id }
        key(chosen, verse.key) { TafsirText(verse, chosen, isTight = density.fontScale >= 1.5f && place.most < 200 * density.fontScale, Modifier.weight(1f, fill = false)) }
    }
}

/** [isTight]: with very large text there is no room to keep the credit in view, so it comes after the words. */
@Composable
private fun TafsirText(verse: Verse, choice: TafsirChoice, isTight: Boolean, modifier: Modifier) {
    val texts = LocalContext.current.waqar.texts
    val colours = ReaderInk.current
    if (!texts.isReady(choice.kind, choice.key)) {
        DownloadBlock(choice.kind, choice.key, if (choice.kind == EncKind.TAFSIRS) tr("تنزيل التفسير") else tr("تنزيل المعاني"), DownloadInk(colours.accent, colours.onGold, colours.muted, colours.track),
            modifier.verticalScroll(rememberScrollState()).padding(vertical = 10.dp))
        return
    }
    val published = rememberPublished(choice.kind, choice.key)
    val isArabic = choice.kind == EncKind.TAFSIRS
    val explained = published?.explained(verse.key)
    val words = explained?.meaning
    // Each text reads from its own side, whichever way the app does.
    val rtl = isArabic || published?.isRtl == true
    val language = published?.language ?: "ar"
    fun TextStyle.own(text: String) = if (isArabic) inArabic().copy(textAlign = TextAlign.Right)
        else copy(fontFamily = WaqarFonts.wordsOf(language, text), textDirection = if (rtl) TextDirection.Rtl else TextDirection.Ltr, textAlign = if (rtl) TextAlign.Right else TextAlign.Left)
    val credit = Tafsir.of(choice.key)?.credit ?: published?.credit.orEmpty()
    Column(modifier.verticalScroll(rememberScrollState()), Arrangement.spacedBy(8.dp)) {
        val span = explained?.ayahs
        if (span != null && span.first < span.last) Text(
            if (span.last - span.first == 1) tr("الآيتان {}-{}", span.first, span.last) else tr("الآيات {}-{}", span.first, span.last),
            Modifier.fillMaxWidth().semantics { heading() }, style = Type.footnote.semibold(), color = colours.mark,
        )
        // Room for a line while the file is read.
        Text(words?.text ?: if (published == null) " " else tr("لا يوجد شرح لهذه الآية في هذا التفسير."), Modifier.fillMaxWidth(), style = Type.callout.own(words?.text.orEmpty()).copy(lineHeight = 1.75.em), color = colours.title)
        if (!words?.notes.isNullOrEmpty()) Text(words.notes, Modifier.fillMaxWidth(), style = Type.caption.own(words.text + words.notes), color = colours.muted)
        if (isTight) Text(credit, Modifier.fillMaxWidth(), style = Type.caption.own(credit), color = colours.muted)
    }
    if (!isTight) Text(credit, Modifier.fillMaxWidth(), style = Type.caption.own(credit), color = colours.muted)
}

/** «الميسر | السعدي | بيان المعاني», as in the design: the chosen one filled. */
@Composable
private fun Switch(choices: List<TafsirChoice>, chosen: TafsirChoice, onChoose: (TafsirChoice) -> Unit) {
    val colours = ReaderInk.current
    val label = tr("التفسير")
    Row(Modifier.fillMaxWidth().background(colours.track, CircleShape).padding(3.dp).semantics { contentDescription = label }.selectableGroup(), Arrangement.spacedBy(3.dp), Alignment.CenterVertically) {
        for (choice in choices) {
            val on = choice == chosen
            Box(
                // A longer name has more room, so that all are about one size.
                Modifier.weight(choice.title.length.coerceIn(7, 16).toFloat()).clip(CircleShape).background(if (on) colours.accent else Color.Transparent)
                    .selectable(on, role = Role.Tab) { onChoose(choice) }.heightIn(min = 42.dp).padding(horizontal = 6.dp, vertical = 4.dp),
                Alignment.Center,
            ) { FittedText(choice.title, if (on) Type.footnote.bold() else Type.footnote.semibold(), if (on) colours.onGold else colours.muted) }
        }
    }
}

/** The whole page, with the card in its place on it; what is beside the card still answers to the finger. */
private fun Modifier.standing(place: TafsirPlace, height: Float) = layout { card, room ->
    val shown = card.measure(room.copy(minHeight = 0))
    val top = place.top(shown.height.toDp().value, height).dp.roundToPx()
    layout(room.maxWidth, room.maxHeight) { shown.place(0, top) }
}

/** A rounded card with the small pointer at [x], under it or over it; [tip] is the pointer's height, all in dp. */
private fun bubble(x: Float, isUnder: Boolean, tip: Float, unit: Float) = GenericShape { size, _ ->
    val (top, bottom) = if (isUnder) 0f to size.height - tip * unit else tip * unit to size.height
    addRoundRect(RoundRect(Rect(0f, top, size.width, bottom), CornerRadius(20 * unit)))
    if (tip == 0f) return@GenericShape
    val at = (x * unit).coerceIn(34 * unit, (size.width - 34 * unit).coerceAtLeast(34 * unit))
    val pointer = Path().apply {
        // It starts a little inside the card, so the two are one shape.
        val base = if (isUnder) bottom - unit else top + unit
        moveTo(at - 11 * unit, base); lineTo(at, if (isUnder) size.height else 0f); lineTo(at + 11 * unit, base); close()
    }
    op(this, pointer, PathOperation.Union)
}
