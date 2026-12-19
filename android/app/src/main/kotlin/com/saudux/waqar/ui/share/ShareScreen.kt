package com.saudux.waqar.ui.share

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.Image
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material3.Icon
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
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.changedToUp
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.DailyContent
import com.saudux.waqar.core.RecentShare
import com.saudux.waqar.core.RecentShares
import com.saudux.waqar.core.ShareContent
import com.saudux.waqar.core.ShareItem
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.data.Prefs
import com.saudux.waqar.data.RemoteBackgrounds
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.rememberAssetImage
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant
import kotlin.math.abs
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private enum class Panel(val title: String) { TEMPLATE("القالب"), TEXT("النص"), FONT("الخط"), RECENT("الأخيرة") }

/** What the user is doing on the page. It lasts for one visit, also while another tab is open. */
internal class SharePage(val startKind: ShareKind, val startPinned: ShareItem?, group: TemplateGroup) {
    var kind by mutableStateOf(startKind); private set
    var offset by mutableIntStateOf(0); private set
    /** A text chosen elsewhere (the dhikr on the adhkar page), shown until another text is picked. */
    var pinned by mutableStateOf(startPinned); private set
    /** The panel's place in the row. The template is what the owner cares about most (D107), so it opens first. */
    var panel by mutableIntStateOf(0)
    var group by mutableStateOf(group)
    /** The text's place on the card (D143). */
    var shift by mutableFloatStateOf(0f)
    val scroll = ScrollState(0)
    /** The card has scrolled up, so the share buttons fold into one button (D172). */
    var cardAway by mutableStateOf(false)
    /** The folded button was tapped, so the share buttons show again until one is used. */
    var peek by mutableStateOf(false)

    fun step(by: Int) { offset += by; pinned = null }
    fun choose(new: ShareKind) { if (new != kind) show(new) }
    fun show(new: ShareKind, at: Int = 0, text: ShareItem? = null) { kind = new; offset = at; pinned = text }
}

/** Kept while the page is still open in «المزيد» behind another tab. */
private var openPage: SharePage? = null

/** The spring of folding and unfolding the share buttons. */
private fun <T> fold() = spring<T>(dampingRatio = 0.78f, stiffness = 195f)

