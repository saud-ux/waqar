package com.saudux.waqar.ui.prayer

import android.content.Context
import android.content.Intent
import android.provider.Settings
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.Crossfade
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.DoNotDisturbOn
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.NotificationsActive
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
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
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.input.pointer.util.addPointerInputChange
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.Wav
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.AdhanSounds
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.notify.AdhanOption
import com.saudux.waqar.notify.AdhanSound
import com.saudux.waqar.notify.NoticeChannel
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.ProgressRing
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.rememberAssetImage
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.abs
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Loudness of each clip in 32 steps, measured from the recordings, so each waveform has its own clip's shape. */
private val clipBars = mapOf(
    AdhanSound.FIRST to listOf(18, 24, 23, 26, 33, 30, 20, 23, 28, 31, 30, 28, 19, 10, 14, 30, 28, 33, 31, 32, 23, 24, 34, 32, 34, 31, 30, 32, 30, 24, 16, 8),
    AdhanSound.SECOND to listOf(15, 24, 27, 23, 30, 32, 34, 26, 26, 25, 22, 21, 22, 24, 22, 23, 25, 28, 23, 21, 19, 19, 20, 22, 19, 19, 17, 13, 10, 9, 8, 7),
)

/**
 * «صوت الأذان» as a Lock Screen (D127, D173): the chosen prayer's adhan as the clock, and the notice as it will
 * arrive. Swiping the notice changes the sound; swiping anywhere else changes the prayer, and the sky with it.
 */
@Composable
fun PrayerSoundScreen() {
    val context = LocalContext.current
    val session = context.waqar.session
    var night by context.waqar.prefs.settingsNight
    val preview = remember { AdhanPreview(context.applicationContext) }
    val sound = session.adhanSound
    // D242: the app's own sounds and the panel's muezzins, as the panel orders them; it changes while the page is open.
    val sounds = AdhanSounds.list
    var prayer by rememberSaveable { mutableStateOf(nextPrayer(session)) }
    // The last change moved on (Fajr to Isha): which way the digits roll and the name slides.
    var forward by remember { mutableStateOf(true) }
    var banner by remember { mutableStateOf(false) }
    var tries by remember { mutableIntStateOf(0) }
    val ink by animateColorAsState(SettingsSky.ink(night), tween(400), label = "ink")

    DisposableEffect(Unit) { onDispose { preview.stop() } }
    LifecycleEventEffect(Lifecycle.Event.ON_STOP) { preview.stop() }
    LaunchedEffect(preview.playing) { while (preview.playing != null) { preview.tick(); delay(100) } }
    LaunchedEffect(tries) { if (tries > 0) { delay(3_500); banner = false } }

    // These read the session, not `sound`: Compose takes `::stepSound` for unchanged and would keep an old `sound`.
    fun choose(item: AdhanOption) {
        if (item.id == session.adhanSoundId) return
        preview.stop()
        session.chooseAdhanSound(item)
    }
    fun stepSound(step: Int) {
        val list = AdhanSounds.list
        list.getOrNull(list.indexOfFirst { it.id == session.adhanSound.id } + step)?.let(::choose)
    }
    fun goTo(target: Prayer) {
        if (target == prayer) return
        preview.stop()
        forward = target > prayer
        prayer = target
    }
    fun tryNow() {
        preview.stop()
        banner = true
        tries++
        preview.toggle(session.adhanSound)
    }

    SkyStatusBar(night)
    CompositionLocalProvider(LocalContentColor provides ink) {
        Column(Modifier.fillMaxSize().prayerSky(prayer, night)) {
            WaqarTopBar(tr("صوت الأذان"), tint = ink) { MoreMenu(night, ink) { night = !night } }
            // D167: Fajr is the leftmost, so a swipe from right to left moves on.
            BoxWithConstraints(Modifier.fillMaxSize().sideSwipe { way -> Prayer.entries.getOrNull(prayer.ordinal - way)?.let(::goTo) }) {
                Column(
                    Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).heightIn(min = maxHeight).padding(start = 16.dp, end = 16.dp, bottom = 12.dp),
                    Arrangement.SpaceBetween,
                ) {
                    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally) {
                        Text(today(session), Modifier.padding(top = 8.dp), style = Type.subheadline.semibold(), color = ink.copy(alpha = 0.75f))
                        LockClock(prayer, session.today?.let { Arabic.clock(it.time(prayer), session.zone) } ?: "—:—", forward)
                        NoticeCard(prayer, sound, sounds, preview, night, Modifier.padding(top = 14.dp), ::stepSound, ::tryNow)
                        Dots(sounds, sound, { it.title }, SettingsSky.gold(night), ink, 26.dp, 18.dp, 7.dp, Modifier.padding(top = 8.dp), ::choose)
                        Text(sound.title, style = Type.caption.semibold(), color = ink.copy(alpha = 0.7f))
                        Text(tr("اسحب الإشعار لتغيير الصوت · اضغطه لتجربته بالصوت"), Modifier.clearAndSetSemantics {}, style = Type.caption,
                            color = ink.copy(alpha = 0.55f), textAlign = TextAlign.Center)
                    }
                    Column(Modifier.fillMaxWidth().padding(top = 18.dp), Arrangement.spacedBy(10.dp)) {
                        Pager(prayer, forward, ink, ::goTo)
                        Controls(prayer, sound, preview, night, ink, ::tryNow)
                    }
                }
                // By its full name: the Column around the box has an AnimatedVisibility of its own.
                androidx.compose.animation.AnimatedVisibility(
                    banner, Modifier.padding(horizontal = 12.dp),
                    enter = slideInVertically(spring(0.8f, 195f)) { -it } + fadeIn(), exit = slideOutVertically(spring(0.8f, 195f)) { -it } + fadeOut(),
                ) { Banner(title(prayer)) { banner = false } }
            }
        }
    }
}

