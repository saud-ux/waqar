package com.saudux.waqar.ui.quran

import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Bookmark
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInParent
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.Bookmark
import com.saudux.waqar.core.DailyContent
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.ReadingPosition
import com.saudux.waqar.core.Verse
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.ConfirmDialog
import com.saudux.waqar.ui.EmptyState
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.PrimaryButton
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.SecondaryButton
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.listening.ListeningHome
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private const val LISTENING = "listening"

// Mushaf paper stays cream at night, like the reader (D31).
internal val paper = hex(0xFBF6E9)
internal val paperEdge = hex(0xE3D2A6)
internal val paperInk = hex(0x25372B)
internal val paperMuted = hex(0x6B6459)

/** The Quran tab behind the mushaf: «التلاوات · القراءة», then the reading tools, bookmarks, khatma and the verse of the day. */
@Composable
fun QuranScreen() {
    val app = LocalContext.current.waqar
    val session = app.session
    val quran = app.library.quran
    var mode by app.prefs.quranMode
    val scroll = rememberScrollState()
    Column(
        Modifier.fillMaxSize().background(Horizon.page).statusBarsPadding().verticalScroll(scroll)
            .padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 28.dp),
        Arrangement.spacedBy(16.dp),
    ) {
        Header(isAvailable = quran != null)
        Segments(listOf("التلاوات" to Icons.Rounded.Headphones, "القراءة" to Icons.AutoMirrored.Rounded.MenuBook), if (mode == LISTENING) 0 else 1) {
            mode = if (it == 0) LISTENING else "reading"
        }
        if (mode == LISTENING) ListeningHome() else {
            val scope = rememberCoroutineScope()
            var bookmarksTop by remember { mutableIntStateOf(0) }
            var khatmaTop by remember { mutableIntStateOf(0) }
            fun jump(top: Int) { scope.launch { scroll.animateScrollTo(top, tween(250)) } }
            if (quran != null) ResumeCard(quran, session.readingPosition) else MissingMushaf()
            Tools(session, quran != null, { jump(bookmarksTop) }, { jump(khatmaTop) })
            Bookmarks(session, quran != null, Modifier.onGloballyPositioned { bookmarksTop = it.positionInParent().y.toInt() })
            Khatma(session, Modifier.onGloballyPositioned { khatmaTop = it.positionInParent().y.toInt() })
            val daily = quran?.let { remember(session.clock, session.zone) { DailyContent.verseOfDay(session.clock, session.zone, it) } }
            if (daily != null) DailyVerse(quran, daily)
            else EmptyState(Icons.AutoMirrored.Rounded.MenuBook, "آية اليوم", "ستظهر آية اليوم بعد التحقق من النص الرسمي للمصحف.")
        }
    }
}

/** Shown in place of the mushaf when its file does not pass the store's checks. */
@Composable
internal fun MissingMushaf() = EmptyState(Icons.AutoMirrored.Rounded.MenuBook, "المصحف برواية حفص",
    "لن نعرض آيات من مصدر غير موثق. بعد استيراد قاعدة مجمع الملك فهد واجتياز فحوصات الآيات ستظهر صفحات المصحف والبحث والتفسير.")

@Composable
private fun Header(isAvailable: Boolean) = Box(Modifier.fillMaxWidth().heightIn(min = 114.dp)) {
    // Taller than the header and out to the screen's left edge, behind what follows.
    Box(Modifier.matchParentSize().wrapContentSize(Alignment.TopEnd, unbounded = true)) {
        QuranHeroArt(Modifier.offset(x = 16.dp).size(170.dp, 132.dp))
    }
    Column(Modifier.padding(start = 4.dp, end = 4.dp, top = 10.dp), Arrangement.spacedBy(5.dp)) {
        Text("القرآن الكريم", Modifier.semantics { heading() }, style = Type.largeTitle.bold(), color = Horizon.ink)
        Text("قراءة واستماع لكتاب الله", style = Type.subheadline, color = Horizon.muted)
        if (isAvailable) Text("رواية حفص عن عاصم", Modifier.padding(top = 2.dp).background(Horizon.goldSoft, CircleShape).padding(horizontal = 10.dp, vertical = 4.dp),
            style = Type.caption.semibold(), color = Horizon.goldInk)
    }
}

