package com.saudux.waqar.ui.quran

import android.content.ClipData
import android.content.ClipboardManager
import android.view.accessibility.AccessibilityManager
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.tween
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.outlined.ArrowCircleDown
import androidx.compose.material.icons.rounded.Bookmark
import androidx.compose.material.icons.rounded.BookmarkBorder
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.CheckCircleOutline
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Translate
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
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
import com.saudux.waqar.core.MushafSheet
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.PanelNumbers
import com.saudux.waqar.core.PrintedMushaf
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.ReaderMushaf
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.Verse
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.MushafFonts
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.WaqarPage
import com.saudux.waqar.ui.ownHex
import com.saudux.waqar.ui.more.motionAllowed
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private val shade = ownHex(0x4B3620).copy(alpha = 0.45f)
/** D253: the two mushafs, in the menu's order. */
private val mushafs get() = listOf(ReaderMushaf.MADINAH to tr("مصحف المدينة"), ReaderMushaf.ADJUSTABLE to tr("مصحف بخط متغيّر"))
private val sizes get() = listOf(tr("صغير") to 0.88f, tr("متوسط") to 1f, tr("كبير") to 1.15f, tr("أكبر") to 1.3f)

/** What is on screen and the marked verse. */
private class Reading(at: Leaf, focus: VerseKey?) {
    var at by mutableStateOf(at)
    var focus by mutableStateOf(focus)
    /** How the pages are moving (D296). */
    val roll = PageRoll()
}

/**
 * The mushaf, page by page, from the official KFGQPC Hafs text (D53, D123, D212). The whole page is on the screen and
 * the controls come with a tap. The page follows the finger, or a tap on its edge turns it: the next page comes from the left, and
 * the lines above and below a page move with it (D296). In «مصحف بخط متغيّر»
 * the lines follow the screen. In «مصحف المدينة» (D261) a page is the 1421H print's fifteen lines once its font is on
 * the phone, and until then the Hafs page as before.
 */
@Composable
fun ReaderScreen(page: Int, focus: VerseKey?, isTabHome: Boolean) {
    val quran = LocalContext.current.waqar.library.quran
    if (quran == null) { WaqarPage(tr("القرآن الكريم")) { MissingMushaf() }; return }
    // D256: the page follows the look (cream by day, the look's own page at night), and so do the clock and battery above it.
    BoxWithConstraints(Modifier.fillMaxSize().background(ReaderInk.current.page).statusBarsPadding()) {
        Mushaf(quran, Screen.Reader(page, focus, isTabHome), maxWidth.value, maxHeight.value)
    }
}

