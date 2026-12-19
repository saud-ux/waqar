package com.saudux.waqar.ui.quran

import android.content.ClipData
import android.content.ClipboardManager
import androidx.activity.compose.LocalActivity
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.awaitHorizontalTouchSlopOrCancellation
import androidx.compose.foundation.gestures.horizontalDrag
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.rounded.Bookmark
import androidx.compose.material.icons.rounded.BookmarkBorder
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.PinDrop
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.Verse
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPage
import com.saudux.waqar.ui.WaqarTheme
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

private val gold = hex(0xB5873F)
private val goldLight = hex(0xE3C995)
private val goldDot = hex(0xD6A954)
private val forest = hex(0x254D32)
private val deep = hex(0x1F4A35)
private val cream = hex(0xFFF8EA)
private val card = hex(0xFFFAF3)
private val track = hex(0xEFE6D3)
private val shade = hex(0x4B3620).copy(alpha = 0.45f)
private val cover = Brush.linearGradient(listOf(hex(0x2B5A3C), hex(0x143524)))
private val sizes = listOf("صغير" to 0.88f, "متوسط" to 1f, "كبير" to 1.15f, "أكبر" to 1.3f)

/** The page on screen, the marked verse and the scroll place. */
private class Reading(page: Int, focus: VerseKey?, scroll: Int = 0) {
    var page by mutableIntStateOf(page)
    var focus by mutableStateOf(focus)
    val scroll = ScrollState(scroll)
}

/** In pixels from the top of the scrolling page: the focused verse's block, and the verse itself. */
private data class Spot(val block: Float, val top: Float, val bottom: Float)

/**
 * The mushaf, page by page, from the official KFGQPC Hafs text (D53, D123). Drag to the right for the next
 * page. Lines follow the screen, so it is not a copy of the printed Madinah page.
 */
@Composable
fun ReaderScreen(page: Int, focus: VerseKey?, isTabHome: Boolean) {
    val quran = LocalContext.current.waqar.library.quran
    if (quran == null) WaqarPage("القرآن الكريم") { MissingMushaf() } else Mushaf(quran, Screen.Reader(page, focus, isTabHome))
}

