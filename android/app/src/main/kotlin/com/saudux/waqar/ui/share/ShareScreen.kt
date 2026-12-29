package com.saudux.waqar.ui.share

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PageSize
import androidx.compose.foundation.pager.PagerDefaults
import androidx.compose.foundation.pager.PagerSnapDistance
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.TextFields
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.min
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.AdhkarPanel
import com.saudux.waqar.core.DailyContent
import com.saudux.waqar.core.DailyPanel
import com.saudux.waqar.core.PanelLists
import com.saudux.waqar.core.RecentShares
import com.saudux.waqar.core.ShareContent
import com.saudux.waqar.core.ShareItem
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.ShareTextsPanel
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.Prefs
import com.saudux.waqar.data.RemoteBackgrounds
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.rememberAssetImage
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant
import kotlin.math.abs
import kotlin.math.absoluteValue
import kotlin.math.ceil
import kotlin.math.roundToInt
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** What the user is doing on the page. It lasts for one visit, also while another tab is open. */
internal class SharePage(val startKind: ShareKind, val startPinned: ShareItem?) {
    var kind by mutableStateOf(startKind); private set
    /** The text's place in the strip of [kind]; null until one is chosen, which is the text of the day. */
    var index by mutableStateOf<Int?>(null); private set
    /** A text that is not in the app's own lists, from the adhkar page or «الأخيرة» (D112): the first in the strip of [extraKind]. */
    var extra by mutableStateOf<ShareItem?>(null); private set
    private var extraKind by mutableStateOf(startKind)
    /** The text's place on the card (D143). */
    var shift by mutableFloatStateOf(0f)
    /** «الخط والشعار» is open in place of the lists and the share buttons. */
    var tools by mutableStateOf(false)
    /** The strip shows the last shared cards instead of the texts (D109). */
    var recent by mutableStateOf(false)

    fun strip(texts: List<ShareItem>): List<ShareItem> {
        val first = extra?.takeIf { extraKind == kind } ?: return texts
        return listOf(first) + texts.filter { it != first }
    }
    fun choose(new: ShareKind) {
        recent = false
        if (new != kind) { kind = new; index = null; shift = 0f }
    }
    fun pick(at: Int) { index = at; shift = 0f }
    /**
     * Shows [item], which joins the strip when [texts] does not have it. A text handed in when the page opens
     * (any dhikr from the adhkar page, D224) always comes [first] in its strip.
     */
    fun show(new: ShareKind, item: ShareItem, texts: List<ShareItem>, first: Boolean = false) {
        kind = new
        recent = false
        if (first || item !in texts) { extra = item; extraKind = new }
        pick(strip(texts).indexOf(item))
    }
}

/** Kept while the page is still open in «المزيد» behind another tab. */
private var openPage: SharePage? = null

private fun <T> glide(): FiniteAnimationSpec<T> = tween(280, easing = CubicBezierEasing(0.2f, 0.8f, 0.3f, 1f))

/**
 * «بطاقات للمشاركة» (D101, D224; owner, 2026-12-23: design 100 «١ مرتّبة»), top to bottom: the kinds, the card on its
 * backgrounds as large as its room, the dots, every text of the kind in full, the two groups with «الخط والشعار», and the
 * share buttons, always in reach. «الخط والشعار» takes the place of the strip, the switch and the buttons, so the card only
 * grows smaller and nothing covers it.
 */
