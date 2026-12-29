package com.saudux.waqar.ui.more

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.selection.selectable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ArrowCircleDown
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Enc
import com.saudux.waqar.core.EncItem
import com.saudux.waqar.core.EncKind
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.EncStore
import com.saudux.waqar.data.PublishedTexts
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.quran.FinderField
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlinx.coroutines.launch

internal val pageInk @Composable get() = DownloadInk(Horizon.accent, Horizon.onAccent, Horizon.muted, Horizon.track)

/** English is in the app; the list's own entry goes before this one when it came. */
private val bundledEnglish = EncItem(PublishedTexts.ENGLISH, "en", "English", "English", "ltr", "", "0", file = "", bytes = 0, sha256 = "", isDefault = true)

/**
 * D281: «لغة معاني القرآن»: every translation QuranEnc publishes, whatever the app's own language is. A tap on one that is
 * not on the phone downloads it, and it is chosen when it has arrived. Above the list, in another language than Arabic,
 * the meanings of the adhkar and of the names in it.
 */
@Composable
fun MeaningLanguagesScreen() {
    val app = LocalContext.current.waqar
    val store = app.enc
    val texts = app.texts
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    var query by rememberSaveable { mutableStateOf("") }
    LaunchedEffect(Unit) { store.refresh() }

    val listed = store.index?.items(EncKind.MEANINGS).orEmpty()
    // Offline, what is on the phone is still there to choose.
    val all = (listed + store.installed(EncKind.MEANINGS).filter { old -> listed.none { it.id == old.id } }).let { l -> if (l.any { it.id == PublishedTexts.ENGLISH }) l else l + bundledEnglish }
    val first = listOf(Words.language.code, "en")
    val sorted = all.sortedWith(compareBy({ first.indexOf(it.language).let { at -> if (at < 0) first.size else at } }, { it.english.lowercase() }, { !it.isDefault }, { it.title }))
    val several = all.groupingBy { it.language }.eachCount().filter { it.value > 1 }.keys
    val wanted = query.trim().lowercase()
    val found = if (wanted.isEmpty()) sorted else sorted.filter { item ->
        listOf(item.native, item.english, item.title, item.language, Language.OWN.firstOrNull { it.code == item.language }?.title.orEmpty()).any { wanted in it.lowercase() }
    }
    val chosen = app.prefs.quranMeaning
    // The last one touched: a download that ends later does not take the place of another choice.
    var touched by remember { mutableStateOf("") }

    Column(Modifier.fillMaxSize().background(Horizon.page).imePadding()) {
        WaqarTopBar(tr("لغة معاني القرآن"))
        FinderField(query, tr("ابحث عن لغة"), Modifier.padding(horizontal = 16.dp, vertical = 6.dp), { focus.clearFocus() }) { query = it }
        LazyColumn(Modifier.weight(1f).fillMaxWidth(), contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 28.dp)) {
            if (wanted.isEmpty()) {
                val own = listOf(EncKind.ADHKAR to tr("معاني الأذكار"), EncKind.NAMES to tr("معاني أسماء الله الحسنى")).mapNotNull { (kind, title) ->
                    (texts.listed(kind, Words.language) ?: store.installedOf(kind, Words.language.code))?.let { Triple(kind, title, it) }
                }
                if (own.isNotEmpty() && Words.language != Language.ARABIC) {
                    item { ListTitle(tr("المعاني بلغة التطبيق")) }
                    items(own, key = { it.first.id }) { (kind, title, item) -> TextRow(kind, item, title, item.shownName.takeIf { item.language != Words.language.code }, null, isChosen = null) }
                    item { ListTitle(tr("معاني القرآن")) }
                }
                item { ChoiceRow(tr("مثل لغة التطبيق"), texts.defaultMeaning(Words.language)?.let { id -> all.firstOrNull { it.id == id }?.shownName } ?: tr("بدون ترجمة"), chosen.value.isEmpty()) { touched = ""; chosen.value = "" } }
                item { ChoiceRow(tr("بدون ترجمة"), null, chosen.value == PublishedTexts.NONE) { touched = ""; chosen.value = PublishedTexts.NONE } }
            }
            items(found, key = { it.id }) { item ->
                TextRow(EncKind.MEANINGS, item, item.shownName, item.english.takeIf { it != item.shownName }, item.title.takeIf { item.language in several && it.isNotBlank() }, chosen.value == item.id, { touched = item.id }) { if (touched == item.id) chosen.value = item.id }
            }
            if (found.isEmpty()) item { Text(tr("لا توجد لغة بهذا البحث"), Modifier.fillMaxWidth().padding(vertical = 36.dp), style = Type.body, color = Horizon.muted, textAlign = TextAlign.Center) }
            if (store.index == null) item {
                Column(Modifier.fillMaxWidth().padding(vertical = 24.dp), Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) {
                    Text(if (store.isRefreshing) tr("جارٍ تحميل القائمة…") else tr("تعذّر عرض القائمة. تحقّق من الاتصال ثم أعد المحاولة."), style = Type.subheadline, color = Horizon.muted, textAlign = TextAlign.Center)
                    if (!store.isRefreshing) TextButton({ scope.launch { store.refresh(force = true) } }) { Text(tr("إعادة المحاولة"), style = Type.subheadline.bold(), color = Horizon.accent) }
                }
            }
        }
    }
}