/**
 * «بطاقات للمشاركة» (D101, D106): a large card, one panel under it at a time, and the share buttons at the
 * bottom while the card is in sight; they fold into one «مشاركة» in the card's colour once it scrolls up (D172).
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
    val font = ShareFont.of(prefs.shareFont.value)
    val page = remember {
        openPage?.takeIf { it.startKind == kind && it.startPinned === pinned } ?: SharePage(kind, pinned, template.group)
    }
    DisposableEffect(page) {
        onDispose { openPage = page.takeIf { router.stack(WaqarTab.MORE).lastOrNull() is Screen.Share } }
    }

    val texts = remember {
        val quran = app.library.quran
        ShareKind.entries.associateWith { if (quran == null) emptyList() else ShareContent.items(it, quran, app.library.adhkar) }
    }
    fun today(count: Int) = DailyContent.dayIndex(Instant.now(), app.session.zone).mod(count)
    val items = texts.getValue(page.kind)
    val position = if (items.isEmpty()) 0 else (today(items.size) + page.offset).mod(items.size)
    val item = page.pinned ?: items.getOrNull(position)

    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        WaqarTopBar("بطاقات للمشاركة")
        if (item == null) {
            Text("المحتوى غير متاح الآن.", Modifier.fillMaxWidth().padding(vertical = 52.dp), style = Type.subheadline,
                color = Horizon.muted, textAlign = TextAlign.Center)
            return@Column
        }
        val card = ShareCard(template, item, page.kind, font, prefs.shareLogo.value, prefs.shareName.value)
        val folded = page.cardAway && !page.peek
        val playing = app.listening.currentTrack != null
        val tint = rememberShareTint(template)

        // The player wins the place above the tab bar; the button then floats on the page instead.
        DisposableEffect(folded, playing, card, tint) {
            val accessory: (@Composable () -> Unit)? = if (folded && !playing) ({ FoldedAccessory(card, tint) { page.peek = true } }) else null
            router.shareAccessory = accessory
            onDispose { if (router.shareAccessory === accessory) router.shareAccessory = null }
        }

        Box(Modifier.weight(1f).fillMaxWidth()) {
            val density = LocalDensity.current
            // The page always keeps the buttons' room, so folding them never moves it (D177).
            var dockRoom by remember { mutableStateOf(104.dp) }
            Column(
                Modifier.fillMaxSize().verticalScroll(page.scroll).padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 12.dp + dockRoom),
                Arrangement.spacedBy(16.dp),
            ) {
                Preview(page, card)
                BrandToggles(prefs)
                val recent = remember(prefs.recentShares.value) { RecentShares.parse(prefs.recentShares.value) }
                // «الأخيرة» appears once something has been shared.
                val panels = if (recent.isEmpty()) Panel.entries - Panel.RECENT else Panel.entries
                val panel = panels.getOrElse(page.panel) { Panel.TEMPLATE }
                Segments(panels, panel, { it.title }) { page.panel = it.ordinal }
                when (panel) {
                    Panel.TEMPLATE -> TemplatePanel(page, templates, card) { prefs.shareTemplate.value = it.id }
                    Panel.TEXT -> TextPanel(page, position, items.size)
                    Panel.FONT -> FontPanel(item.isQuran, font) { prefs.shareFont.value = it.id }
                    Panel.RECENT -> RecentPanel(recent, templates, texts, card) { old ->
                        prefs.shareTemplate.value = old.template.id
                        prefs.shareFont.value = old.font.id
                        page.group = old.template.group
                        val list = texts.getValue(old.kind)
                        val index = list.indexOfFirst { it.id == old.item.id }
                        if (index >= 0) page.show(old.kind, at = index - today(list.size)) else page.show(old.kind, text = old.item)
                    }
                }
            }
            FoldWithScroll(page)

            // While the buttons are open from the folded one, a tap on the page folds them.
            if (page.peek && page.cardAway) Box(Modifier.fillMaxSize().pointerInput(Unit) { detectTapGestures { page.peek = false } })
            val corner = TransformOrigin(1f, 1f)
            androidx.compose.animation.AnimatedVisibility(
                folded && playing, Modifier.align(Alignment.BottomStart).padding(start = 16.dp, bottom = 12.dp),
                enter = scaleIn(fold(), 0.4f, corner) + fadeIn(), exit = scaleOut(fold(), 0.4f, corner) + fadeOut(),
            ) { FloatingShareButton(card, tint) { page.peek = true } }
            var notice by remember { mutableStateOf<String?>(null) }
            androidx.compose.animation.AnimatedVisibility(
                !folded, Modifier.align(Alignment.BottomCenter),
                enter = slideInVertically(fold()) { it } + fadeIn(), exit = slideOutVertically(fold()) { it } + fadeOut(),
            ) { ShareDock(card, page, Modifier.onSizeChanged { dockRoom = with(density) { it.height.toDp() } }) { notice = it } }
            Notice(notice, Modifier.align(Alignment.BottomCenter).padding(bottom = 90.dp)) { notice = null }
        }
    }
}

@Composable
private fun Notice(message: String?, modifier: Modifier, onEnd: () -> Unit) {
    LaunchedEffect(message) { if (message != null) { delay(2_200); onEnd() } }
    // The words stay while the capsule fades away.
    var last by remember { mutableStateOf("") }
    if (message != null) last = message
    AnimatedVisibility(message != null, modifier, enter = fadeIn(), exit = fadeOut()) {
        Text(last, Modifier.semantics { liveRegion = LiveRegionMode.Polite }.background(Horizon.accent, CircleShape)
            .padding(horizontal = 18.dp, vertical = 10.dp), style = Type.subheadline.semibold(), color = Horizon.onAccent)
    }
}

private val previewWidth = 196.dp
private val previewHeight = previewWidth * 16 / 9

/**
 * The buttons fold once a quarter of the card has scrolled up, and unfold only when it is back near the top,
 * so a small scroll never makes them flicker (D177).
 */
