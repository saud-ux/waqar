package com.saudux.waqar.ui.quran

import android.graphics.Paint
import android.graphics.Rect
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.SurahInfo
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.listening.plainName
import com.saudux.waqar.ui.listening.searchable
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/** The index as a page of its own, with the field ready: the reader's «بحث». */
@Composable
fun QuranSearchScreen() = Column(Modifier.fillMaxSize().background(Horizon.page)) {
    val router = LocalRouter.current
    WaqarTopBar(tr("الفهرس"), tint = Horizon.ink)
    LocalContext.current.waqar.library.quran?.let { QuranFinder(it, startsTyping = true, Modifier.weight(1f)) { to -> router.push(to) } }
}

private const val MOST_VERSES = 50

/**
 * «الفهرس» and the search in one (owner, 2026-12-20): the surahs and the juz, and with a word in the field the page, the
 * surahs and the verses that match. All from the official database; a result shows its text untouched.
 */
@Composable
fun QuranFinder(quran: QuranStore, startsTyping: Boolean, modifier: Modifier = Modifier, onOpen: (Screen.Reader) -> Unit) {
    val focus = LocalFocusManager.current
    val field = remember { FocusRequester() }
    var query by rememberSaveable { mutableStateOf("") }
    var showsJuz by rememberSaveable { mutableStateOf(false) }
    val text = query.trim()
    val number = text.toIntOrNull()
    val surahs = remember(text) { if (number != null) emptyList() else quran.surahs.filter { it.matches(text) } }
    val verses = remember(text) { if (number == null && text.length >= 2) quran.search(text, MOST_VERSES) else emptyList() }
    val list = rememberLazyListState()
    // A new word or the other list starts at its top; coming back from a page does not.
    var shown by rememberSaveable { mutableStateOf("") }
    LaunchedEffect(text, showsJuz) { "$showsJuz $text".let { if (shown.isNotEmpty() && shown != it) list.scrollToItem(0); shown = it } }
    var didFocus by rememberSaveable { mutableStateOf(false) }
    LaunchedEffect(Unit) { if (startsTyping && !didFocus) { didFocus = true; field.requestFocus() } }

    // D234: in English each verse found has its meaning under it.
    val meanings = rememberMeanings()
    fun openPage(page: Int) = onOpen(Screen.Reader(page, quran.page(page).first().key))
    fun name(surah: Int) = quran.surah(surah)?.plainName.orEmpty()

    Column(modifier.fillMaxWidth()) {
        FinderField(query, tr("سورة أو صفحة أو كلمة من آية"), Modifier.padding(horizontal = 18.dp, vertical = 6.dp).focusRequester(field), { focus.clearFocus() }) { query = it }
        if (text.isEmpty()) Row(Modifier.fillMaxWidth().padding(horizontal = 18.dp, vertical = 4.dp), Arrangement.spacedBy(8.dp)) {
            Choice(tr("السور"), !showsJuz) { showsJuz = false }
            Choice(tr("الأجزاء"), showsJuz) { showsJuz = true }
        }
        LazyColumn(Modifier.weight(1f).fillMaxWidth().imePadding(), list, PaddingValues(start = 18.dp, end = 18.dp, bottom = 28.dp)) {
            if (text.isEmpty() && showsJuz) items(quran.juzStarts) { juz ->
                NumberedRow(juz.juz, tr("الجزء {}", juz.juz), tr("{} · الصفحة {}", name(juz.key.surah), juz.page)) { onOpen(Screen.Reader(juz.page, juz.key)) }
            }
            else {
                if (number != null && number in 1..604) item {
                    NumberedRow(number, tr("الصفحة {}", number), tr("{} · الجزء {}", name(quran.page(number).first().key.surah), quran.juzForPage(number))) { openPage(number) }
                }
                items(surahs) { surah ->
                    NumberedRow(surah.number, surah.plainName, tr("{} · الصفحة {}", Arabic.ayahs(surah.ayahCount), surah.firstPage)) { onOpen(Screen.Reader(surah.firstPage, VerseKey(surah.number, 1))) }
                }
                if (verses.isNotEmpty()) item {
                    Text(if (verses.size == MOST_VERSES) tr("أول {} نتيجة", MOST_VERSES) else tr("النتائج: {}", verses.size),
                        Modifier.padding(start = 4.dp, end = 4.dp, top = 16.dp).semantics { heading() }, style = Type.footnote.semibold(), color = Horizon.goldInk)
                }
                items(verses, key = { "${it.key.surah}:${it.key.ayah}" }) { verse ->
                    Column(Modifier.fillMaxWidth().clickable(role = Role.Button) { onOpen(Screen.Reader(verse.page, verse.key)) }.padding(horizontal = 4.dp, vertical = 12.dp), Arrangement.spacedBy(6.dp)) {
                        VersePreview(verse, mushafStyle(21f), Horizon.ink)
                        meanings?.let { all -> all.meaning(verse.key)?.let { MeaningPreview(all, it, Horizon.muted) } }
                        Text(tr("{} · الآية {} · الصفحة {}", name(verse.key.surah), verse.key.ayah, verse.page), style = Type.caption, color = Horizon.muted)
                    }
                    HorizontalDivider(color = Horizon.track)
                }
                if (text.isNotEmpty() && surahs.isEmpty() && verses.isEmpty() && number !in 1..604) item {
                    Text(tr("لا توجد نتائج مطابقة."), Modifier.fillMaxWidth().padding(vertical = 36.dp), style = Type.body, color = Horizon.muted, textAlign = TextAlign.Center)
                }
            }
        }
    }
}

