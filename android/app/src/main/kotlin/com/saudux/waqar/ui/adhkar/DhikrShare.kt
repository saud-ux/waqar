package com.saudux.waqar.ui.adhkar

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PageSize
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Brush
import androidx.compose.material.icons.rounded.ChatBubbleOutline
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.IosShare
import androidx.compose.material.icons.rounded.SaveAlt
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.util.lerp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.saudux.waqar.core.DhikrMessage
import com.saudux.waqar.core.DhikrMessageText
import com.saudux.waqar.core.MessageChoices
import com.saudux.waqar.core.MessageWords
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.ShareItem
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.aheadChevron
import com.saudux.waqar.ui.backChevron
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.share.CardArt
import com.saudux.waqar.ui.share.ShareCard
import com.saudux.waqar.ui.share.ShareCardView
import com.saudux.waqar.ui.share.ShareTargets
import com.saudux.waqar.ui.share.ShareTemplates
import com.saudux.waqar.ui.share.card
import com.saudux.waqar.ui.share.remember
import com.saudux.waqar.waqar
import kotlin.math.absoluteValue
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** The dhikr on the adhkar page, ready to be shared (D230). [card] is null when it cannot be a card (D133). */
data class DhikrToShare(
    val id: String,
    val words: List<MessageWords>,
    val count: Int,
    val sectionTitle: String,
    val source: String?,
    val card: ShareItem?,
) {
    fun message(choices: MessageChoices): DhikrMessageText = DhikrMessage.compose(id, words, choices, count, sectionTitle, source)
}

// Design 51 «ب» and 52 way 3 colours; the dark ones keep the same roles on the charcoal and olive pages.
private val bubble @Composable get() = adaptive(0xDCEFD2, 0x22382A)
private val bubbleInk @Composable get() = adaptive(0x1E2B20, 0xEEE8DF)
private val noteInk @Composable get() = adaptive(0x3C5A44, 0xB9D3BF)
private val linkInk @Composable get() = adaptive(0x1F6F52, 0x9FD3B5)
private val slide @Composable get() = adaptive(0xEDE4D4, 0x24211D)
private val preview @Composable get() = adaptive(0xEFE7DA, 0x1C1A17)
private val chipOff @Composable get() = adaptive(0xE9E1D3, 0x2A2620)
private val ring @Composable get() = adaptive(0xB9AF9D, 0x6B6459)
private val warning @Composable get() = adaptive(0x9A5B2E, 0xE0A877)
private val handle @Composable get() = adaptive(0xD3C9B7, 0x494237)

/** The choices kept on the phone (D230), read and written as Compose state. */
private class Choices(private val context: Context) {
    private val prefs = context.waqar.prefs
    val value: MessageChoices get() = MessageChoices.parse(prefs.dhikrMessage.value)
    fun set(new: MessageChoices) { prefs.dhikrMessage.value = new.toJson() }
    fun change(edit: MessageChoices.() -> MessageChoices) = set(value.edit())
}