internal val EncItem.shownName: String get() = native.ifBlank { english.ifBlank { title.ifBlank { id } } }

@Composable
private fun ListTitle(text: String) = Text(text, Modifier.padding(start = 4.dp, end = 4.dp, top = 14.dp, bottom = 4.dp).semantics { heading() }, style = Type.footnote.semibold(), color = Horizon.goldInk)

@Composable
private fun ChoiceRow(title: String, detail: String?, isChosen: Boolean, onChoose: () -> Unit) = Column {
    Row(
        Modifier.fillMaxWidth().selectable(isChosen, role = Role.RadioButton, onClick = onChoose).heightIn(min = 60.dp).padding(horizontal = 4.dp, vertical = 8.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            Text(title, style = Type.body.semibold(), color = Horizon.ink)
            detail?.let { Text(it, style = Type.caption, color = Horizon.muted) }
        }
        if (isChosen) Icon(Icons.Rounded.CheckCircle, null, Modifier.size(24.dp), tint = Horizon.accent)
    }
    HorizontalDivider(color = Horizon.track)
}

/** One file: its names and size, whether it is on the phone, and what can be done with it now. [isChosen] is null where there is nothing to choose. */
@Composable
private fun TextRow(kind: EncKind, item: EncItem, title: String, detail: String?, edition: String?, isChosen: Boolean?, onTouch: () -> Unit = {}, onChoose: () -> Unit = {}) {
    val app = LocalContext.current.waqar
    val store = app.enc
    val isReady = app.texts.isReady(kind, item.id)
    val installed = store.installed(kind, item.id)
    val progress = store.progress(kind, item.id)
    val update = store.update(kind, item.id, app.texts.version(kind, item.id))
    var asksToDelete by remember { mutableStateOf(false) }
    val tap = { onTouch(); if (isReady) onChoose() else if (progress == null) store.index?.item(kind, item.id)?.let { store.download(kind, it, onChoose) } }
    Column {
        Row(
            Modifier.fillMaxWidth().then(if (isChosen != null) Modifier.selectable(isChosen, role = Role.RadioButton) { tap() } else Modifier.clickable(enabled = !isReady, role = Role.Button) { tap() })
                .heightIn(min = 64.dp).padding(horizontal = 4.dp, vertical = 8.dp),
            Arrangement.spacedBy(4.dp), Alignment.CenterVertically,
        ) {
            Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                Text(title, style = Type.body.semibold().let { if (kind == EncKind.MEANINGS) it.copy(fontFamily = WaqarFonts.wordsOf(item.language, title), textDirection = TextDirection.Content) else it }, color = Horizon.ink)
                val size = sizeText(item)
                val state = when {
                    progress != null -> tr("جارٍ التنزيل… {}", "${(progress * 100).toInt()}%")
                    store.hasFailed(kind, item.id) -> when (store.failure(kind, item.id)) {
                        EncStore.Failure.NO_SPACE -> tr("لا توجد مساحة كافية على الجوال.")
                        EncStore.Failure.DAMAGED -> tr("الملف تالف. نزّله مرة أخرى.")
                        else -> tr("تعذّر التنزيل")
                    }
                    isReady -> tr("على الجوال")
                    else -> size
                }
                Text(listOfNotNull(detail, state, size.takeIf { isReady && item.bytes > 0 }).joinToString(" · "),
                    // The app's own side, though the first word may be a Latin one.
                    style = Type.caption.copy(textDirection = if (Words.language.isRtl) TextDirection.Rtl else TextDirection.Ltr), color = Horizon.muted)
                edition?.let { Text(it, style = Type.caption.copy(fontFamily = WaqarFonts.wordsOf(item.language, it), textDirection = TextDirection.Content), color = Horizon.muted) }
                if (progress != null) LinearProgressIndicator({ progress }, Modifier.fillMaxWidth().padding(top = 4.dp), color = Horizon.accent, trackColor = Horizon.track, drawStopIndicator = {})
                if (update != null && progress == null) Text(tr("يتوفر إصدار أحدث") + " · " + tr("تحديث"),
                    Modifier.clip(corners(10.dp)).clickable(role = Role.Button) { store.download(kind, update) }.heightIn(min = 40.dp).padding(vertical = 9.dp), style = Type.footnote.semibold(), color = Horizon.accent)
            }
            when {
                progress != null -> IconButton({ store.cancel(kind, item.id) }) { Icon(Icons.Rounded.Close, tr("إلغاء التنزيل"), tint = Horizon.muted) }
                isReady -> {
                    if (installed != null) IconButton({ asksToDelete = true }) { Icon(Icons.Rounded.DeleteOutline, tr("حذف التنزيل"), tint = Horizon.muted) }
                    if (isChosen == true) Icon(Icons.Rounded.CheckCircle, null, Modifier.size(24.dp), tint = Horizon.accent)
                }
                store.hasFailed(kind, item.id) -> Box(Modifier.size(48.dp), Alignment.Center) { Icon(Icons.Rounded.Refresh, tr("إعادة المحاولة"), tint = Horizon.accent) }
                else -> Box(Modifier.size(48.dp), Alignment.Center) { Icon(Icons.Outlined.ArrowCircleDown, tr("تنزيل"), tint = Horizon.accent) }
            }
        }
        HorizontalDivider(color = Horizon.track)
    }
    if (asksToDelete) com.saudux.waqar.ui.ConfirmDialog(title, tr("حذف التنزيل"), destructive = true, onDismiss = { asksToDelete = false }) { store.delete(kind, item.id) }
}