@Composable
private fun Mushaf(quran: QuranStore, opened: Screen.Reader) {
    val app = LocalContext.current.waqar
    val session = app.session
    val router = LocalRouter.current
    val scope = rememberCoroutineScope()
    val look = LocalLook.current
    val state = rememberSaveable(saver = Saver(
        // Kept while other pages are open above this one. Once it is closed nothing is kept, so opening
        // the same bookmark again shows the bookmark's page, not the last page turned to.
        save = { s ->
            if (WaqarTab.entries.none { opened in router.stack(it) }) null
            else listOf(s.page, s.focus?.surah ?: 0, s.focus?.ayah ?: 0, s.scroll.value)
        },
        restore = { (page, surah, ayah, scroll) -> Reading(page, if (surah > 0) VerseKey(surah, ayah) else null, scroll) },
    )) { Reading(opened.page.coerceIn(1, 604), opened.focus) }
    val verses = remember(state.page) { quran.page(state.page) }
    val blocks = remember(verses) { MushafBlock.of(verses) }
    val fontScale = app.prefs.readerFontScale.value.toFloatOrNull() ?: 1f
    var actionVerse by remember { mutableStateOf<Verse?>(null) }
    var isCopied by remember { mutableStateOf(false) }
    var showsScrubber by remember { mutableStateOf(false) }
    var asksKhatma by remember { mutableStateOf(false) }
    var controlsHeight by remember { mutableIntStateOf(0) }
    var content by remember { mutableStateOf<LayoutCoordinates?>(null) }
    var spot by remember { mutableStateOf<Spot?>(null) }

    // Opening a page says where the reader is; it never counts for the khatma.
    fun save(verse: Verse) = session.saveReadingPosition(verse.key, verse.page)
    fun go(target: Int) {
        if (target !in 1..604 || target == state.page) return
        state.page = target
        state.focus = null
        actionVerse = null
        showsScrubber = false
        scope.launch { state.scroll.scrollTo(0) }
        save(quran.page(target).first())
    }
    fun select(verse: Verse, toggles: Boolean) {
        isCopied = false
        val clears = toggles && actionVerse?.key == verse.key
        actionVerse = if (clears) null else verse
        state.focus = if (clears) null else verse.key
    }
    fun bookmark(verse: Verse) = session.addBookmark("${quran.surahTitle(verse.key.surah)} — الآية ${verse.key.ayah}", verse.key, verse.page)
    /** This page's surah by the reciter playing now or chosen last; before any listening, the recitations open to choose one. */
    fun listen() {
        val surah = verses.first().key.surah
        val playing = app.listening.currentTrack
        if (playing?.surah == surah) { if (!app.listening.isPlaying) app.listening.togglePause(); return }
        val reciter = playing?.reciter ?: app.prefs.reciter.value.takeIf { app.prefs.recitationPosition.value.isNotEmpty() }
        val recitation = reciter?.let(Reciter::of)?.let { app.library.audio.track(it, surah) }
        if (recitation != null) app.listening.play(recitation) else router.push(Screen.Recitations())
    }

    LaunchedEffect(Unit) {
        val focused = verses.firstOrNull { it.key == state.focus }
        save(focused ?: verses.first())
        if (focused == null) return@LaunchedEffect
        val at = snapshotFlow { spot.takeIf { controlsHeight > 0 && state.scroll.viewportSize > 0 } }.first { it != null }!!
        // From the block's start when the whole verse then shows, or else from the verse itself.
        state.scroll.scrollTo((if (at.bottom - at.block <= state.scroll.viewportSize - controlsHeight) at.block else at.top).roundToInt())
    }
    val activity = LocalActivity.current
    if (look.isDark && activity != null) DisposableEffect(activity) {
        // The page is cream at night too, so the clock and battery above it must be dark.
        val bars = WindowCompat.getInsetsController(activity.window, activity.window.decorView)
        bars.isAppearanceLightStatusBars = true
        onDispose { bars.isAppearanceLightStatusBars = false }
    }

    // D31: paper in every look, slightly dimmed at night.
    WaqarTheme(Look.LIGHT) {
        Column(Modifier.fillMaxSize().background(paper).drawWithContent { drawContent(); if (look.isDark) drawRect(Color.Black.copy(alpha = 0.06f)) }) {
            Bar(quran, state.page, verses, opened.isTabHome, session.isBookmarked(verses.first().key),
                onTitle = { showsScrubber = !showsScrubber }, onBookmark = { bookmark(verses.first()) })
            Box(Modifier.weight(1f)) {
                Column(
                    Modifier.fillMaxSize().pageSwipe { go(state.page + it) }.verticalScroll(state.scroll).onGloballyPositioned { content = it }
                        .padding(start = 10.dp, end = 10.dp, top = 6.dp, bottom = 16.dp + with(LocalDensity.current) { controlsHeight.toDp() }),
                ) {
                    Sheet(quran, state.page, verses) {
                        for (block in blocks) BlockView(quran, block, state.focus, fontScale,
                            onFocusPlaced = { column, paragraph, top, bottom ->
                                content?.takeIf { it.isAttached }?.let { page ->
                                    fun y(place: LayoutCoordinates, inside: Float) = page.localPositionOf(place, Offset(0f, inside)).y
                                    spot = Spot(y(column, 0f), y(paragraph, top), y(paragraph, bottom))
                                }
                            },
                            onTap = { select(it, toggles = true) }, onLongPress = { select(it, toggles = false) })
                    }
                }
                // The controls float over the paper; the last lines still scroll clear of them.
                Column(
                    Modifier.align(Alignment.BottomCenter).fillMaxWidth().onSizeChanged { controlsHeight = it.height }
                        .padding(start = 12.dp, end = 12.dp, top = 8.dp, bottom = 6.dp),
                    Arrangement.spacedBy(10.dp), Alignment.End,
                ) {
                    AnimatedContent(actionVerse, contentKey = { it != null }, label = "verse",
                        transitionSpec = { (slideInVertically(tween(180)) { it } + fadeIn(tween(180))) togetherWith (slideOutVertically(tween(180)) { it } + fadeOut(tween(180))) },
                    ) { verse ->
                        if (verse != null) VerseActions(quran, verse, isCopied,
                            onSave = { save(verse); actionVerse = null },
                            onBookmark = { bookmark(verse); actionVerse = null },
                            onListen = { router.push(Screen.Recitations()) },
                            onCopy = {
                                val text = "${verse.uthmani} [${quran.surahTitle(verse.key.surah)}: ${verse.key.ayah}]"
                                app.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("آية", text))
                                isCopied = true
                            })
                    }
                    AnimatedVisibility(showsScrubber, enter = slideInVertically(tween(200)) { it } + fadeIn(tween(200)), exit = slideOutVertically(tween(200)) { it } + fadeOut(tween(200))) {
                        Scrubber(state.page, ::go)
                    }
                    Capsule(session.isKhatmaConfirmed(state.page), fontScale, onListen = ::listen, onConfirm = { asksKhatma = true },
                        onSearch = { router.push(Screen.QuranSearch) }, onSize = { app.prefs.readerFontScale.value = it.toString() })
                }
            }
        }
    }
    if (asksKhatma) KhatmaDialog(session, state.page) { asksKhatma = false }
}