private operator fun IntRange.contains(value: Int?) = value != null && value >= first && value <= last

private fun SurahInfo.matches(text: String): Boolean {
    val wanted = searchable(text.removePrefix("سورة ").trim())
    return wanted.isEmpty() || wanted in searchable(name) || wanted in shownName.lowercase()
}

/** The search field of the Quran's index and of the list of its meanings (D281). */
@Composable
internal fun FinderField(query: String, hint: String, modifier: Modifier, onDone: () -> Unit, onChange: (String) -> Unit) {
    val none = Color.Transparent
    val shape = corners(17.dp)
    val shade = Horizon.shadow.copy(alpha = 0.25f)
    // The font's low dots need more than its own line height, or the field cuts them.
    val style = Type.body.copy(lineHeight = 1.8.em, lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.None))
    TextField(query, onChange, modifier.fillMaxWidth().shadow(4.dp, shape, ambientColor = shade, spotColor = shade),
        textStyle = style.copy(color = Horizon.ink), singleLine = true, shape = shape,
        placeholder = { Text(hint, style = style, color = Horizon.muted, maxLines = 1) },
        leadingIcon = { Icon(Icons.Rounded.Search, null, tint = Horizon.muted) },
        trailingIcon = if (query.isEmpty()) null else { { IconButton({ onChange("") }) { Icon(Icons.Rounded.Close, tr("مسح البحث"), tint = Horizon.muted) } } },
        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search), keyboardActions = KeyboardActions { onDone() },
        colors = TextFieldDefaults.colors(focusedContainerColor = Horizon.card, unfocusedContainerColor = Horizon.card, focusedIndicatorColor = none, unfocusedIndicatorColor = none, cursorColor = Horizon.accent))
}

@Composable
private fun RowScope.Choice(title: String, on: Boolean, onClick: () -> Unit) = Box(
    Modifier.weight(1f).clip(CircleShape).background(if (on) Horizon.soft else Color.Transparent).selectable(on, role = Role.Tab, onClick = onClick).heightIn(min = 46.dp),
    Alignment.Center,
) { Text(title, style = Type.subheadline.bold(), color = if (on) Horizon.accent else Horizon.muted) }

/** A row of the index, the juz and the bookmarks: its number in the mushaf's own verse mark (owner, 2026-12-20, look «ج»). */
@Composable
internal fun NumberedRow(number: Int, title: String, detail: String, modifier: Modifier = Modifier, hasLine: Boolean = true, onClick: () -> Unit) {
    Column(modifier) {
        Row(Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = onClick).heightIn(min = 66.dp).padding(horizontal = 4.dp, vertical = 7.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            VerseSeal(number)
            Column(Modifier.weight(1f)) {
                Text(title, style = Type.body.bold(), color = Horizon.ink)
                Text(detail, style = Type.footnote, color = Horizon.muted)
            }
        }
        if (hasLine) HorizontalDivider(color = Horizon.track)
    }
}

private val sealFace by lazy { WaqarFonts.mushafFace() }

/** The official font joins the mark and the digits after it into one sign; it is placed by its own edges, so none of it is cut. */
@Composable
internal fun VerseSeal(number: Int) {
    val color = adaptive(0x8A6224, 0xD9B56E)
    val sign = remember(number) { "\u06DD" + "$number".map { '٠' + (it - '0') }.joinToString("") }
    Canvas(Modifier.size(46.dp).clearAndSetSemantics {}) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = sealFace; textSize = 100f; this.color = color.toArgb() }
        val edges = Rect().also { paint.getTextBounds(sign, 0, sign.length, it) }
        if (edges.isEmpty) return@Canvas
        val fit = minOf(size.width / edges.width(), size.height / edges.height())
        paint.textSize = 100f * fit
        drawContext.canvas.nativeCanvas.drawText(sign, size.width / 2 - edges.exactCenterX() * fit, size.height / 2 - edges.exactCenterY() * fit, paint)
    }
}

fun QuranStore.surahTitle(number: Int): String = surah(number)?.title.orEmpty()