private fun title(prayer: Prayer) = tr("حان وقت صلاة {}", prayer.title)

private fun today(session: WaqarSession): String =
    ReminderWords.date(maxOf(session.clock, Instant.now()), session.zone)

private fun nextPrayer(session: WaqarSession): Prayer {
    val day = session.today ?: return Prayer.DHUHR
    return Prayer.entries.firstOrNull { day.time(it) > Instant.now() } ?: Prayer.FAJR
}

/** The sky of the prayer on show; one melts into the next. */
@Composable
private fun Modifier.prayerSky(prayer: Prayer, night: Boolean): Modifier {
    val colors = SettingsSky.prayerSky(prayer, night).map { animateColorAsState(it, tween(600), label = "sky") }
    return drawBehind { drawRect(Brush.verticalGradient(colors.map { it.value })) }
}

// The Lock Screen

/** Digits that roll to the next prayer's time. Never wider than the page, however large the phone's text is. */
@Composable
private fun LockClock(prayer: Prayer, time: String, forward: Boolean) = BoxWithConstraints(
    Modifier.fillMaxWidth().clearAndSetSemantics { contentDescription = tr("وقت {}، {}", prayer.title, time) }, Alignment.Center,
) {
    val widest = maxWidth / 2.9f
    val style = Type.time(84, FontWeight.Bold).let { it.copy(fontSize = with(LocalDensity.current) { minOf(it.fontSize.toDp(), widest).toSp() }) }
    LeftToRight {
        Row {
            time.forEachIndexed { index, digit ->
                // Counted from the end, so minutes stay minutes when the hour gains a digit.
                key(time.length - index) {
                    AnimatedContent(
                        digit, label = "digit",
                        transitionSpec = {
                            val way = if (forward) 1 else -1
                            (slideInVertically(spring(0.82f, 158f)) { way * it / 2 } + fadeIn()) togetherWith
                                (slideOutVertically(spring(0.82f, 158f)) { -way * it / 2 } + fadeOut()) using SizeTransform(clip = false)
                        },
                    ) { Text(it.toString(), style = style, maxLines = 1) }
                }
            }
        }
    }
}

