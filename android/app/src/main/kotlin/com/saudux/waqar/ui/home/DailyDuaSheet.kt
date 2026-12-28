package com.saudux.waqar.ui.home

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.saudux.waqar.WaqarApp
import com.saudux.waqar.core.AudioTrack
import com.saudux.waqar.core.DailyContent
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.LocalDate
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** D263: one ayah of a timed recording, in seconds: from its start to the next ayah's, or the surah's end. */
private class AyahRecording(val track: AudioTrack, val from: Double, val until: Double)

/**
 * D263: «دعاء اليوم» as the owner chose it («أدعية الأسبوع»): the six days before [day] and [day] itself, each with
 * the dua the widget showed on it, swiped between; the dua can be heard, copied and shared.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun DailyDuaSheet(day: String, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val app = context.waqar
    val session = app.session
    val listening = app.listening
    val quran = app.library.quran
    val today = maxOf(session.clock, Instant.now()).atZone(session.zone).toLocalDate()
    val last = remember(day) { runCatching { LocalDate.parse(day) }.getOrNull() } ?: today
    val week = remember(last, quran, Words.language) {
        quran?.let { DailyContent.duaWeek(last, it) } ?: (6L downTo 0L).map { DailyContent.DuaDay(last.minusDays(it), null) }
    }
    val sheet = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val scope = rememberCoroutineScope()
    val pager = rememberPagerState(week.lastIndex) { week.size }
    // The page whose ayah this sheet is playing; the player stops with a change of day and with the sheet.
    var playingPage by remember { mutableStateOf<Int?>(null) }
    var copies by remember { mutableIntStateOf(0) }
    var notice by remember { mutableStateOf<String?>(null) }
    fun stopListening() {
        if (playingPage != null && listening.playsOneAyah) listening.stop()
        playingPage = null
    }
    LaunchedEffect(pager) { snapshotFlow { pager.currentPage }.collect { if (playingPage != null && playingPage != it) stopListening() } }
    DisposableEffect(Unit) { onDispose { if (playingPage != null && listening.playsOneAyah) listening.stop() } }
    LaunchedEffect(copies) { if (copies > 0) { delay(1_600); copies = 0 } }
    fun close() { scope.launch { sheet.hide() }.invokeOnCompletion { onDismiss() } }

    val shown = week.getOrNull(pager.currentPage)
    val dua = shown?.dua
    val key = dua?.key
    val reference = key?.let { k -> quran?.let { DailyContent.sheetReference(k, it) } } ?: dua?.reference.orEmpty()
    val recording = remember(key) { key?.let { recording(app, it) } }
    val playing = playingPage == pager.currentPage && listening.playsOneAyah && listening.isPlaying
    val rule = Horizon.ink.copy(alpha = 0.12f)

    ModalBottomSheet(
        onDismissRequest = onDismiss, sheetState = sheet, shape = corners(topStart = 30.dp, topEnd = 30.dp),
        containerColor = WaqarPalette.ivory, dragHandle = null,
    ) {
        Box(Modifier.fillMaxWidth().fillMaxHeight(0.9f)) {
            Column(Modifier.fillMaxSize()) {
                Box(Modifier.fillMaxWidth().height(58.dp)) {
                    Text(tr("دعاء اليوم"), Modifier.align(Alignment.Center).semantics { heading() }, style = Type.subheadline.bold(), color = WaqarPalette.ink)
                    Box(
                        Modifier.align(Alignment.CenterStart).padding(start = 14.dp).height(38.dp).clip(CircleShape).background(Horizon.card)
                            .border(1.dp, rule, CircleShape).clickable(role = Role.Button, onClick = ::close).padding(horizontal = 16.dp),
                        Alignment.Center,
                    ) { Text(tr("إغلاق"), style = Type.subheadline, color = WaqarPalette.forest) }
                }
                DayChips(week, today, pager.currentPage) { index -> scope.launch { pager.animateScrollToPage(index) } }
                // RTL: the earlier days are to the right, as the chips are.
                HorizontalPager(pager, Modifier.fillMaxWidth().weight(1f)) { index -> DuaPage(week[index], today, quran) }
                Dots(week.size, pager.currentPage, rule)
                Text(
                    tr("اسحب يمينًا ويسارًا للأيام الماضية"), Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 10.dp),
                    style = Type.caption, color = WaqarPalette.muted, textAlign = TextAlign.Center,
                )
                Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, bottom = 30.dp), Arrangement.spacedBy(8.dp)) {
                    if ((recording != null || dua == null) && PanelSettings.shows(PanelLook.Part.DUA_LISTEN)) SheetButton(
                        if (playing) tr("إيقاف") else tr("استمع"), if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, rule,
                        Modifier.weight(1f).testTag("dua.sheet.play"), enabled = recording != null, on = playing,
                    ) {
                        if (playing) stopListening()
                        else recording?.let { playingPage = pager.currentPage; listening.playAyah(it.track, it.from, it.until) }
                    }
                    if (PanelSettings.shows(PanelLook.Part.DUA_COPY)) SheetButton(
                        tr("انسخ"), if (copies > 0) Icons.Rounded.Check else Icons.Rounded.ContentCopy, rule,
                        Modifier.weight(1f).testTag("dua.sheet.copy"), enabled = dua != null,
                    ) {
                        dua ?: return@SheetButton
                        context.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText(tr("دعاء اليوم"), shareText(dua.text, reference)))
                        copies++
                        notice = tr("نُسخ الدعاء")
                    }
                    if (PanelSettings.shows(PanelLook.Part.DUA_SHARE)) SheetButton(tr("شارك"), Icons.Rounded.Share, rule, Modifier.weight(1f).testTag("dua.sheet.share"), enabled = dua != null) {
                        dua?.let { sendText(context, shareText(it.text, reference)) }
                    }
                }
            }
            Notice(notice, Modifier.align(Alignment.TopCenter).padding(top = 64.dp)) { notice = null }
        }
    }
}

/** The ayah by the reciter last listened to when that recording has verse timings, else by the first that has. */
private fun recording(app: WaqarApp, key: VerseKey): AyahRecording? {
    val count = app.library.quran?.surah(key.surah)?.ayahCount ?: return null
    val last = listOfNotNull(app.listening.currentTrack?.reciter, app.listening.resume?.reciterKey).mapNotNull(Reciter::of)
    for (reciter in (last + Reciter.entries).distinct()) {
        val track = app.library.audio.track(reciter, key.surah) ?: continue
        val timing = app.library.timings.of(track, count) ?: continue
        val start = timing.starts.getOrNull(key.ayah - 1) ?: continue
        return AyahRecording(track, start / 1000.0, (timing.starts.getOrNull(key.ayah) ?: timing.end) / 1000.0)
    }
    return null
}