@Composable
fun ShareScreen(kind: ShareKind, pinned: ShareItem?) {
    val context = LocalContext.current
    val app = context.waqar
    val prefs = app.prefs
    val router = LocalRouter.current

    val templates = remember(RemoteBackgrounds.revision) { ShareTemplates.available(context) }
    LaunchedEffect(Unit) { RemoteBackgrounds.refresh(context) }
    val template = templates.firstOrNull { it.id == prefs.shareTemplate.value } ?: templates.first()

    // D243: the panel's lists (share texts, adhkar, daily verses) show at once.
    val texts = remember(ShareTextsPanel.now(), AdhkarPanel.now(), DailyPanel.now()) {
        val quran = app.library.quran
        ShareKind.entries.associateWith { if (quran == null) emptyList() else ShareContent.items(it, quran, app.library.adhkar) }
    }
    val page = remember {
        openPage?.takeIf { it.startKind == kind && it.startPinned === pinned }
            ?: SharePage(kind, pinned).apply { pinned?.let { show(kind, it, texts.getValue(kind), first = true) } }
    }
    DisposableEffect(page) {
        onDispose { openPage = page.takeIf { router.stack(WaqarTab.MORE).lastOrNull() is Screen.Share } }
    }
    BackHandler(page.tools) { page.tools = false }

    val own = texts.getValue(page.kind)
    val strip = page.strip(own)
    val at = page.index?.takeIf { it in strip.indices }
        ?: (strip.size - own.size + DailyContent.dayIndex(Instant.now(), app.session.zone).mod(own.size.coerceAtLeast(1)))
    val item = strip.getOrNull(at)

    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        WaqarTopBar(tr("بطاقات للمشاركة"))
        if (item == null) {
            Text(tr("المحتوى غير متاح الآن."), Modifier.fillMaxWidth().padding(vertical = 52.dp), style = Type.subheadline,
                color = Horizon.muted, textAlign = TextAlign.Center)
            return@Column
        }
        val card = prefs.card(template, item, page.kind)
        fun use(new: ShareTemplate) { if (new.id != prefs.shareTemplate.value) { prefs.shareTemplate.value = new.id; page.shift = 0f } }
        val recent = remember(prefs.recentShares.value, templates) { rebuild(prefs, templates, texts) }
        var notice by remember { mutableStateOf<String?>(null) }

        Box(Modifier.weight(1f).fillMaxWidth()) {
            BoxWithConstraints(Modifier.fillMaxSize()) {
                val full = maxHeight
                // Under this the lists and a card that can be read do not fit together, so the page scrolls.
                val scrolls = !page.tools && full < 530.dp * LocalDensity.current.fontScale.coerceIn(1f, 1.3f)
                val scroll = rememberScrollState()
                Column(if (scrolls) Modifier.verticalScroll(scroll) else Modifier.fillMaxSize()) {
                    Kinds(page, hasRecent = recent.isNotEmpty())
                    Cards(
                        page, templates.filter { it.group == template.group }, card, ::use, { page.pick((at + it).mod(strip.size)) },
                        if (scrolls) Modifier.height(330.dp) else Modifier.weight(1f),
                    )
                    Part(!page.tools) {
                        if (page.recent && recent.isNotEmpty()) RecentStrip(recent) { old ->
                            prefs.shareTemplate.value = old.template.id
                            prefs.shareFont.value = old.font.id
                            page.show(old.kind, old.item, texts.getValue(old.kind))
                        } else TextStrip(page.kind, strip, at, page::pick)
                        Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 8.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
                            GroupSwitch(template.group, Modifier.weight(1f)) { group ->
                                if (group != template.group) templates.firstOrNull { it.group == group }?.let(::use)
                            }
                            ToolsButton { page.tools = true }
                        }
                        ShareDock(card, page, Modifier.navigationBarsPadding()) { notice = it }
                    }
                    // The kinds stay above the card, so the panel scrolls before the card grows too small to read.
                    Part(page.tools) { Tools(prefs, card, Modifier.heightIn(max = full - 250.dp)) { page.tools = false } }
                }
            }
            Notice(notice, Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 96.dp)) { notice = null }
        }
    }
}

/** A part of the page that gives its room to the card, or takes it, when «الخط والشعار» opens and closes. */
@Composable
private fun ColumnScope.Part(visible: Boolean, content: @Composable ColumnScope.() -> Unit) = AnimatedVisibility(
    visible, enter = expandVertically(glide()) + fadeIn(tween(200)), exit = shrinkVertically(glide()) + fadeOut(tween(120)),
) { Column(content = content) }

@Composable
internal fun Notice(message: String?, modifier: Modifier, onEnd: () -> Unit) {
    LaunchedEffect(message) { if (message != null) { delay(2_200); onEnd() } }
    // The words stay while the capsule fades away.
    var last by remember { mutableStateOf("") }
    if (message != null) last = message
    AnimatedVisibility(message != null, modifier, enter = fadeIn(), exit = fadeOut()) {
        Text(last, Modifier.semantics { liveRegion = LiveRegionMode.Polite }.background(Horizon.accent, CircleShape)
            .padding(horizontal = 18.dp, vertical = 10.dp), style = Type.subheadline.semibold(), color = Horizon.onAccent)
    }
}

// The texts

/** One short word each, in the order of the approved design. */
private val ShareKind.short get() = when (this) {
    ShareKind.AYAH -> tr("آية")
    ShareKind.FRIDAY -> tr("الجمعة")
    else -> title
}.replaceFirstChar(Char::uppercase)

