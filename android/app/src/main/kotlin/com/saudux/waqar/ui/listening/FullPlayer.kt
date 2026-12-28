package com.saudux.waqar.ui.listening

import android.graphics.Bitmap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Bedtime
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.Forward5
import androidx.compose.material.icons.rounded.Repeat
import androidx.compose.material.icons.rounded.RepeatOne
import androidx.compose.material.icons.rounded.Replay5
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.IconButtonDefaults
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLinkStyles
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withLink
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.audio.Listening
import com.saudux.waqar.audio.PlayState
import com.saudux.waqar.audio.SleepTimer
import com.saudux.waqar.core.AyahTimings
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.SurahInfo
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/** Text on the cream page, which stays light in every look. */
private val pageInk = hex(0x16302A)
/** A link's usual colour and underline must never mark the Quran text. */
private val plainLink = TextLinkStyles(SpanStyle(color = pageInk, textDecoration = TextDecoration.None))

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun PlayerSheet(onDismiss: () -> Unit) = ModalBottomSheet(
    onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = Color.Transparent,
    dragHandle = null, contentWindowInsets = { WindowInsets(0) },
) { FullPlayer(Modifier.fillMaxHeight(0.95f)) }

/** The whole player: the reciter, the surah with the verses as they are recited, and every control (D62, D135). */
@Composable
internal fun FullPlayer(modifier: Modifier = Modifier) {
    val app = LocalContext.current.waqar
    val listening = app.listening
    val track = listening.currentTrack ?: return
    val surah = app.library.quran?.surah(track.surah)
    val timing = remember(track) { surah?.let { app.library.timings.of(track, it.ayahCount) } }
    Box(modifier.fillMaxWidth()) {
        BlurredPhoto(track.reciter, 30.dp, brightness = -0.35f, saturation = 1.1f, shade = 0.15f, Modifier.matchParentSize())
        Column(
            Modifier.fillMaxSize().navigationBarsPadding().padding(start = 22.dp, end = 22.dp, top = 10.dp, bottom = 12.dp),
            Arrangement.spacedBy(14.dp), Alignment.CenterHorizontally,
        ) {
            Box(Modifier.size(36.dp, 5.dp).background(Horizon.onHero.copy(alpha = 0.4f), CircleShape))
            Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
                Text(Reciter.of(track.reciter)?.title.orEmpty(), style = Type.footnote.semibold(), color = Horizon.onHero.copy(alpha = 0.85f))
                Text(tr("رواية حفص عن عاصم"), style = Type.footnote, color = Horizon.onHero.copy(alpha = 0.85f))
            }
            // Smaller when the verses follow the recitation, so they get the room.
            Arch(track.reciter, if (timing == null) 150.dp else 96.dp)
            if (surah != null) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(surah.title, style = Type.surahName(28), color = Horizon.onHero, textAlign = TextAlign.Center)
                    Text(tr("{} · من الصفحة {}", surah.ayahCountText, surah.firstPage), style = Type.caption, color = Horizon.onHero.copy(alpha = 0.8f))
                }
                if (timing != null) LiveVerses(surah, timing, Modifier.weight(1f)) else OpeningCard(surah, Modifier.weight(1f, fill = false))
            }
            Position(listening)
            Controls(listening)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                val repeat = listening.repeatOne
                Pill(if (repeat) tr("تكرار السورة") else tr("تكرار"), if (repeat) Icons.Rounded.RepeatOne else Icons.Rounded.Repeat, repeat,
                    if (repeat) tr("إيقاف تكرار السورة") else tr("تكرار السورة")) { listening.repeatOne = !repeat }
                val sleep = listening.sleep
                val on = sleep != SleepTimer.OFF
                if (PanelSettings.shows(PanelLook.Part.SLEEP_TIMER)) Pill(if (on) tr("يتوقف بعد {}", sleep.label) else tr("مؤقت"), if (on) Icons.Rounded.Bedtime else Icons.Outlined.Bedtime, on,
                    tr("مؤقت الإيقاف"), if (on) sleep.label else tr("متوقف")) { listening.chooseSleep(sleep.next) }
            }
        }
    }
}

/** The reciter's photo under an arch, with a gold edge. */
@Composable
private fun Arch(key: String, width: Dp) {
    val shape = RoundedCornerShape(topStart = width / 2, topEnd = width / 2, bottomStart = width / 5, bottomEnd = width / 5)
    Image(reciterImage(key), null, Modifier.size(width, width * 1.17f).shadow(16.dp, shape).clip(shape).border(3.dp, playerGold, shape), contentScale = ContentScale.Crop)
}