/** The adhan notice as it will arrive: WAQAR's icon, the title and the clip's waveform. */
@Composable
private fun NoticeCard(
    prayer: Prayer, sound: AdhanOption, sounds: List<AdhanOption>, preview: AdhanPreview, night: Boolean, modifier: Modifier,
    onStep: (Int) -> Unit, onTry: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    val offset = remember { Animatable(0f) }
    val shape = corners(22.dp)
    Box(
        modifier.fillMaxWidth().graphicsLayer { translationX = offset.value }
            .sideSwipe(
                onMove = { x ->
                    val atEdge = sound.id == (if (x > 0) sounds.last() else sounds.first()).id
                    scope.launch { offset.snapTo(x * if (atEdge) 0.25f else 0.9f) }
                },
                onRelease = { scope.launch { offset.animateTo(0f, spring(0.85f, 273f)) } },
                // The next sound sits to the left.
                onSwipe = onStep,
            )
            .shadow(10.dp, shape).background(if (night) hex(0xE8E9EA) else hex(0xFCFCFC), shape).clip(shape)
            .clickable(onClickLabel = tr("يعرض الإشعار بصوته"), role = Role.Button, onClick = onTry)
            .semantics {
                contentDescription = title(prayer) + tr("، ") + sound.title
                customActions = listOf(
                    CustomAccessibilityAction(tr("الصوت التالي")) { onStep(1); true },
                    CustomAccessibilityAction(tr("الصوت السابق")) { onStep(-1); true },
                )
            },
    ) {
        Row(Modifier.padding(12.dp).clearAndSetSemantics {}, Arrangement.spacedBy(10.dp)) {
            AppIcon()
            Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                NoticeHeader(Type.caption)
                Crossfade(prayer, label = "title") { Text(title(it), style = Type.subheadline.bold(), color = noticeInk) }
                barsOf(sound)?.let { Waveform(it, sound, preview, Modifier.padding(top = 6.dp)) }
            }
        }
    }
}

private val noticeInk = hex(0x111111)

@Composable
private fun NoticeHeader(style: TextStyle) = Row {
    Text(tr("وقار"), Modifier.weight(1f), style = style.bold(), color = hex(0x6B6B6B))
    Text(tr("الآن"), style = style, color = hex(0x6B6B6B))
}

@Composable
internal fun AppIcon(size: Dp = 38.dp) {
    val shape = RoundedCornerShape(size * 0.2237f)
    Image(rememberAssetImage("WaqarAppIconSmall.imageset/waqar-app-icon-180.png"), null,
        Modifier.size(size).clip(shape).border(0.5.dp, Color.Black.copy(alpha = 0.08f), shape))
}

/** The app's own clips have measured bars; D242: a muezzin from the panel has them read from its file, once. */
@Composable
private fun barsOf(sound: AdhanOption): List<Int>? {
    val measured = sound.builtIn?.let { clipBars[it] }
    val file = sound.file
    var read by remember(file) { mutableStateOf<List<Int>?>(null) }
    LaunchedEffect(file) {
        if (file != null) read = withContext(Dispatchers.IO) { runCatching { Wav.bars(file.readBytes()) }.getOrNull() }
    }
    return measured ?: read
}

/** The part already heard turns gold, with «0:06 / 0:20». */
@Composable
private fun Waveform(bars: List<Int>, sound: AdhanOption, preview: AdhanPreview, modifier: Modifier) = LeftToRight {
    val playing = preview.isPlaying(sound)
    Row(modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        Canvas(Modifier.weight(1f).height(36.dp)) {
            val heard = if (playing) preview.fraction else 0.0
            val gap = 3.dp.toPx()
            val width = minOf(5.dp.toPx(), (size.width - gap * (bars.size - 1)) / bars.size)
            bars.forEachIndexed { i, step ->
                val height = step.dp.toPx()
                drawRoundRect(
                    if (playing && (i + 0.5) / bars.size <= heard) hex(0xB5873F) else hex(0x16302A).copy(alpha = 0.28f),
                    Offset(i * (width + gap), (size.height - height) / 2), Size(width, height), CornerRadius(width / 2),
                )
            }
        }
        Text(seconds(if (playing) preview.elapsed else 0.0) + " / " + seconds(sound.seconds), style = Type.time(12), color = noticeInk, maxLines = 1, softWrap = false)
    }
}