@Composable
private fun Kinds(page: SharePage, hasRecent: Boolean) = Row(
    Modifier.fillMaxWidth().height(IntrinsicSize.Min).padding(horizontal = 16.dp).selectableGroup(), Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
) {
    listOf(ShareKind.AYAH, ShareKind.DUA, ShareKind.DHIKR, ShareKind.FRIDAY).forEach { kind ->
        val on = kind == page.kind && !page.recent
        Box(
            Modifier.weight(1f).fillMaxHeight().heightIn(min = 48.dp).padding(vertical = 2.dp).clip(CircleShape)
                .background(if (on) Horizon.accent else Horizon.card).selectable(on, role = Role.Tab) { page.choose(kind) }.padding(horizontal = 4.dp),
            Alignment.Center,
        ) { Text(kind.short, style = Type.subheadline.bold(), color = if (on) Horizon.onAccent else Horizon.ink, maxLines = 1) }
    }
    // «الأخيرة» appears once something has been shared (D109).
    if (hasRecent) Box(
        Modifier.size(48.dp).padding(2.dp).clip(CircleShape).background(if (page.recent) Horizon.accent else Horizon.card)
            .selectable(page.recent, role = Role.Tab) { page.recent = true },
        Alignment.Center,
    ) { Icon(Icons.Rounded.History, tr("الأخيرة"), Modifier.size(21.dp), tint = if (page.recent) Horizon.onAccent else Horizon.muted) }
}

/** Nothing is ever cut: the tile is as wide as two lines of the text need. Quran text is in the mushaf's face only. */
@Composable
private fun TileWords(item: ShareItem) {
    // In one paragraph: passages handed over from the adhkar page come on separate lines.
    val text = remember(item) { item.text.replace('\n', ' ') }
    val style = (if (item.isQuran) Type.mushaf(18).copy(lineHeight = 1.55.em) else Type.subheadline.copy(fontSize = 14.sp, lineHeight = 1.6.em)).copy(
        textAlign = TextAlign.Center, platformStyle = PlatformTextStyle(includeFontPadding = false),
        lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.None),
    )
    val measurer = rememberTextMeasurer(0)
    val density = LocalDensity.current
    val width = remember(text, density) {
        val step = with(density) { 6.dp.roundToPx() }
        var width = maxOf(with(density) { 92.dp.roundToPx() }, ceil(measurer.measure(text, style).size.width / 2f).toInt())
        while (measurer.measure(text, style, constraints = Constraints(maxWidth = width)).lineCount > 2) width += step
        with(density) { (width + 1).toDp() }
    }
    Text(text, Modifier.width(width), style = style, color = Horizon.ink)
}

/** The strip is for choosing, so its words grow only a little with the phone's text size and leave the room to the card. */
@Composable
private fun Strip(content: @Composable (height: Dp) -> Unit) {
    val density = LocalDensity.current
    val scale = density.fontScale.coerceAtMost(1.3f)
    CompositionLocalProvider(LocalDensity provides Density(density.density, scale)) { content(74.dp * scale.coerceAtLeast(1f)) }
}

private val tile get() = corners(16.dp)
private val stripEdges = PaddingValues(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 2.dp)

/** Every text of the kind, on two lines each. */
@Composable
private fun TextStrip(kind: ShareKind, texts: List<ShareItem>, at: Int, onPick: (Int) -> Unit) = Strip { height ->
    val list = key(kind) { rememberLazyListState(at) }
    LaunchedEffect(kind, at, texts.size) {
        // In the middle when there is room; a long text starts at the edge.
        fun place() = list.layoutInfo.visibleItemsInfo.firstOrNull { it.index == at }
        if (place() == null) list.scrollToItem(at)
        val chosen = place() ?: return@LaunchedEffect
        val room = with(list.layoutInfo) { viewportSize.width - beforeContentPadding - afterContentPadding }
        list.animateScrollToItem(at, -((room - chosen.size) / 2).coerceAtLeast(0))
    }
    // Under the card now, so the tests find it by its name rather than as the first list on the page (as «share.texts» on iPhone).
    LazyRow(Modifier.fillMaxWidth().selectableGroup().testTag("share.texts"), list, stripEdges, horizontalArrangement = Arrangement.spacedBy(9.dp)) {
        itemsIndexed(texts) { index, item ->
            val on = index == at
            Box(
                Modifier.height(height).clip(tile).background(Horizon.card).then(if (on) Modifier.border(2.5.dp, Horizon.accent, tile) else Modifier)
                    .selectable(on, role = Role.RadioButton) { onPick(index) }.padding(horizontal = 14.dp),
                Alignment.Center,
            ) { TileWords(item) }
        }
    }
}