/** The reciter's photo as a dark, soft ground. Shrinking it first keeps it soft before Android 12, which has no blur. */
@Composable
internal fun BlurredPhoto(key: String, radius: Dp, brightness: Float, saturation: Float, shade: Float, modifier: Modifier) {
    val photo = reciterImage(key)
    val small = remember(photo) { Bitmap.createScaledBitmap(photo.asAndroidBitmap(), 24, 24, true).asImageBitmap() }
    val filter = remember(brightness, saturation) {
        ColorFilter.colorMatrix(ColorMatrix().apply { setToSaturation(saturation); for (row in 0..2) this[row, 4] = brightness * 255 })
    }
    Box(modifier.clipToBounds()) {
        // Larger than its place, so the blur's faint edge stays outside.
        Image(small, null, Modifier.fillMaxSize().scale(1.3f).blur(radius), contentScale = ContentScale.Crop, colorFilter = filter)
        Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = shade)))
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Position(listening: Listening) {
    val track = listening.currentTrack ?: return
    val light = Horizon.onHero
    val total = listening.duration
    if (listening.state == PlayState.FAILED || total <= 0) {
        val name = Reciter.of(track.reciter)?.title.orEmpty()
        val status = when (listening.state) {
            PlayState.FAILED -> LOAD_FAILED
            PlayState.LOADING -> tr("{} · جارٍ التحميل…", name)
            PlayState.PAUSED -> tr("{} · متوقفة مؤقتًا", name)
            else -> name
        }
        Text(status, style = Type.caption, color = light.copy(alpha = 0.8f), textAlign = TextAlign.Center)
    }
    if (total <= 0) return
    // Where the finger is while it drags; the player moves when it lets go.
    var dragged by remember(track) { mutableStateOf<Float?>(null) }
    val shown = dragged?.toDouble() ?: listening.position.coerceAtMost(total)
    Column {
        Slider(
            shown.toFloat(), { dragged = it }, Modifier.height(32.dp).semantics { contentDescription = tr("موضع التلاوة"); stateDescription = clock(shown) },
            onValueChangeFinished = { dragged?.let { listening.seek(it.toDouble()) }; dragged = null },
            valueRange = 0f..total.toFloat(),
            thumb = { Box(Modifier.size(20.dp).shadow(3.dp, CircleShape).background(Color.White, CircleShape)) },
            track = {
                SliderDefaults.Track(it, Modifier.height(4.dp), drawStopIndicator = null, thumbTrackGapSize = 0.dp,
                    colors = SliderDefaults.colors(activeTrackColor = playerGold, inactiveTrackColor = light.copy(alpha = 0.22f)))
            },
        )
        Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
            Text(clock(shown), style = Type.time(11), color = light.copy(alpha = 0.75f))
            Text("-" + clock(total - shown), style = Type.time(11), color = light.copy(alpha = 0.75f))
        }
    }
}

/** Previous surah, 5 seconds back, play, 5 seconds forward, next surah: from the left, as on any player. */
@Composable
private fun Controls(listening: Listening) = CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
    Row(Modifier.fillMaxWidth().padding(horizontal = 6.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
        val known = listening.duration > 0
        ControlButton(Icons.Rounded.SkipPrevious, tr("السورة السابقة")) { listening.step(-1) }
        ControlButton(Icons.Rounded.Replay5, tr("رجوع ٥ ثوانٍ"), known) { listening.seek(listening.position - 5) }
        IconButton(listening::togglePause, Modifier.size(54.dp).background(hex(0xFFF9EC), CircleShape)) {
            val name = when {
                listening.isPlaying -> tr("إيقاف مؤقت")
                listening.state == PlayState.FAILED -> tr("إعادة المحاولة")
                else -> tr("متابعة")
            }
            Icon(playIcon(listening.isPlaying), name, Modifier.size(30.dp), tint = Horizon.heroBottom)
        }
        ControlButton(Icons.Rounded.Forward5, tr("تقديم ٥ ثوانٍ"), known) { listening.seek(listening.position + 5) }
        ControlButton(Icons.Rounded.SkipNext, tr("السورة التالية")) { listening.step(1) }
    }
}

@Composable
private fun ControlButton(icon: ImageVector, name: String, enabled: Boolean = true, onClick: () -> Unit) = IconButton(
    onClick, Modifier.size(44.dp), enabled,
    colors = IconButtonDefaults.iconButtonColors(contentColor = Horizon.onHero, disabledContentColor = Horizon.onHero.copy(alpha = 0.4f)),
) { Icon(icon, name, Modifier.size(28.dp)) }