/** Like turning a leaf: +1 for a drag to the right, -1 to the left. Only a clearly sideways drag counts. */
private fun Modifier.pageSwipe(onTurn: (Int) -> Unit): Modifier = pointerInput(Unit) {
    awaitEachGesture {
        val down = awaitFirstDown(requireUnconsumed = false)
        val drag = awaitHorizontalTouchSlopOrCancellation(down.id) { change, _ -> change.consume() } ?: return@awaitEachGesture
        var end = drag.position
        if (!horizontalDrag(drag.id) { end = it.position; it.consume() }) return@awaitEachGesture
        val (x, y) = end - down.position
        if (abs(x) > 60.dp.toPx() && abs(x) > abs(y) * 1.5f) onTurn(if (x > 0) 1 else -1)
    }
}

private fun QuranStore.namesOn(verses: List<Verse>): List<String> = verses.map { it.key.surah }.distinct().map(::surahTitle)

/** One line that shrinks to fit before it is cut: three surah names and the page number share a title on page 604. */
@Composable
private fun FittedText(text: String, style: TextStyle, color: Color, modifier: Modifier = Modifier) =
    BasicText(text, modifier, style.copy(color = color, lineHeight = 1.65.em), maxLines = 1, overflow = TextOverflow.Ellipsis,
        autoSize = TextAutoSize.StepBased(minFontSize = style.fontSize * 0.4f, maxFontSize = style.fontSize, stepSize = 0.5.sp))

/** The title carries the page number and opens the page slider (D123). */
@Composable
private fun Bar(quran: QuranStore, page: Int, verses: List<Verse>, isTabHome: Boolean, isBookmarked: Boolean, onTitle: () -> Unit, onBookmark: () -> Unit) {
    val router = LocalRouter.current
    val names = quran.namesOn(verses)
    Row(Modifier.fillMaxWidth().statusBarsPadding().heightIn(min = 52.dp).padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
        IconButton({ router.back() }) {
            // Opened by the tab itself, there is nothing to go back to: the button leads to the Quran menu (D21).
            if (isTabHome) Icon(Icons.AutoMirrored.Rounded.FormatListBulleted, "قائمة المصحف", tint = forest)
            else Icon(Icons.AutoMirrored.Rounded.ArrowBack, "رجوع", tint = forest)
        }
        Column(
            Modifier.weight(1f).clip(RoundedCornerShape(10.dp)).clickable(onClickLabel = "يفتح شريط الانتقال إلى صفحة", onClick = onTitle)
                .semantics { contentDescription = "الصفحة $page، ${names.joinToString(" و")}" }.padding(horizontal = 4.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            FittedText(names.joinToString(" · ") + " · $page", Type.headline, paperInk, Modifier.clearAndSetSemantics {})
            Text("الجزء ${quran.juzForPage(page)}", Modifier.clearAndSetSemantics {}, style = Type.caption, color = paperMuted)
        }
        IconButton(onBookmark) {
            Icon(if (isBookmarked) Icons.Rounded.Bookmark else Icons.Rounded.BookmarkBorder, "إضافة علامة مرجعية لهذه الصفحة", tint = forest)
        }
    }
}

/** A green cover with a gold-ruled paper page inside; the bands carry the surah, the page and the juz. */
@Composable
private fun Sheet(quran: QuranStore, page: Int, verses: List<Verse>, content: @Composable () -> Unit) {
    val shape = RoundedCornerShape(12.dp)
    val shadow = deep.copy(alpha = 0.5f)
    Column(Modifier.fillMaxWidth().shadow(8.dp, shape, ambientColor = shadow, spotColor = shadow).background(cover, shape).padding(6.dp)) {
        Row(Modifier.fillMaxWidth().padding(start = 8.dp, end = 8.dp, top = 3.dp, bottom = 8.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            val style = Type.footnote.semibold()
            FittedText(quran.namesOn(verses).joinToString(" · "), style, goldLight, Modifier.weight(1f, fill = false))
            Diamond(Modifier.padding(horizontal = 12.dp))
            Text("الصفحة $page · الجزء ${quran.juzForPage(page)}", style = style, color = goldLight, maxLines = 1)
        }
        val paperShape = RoundedCornerShape(7.dp)
        Column(
            Modifier.fillMaxWidth().background(paper, paperShape).border(1.5.dp, goldDot, paperShape)
                .padding(4.dp).border(1.dp, paperEdge, RoundedCornerShape(4.dp)).padding(10.dp),
            Arrangement.spacedBy(10.dp),
        ) { content() }
        Row(Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 3.dp).clearAndSetSemantics {}, Arrangement.spacedBy(12.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) {
            Diamond()
            Text("$page", style = Type.time(15), color = goldLight)
            Diamond()
        }
    }
}

@Composable
private fun Diamond(modifier: Modifier = Modifier) = Box(modifier.size(7.dp).rotate(45f).background(goldLight))

@Composable
private fun BlockView(
    quran: QuranStore, block: MushafBlock, focus: VerseKey?, fontScale: Float,
    onFocusPlaced: (column: LayoutCoordinates, paragraph: LayoutCoordinates, top: Float, bottom: Float) -> Unit,
    onTap: (Verse) -> Unit, onLongPress: (Verse) -> Unit,
) {
    val first = block.verses.first().key
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp)) {
        block.heading?.let { SurahHeading(quran, it) }
        MushafParagraph(block, focus, fontScale, "${quran.surahTitle(first.surah)}، الآيات ${first.ayah} إلى ${block.verses.last().key.ayah}",
            onFocusPlaced = { paragraph, top, bottom -> paragraph.parentLayoutCoordinates?.let { onFocusPlaced(it, paragraph, top, bottom) } },
            onTap = onTap, onLongPress = onLongPress)
    }
}