/** The last shared cards that can still be rebuilt from today's content and templates (D109). */
private fun rebuild(prefs: Prefs, templates: List<ShareTemplate>, texts: Map<ShareKind, List<ShareItem>>): List<ShareCard> =
    RecentShares.parse(prefs.recentShares.value).mapNotNull { share ->
        val kind = ShareKind.entries.firstOrNull { it.id == share.kind } ?: return@mapNotNull null
        val item = texts.getValue(kind).firstOrNull { it.id == share.itemId } ?: share.text?.let { ShareItem(share.itemId, it) }
        val template = templates.firstOrNull { it.id == share.templateId }
        if (item == null || template == null) null else ShareCard(template, item, kind, ShareFont.of(share.font))
    }

@Composable
private fun RecentStrip(cards: List<ShareCard>, onRestore: (ShareCard) -> Unit) = Strip { height ->
    LazyRow(Modifier.fillMaxWidth(), contentPadding = stripEdges, horizontalArrangement = Arrangement.spacedBy(9.dp)) {
        items(cards) { old ->
            Row(
                Modifier.height(height).clip(tile).background(Horizon.card).clickable(role = Role.Button) { onRestore(old) }.padding(start = 8.dp, end = 14.dp),
                Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
            ) {
                ShareCardView(old, (height - 14.dp) * 9 / 16, Modifier.clip(corners(6.dp)))
                TileWords(old.item)
            }
        }
    }
}

// The card

/**
 * Swipe the card sideways for the next background of its group; drag it up or down to move the text itself. The
 * shared picture uses the same place. The card takes all the height of its room, no wider than 72% of the page
 * (design 100 «١»), with the dots of the group under it.
 */
@Composable
private fun Cards(
    page: SharePage, templates: List<ShareTemplate>, card: ShareCard, onUse: (ShareTemplate) -> Unit, onStep: (Int) -> Unit, modifier: Modifier,
) = BoxWithConstraints(modifier.fillMaxWidth(), Alignment.Center) {
    val dots = 24.dp * LocalDensity.current.fontScale.coerceIn(1f, 1.3f)
    val (above, below) = 8.dp to 14.dp
    val width = (min(maxWidth * 0.72f * 16 / 9, maxHeight - dots - above - below) * 9 / 16).coerceAtLeast(40.dp)
    val edge = ((maxWidth - width) / 2).coerceAtLeast(0.dp)
    val scope = rememberCoroutineScope()
    val chosen = templates.indexOfFirst { it.id == card.template.id }.coerceAtLeast(0)
    val current by rememberUpdatedState(templates)
    val use by rememberUpdatedState(onUse)
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        key(card.template.group) {
            val pager = rememberPagerState(chosen) { current.size }
            // The card in the middle is the chosen one. One chosen elsewhere («الأخيرة») comes to the middle.
            LaunchedEffect(pager) { snapshotFlow { pager.currentPage }.collect { if (pager.isScrollInProgress) current.getOrNull(it)?.let(use) } }
            LaunchedEffect(chosen) { if (!pager.isScrollInProgress && pager.currentPage != chosen) pager.scrollToPage(chosen) }
            HorizontalPager(
                pager, Modifier.fillMaxWidth(), contentPadding = PaddingValues(start = edge, end = edge, top = above, bottom = below),
                pageSize = PageSize.Fixed(width), pageSpacing = 14.dp, beyondViewportPageCount = 1,
                // The list of the group just left can still be asked once while the switch lands.
                key = { current.getOrNull(it)?.id ?: "page $it" },
                flingBehavior = PagerDefaults.flingBehavior(pager, PagerSnapDistance.atMost(3)),
            ) { index ->
                val template = current.getOrNull(index) ?: return@HorizontalPager
                val far = Modifier.graphicsLayer {
                    // A card of the group just left can be measured once more after the list has become shorter;
                    // the pager throws for a page it no longer has.
                    val away = if (index < pager.pageCount) pager.getOffsetDistanceInPages(index).absoluteValue else 1f
                    scaleX = 1f - 0.07f * away.coerceAtMost(1f)
                    scaleY = scaleX
                }
                if (template.id == card.template.id) ChosenCard(page, card, width, far, onStep)
                else ShareCardView(
                    card.copy(template = template), width, small = false,
                    modifier = far.framed().clickable(role = Role.Button) { scope.launch { pager.animateScrollToPage(index) } }
                        .semantics { contentDescription = template.name },
                )
            }
            Dots(page, current.size, pager.currentPage, Modifier.height(dots))
        }
    }
}