/** The mushaf's own words, without the joiner that only keeps the mark on its line, and the reference. */
private fun shareText(text: String, reference: String) = "${text.replace("\u2060", "")}\n$reference"

private fun sendText(context: Context, text: String) {
    val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text)
    runCatching { context.startActivity(Intent.createChooser(send, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
}

/** «جمعة», or «Fri» in another language. */
private fun shortWeekday(day: HijriDay): String = if (Words.isArabic) day.weekday.removePrefix("ال") else day.weekday.take(3)

@Composable
private fun DayChips(week: List<DailyContent.DuaDay>, today: LocalDate, current: Int, onChoose: (Int) -> Unit) {
    val forest = WaqarPalette.forest
    Row(Modifier.fillMaxWidth().padding(start = 14.dp, end = 14.dp, top = 4.dp), Arrangement.spacedBy(6.dp)) {
        week.forEachIndexed { index, item ->
            val hijri = HijriDay(item.date)
            val on = index == current
            val isToday = item.date == today
            val shape = corners(16.dp)
            Column(
                Modifier.weight(1f).height(62.dp).clip(shape).background(if (on) forest else adaptive(0xEFE7D7, 0x28251F))
                    .then(if (isToday && !on) Modifier.border(1.5.dp, forest, shape) else Modifier)
                    .clickable(role = Role.Tab) { onChoose(index) }
                    .semantics { this.selected = on; contentDescription = hijri.fullText }.testTag("dua.sheet.day.$index"),
                Arrangement.Center, Alignment.CenterHorizontally,
            ) {
                Text(if (isToday) tr("اليوم") else shortWeekday(hijri), style = Type.caption2, color = if (on) hex(0xDDEBDF) else WaqarPalette.muted, maxLines = 1)
                Text(item.hijriDay.toString(), style = Type.headline.bold(), color = if (on) Color.White else WaqarPalette.ink, maxLines = 1)
            }
        }
    }
}

@Composable
private fun DuaPage(item: DailyContent.DuaDay, today: LocalDate, quran: QuranStore?) {
    val dua = item.dua
    val headingInk = if (LocalLook.current.isDark) hex(0x9FC2A3) else WaqarPalette.forest
    Box(Modifier.fillMaxSize().padding(horizontal = 24.dp), Alignment.Center) {
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(vertical = 10.dp), Arrangement.spacedBy(14.dp), Alignment.CenterHorizontally) {
            Text(
                if (item.date == today) tr("دعاء اليوم") else tr("دعاء {}", HijriDay(item.date).weekday),
                style = Type.subheadline.bold(), color = headingInk, textAlign = TextAlign.Center,
            )
            if (dua == null || quran == null) Text(
                tr("لا يتوفر دعاء موثّق لهذا اليوم بعد. افتح وقار لتحديث المحتوى."), style = Type.body, color = WaqarPalette.muted, textAlign = TextAlign.Center,
            ) else {
                // The mushaf's text with its own end-of-ayah mark and number.
                val style = if (dua.key != null) Type.mushaf(28).let { it.copy(lineHeight = it.fontSize * 2.1f) } else Type.title2
                Text(dua.text, Modifier.testTag("dua.detail.fullText"), style = style, color = WaqarPalette.ink, textAlign = TextAlign.Center)
                Text(dua.key?.let { DailyContent.sheetReference(it, quran) } ?: dua.reference, style = Type.subheadline, color = WaqarPalette.muted, textAlign = TextAlign.Center)
            }
        }
    }
}

@Composable
private fun Dots(count: Int, at: Int, rule: Color) {
    Row(Modifier.fillMaxWidth().clearAndSetSemantics {}, Arrangement.spacedBy(5.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) {
        val gold = Horizon.gold
        repeat(count) { index ->
            val on = index == at
            val width by animateDpAsState(if (on) 18.dp else 6.dp, tween(250), label = "dot")
            Box(Modifier.size(width, 6.dp).background(if (on) gold else rule, CircleShape))
        }
    }
}

@Composable
private fun SheetButton(
    label: String, icon: ImageVector, rule: Color, modifier: Modifier, enabled: Boolean = true, on: Boolean = false, onClick: () -> Unit,
) {
    val forest = WaqarPalette.forest
    val shape = corners(16.dp)
    val ink = if (on) Color.White else WaqarPalette.ink
    Row(
        modifier.height(48.dp).alpha(if (enabled) 1f else 0.4f).clip(shape).background(if (on) forest else Horizon.card)
            .border(1.dp, if (on) forest else rule, shape).clickable(enabled = enabled, role = Role.Button, onClick = onClick),
        Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
    ) {
        Icon(icon, null, Modifier.size(19.dp), tint = ink)
        Text(label, style = Type.subheadline, color = ink, maxLines = 1)
    }
}

/** A short dark line under the top bar, gone after two seconds. */
@Composable
private fun Notice(text: String?, modifier: Modifier, onGone: () -> Unit) {
    LaunchedEffect(text) { if (text != null) { delay(2_000); onGone() } }
    AnimatedVisibility(text != null, modifier, enter = fadeIn() + slideInVertically { -it / 2 }, exit = fadeOut() + slideOutVertically { -it / 2 }) {
        Text(text.orEmpty(), Modifier.background(hex(0x1B2A20), corners(18.dp)).padding(horizontal = 18.dp, vertical = 10.dp),
            style = Type.subheadline.bold(), color = hex(0xFFF9EC), textAlign = TextAlign.Center)
    }
}