private fun seconds(value: Double) = "0:" + value.toInt().toString().padStart(2, '0')

/** One dot per item; the chosen one is longer. */
@Composable
private fun <T> Dots(
    items: List<T>, chosen: T, name: (T) -> String, color: Color, ink: Color, space: Dp, long: Dp, short: Dp,
    modifier: Modifier = Modifier, onChoose: (T) -> Unit,
) = Row(modifier, Arrangement.spacedBy(2.dp)) {
    items.forEach { item ->
        val on = item == chosen
        val width by animateDpAsState(if (on) long else short, tween(200), label = "dot")
        Box(Modifier.size(space).clip(CircleShape).selectable(on, role = Role.Tab) { onChoose(item) }.semantics { contentDescription = name(item) }, Alignment.Center) {
            Box(Modifier.size(width, short).background(if (on) color else ink.copy(alpha = 0.25f), CircleShape))
        }
    }
}

/** The prayer's name slides in from the side the finger came from. Fajr's dot is at the left (D167). */
@Composable
private fun Pager(prayer: Prayer, forward: Boolean, ink: Color, onChoose: (Prayer) -> Unit) = LeftToRight {
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) {
        val slide = with(LocalDensity.current) { 44.dp.roundToPx() } * if (forward) 1 else -1
        AnimatedContent(
            prayer, Modifier.fillMaxWidth().clipToBounds(), label = "name",
            transitionSpec = {
                (slideInHorizontally(spring(0.82f, 158f)) { slide } + fadeIn()) togetherWith (slideOutHorizontally(spring(0.82f, 158f)) { -slide } + fadeOut())
            },
        ) { Text(it.title, Modifier.fillMaxWidth(), style = Type.title2.bold(), textAlign = TextAlign.Center) }
        Dots(Prayer.entries, prayer, { it.title }, ink, ink, 30.dp, 22.dp, 8.dp, onChoose = onChoose)
        Text(tr("اسحب يمينًا ويسارًا لتغيير الصلاة"), Modifier.clearAndSetSemantics {}, style = Type.caption, color = ink.copy(alpha = 0.6f))
    }
}

// Play, what Android decides, and try

@Composable
private fun Controls(prayer: Prayer, sound: AdhanOption, preview: AdhanPreview, night: Boolean, ink: Color, onTry: () -> Unit) =
    Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        val context = LocalContext.current
        val playing = preview.isPlaying(sound)
        ProgressRing(if (playing) preview.fraction else 0.0, Modifier.size(68.dp), 3.dp, SettingsSky.gold(night), Color.Transparent) {
            RoundButton(if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, if (playing) tr("إيقاف") else tr("استماع إلى {}", sound.title), night, ink) {
                if (sound.hasClip) preview.toggle(sound) else onTry()
            }
        }
        Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(tr("صوت الإشعار يتبع مستوى صوت الإشعارات ووضع «عدم الإزعاج» في جوالك."), style = Type.caption2, color = ink.copy(alpha = 0.8f), textAlign = TextAlign.Center)
            Box(
                Modifier.clip(corners(10.dp)).clickable(role = Role.Button) { openChannel(context, prayer, sound) }.heightIn(min = 40.dp).padding(horizontal = 6.dp),
                Alignment.Center,
            ) { Text(tr("غيّره من إعدادات الجوال"), style = Type.caption.semibold().copy(textDecoration = TextDecoration.Underline), textAlign = TextAlign.Center) }
        }
        RoundButton(Icons.Rounded.NotificationsNone, tr("جرّب الإشعار الآن"), night, ink, onTry)
    }