@Composable
private fun Modifier.framed(): Modifier {
    val shape = corners(24.dp)
    return shadow(12.dp, shape, ambientColor = Horizon.shadow.copy(alpha = 0.35f), spotColor = Horizon.shadow.copy(alpha = 0.45f)).clip(shape)
}

@Composable
private fun ChosenCard(page: SharePage, card: ShareCard, width: Dp, far: Modifier, onStep: (Int) -> Unit) {
    val scope = rememberCoroutineScope()
    val art = rememberCardArt(card)
    val current by rememberUpdatedState(art)
    var live by remember { mutableFloatStateOf(0f) }
    fun shown() = current.clampShift(current.clampShift(page.shift) + live)
    fun move(by: Float) { scope.launch { page.slide(current.clampShift(page.shift + by)) } }
    ShareCardView(
        card, width, small = false, art = art, shift = ::shown,
        modifier = far.framed()
            .pointerInput(page) {
                // The drag's direction is fixed once, at its start (D171): up or down is the text's, and nothing can
                // take it over half way; sideways is left to the backgrounds.
                awaitEachGesture {
                    val down = awaitFirstDown(requireUnconsumed = false)
                    var moved = Offset.Zero
                    var mine = false
                    do {
                        val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
                        if (!mine && change.isConsumed) break
                        moved += change.positionChange()
                        if (!mine && maxOf(abs(moved.x), abs(moved.y)) >= viewConfiguration.touchSlop * 0.8f) {
                            if (abs(moved.y) <= abs(moved.x)) break
                            mine = true
                        }
                        if (mine) { live = moved.y / size.height; change.consume() }
                    } while (change.pressed)
                    if (mine) page.shift = shown()
                    live = 0f
                }
            }
            .semantics {
                contentDescription = card.item.text
                stateDescription = card.template.name
                fun action(label: String, run: () -> Unit) = CustomAccessibilityAction(label) { run(); true }
                customActions = listOf(
                    action(tr("النص التالي")) { onStep(1) }, action(tr("النص السابق")) { onStep(-1) },
                    action(tr("رفع النص")) { move(-0.05f) }, action(tr("إنزال النص")) { move(0.05f) },
                )
            },
    )
}

private suspend fun SharePage.slide(to: Float) = animate(shift, to, animationSpec = tween(200)) { value, _ -> shift = value }

/**
 * One dot for each background of the group, the long one for the card in the middle (design 100 «١»). No line of words
 * under the card any more: while the text is out of the middle, the way back to it stands in the dots' place, and a swipe
 * to another background brings the dots back.
 */
@Composable
private fun Dots(page: SharePage, count: Int, at: Int, modifier: Modifier) = Box(modifier.fillMaxWidth(), Alignment.Center) {
    val scope = rememberCoroutineScope()
    val many = count > 24
    val dot = if (many) 4.dp else 6.dp
    if (abs(page.shift) > 0.005f) Text(
        tr("إعادته إلى الوسط"), Modifier.clip(CircleShape).clickable(role = Role.Button) { scope.launch { page.slide(0f) } }.padding(horizontal = 12.dp),
        style = Type.footnote.semibold(), color = Horizon.accent, maxLines = 1,
    ) else if (count > 1) Row(Modifier.clearAndSetSemantics {}, Arrangement.spacedBy(if (many) 3.dp else 5.dp), Alignment.CenterVertically) {
        repeat(count) { index ->
            val on = index == at
            val long by animateDpAsState(if (on) dot * 8 / 3 else dot, tween(200), label = "dot")
            Box(Modifier.size(long, dot).background(if (on) Horizon.accent else Horizon.muted.copy(alpha = 0.35f), CircleShape))
        }
    }
}

