package com.saudux.waqar.ui.quran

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
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/** Surahs and juz, all from the official database's own data. */
@Composable
fun QuranIndexScreen() = QuranPage("فهرس المصحف") { quran ->
    val router = LocalRouter.current
    var mode by rememberSaveable { mutableIntStateOf(0) }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = listPadding) {
        item { Segments(listOf("السور" to null, "الأجزاء" to null), mode) { mode = it } }
        item { ListTitle(if (mode == 0) "السور" else "الأجزاء") }
        if (mode == 0) itemsIndexed(quran.surahs) { index, surah ->
            ListRow(index, quran.surahs.size, { router.push(Screen.Reader(surah.firstPage, VerseKey(surah.number, 1))) }) {
                Box(Modifier.widthIn(min = 34.dp).heightIn(min = 34.dp).background(WaqarPalette.sageSoft, CircleShape), Alignment.Center) {
                    Text("${surah.number}", Modifier.padding(horizontal = 6.dp), style = Type.subheadline.semibold().copy(fontFeatureSettings = "tnum"), color = WaqarPalette.ink)
                }
                Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                    Text(surah.title, style = mushafStyle(22f), color = WaqarPalette.ink)
                    Text("${Arabic.ayahs(surah.ayahCount)} · الصفحة ${surah.firstPage}", style = Type.caption, color = WaqarPalette.muted)
                }
            }
        } else itemsIndexed(quran.juzStarts) { index, juz ->
            ListRow(index, quran.juzStarts.size, { router.push(Screen.Reader(juz.page, juz.key)) }) {
                Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                    Text("الجزء ${juz.juz}", style = Type.headline, color = WaqarPalette.ink)
                    Text("يبدأ من ${quran.surahTitle(juz.key.surah)} الآية ${juz.key.ayah} · الصفحة ${juz.page}", style = Type.caption, color = WaqarPalette.muted)
                }
            }
        }
    }
}

/** Offline search in the separate index without marks; the results show the official text untouched. */
@Composable
fun QuranSearchScreen() = QuranPage("البحث في القرآن") { quran ->
    val router = LocalRouter.current
    val focus = LocalFocusManager.current
    var query by rememberSaveable { mutableStateOf("") }
    val text = query.trim()
    val results = remember(text) { if (text.length >= 2) quran.search(text) else emptyList() }
    LazyColumn(Modifier.fillMaxSize().imePadding(), contentPadding = listPadding) {
        item {
            val none = Color.Transparent
            // The font's low dots need more than its own line height, or the field cuts them.
            val style = Type.body.copy(textDirection = TextDirection.Rtl, lineHeight = 1.8.em,
                lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.None))
            TextField(query, { query = it }, Modifier.fillMaxWidth(), textStyle = style.copy(color = WaqarPalette.ink), singleLine = true,
                placeholder = { Text("ابحث بكلمات من الآية", style = style, color = WaqarPalette.muted) }, shape = RoundedCornerShape(14.dp),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search), keyboardActions = KeyboardActions { focus.clearFocus() },
                colors = TextFieldDefaults.colors(focusedContainerColor = WaqarPalette.cream, unfocusedContainerColor = WaqarPalette.cream,
                    focusedIndicatorColor = none, unfocusedIndicatorColor = none, cursorColor = Horizon.accent))
        }
        item {
            Text("البحث يتجاهل التشكيل في فهرس منفصل، ويعرض النص الأصلي دون تعديل.", Modifier.padding(horizontal = 14.dp, vertical = 8.dp),
                style = Type.footnote, color = WaqarPalette.muted)
        }
        if (text.length < 2) return@LazyColumn
        item { ListTitle("النتائج: ${results.size}") }
        if (results.isEmpty()) item { ListRow(0, 1, null) { Text("لا توجد نتائج مطابقة.", style = Type.body, color = WaqarPalette.muted) } }
        itemsIndexed(results, key = { _, verse -> "${verse.key.surah}:${verse.key.ayah}" }) { index, verse ->
            ListRow(index, results.size, { router.push(Screen.Reader(verse.page, verse.key)) }) {
                Column(Modifier.weight(1f), Arrangement.spacedBy(6.dp)) {
                    VersePreview(verse, mushafStyle(22f), WaqarPalette.ink)
                    Text("${quran.surahTitle(verse.key.surah)} · الآية ${verse.key.ayah} · الصفحة ${verse.page}", style = Type.caption, color = WaqarPalette.muted)
                }
            }
        }
    }
}

fun QuranStore.surahTitle(number: Int): String = surah(number)?.title.orEmpty()

@Composable
private fun QuranPage(title: String, content: @Composable (QuranStore) -> Unit) = Column(Modifier.fillMaxSize().background(WaqarPalette.ivory)) {
    WaqarTopBar(title)
    LocalContext.current.waqar.library.quran?.let { content(it) }
}

private val listPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 28.dp)

@Composable
private fun ListTitle(text: String) =
    Text(text, Modifier.padding(start = 14.dp, end = 14.dp, top = 18.dp, bottom = 6.dp).semantics { heading() }, style = Type.footnote.semibold(), color = WaqarPalette.muted)

/** One row of an iOS-style grouped list: only the first and last rows have round corners. */
@Composable
private fun ListRow(index: Int, count: Int, onClick: (() -> Unit)?, content: @Composable RowScope.() -> Unit) {
    val top = if (index == 0) 14.dp else 0.dp
    val bottom = if (index == count - 1) 14.dp else 0.dp
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(top, top, bottom, bottom)).background(WaqarPalette.cream)) {
        if (index > 0) Box(Modifier.fillMaxWidth().padding(start = 16.dp).height(1.dp).background(Horizon.track))
        Row((if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier).fillMaxWidth().heightIn(min = 48.dp).padding(horizontal = 14.dp, vertical = 10.dp),
            Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            content()
            if (onClick != null) Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(20.dp), tint = WaqarPalette.muted)
        }
    }
}

/** A choice of one: the Quran tab's «التلاوات · القراءة» and the index's «السور · الأجزاء». */
@Composable
fun Segments(choices: List<Pair<String, ImageVector?>>, chosen: Int, onChoose: (Int) -> Unit) {
    val shape = RoundedCornerShape(22.dp)
    Row(Modifier.fillMaxWidth().shadow(4.dp, shape, ambientColor = Horizon.shadow.copy(alpha = 0.3f), spotColor = Horizon.shadow.copy(alpha = 0.3f)).background(Horizon.card, shape).padding(5.dp), Arrangement.spacedBy(4.dp)) {
        choices.forEachIndexed { index, (title, icon) ->
            val on = index == chosen
            val tint = if (on) Horizon.onAccent else Horizon.ink
            val inner = RoundedCornerShape(18.dp)
            Row(
                Modifier.weight(1f).clip(inner).background(if (on) Horizon.accent else Color.Transparent)
                    .selectable(on, role = Role.Tab) { onChoose(index) }.heightIn(min = 42.dp).padding(horizontal = 6.dp),
                Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
            ) {
                if (icon != null) Icon(icon, null, Modifier.size(18.dp), tint = tint)
                Text(title, style = Type.subheadline.semibold(), color = tint)
            }
        }
    }
}