/** «لغة معاني القرآن» on the language card: what is shown now, and the way to the list. */
@Composable
internal fun MeaningLanguageRow() {
    val app = LocalContext.current.waqar
    val router = LocalRouter.current
    val id = app.texts.meaningId
    val name = when {
        id == null -> tr("بدون ترجمة")
        else -> (app.enc.index?.item(EncKind.MEANINGS, id) ?: app.enc.installed(EncKind.MEANINGS, id))?.shownName ?: if (id == PublishedTexts.ENGLISH) "English" else id
    }
    Row(
        Modifier.fillMaxWidth().clip(corners(12.dp)).clickable(role = Role.Button) { router.push(com.saudux.waqar.ui.Screen.MeaningLanguages) }.heightIn(min = 52.dp).padding(horizontal = 4.dp, vertical = 6.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            Text(tr("لغة معاني القرآن"), style = Type.subheadline.semibold(), color = Horizon.ink)
            Text(name, style = Type.caption.copy(fontFamily = WaqarFonts.wordsOf(if (id == null) Words.language.code else app.enc.index?.item(EncKind.MEANINGS, id)?.language ?: "en", name)), color = Horizon.muted)
        }
        Chevron()
    }
}

/**
 * D281: once for each language but Arabic: one question for the meanings of the Quran, the adhkar and the names in it, with
 * their size. «ليس الآن» leaves them on the page «لغة معاني القرآن».
 */
@Composable
internal fun MeaningsQuestion() {
    val app = LocalContext.current.waqar
    val language = app.languages.current
    if (language == Language.ARABIC || language.code in app.enc.asked) return
    LaunchedEffect(language) { app.enc.refresh() }
    val files = app.texts.missing()
    if (files.isEmpty()) return
    fun done() = app.enc.markAsked(language.code)
    val what = files.joinToString(tr("، ")) { (kind, _) ->
        when (kind) { EncKind.ADHKAR -> tr("معاني الأذكار"); EncKind.NAMES -> tr("معاني أسماء الله الحسنى"); else -> tr("معاني القرآن") }
    }
    AlertDialog(
        onDismissRequest = ::done, containerColor = Horizon.page,
        title = { Text(tr("تنزيل المعاني بلغتك؟"), style = Type.headline, color = Horizon.ink) },
        text = { Text(tr("{}. تظهر بجانب النص العربي كما نشرتها مصادرها، وتعمل بعد التنزيل دون اتصال. الحجم {} م.ب.", what, Enc.megabytes(files.sumOf { it.second.bytes })), style = Type.subheadline, color = Horizon.muted) },
        confirmButton = { TextButton({ done(); files.forEach { (kind, item) -> app.enc.download(kind, item) } }) { Text(tr("تنزيل"), style = Type.subheadline.bold(), color = Horizon.accent) } },
        dismissButton = { TextButton(::done) { Text(tr("ليس الآن"), style = Type.subheadline, color = Horizon.muted) } },
    )
}