/** There the user can change or silence each kind of notice, over what WAQAR chose. */
private fun openChannel(context: Context, prayer: Prayer, sound: AdhanOption) = context.startActivity(
    Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        .putExtra(Settings.EXTRA_CHANNEL_ID, NoticeChannel.idOf(NoticeKind.ADHAN, prayer, sound)),
)

@Composable
private fun RoundButton(icon: ImageVector, label: String, night: Boolean, ink: Color, onClick: () -> Unit) = Box(
    Modifier.size(62.dp).clip(CircleShape).background(SettingsSky.soft(night)).border(1.dp, ink.copy(alpha = 0.12f), CircleShape)
        .clickable(role = Role.Button, onClick = onClick),
    Alignment.Center,
) { Icon(icon, label, Modifier.size(28.dp), tint = ink) }

@Composable
private fun MoreMenu(night: Boolean, ink: Color, onTheme: () -> Unit) {
    val router = LocalRouter.current
    var open by remember { mutableStateOf(false) }
    Box {
        IconButton({ open = true }) { Icon(Icons.Rounded.MoreHoriz, tr("خيارات صوت الأذان"), tint = ink) }
        DropdownMenu(open, { open = false }) {
            MenuRow(if (night) tr("خلفية فاتحة") else tr("خلفية داكنة"), if (night) Icons.Rounded.LightMode else Icons.Rounded.DarkMode) { open = false; onTheme() }
            MenuRow(tr("إعدادات التنبيهات"), Icons.Rounded.NotificationsActive) { open = false; router.push(Screen.NotificationSettings) }
            MenuRow(tr("وضع عدم الإزعاج"), Icons.Rounded.DoNotDisturbOn) { open = false; router.push(Screen.FocusGuide) }
        }
    }
}

@Composable
private fun MenuRow(text: String, icon: ImageVector, onClick: () -> Unit) =
    DropdownMenuItem({ Text(text, style = Type.subheadline) }, onClick, leadingIcon = { Icon(icon, null) })

/** How the notice arrives: it drops in from the top. Inside the app only; nothing is sent. */
@Composable
private fun Banner(title: String, onDismiss: () -> Unit) {
    val shape = corners(22.dp)
    Row(
        Modifier.fillMaxWidth().shadow(12.dp, shape).background(hex(0xF7F7F7), shape).clip(shape).clickable(onClick = onDismiss)
            .semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite }.padding(12.dp),
        Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
    ) {
        AppIcon()
        Column(Modifier.weight(1f), Arrangement.spacedBy(1.dp)) {
            NoticeHeader(Type.caption2)
            Text(title, style = Type.subheadline.bold(), color = noticeInk)
        }
    }
}

@Composable
private fun LeftToRight(content: @Composable () -> Unit) = CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr, content = content)

/** A sideways swipe: [onSwipe] gets 1 to the right and -1 to the left, when it was long or quick enough. */
@Composable
private fun Modifier.sideSwipe(onMove: (Float) -> Unit = {}, onRelease: () -> Unit = {}, onSwipe: (Int) -> Unit): Modifier {
    val move by rememberUpdatedState(onMove)
    val release by rememberUpdatedState(onRelease)
    val swipe by rememberUpdatedState(onSwipe)
    return pointerInput(Unit) {
        val speed = VelocityTracker()
        var x = 0f
        detectHorizontalDragGestures(
            onDragStart = { x = 0f; speed.resetTracking() },
            onDragCancel = { release() },
            onDragEnd = {
                val thrown = x + speed.calculateVelocity().x * 0.25f
                if (abs(x) > 60.dp.toPx() || abs(x) > 18.dp.toPx() && abs(thrown) > 160.dp.toPx()) swipe(if (x > 0) 1 else -1)
                release()
            },
        ) { change, amount ->
            speed.addPointerInputChange(change)
            change.consume()
            x += amount
            move(x)
        }
    }
}