/** «ثيمات وقار» (the owner's designs) or «ثيمات عامة» (photos), never mixed (D103, D224). */
@Composable
private fun GroupSwitch(selected: TemplateGroup, modifier: Modifier, onSelect: (TemplateGroup) -> Unit) = Row(
    modifier.height(IntrinsicSize.Min).background(Horizon.track, CircleShape).padding(3.dp).selectableGroup(), Arrangement.spacedBy(3.dp),
) {
    val dark = LocalLook.current.isDark
    TemplateGroup.entries.forEach { group ->
        val on = group == selected
        Box(
            Modifier.weight(1f).fillMaxHeight().heightIn(min = 42.dp)
                .then(if (on) Modifier.shadow(2.dp, CircleShape).background(if (dark) Horizon.accent else Horizon.card, CircleShape) else Modifier)
                .clip(CircleShape).selectable(on, role = Role.Tab) { onSelect(group) }.padding(horizontal = 4.dp),
            Alignment.Center,
        ) {
            Text(group.title, style = Type.footnote.bold(), textAlign = TextAlign.Center,
                color = if (!on) Horizon.muted else if (dark) Horizon.onAccent else Horizon.ink)
        }
    }
}

// «الخط والشعار»

@Composable
internal fun ToolsButton(onClick: () -> Unit) = Row(
    Modifier.heightIn(min = 48.dp).clip(CircleShape).background(Horizon.card).clickable(role = Role.Button, onClick = onClick).padding(horizontal = 14.dp),
    Arrangement.spacedBy(7.dp), Alignment.CenterVertically,
) {
    Icon(Icons.Rounded.TextFields, null, Modifier.size(20.dp), tint = Horizon.ink)
    Text(tr("الخط والشعار"), style = Type.footnote.bold(), color = Horizon.ink)
}

@Composable
private fun Tools(prefs: Prefs, card: ShareCard, modifier: Modifier, onDone: () -> Unit) {
    val shape = corners(topStart = 30.dp, topEnd = 30.dp)
    Column(
        Modifier.fillMaxWidth().shadow(14.dp, shape).background(Horizon.card, shape).then(modifier)
            .verticalScroll(rememberScrollState()).navigationBarsPadding().padding(top = 12.dp, bottom = 16.dp),
        Arrangement.spacedBy(9.dp),
    ) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            Text(tr("الخط والشعار"), Modifier.semantics { heading() }, style = Type.headline.bold(), color = Horizon.ink)
            Box(
                Modifier.heightIn(min = 48.dp).clip(CircleShape).background(Horizon.accent).clickable(role = Role.Button, onClick = onDone).padding(horizontal = 20.dp),
                Alignment.Center,
            ) { Text(tr("تم"), style = Type.subheadline.bold(), color = Horizon.onAccent) }
        }
        if (card.item.isQuran) Box(Modifier.fillMaxWidth().heightIn(min = 48.dp).padding(horizontal = 20.dp), Alignment.Center) {
            Text(tr("الآيات دائمًا بخط المصحف، ويمكنك تكبيرها وتصغيرها"), style = Type.footnote, color = Horizon.muted, textAlign = TextAlign.Center)
        } else Fonts(card.font) { prefs.shareFont.value = it.id }
        TextSize(prefs)
        Row(Modifier.height(IntrinsicSize.Min).padding(horizontal = 16.dp), Arrangement.spacedBy(10.dp)) {
            Choice(tr("شعار وقار"), prefs.shareLogo, Modifier.weight(1f).fillMaxHeight()) {
                Image(rememberAssetImage(CardArt.LOGO), null, Modifier.size(34.dp).clip(corners(9.dp)))
            }
            Choice(tr("اسم وقار"), prefs.shareName, Modifier.weight(1f).fillMaxHeight()) {
                Box(Modifier.size(34.dp).background(Horizon.card, corners(9.dp)), Alignment.Center) {
                    val size = with(LocalDensity.current) { 12.dp.toSp() }
                    Text("وقار", Modifier.clearAndSetSemantics {}, style = Type.caption.bold().copy(fontSize = size), color = Horizon.accent, maxLines = 1)
                }
            }
        }
        if (card.kind == ShareKind.FRIDAY) {
            Choice(tr("سطر سورة الكهف"), prefs.shareFridayNote, Modifier.padding(horizontal = 16.dp).fillMaxWidth())
            // Only on «سماء المدينة», and only while the line is on (2026-12-26).
            if (card.note && NoteInk.offeredOn(card.template)) NoteInks(prefs, card.noteInk)
        }
    }
}