/** The verse the reader stopped at, on mushaf paper (D52). */
@Composable
private fun ResumeCard(quran: QuranStore, position: ReadingPosition?) {
    val router = LocalRouter.current
    val page = position?.page ?: 1
    val focus = position?.let { VerseKey(it.surah, it.ayah) }
    val verse = remember(focus) { quran.verse(focus ?: VerseKey(1, 1)) }
    val shape = RoundedCornerShape(24.dp)
    val shade = Horizon.shadow.copy(alpha = 0.4f)
    Column(
        Modifier.fillMaxWidth().shadow(8.dp, shape, ambientColor = shade, spotColor = shade)
            .background(paper, shape).border(1.dp, paperEdge, shape).padding(6.dp).border(1.dp, paperEdge, RoundedCornerShape(19.dp)).padding(12.dp),
        Arrangement.spacedBy(12.dp),
    ) {
        Text(if (position == null) "ابدأ من أول المصحف · الصفحة 1" else "آخر موضع: الآية ${position.ayah} · الصفحة $page · الجزء ${quran.juzForPage(page)}",
            Modifier.fillMaxWidth(), style = Type.caption, color = paperMuted)
        if (verse != null) Column { VersePreview(verse, mushafStyle(23f, spacing = 8 / 23f).copy(textAlign = TextAlign.Center), paperInk) }
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
            Text(quran.surahTitle(position?.surah ?: 1), Modifier.weight(1f), style = Type.title3.bold(), color = paperInk, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Row(
                Modifier.clip(CircleShape).background(hex(0x254D32))
                    .clickable(role = Role.Button) { router.push(Screen.Reader(page, focus)) }
                    .semantics { contentDescription = "تابع القراءة من الصفحة $page" }
                    .heightIn(min = 44.dp).padding(start = 16.dp, end = 10.dp),
                Arrangement.spacedBy(2.dp), Alignment.CenterVertically,
            ) {
                Text("تابع القراءة", style = Type.subheadline.bold(), color = hex(0xFFF9EE))
                Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(20.dp), tint = hex(0xFFF9EE))
            }
        }
    }
}

/** The reading tools as one list, each with its value now. */
@Composable
private fun Tools(session: WaqarSession, isAvailable: Boolean, onBookmarks: () -> Unit, onKhatma: () -> Unit) {
    val router = LocalRouter.current
    val bookmarks = session.bookmarks
    Column(Modifier.fillMaxWidth().horizonCard(22.dp).clip(RoundedCornerShape(22.dp))) {
        Tool("فهرس السور والأجزاء", "114 سورة · 30 جزءًا", Icons.AutoMirrored.Rounded.FormatListBulleted, 0x3F8A63, 0x1F4A35, isEnabled = isAvailable) { router.push(Screen.QuranIndex) }
        ToolDivider()
        Tool("البحث في القرآن", "بالكلمة أو جزء من الآية", Icons.Rounded.Search, 0xD6A954, 0xA5742C, isEnabled = isAvailable) { router.push(Screen.QuranSearch) }
        ToolDivider()
        Tool("العلامات المرجعية", bookmarks.firstOrNull()?.let { "آخرها: ${it.label}" } ?: "لا توجد علامات بعد", Icons.Rounded.Bookmark, 0x58B0AC, 0x27727A,
            value = if (bookmarks.isEmpty()) null else "${bookmarks.size}", onClick = onBookmarks)
        ToolDivider()
        Tool("الختمة", "${session.confirmedPages} من 604 صفحة", Icons.Rounded.Layers, 0xC39A72, 0x87592F,
            value = Arabic.progressPercent(session.saved.khatmaFraction), onClick = onKhatma)
    }
}

@Composable
private fun ToolDivider() = Box(Modifier.fillMaxWidth().padding(start = 64.dp).height(1.dp).background(Horizon.track))