@Composable
private fun Mushaf(quran: QuranStore, opened: Screen.Reader, width: Float, height: Float) {
    val context = LocalContext.current
    val app = context.waqar
    val session = app.session
    val router = LocalRouter.current
    val scope = rememberCoroutineScope()
    val state = rememberSaveable(saver = Saver(
        // Kept while other pages are open above this one. Once it is closed nothing is kept, so opening
        // the same bookmark again shows the bookmark's page, not the last page turned to.
        save = { s ->
            if (WaqarTab.entries.none { opened in router.stack(it) }) null
            else listOf(s.at.page, s.at.start, s.focus?.surah ?: 0, s.focus?.ayah ?: 0)
        },
        restore = { (page, start, surah, ayah) -> Reading(Leaf(page, start), if (surah > 0) VerseKey(surah, ayah) else null) },
    )) {
        val page = opened.page.coerceIn(1, 604)
        val focus = opened.focus?.takeIf { quran.verse(it)?.page == page }
        Reading(Leaf(page, if (focus == null) 0 else MushafSheet.startOf(focus, quran.page(page))), focus)
    }
    val fontScale = app.prefs.readerFontScale.value.toFloatOrNull() ?: 1f
    // The page is fitted to the screen, so the phone's own text size only counts when it is set for weak sight.
    val phoneScale = LocalDensity.current.fontScale.let { if (it >= 1.5f) it else 1f }
    // D253: in the Madinah mushaf neither size counts, so a page is one screen; the chosen size is kept for the other mushaf.
    val mushaf = ReaderMushaf.of(app.prefs.readerMushaf.value)
    val scale = mushaf.scale(fontScale, phoneScale)
    val ink = remember { MushafInk(WaqarFonts.mushafFace()) }
    /** File 104 ٣: the button shows only while the panel's `tajweed_button` is true; the colours draw only then. */
    val tajweedOffered = Tajweed.isOffered(RemoteConfig.config)
    var hasTajweed by remember { mutableStateOf(false) }
    LaunchedEffect(tajweedOffered) { if (tajweedOffered) { withContext(Dispatchers.IO) { Tajweed.load(app) }; hasTajweed = true } }
    val tajweedShows = tajweedOffered && hasTajweed && app.prefs.readerTajweed.value
    // D261: «مصحف المدينة» is the 1421H print wherever a page has its font; the other mushaf never uses it, nor do the
    // tajweed colours (D273): the print has one glyph for a whole word.
    val print = remember(mushaf, tajweedShows) { app.library.printed?.takeIf { mushaf == ReaderMushaf.MADINAH && !tajweedShows }?.let { PrintedSource(it, app.mushafFonts) } }
    // A leaf is a page and a word on it, so the same words stay in view when the size or the mushaf changes.
    // D299: with the colours the page keeps the print's lines, its size and its words' places.
    val lines = remember(mushaf, tajweedShows) { app.library.printed?.takeIf { mushaf == ReaderMushaf.MADINAH && tajweedShows }?.let { PrintedSource(it, app.mushafFonts) } }
    val pages = remember(width, height, scale, print, lines) { MushafPages(quran, ink, width, height, scale, print, lines) }
    val page = state.at.page
    LaunchedEffect(page, print, lines) { (print ?: lines)?.fonts?.want(page) }
    /** A quiet word while the open page's font is on its way; a failure says nothing, and the Hafs page stays. */
    val fetchesFont = print != null && page in print.fonts.loading && pages.printInk(page) == null
    val verses = remember(page) { quran.page(page) }
    var actionVerse by remember { mutableStateOf<Verse?>(null) }
    /** Where the verse was touched, in dp: its tools come out around it. */
    var finger by remember { mutableStateOf(Offset.Zero) }
    /** The tool just used, and how many were, so that each one is seen for its own moment. */
    var done by remember { mutableStateOf<VerseTool?>(null) }
    var uses by remember { mutableIntStateOf(0) }
    var showsControls by remember { mutableStateOf(true) }
    var showsScrubber by remember { mutableStateOf(false) }
    var showsMenu by remember { mutableStateOf(false) }
    var asksKhatma by remember { mutableStateOf(false) }
    /** D234: read as the mushaf opens, so the first verse touched already has its meaning. */
    val meanings = rememberMeanings()
    /** D281: the verse whose tafsir card is open, from «التفسير»; it stays marked. */
    var tafsirVerse by remember { mutableStateOf<Verse?>(null) }
    var tajweedToast by remember { mutableStateOf("") }
    /** Each toast counts, so a quick second tap keeps the new one up for its own moment. */
    var tajweedToasts by remember { mutableIntStateOf(0) }
    var showsTajweedToast by remember { mutableStateOf(false) }

    // Opening a page says where the reader is; it never counts for the khatma.
    fun save(verse: Verse) = session.saveReadingPosition(verse.key, verse.page)
    fun go(target: Leaf) {
        if (target == state.at) return
        state.at = target
        state.focus = null
        actionVerse = null
        tafsirVerse = null
        quran.verse(pages.screen(target).firstVerse)?.let(::save)
    }
    fun hideControls() { showsControls = false; showsScrubber = false }
    /** Opens the page on that side, when there is one: from where the finger left it, it comes to rest in its place. */
    fun settle(step: Int, speed: Float) {
        val roll = state.roll
        val target = if (step == 0) null else pages.beside(state.at, forward = step > 0)
        if (target != null) { roll.moved -= step; go(target); hideControls() }
        roll.settling?.cancel()
        if (!motionAllowed) { roll.moved = 0f; return }
        roll.settling = scope.launch { animate(roll.moved, 0f, speed, PageTurning.settling) { value, _ -> roll.moved = value } }
    }
    fun putAway() { actionVerse = null; tafsirVerse = null; state.focus = null }
    /** A tap on an edge turns one page by itself; with the tafsir open, it is a tap beside the card. */
    fun flip(forward: Boolean) { if (tafsirVerse != null) putAway() else if (!state.roll.isMoving) settle(if (forward) 1 else -1, 0f) }
    fun select(key: VerseKey, at: Offset) {
        val verse = verses.firstOrNull { it.key == key } ?: return
        done = null
        finger = at
        // With the tafsir open, another verse has its own tafsir on the card.
        if (tafsirVerse != null) tafsirVerse = verse else actionVerse = verse
        state.focus = key
        // The circles need the room, and the page stays in view around them.
        hideControls()
    }
    /** A verse opens its tools; the same verse again, or beside the text, puts everything away. */
    fun tap(key: VerseKey?, at: Offset) {
        if (key != null && key != (tafsirVerse ?: actionVerse)?.key) return select(key, at)
        if (actionVerse != null || tafsirVerse != null) putAway()
        else if (showsControls) hideControls() else showsControls = true
    }
    fun bookmark(verse: Verse) = session.toggleBookmark("${quran.surah(verse.key.surah)?.mushafTitle} — الآية ${verse.key.ayah}", verse.key, verse.page)
    fun use(tool: VerseTool, verse: Verse) {
        // The circles of a verse that was left are still fading away.
        if (verse != actionVerse) return
        when (tool) {
            VerseTool.SAVE -> save(verse)
            VerseTool.BOOKMARK -> bookmark(verse)
            VerseTool.TAFSIR -> { actionVerse = null; tafsirVerse = verse; return }
            VerseTool.LISTEN -> { putAway(); router.push(Screen.Recitations()); return }
            VerseTool.COPY -> {
                val text = "${verse.uthmani} [${quran.surah(verse.key.surah)?.mushafTitle}: ${verse.key.ayah}]"
                app.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText(tr("آية"), text))
            }
        }
        done = tool
        uses++
    }
    /** This page's surah by the reciter playing now or chosen last; before any listening, the recitations open to choose one. */
    fun listen() {
        val surah = verses.first().key.surah
        val playing = app.listening.currentTrack
        if (playing?.surah == surah) { if (!app.listening.isPlaying) app.listening.togglePause(); return }
        val reciter = playing?.reciter ?: app.listening.resume?.reciterKey
        val recitation = reciter?.let(Reciter::of)?.let { app.library.audio.track(it, surah) }
        if (recitation != null) app.listening.play(recitation) else router.push(Screen.Recitations())
    }

    fun showTajweedToast(text: String) { tajweedToast = text; tajweedToasts++ }
    /** One tap on, one tap off. */
    fun toggleTajweed() {
        val chosen = app.prefs.readerTajweed
        chosen.value = !chosen.value
        showTajweedToast(if (chosen.value) tr("ألوان التجويد مفعّلة") else tr("عاد المصحف العادي"))
    }

    LaunchedEffect(Unit) {
        save(verses.firstOrNull { it.key == state.focus } ?: quran.verse(pages.screen(state.at).firstVerse)!!)
        // Seen once when the mushaf opens, then the page is alone.
        delay((PanelNumbers.of(PanelNumbers.Number.CONTROLS_SECONDS) * 1000).toLong())
        if (!showsScrubber && !showsMenu) hideControls()
    }
    LaunchedEffect(tajweedToasts) {
        if (tajweedToasts == 0) return@LaunchedEffect
        showsTajweedToast = true
        delay(1600)
        showsTajweedToast = false
    }
    LaunchedEffect(actionVerse, done, uses) {
        if (done == null || actionVerse == null) return@LaunchedEffect
        delay(1100)
        putAway()
    }
    // A screen reader cannot look for hidden buttons.
    val explores = remember { context.getSystemService(AccessibilityManager::class.java).isTouchExplorationEnabled }
    val areControlsShown = showsControls || explores

    val roll = state.roll
    val gap = with(LocalDensity.current) { PageTurning.GAP.dp.toPx() }
    /** Where the pages were when the finger took them. */
    var held by remember { mutableFloatStateOf(0f) }
    // The gesture outlives the pages it began with: another size or mushaf lays them out again.
    val settles by rememberUpdatedState<(Int, Float) -> Unit> { step, speed -> settle(step, speed) }
    val beside by rememberUpdatedState<(Boolean) -> Leaf?> { forward -> pages.beside(state.at, forward) }
    Box(Modifier.fillMaxSize().clipToBounds().pagePull(
        onTouch = {
            val caught = roll.isMoving
            roll.settling?.cancel()
            held = if (roll.moved != 0f && beside(roll.moved > 0) == null) PageTurning.taken(roll.moved) else roll.moved
            caught
        },
        onStart = { hideControls() },
        onDrag = { way, wide ->
            val moved = held + way / (wide + gap)
            roll.moved = if (moved != 0f && beside(moved > 0) == null) PageTurning.give(moved) else moved
        },
        onEnd = { speed, wide -> settles(PageTurning.target(roll.moved, speed / wide), speed / (wide + gap)) },
    )) {
        // The pages on each side are ready before they are needed; the two beyond them are for a quick second pull.
        val near = remember(pages, state.at) {
            fun side(forward: Boolean) = generateSequence(state.at) { pages.beside(it, forward) }.drop(1).take(2).toList()
            side(true).mapIndexed { index, leaf -> leaf to index + 1 } + (state.at to 0) + side(false).mapIndexed { index, leaf -> leaf to -index - 1 }
        }
        // Known by its place, the page that comes in stays as it is once it has arrived.
        for ((leaf, place) in near) key(leaf) {
            val isCurrent = place == 0
            Box(
                Modifier.fillMaxSize().graphicsLayer { translationX = (roll.moved - place) * (size.width + gap) }
                    .then(if (isCurrent) Modifier else Modifier.clearAndSetSemantics {}),
            ) {
                MushafPageView(pages, leaf, state.focus.takeIf { isCurrent }, colours = ReaderInk.current, tajweed = tajweedShows, onTap = { key, at -> tap(key, at) }, onLongPress = { key, at -> select(key, at) })
                PageHead(quran, leaf.page, fetchesFont && isCurrent, Modifier.then(if (areControlsShown) Modifier.clearAndSetSemantics {} else Modifier.clickable(
                    remember { MutableInteractionSource() }, indication = null, onClickLabel = tr("يُظهر الأدوات")) { tap(null, Offset.Zero) }))
                PageFoot(pages.label(leaf), isShown = !areControlsShown)
            }
        }
        if (near.any { it.second > 0 }) EdgeArea(true, Modifier.matchParentSize()) { flip(true) }
        if (near.any { it.second < 0 }) EdgeArea(false, Modifier.matchParentSize()) { flip(false) }
    }
    Box(Modifier.fillMaxSize()) {
        Column(Modifier.fillMaxWidth()) {
            AnimatedVisibility(areControlsShown, enter = slideInVertically(tween(220)) { -it } + fadeIn(tween(220)), exit = slideOutVertically(tween(220)) { -it } + fadeOut(tween(220))) {
                Bar(quran, page, verses, opened.isTabHome, session.isBookmarked(verses.first().key),
                    onTitle = { showsScrubber = !showsScrubber }, onBookmark = { bookmark(verses.first()) },
                    tajweed = if (tajweedOffered) tajweedShows else null, onTajweed = { toggleTajweed() })
            }
        }
        Column(Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(start = 12.dp, end = 12.dp, top = 8.dp), horizontalAlignment = Alignment.End) {
            AnimatedVisibility(showsScrubber, enter = slideInVertically(tween(200)) { it } + fadeIn(tween(200)), exit = slideOutVertically(tween(200)) { it } + fadeOut(tween(200))) {
                Scrubber(page) { roll.settling?.cancel(); roll.moved = 0f; go(Leaf(it)) }
            }
            AnimatedVisibility(areControlsShown, Modifier.padding(top = 10.dp), enter = slideInVertically(tween(220)) { it } + fadeIn(tween(220)), exit = slideOutVertically(tween(220)) { it } + fadeOut(tween(220))) {
                Capsule(session.isKhatmaConfirmed(page), mushaf, print?.fonts, fontScale, showsMenu, { showsMenu = it }, onListen = { listen() }, onConfirm = { asksKhatma = true },
                    onSearch = { router.push(Screen.QuranSearch) }, onMeanings = { router.push(Screen.MeaningLanguages) }, onMushaf = { app.prefs.readerMushaf.value = it.key }, onSize = { app.prefs.readerFontScale.value = it.toString() })
            }
        }
        // The tajweed toast, above the buttons.
        AnimatedVisibility(showsTajweedToast, Modifier.align(Alignment.BottomCenter).padding(start = 20.dp, end = 20.dp, bottom = (MushafPages.BAND + 72).dp),
            enter = slideInVertically(tween(300)) { it } + fadeIn(tween(250)), exit = slideOutVertically(tween(300)) { it } + fadeOut(tween(250))) {
            TajweedToast(tajweedToast)
        }
    }
    AnimatedContent(actionVerse?.let { it to finger }, label = "verse", transitionSpec = { EnterTransition.None togetherWith fadeOut(tween(140)) }) { touched ->
        if (touched == null) return@AnimatedContent
        val (verse, at) = touched
        VerseMeaningCard(verse, meanings, at.y, height)
        VerseRing(at, width, height, session.isBookmarked(verse.key), done.takeIf { verse == actionVerse }) { use(it, verse) }
    }
    BackHandler(tafsirVerse != null) { putAway() }
    tafsirVerse?.let { verse ->
        val box = remember(pages, state.at, verse) { pages.verseBox(state.at, verse.key) } ?: return@let
        TafsirCard(verse, box, finger.x, height) { putAway() }
    }
    if (asksKhatma) KhatmaDialog(session, page) { asksKhatma = false }
}