/** «لون السطر»: the Friday line black, as before, or white, as two round swatches (2026-12-26). */
@Composable
private fun NoteInks(prefs: Prefs, chosen: NoteInk) = Row(
    Modifier.padding(horizontal = 16.dp).fillMaxWidth().clip(corners(18.dp)).background(Horizon.track)
        .heightIn(min = 54.dp).padding(start = 12.dp, end = 6.dp).selectableGroup().testTag("share.fridayNoteInk"),
    Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
) {
    Text(tr("لون السطر"), Modifier.weight(1f), style = Type.subheadline.bold(), color = Horizon.ink)
    NoteInk.entries.forEach { ink ->
        val on = ink == chosen
        Box(
            Modifier.size(48.dp).clip(CircleShape).selectable(on, role = Role.RadioButton) { prefs.shareFridayNoteInk.value = ink.id }
                .semantics { contentDescription = ink.title }.padding(5.dp)
                .border(2.5.dp, if (on) Horizon.accent else Color.Transparent, CircleShape).padding(4.dp)
                .background(Color(ink.rgb or (0xFF shl 24)), CircleShape).border(1.dp, Horizon.muted.copy(alpha = 0.45f), CircleShape),
        )
    }
}

/** D102: each name is written in its own face. */
@Composable
internal fun Fonts(chosen: ShareFont, onChoose: (ShareFont) -> Unit) {
    val context = LocalContext.current
    Row(Modifier.horizontalScroll(rememberScrollState()).selectableGroup().padding(horizontal = 16.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        PanelLists.arranged(PanelLists.Order.SHARE_FONTS, ShareFont.entries) { it.id }.forEach { option ->
            val on = option == chosen
            val family = remember(option) { FontFamily(option.typeface(context)) }
            Box(
                Modifier.heightIn(min = 48.dp).clip(CircleShape).background(if (on) Horizon.accent else Horizon.track)
                    .selectable(on, role = Role.RadioButton) { onChoose(option) }.padding(horizontal = 16.dp, vertical = 6.dp),
                Alignment.Center,
            ) { Text(option.title, style = TextStyle(fontFamily = family, fontSize = 17.sp), color = if (on) Horizon.onAccent else Horizon.ink) }
        }
    }
}

@Composable
private fun TextSize(prefs: Prefs) = SizeBar(prefs.cardTextSize, textSizes, tr("حجم الخط")) { prefs.shareTextSize.value = it.toString() }

/** Between the small «أ» and the large one, in steps of a twentieth. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun SizeBar(value: Float, range: ClosedFloatingPointRange<Float>, label: String, onChange: (Float) -> Unit) = Row(Modifier.fillMaxWidth().padding(horizontal = 22.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
    Text("أ", Modifier.clearAndSetSemantics {}, style = Type.footnote.bold(), color = Horizon.ink)
    Slider(
        value, { onChange((it * 20).roundToInt() / 20f) },
        Modifier.weight(1f).height(44.dp).semantics { contentDescription = label }, valueRange = range,
        thumb = { Box(Modifier.size(24.dp).shadow(2.dp, CircleShape).background(Horizon.accent, CircleShape)) },
        track = {
            SliderDefaults.Track(it, Modifier.height(5.dp), drawStopIndicator = null, thumbTrackGapSize = 0.dp,
                colors = SliderDefaults.colors(activeTrackColor = Horizon.accent, inactiveTrackColor = Horizon.track))
        },
    )
    Text("أ", Modifier.clearAndSetSemantics {}, style = Type.title2.bold(), color = Horizon.ink)
}

/** One thing the card has or not (D120). */
@Composable
internal fun Choice(title: String, choice: Prefs.Stored<Boolean>, modifier: Modifier, icon: (@Composable () -> Unit)? = null) {
    val on = choice.value
    Row(
        modifier.clip(corners(18.dp)).background(Horizon.track).toggleable(on, role = Role.Checkbox) { choice.value = it }
            .semantics { stateDescription = if (on) tr("مضاف") else tr("غير مضاف") }
            .heightIn(min = 54.dp).padding(horizontal = 12.dp, vertical = 8.dp),
        Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
    ) {
        icon?.invoke()
        Text(title, Modifier.weight(1f), style = Type.subheadline.bold(), color = Horizon.ink)
        Icon(if (on) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked, null, Modifier.size(25.dp),
            tint = if (on) Horizon.accent else Horizon.muted.copy(alpha = 0.6f))
    }
}