/** «شارك الذكر» (design 51 «ب»): the words first, swipe for the WAQAR card. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun DhikrShareSheet(share: DhikrToShare, onDismiss: () -> Unit, onCustomiseCard: (ShareItem) -> Unit) {
    val sheet = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    var words by remember { mutableStateOf(false) }
    ModalBottomSheet(
        onDismissRequest = onDismiss, sheetState = sheet, shape = RoundedCornerShape(topStart = 32.dp, topEnd = 32.dp),
        containerColor = Horizon.page,
        dragHandle = { Box(Modifier.padding(top = 10.dp, bottom = 8.dp).size(38.dp, 5.dp).background(handle, CircleShape)) },
    ) {
        DhikrShareContent(share, onClose = onDismiss, onCustomiseText = { words = true }, onCustomiseCard = onCustomiseCard)
    }
    if (words) DhikrTextDialog(share) { words = false }
}

@Composable
internal fun DhikrShareContent(
    share: DhikrToShare, onClose: () -> Unit, onCustomiseText: () -> Unit, onCustomiseCard: (ShareItem) -> Unit,
    pager: PagerState = rememberPagerState { if (share.card != null) 2 else 1 },
) {
    val context = LocalContext.current
    val choices = remember { Choices(context) }
    val message = share.message(choices.value)
    val card = share.card?.let { item -> rememberDhikrCard(item) }
    var notice by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    val onCard = pager.currentPage == 1 && card != null
    Box {
        Column(Modifier.fillMaxWidth().navigationBarsPadding().padding(bottom = 22.dp)) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(tr("شارك الذكر"), Modifier.weight(1f).semantics { heading() }, style = Type.title3.bold(), color = Horizon.ink)
                RoundIcon(Icons.Rounded.Close, tr("إغلاق"), Horizon.card, Horizon.muted, 44.dp, onClose)
            }
            BoxWithConstraints(Modifier.fillMaxWidth()) {
                val screen = LocalContext.current.resources.configuration.screenHeightDp
                val height = (screen - 410).toFloat().coerceIn(300f, 437f).dp
                val width = height * 9 / 16
                val side = ((maxWidth - width) / 2).coerceAtLeast(0.dp)
                HorizontalPager(
                    pager, Modifier.fillMaxWidth().height(height + 18.dp).semantics { contentDescription = tr("اسحب واختر") },
                    contentPadding = PaddingValues(horizontal = side), pageSpacing = 14.dp, pageSize = PageSize.Fixed(width),
                    verticalAlignment = Alignment.Top,
                ) { page ->
                    val away = ((pager.currentPage - page) + pager.currentPageOffsetFraction).absoluteValue.coerceIn(0f, 1f)
                    val shape = RoundedCornerShape(24.dp)
                    Box(
                        Modifier.padding(top = 4.dp).size(width, height).graphicsLayer { scaleX = lerp(1f, 0.94f, away); scaleY = scaleX }
                            .shadow(12.dp, shape, ambientColor = hexShadow, spotColor = hexShadow).clip(shape)
                            .clickable(role = Role.Button) { scope.launch { pager.animateScrollToPage(page) } },
                    ) {
                        if (page == 0) Box(Modifier.fillMaxSize().background(slide).verticalScroll(rememberScrollState()).padding(16.dp), Alignment.Center) {
                            Box(Modifier.heightIn(min = height - 32.dp), Alignment.Center) { MessageBubble(message, small = true) }
                        } else if (card != null) ShareCardView(card, width)
                    }
                }
            }
            Text(if (onCard) tr("بطاقة وقار") else tr("كلام"), Modifier.fillMaxWidth().padding(bottom = 8.dp), style = Type.headline.bold(),
                color = Horizon.ink, textAlign = TextAlign.Center)
            if (card != null) Row(Modifier.fillMaxWidth().height(8.dp), Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) {
                repeat(2) { Box(Modifier.size(if (pager.currentPage == it) 20.dp else 7.dp, 7.dp).background(if (pager.currentPage == it) Horizon.accent else ring, CircleShape)) }
            }
            Column(Modifier.padding(horizontal = 18.dp)) {
                Spacer(Modifier.height(12.dp))
                // D243: "share_cards" off takes «خصّص البطاقة» away; the card itself can still be sent.
                if (onCard) { if (RemoteConfig.config.allows(PanelFeatures.SHARE_CARDS)) CustomiseRow(Icons.Rounded.Brush, tr("خصّص البطاقة")) { share.card?.let(onCustomiseCard) } }
                else CustomiseRow(Icons.Rounded.ChatBubbleOutline, tr("خصّص الكلام"), onCustomiseText)
                Spacer(Modifier.height(16.dp))
                ShareBar(share, message, card.takeIf { onCard }) { notice = it }
            }
        }
        Notice(notice, Modifier.align(Alignment.TopCenter)) { notice = null }
    }
}

private val hexShadow = Color(0x5A32260F)

@Composable
private fun rememberDhikrCard(item: ShareItem): ShareCard {
    val context = LocalContext.current
    val prefs = context.waqar.prefs
    val templates = remember { ShareTemplates.available(context) }
    val template = templates.firstOrNull { it.id == prefs.shareTemplate.value } ?: templates.first()
    return remember(template, item, prefs.shareFont.value, prefs.shareLogo.value, prefs.shareName.value, prefs.shareTextSize.value) {
        prefs.card(template, item, ShareKind.DHIKR)
    }
}

/** The friend's chat bubble: the note, the words, the count and list, the source, and the link. */
@Composable
internal fun MessageBubble(message: DhikrMessageText, small: Boolean = false, modifier: Modifier = Modifier) {
    val long = message.words.length > 80
    val base = if (small) 13.5f else 14.5f
    val words = when { small && long -> 14.5f; small -> 16.5f; long -> 15.5f; else -> 17.5f }
    Column(
        modifier.widthIn(max = 300.dp).shadow(1.dp, RoundedCornerShape(18.dp, 18.dp, 5.dp, 18.dp))
            .background(bubble, RoundedCornerShape(topStart = 18.dp, topEnd = 18.dp, bottomEnd = 5.dp, bottomStart = 18.dp))
            .padding(horizontal = 15.dp, vertical = 13.dp),
        Arrangement.spacedBy(6.dp),
    ) {
        val plain = Type.body.copy(fontSize = base.sp, lineHeight = (base * 1.7f).sp, textDirection = TextDirection.ContentOrRtl)
        message.note?.let { Text(it, style = plain.bold(), color = noteInk) }
        Text(message.words, style = plain.bold().copy(fontSize = words.sp, lineHeight = (words * 1.85f).sp), color = bubbleInk)
        message.details?.let { Text(it, style = plain, color = bubbleInk) }
        message.source?.let { Text(it, style = plain, color = bubbleInk) }
        message.link?.let { link ->
            Text(buildAnnotatedString {
                append(message.linkLine); append("\n")
                withStyle(SpanStyle(color = linkInk, textDecoration = TextDecoration.Underline)) { append("\u2066$link\u2069") }
            }, style = plain, color = bubbleInk)
        }
    }
}