@Composable
private fun SurahHeading(quran: QuranStore, surah: Int) = Column(Modifier.fillMaxWidth().padding(top = 2.dp), Arrangement.spacedBy(8.dp)) {
    val style = mushafStyle(24f).copy(textAlign = TextAlign.Center)
    Box(Modifier.fillMaxWidth().background(hex(0xF3EAD0), SurahPlaque).border(1.5.dp, gold, SurahPlaque).padding(4.dp).border(0.8.dp, forest.copy(alpha = 0.8f), SurahPlaque).padding(horizontal = 11.dp, vertical = 5.dp)) {
        val dot = Modifier.size(7.dp).background(goldDot, CircleShape)
        Box(Modifier.align(Alignment.CenterStart).then(dot))
        Text(quran.surahTitle(surah), Modifier.fillMaxWidth().padding(horizontal = 19.dp).semantics { heading() }, style = style, color = forest)
        Box(Modifier.align(Alignment.CenterEnd).then(dot))
    }
    if (quran.showsBasmalaBefore(surah)) Text(quran.basmala, Modifier.fillMaxWidth().semantics { contentDescription = "بسم الله الرحمن الرحيم" }, style = style, color = paperInk)
}

/** Listen, «أتممت», and «⋯» for search and the text size (D123). */
@Composable
private fun Capsule(isConfirmed: Boolean, fontScale: Float, onListen: () -> Unit, onConfirm: () -> Unit, onSearch: () -> Unit, onSize: (Float) -> Unit) = Row(
    Modifier.shadow(10.dp, CircleShape, ambientColor = shade, spotColor = shade)
        .background(card, CircleShape).border(1.dp, paperEdge, CircleShape).padding(2.dp),
    Arrangement.spacedBy(2.dp), Alignment.CenterVertically,
) {
    IconButton(onListen) { Icon(Icons.Rounded.Headphones, "استماع لسورة هذه الصفحة", tint = forest) }
    IconButton(onConfirm, Modifier.semantics { if (isConfirmed) stateDescription = "اضغط للتراجع عن التأكيد" }) {
        val mark = Modifier.size(28.dp)
        Box(if (isConfirmed) mark.background(Brush.linearGradient(listOf(hex(0x3F8A63), deep)), CircleShape) else mark.border(1.8.dp, forest, CircleShape), Alignment.Center) {
            Icon(Icons.Rounded.Check, if (isConfirmed) "الصفحة مؤكدة في الختمة" else "تأكيد إتمام قراءة هذه الصفحة", Modifier.size(18.dp), tint = if (isConfirmed) Color.White else forest)
        }
    }
    Box {
        var isOpen by remember { mutableStateOf(false) }
        IconButton({ isOpen = true }) {
            Box(Modifier.size(40.dp).background(track, CircleShape), Alignment.Center) { Icon(Icons.Rounded.MoreHoriz, "أدوات أخرى", tint = forest) }
        }
        DropdownMenu(isOpen, { isOpen = false }, containerColor = card) {
            DropdownMenuItem({ Text("بحث", style = Type.body, color = paperInk) }, { isOpen = false; onSearch() }, leadingIcon = { Icon(Icons.Rounded.Search, null, tint = forest) })
            HorizontalDivider(color = paperEdge)
            Text("حجم الخط", Modifier.padding(start = 12.dp, end = 12.dp, top = 10.dp, bottom = 2.dp).semantics { heading() }, style = Type.footnote.semibold(), color = paperMuted)
            for ((title, scale) in sizes) DropdownMenuItem({ Text(title, style = Type.body, color = paperInk) }, { isOpen = false; onSize(scale) },
                Modifier.semantics { if (scale == fontScale) stateDescription = "محدد" },
                leadingIcon = { if (scale == fontScale) Icon(Icons.Rounded.Check, null, tint = forest) })
        }
    }
}

