package com.saudux.waqar.ui.quran

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.GenericShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.rounded.BookmarkBorder
import androidx.compose.material.icons.rounded.CheckCircleOutline
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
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
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Bookmark
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.EmptyState
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.listening.ListeningHome
import com.saudux.waqar.ui.listening.plainName
import com.saudux.waqar.waqar
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private const val LISTENING = "listening"

// The small mushaf pages stay cream paper at night (D31). The reader has its own colours by the look (D256, ReaderInk).
internal val paper = hex(0xFBF6E9)
internal val paperEdge = hex(0xE3D2A6)
internal val paperInk = hex(0x25372B)
internal val paperMuted = hex(0x6B6459)

private enum class QuranSheet { INDEX, MARKS, KHATMA }

/** A bookmark just taken away, kept for a moment so that it can come back to its place. */
private data class Removed(val bookmark: Bookmark, val index: Int)

/** The Quran tab behind the mushaf (owner, 2026-12-20, «الرف»): the page reading stopped at, the bookmarks after it, and three buttons. */
@Composable
fun QuranScreen() {
    val app = LocalContext.current.waqar
    val session = app.session
    val quran = app.library.quran
    var mode by app.prefs.quranMode
    var removed by remember { mutableStateOf<Removed?>(null) }
    var sheet by rememberSaveable { mutableStateOf<QuranSheet?>(null) }
    LaunchedEffect(removed) { if (removed != null) { delay(5000); removed = null } }
    fun remove(bookmark: Bookmark) {
        val index = session.bookmarks.indexOf(bookmark)
        session.removeBookmark(bookmark.id)
        if (bookmark !in session.bookmarks) removed = Removed(bookmark, index)
    }
    fun undo() { removed?.let { session.restoreBookmark(it.bookmark, it.index) }; removed = null }

    // D243: the panel's "recitations" switch takes the listening side away; the saved choice stays for when it is back.
    val withListening = RemoteConfig.config.allows(PanelFeatures.RECITATIONS)
    Box(Modifier.fillMaxSize().background(Horizon.page)) {
        Column(Modifier.fillMaxSize().statusBarsPadding().verticalScroll(rememberScrollState()).padding(top = 14.dp, bottom = 24.dp)) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                Text(tr("القرآن الكريم"), Modifier.weight(1f).semantics { heading() }, style = Type.title.bold(), color = Horizon.ink)
                if (withListening) ModeSwitch(listOf(tr("التلاوات") to Icons.Rounded.Headphones, tr("القراءة") to Icons.AutoMirrored.Rounded.MenuBook), if (mode == LISTENING) 0 else 1) {
                    mode = if (it == 0) LISTENING else "reading"
                }
            }
            Spacer(Modifier.height(20.dp))
            when {
                mode == LISTENING && withListening -> ListeningHome()
                quran == null -> Box(Modifier.padding(horizontal = 16.dp)) { MissingMushaf() }
                else -> ReadingShelf(quran, session, { sheet = it }, ::remove)
            }
        }
        if (sheet == null) removed?.let { UndoNote(Modifier.align(Alignment.BottomCenter), ::undo) }
    }
    if (quran != null) sheet?.let { open -> Sheet(open, quran, session, removed != null, { sheet = null }, ::remove, ::undo) }
}

/** Shown in place of the mushaf when its file does not pass the store's checks. */
@Composable
internal fun MissingMushaf() = EmptyState(Icons.AutoMirrored.Rounded.MenuBook, tr("المصحف برواية حفص"),
    tr("لن نعرض آيات من مصدر غير موثق. بعد استيراد قاعدة مجمع الملك فهد واجتياز فحوصات الآيات ستظهر صفحات المصحف والبحث والتفسير."))

/** The place reading stopped at, then every bookmark, each as its own page of the mushaf. */
@Composable
private fun ReadingShelf(quran: QuranStore, session: WaqarSession, onSheet: (QuranSheet) -> Unit, onRemove: (Bookmark) -> Unit) {
    val router = LocalRouter.current
    val scope = rememberCoroutineScope()
    val ink = remember { MushafInk(WaqarFonts.mushafFace()) }
    val pages = remember(quran) { smallPages(quran, ink) }
    val position = session.readingPosition
    val marks = session.bookmarks
    val state = rememberPagerState { marks.size + 1 }
    fun place(index: Int) = if (index == 0) position else marks.getOrNull(index - 1)?.position
    fun open(index: Int) { router.push(place(index)?.let { Screen.Reader(it.page, VerseKey(it.surah, it.ayah)) } ?: Screen.Reader(1)) }

    Shelf(state, { if (it == 0) "place" else marks.getOrNull(it - 1)?.id ?: it }) { index ->
        val at = place(index)
        val page = at?.page ?: 1
        val name = quran.surah(at?.surah ?: 1)?.plainName.orEmpty()
        Box(Modifier.height(343.dp)) {
            val paperShape = corners(9.dp)
            MushafLeaf(pages, page, 206.dp, Modifier.shadow(10.dp, paperShape, ambientColor = Horizon.shadow.copy(alpha = 0.5f), spotColor = Horizon.shadow.copy(alpha = 0.6f)), at?.let { VerseKey(it.surah, it.ayah) }, paperShape)
            Box(Modifier.matchParentSize().padding(bottom = 40.dp).clip(paperShape).clickable(role = Role.Button) {
                // A page at the side comes forward first.
                if (index == state.currentPage) open(index) else scope.launch { state.animateScrollToPage(index) }
            }.semantics { contentDescription = tr("{} · الصفحة {}", name, page) })
            marks.getOrNull(index - 1)?.let { bookmark ->
                // The bookmark hangs below the page, never over its words; one tap takes it away.
                Box(Modifier.align(Alignment.BottomEnd).offset(x = (-12).dp, y = 2.dp).size(48.dp).clickable(role = Role.Button) { onRemove(bookmark) }
                    .semantics { contentDescription = tr("حذف العلامة {}", session.label(bookmark)) }, Alignment.TopCenter) {
                    Box(Modifier.offset(y = 4.dp).size(20.dp, 38.dp).background(Brush.verticalGradient(listOf(hex(0xC99A4B), hex(0xA97A33))), ribbon))
                }
            }
        }
    }
    val at = state.currentPage.coerceIn(0, marks.size)
    val shown = place(at)
    val page = shown?.page ?: 1
    ShelfCaption(quran.surah(shown?.surah ?: 1)?.plainName.orEmpty(), when {
        shown == null -> tr("الصفحة {}", page)
        at == 0 -> tr("آخر موضع · الصفحة {}", page)
        else -> tr("الآية {} · الصفحة {}", shown.ayah, page)
    })
    ShelfDots(marks.size + 1, at)
    ShelfButton(when { shown == null -> tr("ابدأ القراءة"); at == 0 -> tr("تابع القراءة"); else -> tr("افتح العلامة") }) { open(at) }
    Spacer(Modifier.height(24.dp))
    ShelfTools(listOfNotNull(
        ShelfTool(tr("الفهرس"), Icons.AutoMirrored.Rounded.FormatListBulleted) { onSheet(QuranSheet.INDEX) },
        ShelfTool(tr("العلامات"), Icons.Rounded.BookmarkBorder, marks.size) { onSheet(QuranSheet.MARKS) }.takeIf { PanelSettings.shows(PanelLook.Part.QURAN_MARKS) },
        ShelfTool(tr("الختمة"), Icons.Rounded.CheckCircleOutline) { onSheet(QuranSheet.KHATMA) }.takeIf { PanelSettings.shows(PanelLook.Part.QURAN_KHATMA) },
    ))
}