@Composable
private fun CustomiseRow(icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().heightIn(min = 58.dp).clip(RoundedCornerShape(20.dp)).background(Horizon.card).clickable(role = Role.Button, onClick = onClick)
        .padding(horizontal = 14.dp, vertical = 8.dp),
    Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
) {
    Box(Modifier.size(38.dp).background(chipOff, RoundedCornerShape(12.dp)), Alignment.Center) { Icon(icon, null, Modifier.size(22.dp), tint = Horizon.accent) }
    Text(label, Modifier.weight(1f), style = Type.callout.bold(), color = Horizon.ink)
    Icon(aheadChevron, null, Modifier.size(20.dp), tint = Horizon.ink)
}

@Composable
private fun RoundIcon(
    icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, ground: Color, ink: Color, size: Dp, onClick: () -> Unit,
) = Box(Modifier.size(size).clip(CircleShape).background(ground).clickable(role = Role.Button, onClick = onClick), Alignment.Center) {
    Icon(icon, label, Modifier.size(20.dp), tint = ink)
}

/** «شارك الكلام» with «انسخ الكلام», or «شارك البطاقة» with «احفظ البطاقة» when [card] is set. */
@Composable
private fun ShareBar(share: DhikrToShare, message: DhikrMessageText, card: ShareCard?, onNotice: (String) -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var busy by remember { mutableStateOf(false) }
    var waiting by remember { mutableStateOf<ByteArray?>(null) }
    val failed = tr("ما انحفظت، حاول مرة ثانية")
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("image/jpeg")) { place ->
        val jpeg = waiting
        waiting = null
        if (place != null && jpeg != null) scope.launch { onNotice(if (ShareTargets.write(context, place, jpeg)) tr("انحفظت البطاقة") else failed) }
    }
    fun picture(then: suspend (ByteArray) -> Unit) {
        val shown = card ?: return
        if (busy) return
        busy = true
        scope.launch {
            try {
                val jpeg = runCatching { ShareTargets.jpeg(CardArt.picture(context, shown)) }.getOrNull()
                if (jpeg == null) onNotice(failed) else { context.waqar.prefs.remember(shown, shown.item.text); then(jpeg) }
            } finally { busy = false }
        }
    }
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        Row(
            Modifier.weight(1f).height(56.dp).clip(CircleShape).background(Horizon.accent).clickable(role = Role.Button) {
                if (card == null) sendText(context, message.text)
                else picture { jpeg -> runCatching { ShareTargets.link(context, jpeg) }.getOrNull()?.let { sendCard(context, it, DhikrMessage.cardText(share.id)) } ?: onNotice(failed) }
            },
            Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.IosShare, null, Modifier.size(22.dp), tint = Horizon.onAccent)
            Text(if (card == null) tr("شارك الكلام") else tr("شارك البطاقة"), style = Type.headline.bold(), color = Horizon.onAccent, maxLines = 1)
        }
        Box(
            Modifier.size(56.dp).clip(CircleShape).background(Horizon.card).border(1.dp, adaptive(0xDED4C2, 0x2B2722), CircleShape).clickable(role = Role.Button) {
                if (card == null) {
                    context.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText(tr("وقار"), message.text))
                    onNotice(tr("انتسخ الكلام"))
                } else picture { jpeg ->
                    if (Build.VERSION.SDK_INT >= 29) onNotice(if (ShareTargets.save(context, jpeg)) tr("انحفظت البطاقة") else failed)
                    else { waiting = jpeg; picker.launch("waqar.jpg") }
                }
            },
            Alignment.Center,
        ) {
            Icon(if (card == null) Icons.Rounded.ContentCopy else Icons.Rounded.SaveAlt, if (card == null) tr("انسخ الكلام") else tr("احفظ البطاقة"),
                Modifier.size(22.dp), tint = Horizon.ink)
        }
    }
}