@Composable
private fun Tool(title: String, detail: String, icon: ImageVector, top: Long, bottom: Long, value: String? = null, isEnabled: Boolean = true, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().clickable(isEnabled, role = Role.Button, onClick = onClick).heightIn(min = 60.dp).padding(horizontal = 14.dp, vertical = 12.dp),
    Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
) {
    Box(Modifier.size(38.dp).background(Brush.linearGradient(listOf(hex(top), hex(bottom))), RoundedCornerShape(12.dp)), Alignment.Center) {
        Icon(icon, null, Modifier.size(20.dp), tint = Color.White)
    }
    Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
        Text(title, style = Type.body.semibold(), color = Horizon.ink)
        Text(detail, style = Type.caption, color = Horizon.muted, maxLines = 2, overflow = TextOverflow.Ellipsis)
    }
    if (value != null) Text(value, style = Type.time(15).copy(textDirection = TextDirection.ContentOrRtl), color = Horizon.muted)
    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(20.dp), tint = Horizon.muted)
}

@Composable
private fun Section(title: String, modifier: Modifier, content: @Composable ColumnScope.() -> Unit) =
    Column(modifier.fillMaxWidth().horizonCard(22.dp).padding(16.dp), Arrangement.spacedBy(10.dp)) {
        Text(title, Modifier.semantics { heading() }, style = Type.headline, color = Horizon.ink)
        content()
    }

@Composable
private fun Bookmarks(session: WaqarSession, isAvailable: Boolean, modifier: Modifier) = Section("العلامات المرجعية", modifier) {
    val router = LocalRouter.current
    var toDelete by remember { mutableStateOf<Bookmark?>(null) }
    if (session.bookmarks.isEmpty()) {
        Text(if (isAvailable) "لا توجد علامات مرجعية بعد. أضفها من شريط صفحة القراءة أو بالضغط المطوّل على آية." else "لا توجد علامات مرجعية بعد. تُضاف من صفحات المصحف بعد استيراده.",
            style = Type.subheadline, color = Horizon.muted)
    }
    for (bookmark in session.bookmarks) Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        val at = bookmark.position
        Row(
            Modifier.weight(1f).clip(RoundedCornerShape(10.dp))
                .clickable(isAvailable, role = Role.Button) { router.push(Screen.Reader(at.page, VerseKey(at.surah, at.ayah))) }.heightIn(min = 48.dp),
            Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
        ) {
            Box(Modifier.size(34.dp).background(hex(0xB5873F), RoundedCornerShape(10.dp)), Alignment.Center) { Icon(Icons.Rounded.Bookmark, null, Modifier.size(20.dp), tint = Color.White) }
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(bookmark.label, style = Type.subheadline.semibold(), color = Horizon.ink)
                Text("الصفحة ${at.page}", style = Type.caption, color = Horizon.muted)
            }
        }
        IconButton({ toDelete = bookmark }) { Icon(Icons.Rounded.Delete, "حذف العلامة " + bookmark.label, tint = Horizon.muted) }
    }
    toDelete?.let { ConfirmDialog("حذف العلامة المرجعية؟", "حذف", destructive = true, onDismiss = { toDelete = null }) { session.removeBookmark(it.id) } }
}