/** The line above the page: the surah and the juz, as in a printed mushaf. A tap on it shows the controls. */
@Composable
private fun PageHead(quran: QuranStore, page: Int, fetchesFont: Boolean, modifier: Modifier) {
    val names = remember(page) { quran.namesOn(quran.page(page)) }
    val colours = ReaderInk.current
    Row(
        Modifier.fillMaxWidth().height(MushafPages.BAND.dp).then(modifier).semantics(mergeDescendants = true) { contentDescription = tr("الصفحة {}، {}", page, names.joinToString(tr(" و"))) }.padding(horizontal = 20.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        FittedText(names.joinToString(" · "), surahNameStyle(15f), colours.accent, Modifier.weight(1f).clearAndSetSemantics {})
        if (fetchesFont) FittedText(tr("يُنزّل خط الصفحة…"), Type.caption2, colours.muted, Modifier.clearAndSetSemantics {})
        FittedText(tr("الجزء {}", quran.juzForPage(page)), Type.footnote.semibold(), colours.muted, Modifier.clearAndSetSemantics {})
    }
}

private fun QuranStore.namesOn(verses: List<Verse>): List<String> = verses.map { it.key.surah }.distinct().map(::surahTitle)

/** One line that shrinks to fit before it is cut: three surah names and the page number share a title on page 604. */
@Composable
internal fun FittedText(text: String, style: TextStyle, color: Color, modifier: Modifier = Modifier) =
    BasicText(text, modifier, style.copy(color = color, lineHeight = 1.65.em), maxLines = 1, overflow = TextOverflow.Ellipsis,
        autoSize = TextAutoSize.StepBased(minFontSize = style.fontSize * 0.4f, maxFontSize = style.fontSize, stepSize = 0.5.sp))

/** The title carries the page number and opens the page slider (D123). */
@Composable
private fun Bar(
    quran: QuranStore, page: Int, verses: List<Verse>, isTabHome: Boolean, isBookmarked: Boolean, onTitle: () -> Unit, onBookmark: () -> Unit,
    /** File 104 ٣: null hides the tajweed button; else whether the colours are on. */
    tajweed: Boolean?, onTajweed: () -> Unit,
) {
    val router = LocalRouter.current
    val names = quran.namesOn(verses)
    val colours = ReaderInk.current
    val forest = colours.accent
    // The page fades out under the bar.
    Row(Modifier.fillMaxWidth().background(Brush.verticalGradient(0.72f to colours.page, 1f to colours.page.copy(alpha = 0f))).heightIn(min = 52.dp).padding(start = 4.dp, end = 4.dp, bottom = 20.dp), verticalAlignment = Alignment.CenterVertically) {
        IconButton({ router.back() }) {
            // Opened by the tab itself, there is nothing to go back to: the button leads to the Quran menu (D21).
            if (isTabHome) Icon(Icons.AutoMirrored.Rounded.FormatListBulleted, tr("قائمة المصحف"), tint = forest)
            else Icon(Icons.AutoMirrored.Rounded.ArrowBack, tr("رجوع"), tint = forest)
        }
        Column(
            Modifier.weight(1f).clip(RoundedCornerShape(10.dp)).clickable(onClickLabel = tr("يفتح شريط الانتقال إلى صفحة"), onClick = onTitle)
                .semantics { contentDescription = tr("الصفحة {}، {}", page, names.joinToString(tr(" و"))) }.padding(horizontal = 4.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            FittedText(names.joinToString(" · ") + " · $page", Type.headline, colours.title, Modifier.clearAndSetSemantics {})
            Text(tr("الجزء {}", quran.juzForPage(page)), Modifier.clearAndSetSemantics {}, style = Type.caption, color = colours.muted)
        }
        IconButton(onBookmark) {
            Icon(if (isBookmarked) Icons.Rounded.Bookmark else Icons.Rounded.BookmarkBorder,
                if (isBookmarked) tr("إزالة العلامة المرجعية من هذه الصفحة") else tr("إضافة علامة مرجعية لهذه الصفحة"), tint = forest)
        }
        if (tajweed != null) TajweedButton(tajweed, onTajweed)
    }
}

/**
 * Listen, «أتممت», and «⋯» for search, the mushaf and, in the adjustable one, the text size (D123, D253); in the
 * Madinah one, [fonts] downloads or deletes the whole print (D261).
 */
@Composable
private fun Capsule(
    isConfirmed: Boolean, mushaf: ReaderMushaf, fonts: MushafFonts?, fontScale: Float, isOpen: Boolean, onMenu: (Boolean) -> Unit, onListen: () -> Unit, onConfirm: () -> Unit,
    onSearch: () -> Unit, onMeanings: () -> Unit, onMushaf: (ReaderMushaf) -> Unit, onSize: (Float) -> Unit,
) {
    val colours = ReaderInk.current
    val forest = colours.accent
    // «التلاوات» off on the panel takes the listening buttons of the mushaf with it (D267).
    val listens = RemoteConfig.config.allows(PanelFeatures.RECITATIONS) && PanelSettings.shows(PanelLook.Part.READER_LISTEN)
    Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        if (listens) NamedButton(tr("استماع"), Icons.Rounded.Headphones, tr("استماع لسورة هذه الصفحة"), colours.card, forest, onClick = onListen)
        NamedButton(tr("أتممت"), if (isConfirmed) Icons.Rounded.CheckCircle else Icons.Rounded.CheckCircleOutline,
            if (isConfirmed) tr("الصفحة مؤكدة في الختمة") else tr("تأكيد إتمام قراءة هذه الصفحة"), forest, colours.plaque,
            Modifier.then(if (isConfirmed) Modifier.border(1.5.dp, colours.gold, CircleShape).semantics { stateDescription = tr("اضغط للتراجع عن التأكيد") } else Modifier), onConfirm)
        Box {
            Box(Modifier.size(48.dp, BUTTON.dp).clip(CircleShape).background(colours.plaque).clickable(role = Role.Button) { onMenu(true) }, Alignment.Center) {
                Icon(Icons.Rounded.MoreHoriz, tr("أدوات أخرى"), tint = forest)
            }
            DropdownMenu(isOpen, { onMenu(false) }, containerColor = colours.card) {
                if (PanelSettings.shows(PanelLook.Part.READER_SEARCH)) {
                    DropdownMenuItem({ Text(tr("بحث"), style = Type.body, color = colours.title) }, { onMenu(false); onSearch() }, leadingIcon = { Icon(Icons.Rounded.Search, null, tint = forest) })
                    HorizontalDivider(color = colours.edge)
                }
                DropdownMenuItem({ Text(tr("لغة معاني القرآن"), style = Type.body, color = colours.title) }, { onMenu(false); onMeanings() }, leadingIcon = { Icon(Icons.Rounded.Translate, null, tint = forest) })
                HorizontalDivider(color = colours.edge)
                Text(tr("المصحف"), Modifier.padding(start = 12.dp, end = 12.dp, top = 10.dp, bottom = 2.dp).semantics { heading() }, style = Type.footnote.semibold(), color = colours.muted)
                for ((choice, title) in mushafs) DropdownMenuItem({ Text(title, style = Type.body, color = colours.title) }, { onMenu(false); onMushaf(choice) },
                    Modifier.testTag("reader-mushaf-${choice.key}").semantics { if (choice == mushaf) stateDescription = tr("محدد") },
                    leadingIcon = { if (choice == mushaf) Icon(Icons.Rounded.Check, null, tint = forest) })
                // D253: the Madinah mushaf has one size, so it has no sizes to choose from.
                if (mushaf != ReaderMushaf.ADJUSTABLE) {
                    if (fonts != null) { HorizontalDivider(color = colours.edge); WholePrint(fonts) }
                    return@DropdownMenu
                }
                HorizontalDivider(color = colours.edge)
                Text(tr("حجم الخط"), Modifier.padding(start = 12.dp, end = 12.dp, top = 10.dp, bottom = 2.dp).semantics { heading() }, style = Type.footnote.semibold(), color = colours.muted)
                for ((title, scale) in sizes) DropdownMenuItem({ Text(title, style = Type.body, color = colours.title) }, { onMenu(false); onSize(scale) },
                    Modifier.semantics { if (scale == fontScale) stateDescription = tr("محدد") },
                    leadingIcon = { if (scale == fontScale) Icon(Icons.Rounded.Check, null, tint = forest) })
            }
        }
    }
}

/** In dp: the buttons stand in the page number's place, clear of the last line (D297). */
private const val BUTTON = 36f

/** A button with its picture and its name; [spoken] is what a screen reader says. */
@Composable
private fun RowScope.NamedButton(title: String, icon: ImageVector, spoken: String, text: Color, fill: Color, modifier: Modifier = Modifier, onClick: () -> Unit) = Row(
    Modifier.weight(1f).height(BUTTON.dp).clip(CircleShape).background(fill).then(modifier).clickable(role = Role.Button, onClick = onClick)
        .semantics(mergeDescendants = true) { contentDescription = spoken }.padding(horizontal = 10.dp),
    Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
) {
    Icon(icon, null, Modifier.size(22.dp), tint = text)
    FittedText(title, Type.subheadline.semibold(), text, Modifier.clearAndSetSemantics {})
}

/** D261: the whole print on the phone at once, with its progress and a way to stop; then a way to free the room. */
@Composable
private fun WholePrint(fonts: MushafFonts) {
    val colours = ReaderInk.current
    val forest = colours.accent
    val whole = fonts.whole
    val megabytes = LocalContext.current.waqar.library.printFonts?.totalBytes?.let { (it / 1_000_000).toInt() } ?: 208
    when {
        whole != null -> {
            Column(Modifier.widthIn(min = 200.dp).padding(horizontal = 16.dp, vertical = 10.dp).semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(tr("تنزّل {} من {}", whole, PrintedMushaf.PAGES), style = Type.footnote, color = colours.title)
                LinearProgressIndicator({ whole / PrintedMushaf.PAGES.toFloat() }, Modifier.fillMaxWidth(), color = colours.gold, trackColor = colours.track)
            }
            DropdownMenuItem({ Text(tr("إلغاء"), style = Type.body, color = colours.title) }, { fonts.cancelAll() }, leadingIcon = { Icon(Icons.Rounded.Close, null, tint = forest) })
        }
        fonts.isComplete -> {
            Row(Modifier.widthIn(min = 200.dp).heightIn(min = 48.dp).padding(horizontal = 12.dp).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                Icon(Icons.Rounded.CheckCircle, null, tint = forest)
                Text(tr("المصحف كامل على الجوال"), style = Type.body, color = colours.title)
            }
            DropdownMenuItem({ Text(tr("حذف الخطوط"), style = Type.body, color = colours.title) }, { fonts.deleteAll() }, leadingIcon = { Icon(Icons.Rounded.DeleteOutline, null, tint = forest) })
        }
        else -> DropdownMenuItem({ Text(tr("تنزيل المصحف كاملًا ({} م.ب)", megabytes), style = Type.body, color = colours.title) }, { fonts.downloadAll() },
            Modifier.testTag("reader-print-download"), leadingIcon = { Icon(Icons.Outlined.ArrowCircleDown, null, tint = forest) })
    }
}

/** A slider over the 604 pages, from right to left; the page changes when the finger lifts. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Scrubber(page: Int, onPage: (Int) -> Unit) {
    var value by remember(page) { mutableFloatStateOf(page.toFloat()) }
    val open by rememberUpdatedState(onPage)
    val target = value.roundToInt()
    val shape = RoundedCornerShape(18.dp)
    val colours = ReaderInk.current
    val gold = colours.gold
    Row(
        Modifier.fillMaxWidth().shadow(8.dp, shape, ambientColor = shade, spotColor = shade)
            .background(colours.card, shape).border(1.dp, colours.edge, shape).padding(horizontal = 14.dp, vertical = 4.dp),
        Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
    ) {
        Slider(value, { value = it }, Modifier.weight(1f).semantics { contentDescription = tr("الانتقال إلى صفحة"); stateDescription = tr("الصفحة {}", target) },
            valueRange = 1f..604f, onValueChangeFinished = { open(value.roundToInt()) },
            thumb = { Box(Modifier.size(22.dp).background(gold, CircleShape)) },
            track = {
                SliderDefaults.Track(it, Modifier.height(4.dp), colors = SliderDefaults.colors(activeTrackColor = gold, inactiveTrackColor = colours.track),
                    drawStopIndicator = null, thumbTrackGapSize = 0.dp)
            })
        Text("$target / 604", Modifier.widthIn(min = 62.dp).clearAndSetSemantics {}, style = Type.time(13).copy(textAlign = TextAlign.Center), color = colours.muted)
    }
}