private fun sendText(context: Context, text: String) {
    val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text)
    runCatching { context.startActivity(Intent.createChooser(send, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
}

private fun sendCard(context: Context, picture: Uri, text: String) {
    val send = Intent(Intent.ACTION_SEND).setType("image/jpeg").putExtra(Intent.EXTRA_STREAM, picture).putExtra(Intent.EXTRA_TEXT, text)
        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION).apply { clipData = ClipData.newRawUri(null, picture) }
    runCatching { context.startActivity(Intent.createChooser(send, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
}

/** A short dark line at the top, gone after two seconds. */
@Composable
private fun Notice(text: String?, modifier: Modifier, onGone: () -> Unit) {
    LaunchedEffect(text) { if (text != null) { delay(2_200); onGone() } }
    AnimatedVisibility(text != null, modifier.padding(top = 6.dp), enter = fadeIn() + slideInVertically { -it / 2 }, exit = fadeOut() + slideOutVertically { -it / 2 }) {
        Text(text.orEmpty(), Modifier.background(Color(0xFF1B2A20), RoundedCornerShape(18.dp)).padding(horizontal = 18.dp, vertical = 10.dp),
            style = Type.subheadline.bold(), color = Color(0xFFFFF9EC), textAlign = TextAlign.Center)
    }
}

/** «خصّص الكلام» over the sheet, a whole page like the cards page; back returns to the sheet. */
@Composable
private fun DhikrTextDialog(share: DhikrToShare, onBack: () -> Unit) = Dialog(
    onBack, DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
) {
    val shown = remember { MutableTransitionState(false).apply { targetState = true } }
    AnimatedVisibility(shown, enter = slideInHorizontally(tween(420)) { -it } + fadeIn(tween(200))) {
        DhikrTextPage(share, onBack)
    }
}

/** Design 52 way 3: the live message on top, then what goes in it, a line from the user and a decoration. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun DhikrTextPage(share: DhikrToShare, onBack: () -> Unit) {
    val context = LocalContext.current
    val choices = remember { Choices(context) }
    val now = choices.value
    val message = share.message(now)
    var notice by remember { mutableStateOf<String?>(null) }
    var typed by remember { mutableStateOf(now.note) }
    val focus = remember { FocusRequester() }
    val focusManager = LocalFocusManager.current
    Box(Modifier.fillMaxSize().background(Horizon.page)) {
        Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().imePadding()) {
            Box(Modifier.fillMaxWidth().height(46.dp).padding(horizontal = 16.dp)) {
                RoundIcon(backChevron, tr("رجوع"), Horizon.card, Horizon.ink, 44.dp, onBack)
                Text(tr("خصّص الكلام"), Modifier.align(Alignment.Center).semantics { heading() }, style = Type.headline.bold(), color = Horizon.ink)
            }
            Box(
                Modifier.padding(start = 16.dp, end = 16.dp, top = 4.dp).fillMaxWidth().heightIn(min = 150.dp, max = 270.dp)
                    .background(preview, RoundedCornerShape(20.dp)).verticalScroll(rememberScrollState()).padding(14.dp),
                Alignment.BottomStart,
            ) { MessageBubble(message) }
            Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 16.dp).padding(bottom = 6.dp)) {
                Heading(tr("وش يكون في الرسالة"))
                val toggles = listOf(
                    tr("التشكيل") to now.tashkeel, tr("عدد المرات") to now.count, tr("اسم الورد") to now.section,
                    tr("المصدر") to now.source, tr("الرابط والعدّاد") to now.link,
                )
                fun flip(index: Int) = choices.change {
                    when (index) { 0 -> copy(tashkeel = !tashkeel); 1 -> copy(count = !count); 2 -> copy(section = !section); 3 -> copy(source = !source); else -> copy(link = !link) }
                }
                toggles.chunked(2).forEachIndexed { row, pair ->
                    Row(Modifier.fillMaxWidth().padding(bottom = 8.dp), Arrangement.spacedBy(8.dp)) {
                        pair.forEachIndexed { column, (label, on) -> Toggle(label, on, Modifier.weight(1f)) { flip(row * 2 + column) } }
                    }
                }
                if (!now.link) Text(tr("بدون الرابط ما يوصله العدّاد، ولا يفتح الذكر"), Modifier.padding(horizontal = 2.dp), style = Type.footnote.copy(fontSize = 13.5.sp), color = warning)
                Heading(tr("سطر منك"))
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    (listOf("") + DhikrMessage.notes).forEach { line ->
                        Chip(line.ifEmpty { tr("بدون") }, !now.ownNote && now.note == line) { choices.change { copy(note = line, ownNote = false) }; focusManager.clearFocus() }
                    }
                    Chip("✎ " + tr("اكتب سطرك"), now.ownNote) { typed = now.note; choices.change { copy(ownNote = true) } }
                }
                if (now.ownNote) {
                    LaunchedEffect(Unit) { runCatching { focus.requestFocus() } }
                    BasicTextField(
                        typed, { value -> typed = value.replace('\n', ' ').take(DhikrMessage.NOTE_LIMIT); choices.change { copy(note = typed) } },
                        Modifier.padding(top = 9.dp).fillMaxWidth().height(46.dp).focusRequester(focus)
                            .background(adaptive(0xFFFFFF, 0x1C1A17), RoundedCornerShape(15.dp)).border(1.5.dp, adaptive(0xCFC4B0, 0x494237), RoundedCornerShape(15.dp))
                            .padding(horizontal = 16.dp).semantics { contentDescription = tr("اكتب سطرك") },
                        textStyle = Type.subheadline.copy(color = Horizon.ink, textDirection = TextDirection.ContentOrRtl),
                        singleLine = true, cursorBrush = SolidColor(Horizon.accent),
                        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done), keyboardActions = KeyboardActions { focusManager.clearFocus() },
                        decorationBox = { field ->
                            Box(Modifier.fillMaxHeight(), Alignment.CenterStart) {
                                if (typed.isEmpty()) Text(tr("اكتب سطرك هنا"), style = Type.subheadline, color = Horizon.muted)
                                field()
                            }
                        },
                    )
                }
                Heading(tr("زخرفة"))
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    (listOf("") + DhikrMessage.decorations).forEach { mark ->
                        Chip(mark.ifEmpty { tr("بدون") }, now.decoration == mark, Modifier.widthIn(min = 62.dp)) { choices.change { copy(decoration = mark) } }
                    }
                }
            }
            Box(Modifier.padding(start = 16.dp, end = 16.dp, top = 10.dp, bottom = 22.dp)) { ShareBar(share, message, null) { notice = it } }
        }
        Notice(notice, Modifier.align(Alignment.TopCenter).statusBarsPadding().padding(top = 50.dp)) { notice = null }
    }
}

@Composable
private fun Heading(text: String) =
    Text(text, Modifier.padding(start = 2.dp, end = 2.dp, top = 14.dp, bottom = 8.dp).semantics { heading() }, style = Type.subheadline.bold(), color = Horizon.muted)

@Composable
private fun Toggle(label: String, on: Boolean, modifier: Modifier, onClick: () -> Unit) = Row(
    modifier.height(50.dp).clip(RoundedCornerShape(16.dp)).background(Horizon.card)
        .clickable(role = Role.Switch, onClick = onClick).semantics { stateDescription = if (on) tr("مفعّل") else tr("متوقف") }
        .padding(horizontal = 13.dp),
    Arrangement.SpaceBetween, Alignment.CenterVertically,
) {
    Text(label, Modifier.weight(1f), style = Type.subheadline.bold(), color = Horizon.ink, maxLines = 1)
    Box(
        Modifier.size(22.dp).then(if (on) Modifier.background(Horizon.accent, CircleShape) else Modifier.border(2.dp, ring, CircleShape)),
        Alignment.Center,
    ) { if (on) Icon(Icons.Rounded.Check, null, Modifier.size(14.dp), tint = Horizon.onAccent) }
}

@Composable
private fun Chip(label: String, on: Boolean, modifier: Modifier = Modifier, onClick: () -> Unit) = Box(
    modifier.heightIn(min = 44.dp).clip(CircleShape).background(if (on) Horizon.accent else Horizon.card)
        .clickable(role = Role.Button, onClick = onClick).semantics { selected = on }.padding(horizontal = 15.dp),
    Alignment.Center,
) { Text(label, style = Type.subheadline.bold(), color = if (on) Horizon.onAccent else Horizon.ink, maxLines = 1) }