@Composable
private fun FoldWithScroll(page: SharePage) {
    val density = LocalDensity.current
    LaunchedEffect(page) {
        val top = with(density) { 12.dp.toPx() }
        val height = with(density) { previewHeight.toPx() }
        snapshotFlow { (page.scroll.value - top) / height }.collect { gone ->
            page.cardAway = if (page.cardAway) gone > 0.06f else gone > 0.25f
            if (!page.cardAway) page.peek = false
        }
    }
}

// The card

/**
 * Swipe the card sideways for the next or previous text; drag it up or down to move the text itself. The
 * shared picture uses the same place.
 */
@Composable
private fun Preview(page: SharePage, card: ShareCard) = Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) {
    val scope = rememberCoroutineScope()
    val art = rememberCardArt(card)
    val current by rememberUpdatedState(art)
    var live by remember { mutableFloatStateOf(0f) }
    fun shown() = current.clampShift(current.clampShift(page.shift) + live)
    fun glide(to: Float) { scope.launch { animate(page.shift, to, animationSpec = tween(200)) { value, _ -> page.shift = value } } }
    val shape = RoundedCornerShape(18.dp)
    ShareCardView(
        card, previewWidth, small = false, art = art, shift = ::shown,
        modifier = Modifier
            .shadow(14.dp, shape, ambientColor = Horizon.shadow.copy(alpha = 0.35f), spotColor = Horizon.shadow.copy(alpha = 0.45f))
            .clip(shape)
            .pointerInput(page) {
                // The card takes the whole touch, so the page cannot take a text drag over half way; the
                // drag's direction is fixed once, in its first 10 points (D171).
                awaitEachGesture {
                    val down = awaitFirstDown()
                    var axis: Orientation? = null
                    var moved = Offset.Zero
                    do {
                        val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
                        moved += change.positionChange()
                        val lifted = change.changedToUp()
                        change.consume()
                        if (axis == null && maxOf(abs(moved.x), abs(moved.y)) >= 10.dp.toPx()) {
                            axis = if (abs(moved.y) > abs(moved.x)) Orientation.Vertical else Orientation.Horizontal
                        }
                        if (axis == Orientation.Vertical) live = moved.y / size.height
                        if (lifted && axis == Orientation.Vertical) page.shift = shown()
                        if (lifted && axis == Orientation.Horizontal && abs(moved.x) > 40.dp.toPx()) page.step(if (moved.x < 0) 1 else -1)
                    } while (change.pressed)
                    live = 0f
                }
            }
            .semantics {
                contentDescription = card.item.text
                fun action(label: String, run: () -> Unit) = CustomAccessibilityAction(label) { run(); true }
                customActions = listOf(
                    action("النص التالي") { page.step(1) }, action("النص السابق") { page.step(-1) },
                    action("رفع النص") { glide(current.clampShift(page.shift - 0.05f)) },
                    action("إنزال النص") { glide(current.clampShift(page.shift + 0.05f)) },
                )
            },
    )
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Text("اسحب النص لفوق أو لتحت", style = Type.caption, color = Horizon.muted)
        if (abs(page.shift) > 0.005f) {
            Text("إرجاعه للوسط", Modifier.clickable(role = Role.Button) { glide(0f) }, style = Type.caption.semibold(), color = Horizon.accent)
        }
    }
}