/** A page counts only when the user says so here or in the reader; opening or turning pages never does. */
@Composable
private fun Khatma(session: WaqarSession, modifier: Modifier) = Section("الختمة", modifier) {
    var page by rememberSaveable { mutableIntStateOf(session.readingPosition?.page ?: 1) }
    var asks by remember { mutableStateOf(false) }
    val isConfirmed = session.isKhatmaConfirmed(page)
    Text("${session.confirmedPages} من 604 صفحات مؤكدة", style = Type.caption, color = Horizon.muted)
    LinearProgressIndicator({ session.saved.khatmaFraction.toFloat() },
        Modifier.fillMaxWidth().semantics { stateDescription = Arabic.progressPercent(session.saved.khatmaFraction) },
        color = Horizon.accent, trackColor = Horizon.track, gapSize = 0.dp, drawStopIndicator = {})
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text("الصفحة $page", Modifier.weight(1f), style = Type.subheadline.semibold(), color = Horizon.ink)
        Row(Modifier.background(Horizon.chip, CircleShape)) {
            StepButton(Icons.Rounded.Remove, "الصفحة السابقة", page > 1) { page = (page - 1).coerceAtLeast(1) }
            StepButton(Icons.Rounded.Add, "الصفحة التالية", page < 604) { page = (page + 1).coerceAtMost(604) }
        }
    }
    val tint = if (isConfirmed) Horizon.accent else Horizon.muted
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(if (isConfirmed) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked, null, Modifier.size(20.dp), tint = tint)
        Text(if (isConfirmed) "مؤكدة" else "غير مؤكدة", style = Type.subheadline, color = tint)
    }
    if (isConfirmed) SecondaryButton("التراجع عن تأكيد الصفحة") { asks = true } else PrimaryButton("تأكيد إتمام قراءة الصفحة") { asks = true }
    Text("تُحسب الصفحة بتأكيدك فقط؛ لا تُحسب أثناء التمرير، ويمكنك التراجع عن أي تأكيد.", style = Type.caption, color = Horizon.muted)
    if (asks) KhatmaDialog(session, page, "لن يؤثر ذلك في موضع القراءة أو العلامات المرجعية.") { asks = false }
}

/** Asks before a page is counted, or before its confirmation is taken back. */
@Composable
internal fun KhatmaDialog(session: WaqarSession, page: Int, undoMessage: String? = null, onDismiss: () -> Unit) {
    // Read once: the question must not change while the answer closes it.
    val isConfirmed = remember { session.isKhatmaConfirmed(page) }
    if (isConfirmed) ConfirmDialog("التراجع عن تأكيد الصفحة $page؟", "نعم، تراجع عن التأكيد", undoMessage, destructive = true, onDismiss = onDismiss) { session.undoKhatma(page) }
    else ConfirmDialog("هل أتممت قراءة الصفحة $page بالفعل؟", "نعم، أتممت قراءتها", onDismiss = onDismiss) { session.confirmKhatma(page) }
}

/** Steps once for a tap, and keeps stepping while it is held, like the iPhone's stepper. */
@Composable
private fun StepButton(icon: ImageVector, description: String, isEnabled: Boolean, onStep: () -> Unit) {
    val touches = remember { MutableInteractionSource() }
    val isPressed by touches.collectIsPressedAsState()
    val step by rememberUpdatedState(onStep)
    LaunchedEffect(isPressed) {
        if (!isPressed) return@LaunchedEffect
        delay(500)
        while (true) { step(); delay(70) }
    }
    IconButton(onStep, enabled = isEnabled, interactionSource = touches) { Icon(icon, description, tint = if (isEnabled) Horizon.ink else Horizon.muted.copy(alpha = 0.5f)) }
}

/** The same verse as Home and the widgets; the card opens that exact verse. */
@Composable
private fun DailyVerse(quran: QuranStore, verse: Verse) {
    val router = LocalRouter.current
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(23.dp)).background(Brush.verticalGradient(listOf(Horizon.goldSoft, Horizon.soft)))
            .clickable(onClickLabel = "يفتح الآية المعروضة نفسها في المصحف") { router.push(Screen.Reader(verse.page, verse.key)) }.padding(18.dp),
        Arrangement.spacedBy(10.dp),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Rounded.AutoAwesome, null, Modifier.size(18.dp), tint = Horizon.ink)
            Text("آية اليوم", style = Type.subheadline.bold(), color = Horizon.ink)
        }
        Text(QuranStore.displayText(verse.uthmani), Modifier.fillMaxWidth(), style = mushafStyle(23f, spacing = 8 / 23f).copy(textAlign = TextAlign.Center), color = Horizon.ink)
        Text("${quran.surahTitle(verse.key.surah)} · الآية ${verse.key.ayah}", Modifier.fillMaxWidth(), style = Type.caption.copy(textAlign = TextAlign.Center), color = Horizon.muted)
    }
}