private val ribbon = GenericShape { size, _ ->
    lineTo(size.width, 0f); lineTo(size.width, size.height); lineTo(size.width / 2, size.height * 0.78f); lineTo(0f, size.height); close()
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Sheet(open: QuranSheet, quran: QuranStore, session: WaqarSession, canUndo: Boolean, onDismiss: () -> Unit, onRemove: (Bookmark) -> Unit, onUndo: () -> Unit) {
    val router = LocalRouter.current
    fun read(to: Screen.Reader) { onDismiss(); router.push(to) }
    ModalBottomSheet(onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = Horizon.page) {
        when (open) {
            QuranSheet.INDEX -> Column(Modifier.fillMaxHeight(0.9f)) {
                SheetTitle(tr("الفهرس"))
                QuranFinder(quran, startsTyping = false, Modifier.weight(1f)) { read(it) }
            }
            QuranSheet.MARKS -> Box {
                Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(bottom = if (canUndo) 84.dp else 24.dp)) {
                    SheetTitle(tr("العلامات المرجعية"))
                    MarksList(quran, session, onRemove) { read(it) }
                }
                if (canUndo) UndoNote(Modifier.align(Alignment.BottomCenter).navigationBarsPadding(), onUndo)
            }
            QuranSheet.KHATMA -> Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(start = 18.dp, end = 18.dp, bottom = 24.dp)) {
                Text(tr("الختمة"), Modifier.padding(bottom = 8.dp).semantics { heading() }, style = Type.title2.bold(), color = Horizon.ink)
                KhatmaBook(quran, session)
            }
        }
    }
}

@Composable
private fun SheetTitle(text: String) = Text(text, Modifier.padding(start = 22.dp, end = 22.dp, bottom = 6.dp).semantics { heading() }, style = Type.title2.bold(), color = Horizon.ink)

@Composable
internal fun MarksList(quran: QuranStore, session: WaqarSession, onRemove: (Bookmark) -> Unit, onOpen: (Screen.Reader) -> Unit) = Column(Modifier.fillMaxWidth().padding(horizontal = 18.dp)) {
    if (session.bookmarks.isEmpty()) Text(tr("لا توجد علامات مرجعية بعد. أضفها من شريط صفحة القراءة أو بالضغط المطوّل على آية."),
        Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 36.dp), style = Type.subheadline, color = Horizon.muted, textAlign = TextAlign.Center)
    for (bookmark in session.bookmarks) {
        val at = bookmark.position
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            NumberedRow(at.ayah, quran.surah(at.surah)?.plainName.orEmpty(), tr("الآية {} · الصفحة {}", at.ayah, at.page), Modifier.weight(1f), hasLine = false) { onOpen(Screen.Reader(at.page, VerseKey(at.surah, at.ayah))) }
            IconButton({ onRemove(bookmark) }, Modifier.size(48.dp)) { Icon(Icons.Rounded.DeleteOutline, tr("حذف العلامة {}", session.label(bookmark)), tint = Horizon.muted) }
        }
        HorizontalDivider(color = Horizon.track)
    }
}

@Composable
private fun UndoNote(modifier: Modifier, onUndo: () -> Unit) = Row(
    modifier.padding(16.dp).shadow(8.dp, CircleShape).background(hex(0x26302A), CircleShape).heightIn(min = 50.dp).padding(start = 20.dp, end = 6.dp).semantics { liveRegion = LiveRegionMode.Polite },
    verticalAlignment = Alignment.CenterVertically,
) {
    Text(tr("حُذفت العلامة"), style = Type.subheadline, color = Horizon.onHero)
    TextButton(onUndo) { Text(tr("تراجع"), style = Type.subheadline.bold().copy(fontSize = 15.sp), color = hex(0xEBCB86)) }
}