@Composable
private fun Pill(title: String, icon: ImageVector, on: Boolean, name: String, value: String? = null, onClick: () -> Unit) {
    val color = if (on) playerGold else Horizon.onHero
    Row(
        Modifier.clip(CircleShape).background(Color.White.copy(alpha = if (on) 0.16f else 0.10f)).clickable(role = Role.Button, onClick = onClick)
            .semantics(mergeDescendants = true) { contentDescription = name; if (value != null) stateDescription = value }.padding(horizontal = 12.dp, vertical = 8.dp),
        Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
    ) {
        Icon(icon, null, Modifier.size(16.dp), tint = color)
        Text(title, style = Type.caption.semibold(), color = color, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

// The verses

/** The surah's name in its frame, and the Basmala where the mushaf has one before the surah. */
@Composable
private fun SurahHeading(surah: SurahInfo, titleSize: Int, basmalaSize: Int) {
    Text(surah.title, Modifier.fillMaxWidth().border(1.5.dp, hex(0xD9C9AA), corners(8.dp)).padding(vertical = 2.dp),
        style = Type.mushaf(titleSize), color = hex(0x6E5530), textAlign = TextAlign.Center)
    val quran = LocalContext.current.waqar.library.quran ?: return
    if (quran.showsBasmalaBefore(surah.number)) Text(quran.basmala, style = Type.mushaf(basmalaSize), color = pageInk, textAlign = TextAlign.Center)
}

/**
 * The surah as it is recited, like one paragraph of the mushaf (D62): each verse appears when the reciter
 * reaches it, and those already there never move. The current one is gold; a tap on a verse plays from it.
 */
@Composable
private fun LiveVerses(surah: SurahInfo, timing: AyahTimings.Surah, modifier: Modifier) {
    val app = LocalContext.current.waqar
    val listening = app.listening
    val current by remember(timing) { derivedStateOf { timing.ayahAt((listening.position * 1000).toLong()) } }
    val verses = remember(surah) { app.library.quran?.surahVerses(surah.number).orEmpty().map { QuranStore.displayText(it.uthmani) } }
    val scroll = rememberScrollState()
    var settled by remember(timing) { mutableStateOf(false) }
    LaunchedEffect(timing, current) {
        withFrameNanos {}
        if (settled) scroll.animateScrollTo(scroll.maxValue, tween(500)) else scroll.scrollTo(scroll.maxValue)
        settled = true
    }
    val shape = corners(20.dp)
    Column(
        modifier.fillMaxWidth().clip(shape).background(hex(0xFFFDF6)).border(1.5.dp, hex(0xE7D7B2), shape).verticalScroll(scroll).padding(14.dp),
        Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally,
    ) {
        SurahHeading(surah, titleSize = 16, basmalaSize = 20)
        val last = current
        if (last == null) Text(tr("تظهر كل آية حين يبدأ القارئ بها"), style = Type.caption, color = hex(0x5A6F68))
        else Text(
            remember(surah, last) {
                buildAnnotatedString {
                    for (ayah in 1..last) {
                        val play = LinkAnnotation.Clickable("ayah-$ayah", plainLink) {
                            listening.seek(timing.starts[ayah - 1] / 1000.0 + 0.05)
                            if (listening.state == PlayState.PAUSED) listening.togglePause()
                        }
                        withLink(play) {
                            withStyle(if (ayah == last) SpanStyle(background = playerGold.copy(alpha = 0.38f)) else SpanStyle()) { append(verses[ayah - 1]) }
                        }
                        append(" ")
                    }
                }
            },
            Modifier.fillMaxWidth().semantics { stateDescription = tr("اضغط آية لتشغيل التلاوة منها") },
            style = Type.mushaf(21).copy(lineHeight = 42.sp), color = pageInk, textAlign = TextAlign.Start,
        )
    }
}

/** The surah's opening in the official text, for a recording that has no verse timings. A long verse scrolls; none is cut. */
@Composable
private fun OpeningCard(surah: SurahInfo, modifier: Modifier) {
    val first = LocalContext.current.waqar.library.quran?.verse(VerseKey(surah.number, 1))
    Column(
        modifier.fillMaxWidth().clip(corners(14.dp)).background(hex(0xFFFDF6)).verticalScroll(rememberScrollState()).padding(12.dp),
        Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally,
    ) {
        SurahHeading(surah, titleSize = 15, basmalaSize = 17)
        if (first != null) Text(QuranStore.displayText(first.uthmani), Modifier.semantics { contentDescription = first.imlaei }, style = Type.mushaf(17).copy(lineHeight = 34.sp), color = pageInk, textAlign = TextAlign.Center)
    }
}