/** Two separate choices under the card (D120): the logo, the name, both, or neither. */
@Composable
private fun BrandToggles(prefs: Prefs) = Column(
    Modifier.fillMaxWidth().horizonCard(18.dp).padding(horizontal = 14.dp, vertical = 12.dp), Arrangement.spacedBy(10.dp),
) {
    Text("أضف للبطاقة", style = Type.subheadline.semibold(), color = Horizon.muted)
    Row(Modifier.height(IntrinsicSize.Min), Arrangement.spacedBy(8.dp)) {
        BrandToggle("شعار وقار", prefs.shareLogo) {
            Image(rememberAssetImage(CardArt.LOGO), null, Modifier.size(30.dp).clip(RoundedCornerShape(8.dp)))
        }
        BrandToggle("اسم وقار", prefs.shareName) {
            Box(Modifier.size(30.dp).background(Horizon.chip, RoundedCornerShape(8.dp)), Alignment.Center) {
                val size = with(LocalDensity.current) { 12.dp.toSp() }
                Text("وقار", Modifier.clearAndSetSemantics {}, style = Type.caption.bold().copy(fontSize = size), color = Horizon.accent, maxLines = 1)
            }
        }
    }
}

@Composable
private fun RowScope.BrandToggle(title: String, choice: Prefs.Stored<Boolean>, icon: @Composable () -> Unit) {
    val on = choice.value
    val shape = RoundedCornerShape(14.dp)
    Row(
        Modifier.weight(1f).fillMaxHeight().clip(shape).background(Horizon.page)
            .border(1.5.dp, if (on) Horizon.accent else Horizon.muted.copy(alpha = 0.25f), shape)
            .toggleable(on, role = Role.Checkbox) { choice.value = it }
            .semantics { stateDescription = if (on) "مضاف" else "غير مضاف" }
            .padding(horizontal = 10.dp, vertical = 9.dp),
        Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
    ) {
        icon()
        Text(title, Modifier.weight(1f), style = Type.subheadline.semibold(), color = Horizon.ink)
        Icon(if (on) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked, null, Modifier.size(22.dp),
            tint = if (on) Horizon.accent else Horizon.muted.copy(alpha = 0.5f))
    }
}

// Panels

/** The iPhone's segmented control. */
@Composable
private fun <T> Segments(options: List<T>, selected: T, title: (T) -> String, onSelect: (T) -> Unit) = Row(
    Modifier.fillMaxWidth().height(IntrinsicSize.Min).background(Horizon.track, RoundedCornerShape(11.dp)).padding(3.dp).selectableGroup(),
) {
    options.forEach { option ->
        val on = option == selected
        val shape = RoundedCornerShape(9.dp)
        Box(
            Modifier.weight(1f).fillMaxHeight().heightIn(min = 36.dp)
                .then(if (on) Modifier.shadow(2.dp, shape).background(adaptive(0xFFFAF3, 0x494237), shape) else Modifier)
                .clip(shape).selectable(on, role = Role.Tab) { onSelect(option) }.padding(horizontal = 4.dp, vertical = 6.dp),
            Alignment.Center,
        ) { Text(title(option), style = if (on) Type.footnote.semibold() else Type.footnote, color = Horizon.ink, textAlign = TextAlign.Center) }
    }
}

@Composable
private fun TextPanel(page: SharePage, position: Int, count: Int) = Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
    Segments(ShareKind.entries, page.kind, { it.title }, page::choose)
    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
        // These icons turn themselves round: the arrow back points right.
        StepButton(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, "النص السابق") { page.step(-1) }
        Text("النص ${position + 1} من $count", style = Type.subheadline.semibold(), color = Horizon.muted)
        StepButton(Icons.AutoMirrored.Rounded.KeyboardArrowRight, "النص التالي") { page.step(1) }
    }
}

@Composable
private fun StepButton(icon: ImageVector, label: String, onClick: () -> Unit) = Box(
    Modifier.size(48.dp).clip(CircleShape).clickable(role = Role.Button, onClick = onClick).padding(2.dp).background(Horizon.chip, CircleShape),
    Alignment.Center,
) { Icon(icon, label, tint = Horizon.ink) }