@Composable
private fun VerseActions(quran: QuranStore, verse: Verse, isCopied: Boolean, onSave: () -> Unit, onBookmark: () -> Unit, onListen: () -> Unit, onCopy: () -> Unit) {
    val shape = RoundedCornerShape(18.dp)
    Column(Modifier.fillMaxWidth().shadow(8.dp, shape, ambientColor = deep, spotColor = deep).background(deep, shape).padding(horizontal = 6.dp, vertical = 8.dp),
        Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
        Text("${quran.surahTitle(verse.key.surah)} — الآية ${verse.key.ayah}", style = Type.caption.semibold(), color = goldLight)
        Row(Modifier.fillMaxWidth()) {
            Action("حفظ الموضع", Icons.Rounded.PinDrop, onSave)
            Action("علامة", Icons.Rounded.BookmarkBorder, onBookmark)
            Action("استماع", Icons.Rounded.Headphones, onListen)
            Action(if (isCopied) "نُسخت" else "نسخ", if (isCopied) Icons.Rounded.Check else Icons.Rounded.ContentCopy, onCopy)
        }
    }
}

@Composable
private fun RowScope.Action(title: String, icon: ImageVector, onClick: () -> Unit) = Column(
    Modifier.weight(1f).clip(RoundedCornerShape(12.dp)).clickable(role = Role.Button, onClick = onClick).heightIn(min = 48.dp).padding(vertical = 3.dp),
    Arrangement.spacedBy(3.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
) {
    Icon(icon, null, Modifier.size(20.dp), tint = cream)
    FittedText(title, Type.caption2.semibold(), cream)
}

/** A slider over the 604 pages, from right to left; the page changes when the finger lifts. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Scrubber(page: Int, onPage: (Int) -> Unit) {
    var value by remember(page) { mutableFloatStateOf(page.toFloat()) }
    val open by rememberUpdatedState(onPage)
    val target = value.roundToInt()
    val shape = RoundedCornerShape(18.dp)
    Row(
        Modifier.fillMaxWidth().shadow(8.dp, shape, ambientColor = shade, spotColor = shade)
            .background(card, shape).border(1.dp, paperEdge, shape).padding(horizontal = 14.dp, vertical = 4.dp),
        Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
    ) {
        Slider(value, { value = it }, Modifier.weight(1f).semantics { contentDescription = "الانتقال إلى صفحة"; stateDescription = "الصفحة $target" },
            valueRange = 1f..604f, onValueChangeFinished = { open(value.roundToInt()) },
            thumb = { Box(Modifier.size(22.dp).background(gold, CircleShape)) },
            track = {
                SliderDefaults.Track(it, Modifier.height(4.dp), colors = SliderDefaults.colors(activeTrackColor = gold, inactiveTrackColor = track),
                    drawStopIndicator = null, thumbTrackGapSize = 0.dp)
            })
        Text("$target / 604", Modifier.widthIn(min = 62.dp).clearAndSetSemantics {}, style = Type.time(13).copy(textAlign = TextAlign.Center), color = paperMuted)
    }
}