/** D103: «ثيم وقار» (the owner's designs) and «صور عامة» (photos), one strip at a time. */
@Composable
private fun TemplatePanel(page: SharePage, templates: List<ShareTemplate>, card: ShareCard, onChoose: (ShareTemplate) -> Unit) =
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Segments(TemplateGroup.entries, page.group, { it.title }) { page.group = it }
        LazyRow(
            Modifier.selectableGroup(), contentPadding = PaddingValues(horizontal = 5.dp, vertical = 6.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            items(templates.filter { it.group == page.group }, key = { it.id }) { option ->
                val on = option.id == card.template.id
                SmallCard(card.copy(template = option), option.name, Modifier.selectable(on, role = Role.RadioButton) { onChoose(option) }, on) { page.shift }
            }
        }
    }

@Composable
private fun SmallCard(card: ShareCard, label: String, modifier: Modifier, selected: Boolean = false, shift: () -> Float = { 0f }) {
    val accent = Horizon.accent
    ShareCardView(
        card, 74.dp, shift = shift,
        modifier = Modifier.drawBehind {
            if (!selected) return@drawBehind
            val gap = 3.dp.toPx()
            drawRoundRect(accent, Offset(-gap, -gap), Size(size.width + 2 * gap, size.height + 2 * gap), CornerRadius(11.dp.toPx()), Stroke(2.5.dp.toPx()))
        }.clip(RoundedCornerShape(9.dp)).then(modifier).semantics { contentDescription = label },
    )
}

/** D102: each name is written in its own face. Ayat keep the mushaf font, so with an ayah the names are dimmed. */
@Composable
private fun FontPanel(isQuran: Boolean, chosen: ShareFont, onChoose: (ShareFont) -> Unit) = Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
    if (isQuran) {
        Text("الآيات بخط المصحف دايمًا. الخط اللي تختاره يطلع مع الأدعية والأذكار.", Modifier.padding(horizontal = 6.dp),
            style = Type.caption.semibold(), color = Horizon.muted)
    }
    val context = LocalContext.current
    Row(
        Modifier.horizontalScroll(rememberScrollState()).selectableGroup().alpha(if (isQuran) 0.45f else 1f).padding(horizontal = 4.dp),
        Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
    ) {
        ShareFont.entries.forEach { option ->
            val on = option == chosen
            val family = remember(option) { FontFamily(option.typeface(context)) }
            Box(
                Modifier.heightIn(min = 48.dp).clip(CircleShape).background(if (on) Horizon.accent else Horizon.card)
                    .selectable(on, enabled = !isQuran, role = Role.RadioButton) { onChoose(option) }.padding(horizontal = 14.dp, vertical = 6.dp),
                Alignment.Center,
            ) { Text(option.title, style = TextStyle(fontFamily = family, fontSize = 17.sp), color = if (on) Horizon.onAccent else Horizon.ink) }
        }
    }
}

/** The last shared cards that can still be rebuilt from today's content and templates (D109). */
@Composable
private fun RecentPanel(
    recent: List<RecentShare>, templates: List<ShareTemplate>, texts: Map<ShareKind, List<ShareItem>>, card: ShareCard, onRestore: (ShareCard) -> Unit,
) = LazyRow(contentPadding = PaddingValues(horizontal = 5.dp, vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
    val cards = recent.mapNotNull { share ->
        val kind = ShareKind.entries.firstOrNull { it.id == share.kind } ?: return@mapNotNull null
        val item = texts.getValue(kind).firstOrNull { it.id == share.itemId } ?: share.text?.let { ShareItem(share.itemId, it) }
        val template = templates.firstOrNull { it.id == share.templateId }
        if (item == null || template == null) null else ShareCard(template, item, kind, ShareFont.of(share.font), card.logo, card.name)
    }
    items(cards) { old -> SmallCard(old, old.item.text, Modifier.clickable(role = Role.Button) { onRestore(old) }) }
}
