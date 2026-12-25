package com.saudux.waqar.ui.listening

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibilityScope
import androidx.compose.animation.BoundsTransform
import androidx.compose.animation.ExperimentalSharedTransitionApi
import androidx.compose.animation.SharedTransitionLayout
import androidx.compose.animation.SharedTransitionScope
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ArrowCircleDown
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.PauseCircle
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PlayCircleOutline
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.AudioTrack
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.SurahInfo
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlinx.coroutines.launch

private enum class SurahFilter(private val arabic: String) {
    ALL("كل السور"), DOWNLOADED("المنزّلة"), AMMA("جزء عمّ");

    val title get() = tr(arabic)
}

private class JuzGroup(val juz: Int, val surahs: List<SurahInfo>)

/** Added recently, so they carry «جديد» for now (D175, D207). */
private val newReciters = setOf(Reciter.ALI_JABER, Reciter.BADR)

/**
 * «فهرس المصحف المسموع» (D35, D175): the chosen reciter leads in a large card that becomes a small player
 * while the surahs scroll, and the surahs are grouped by the juz they start in. The router opens the player for [openPlayer].
 */
@Composable
fun RecitationsScreen(openPlayer: Boolean) {
    val app = LocalContext.current.waqar
    val router = LocalRouter.current
    val downloads = app.listening.downloads
    val reciter = app.library.chosenReciter(app.prefs.reciter.value)
    var query by rememberSaveable { mutableStateOf("") }
    var filter by rememberSaveable {
        val page = router.stack(router.tab).lastOrNull() as? Screen.Recitations
        mutableStateOf(if (page?.downloaded == true) SurahFilter.DOWNLOADED else SurahFilter.ALL)
    }
    val list = rememberLazyListState()
    // The first item is a thin empty strip: once it has scrolled away, the card shrinks.
    val compact by remember { derivedStateOf { list.firstVisibleItemIndex > 0 } }
    val saved = downloads.savedIds
    val groups = remember(reciter, query, filter, if (filter == SurahFilter.DOWNLOADED) saved else null) {
        val quran = app.library.quran
        quran?.surahs.orEmpty().filter { surah ->
            val track = reciter?.let { app.library.audio.track(it, surah.number) }
            reciter != null && (filter != SurahFilter.DOWNLOADED || track?.id in saved) &&
                (filter != SurahFilter.AMMA || surah.number >= 78) && matches(surah, query)
        }.groupBy { quran!!.juzForPage(it.firstPage) }.toSortedMap().map { (juz, surahs) -> JuzGroup(juz, surahs) }
    }

    Column(Modifier.fillMaxSize()) {
        WaqarTopBar(tr("التلاوات"), tint = Horizon.ink)
        Column(Modifier.padding(start = 14.dp, end = 14.dp, top = 6.dp, bottom = 8.dp), Arrangement.spacedBy(10.dp)) {
            if (reciter != null) Reciters(reciter, compact)
            SearchField(query) { query = it }
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (option in SurahFilter.entries) FilterChip(option.title, filter == option) { filter = option }
            }
        }
        HorizontalDivider(color = Horizon.track)
        Box(Modifier.fillMaxSize()) {
            LazyColumn(Modifier.fillMaxSize(), list, PaddingValues(start = 30.dp, end = 14.dp, bottom = 16.dp)) {
                item("top") { Spacer(Modifier.height(24.dp)) }
                if (groups.isEmpty()) item("empty") {
                    Text(
                        if (filter == SurahFilter.DOWNLOADED) tr("ما نزّلت سورًا لهذا القارئ بعد. اضغط ↓ بجانب أي سورة.") else tr("ما فيه سورة بهذا الاسم."),
                        Modifier.fillMaxWidth().padding(vertical = 40.dp), style = Type.subheadline, color = Horizon.muted, textAlign = TextAlign.Center,
                    )
                }
                items(groups, { it.juz }) { JuzSection(it, reciter!!) }
            }
            JuzMarks(groups, list, Modifier.align(Alignment.CenterStart))
        }
    }

    val track = app.listening.currentTrack
    if (router.showsPlayer && track != null) PlayerSheet { router.showsPlayer = false }
    LaunchedEffect(track == null) { if (track == null) router.showsPlayer = false }
    if (downloads.failed) AlertDialog(
        onDismissRequest = { downloads.failed = false },
        title = { Text(tr("تعذّر التنزيل"), style = Type.headline) },
        text = { Text(tr("تحقّق من الاتصال ثم أعد المحاولة."), style = Type.subheadline) },
        confirmButton = { TextButton({ downloads.failed = false }) { Text(tr("حسنًا"), style = Type.subheadline.bold(), color = Horizon.accent) } },
        containerColor = Horizon.card,
    )
}

/** A number finds the surahs whose number starts with it; anything else is looked for in the plain name. */
private fun matches(surah: SurahInfo, query: String): Boolean {
    val text = query.trim().ifEmpty { return true }
    val number = text.toIntOrNull() ?: return searchable(text) in searchable(surah.name) || text.trim().lowercase() in surah.shownName.lowercase()
    return surah.number.toString().startsWith(number.toString())
}

// The reciters

/** D175: tapping a reciter moves their photo up into the card, and the previous one's down into the row. */
@OptIn(ExperimentalSharedTransitionApi::class)
@Composable
private fun Reciters(selected: Reciter, compact: Boolean) = SharedTransitionLayout {
    AnimatedContent(selected, label = "reciter", transitionSpec = { fadeIn(tween(300)) togetherWith fadeOut(tween(200)) }) { reciter ->
        val scope = this
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            AnimatedContent(compact, label = "card", transitionSpec = { fadeIn(tween(250, easing = FastOutSlowInEasing)) togetherWith fadeOut(tween(250)) }) { small ->
                if (small) CompactCard(reciter) else ReciterCard(reciter, movingPhoto(reciter, scope))
            }
            Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                for (other in Reciter.entries - reciter) ReciterTile(other, movingPhoto(other, scope), Modifier.weight(1f))
            }
        }
    }
}

@OptIn(ExperimentalSharedTransitionApi::class)
@Composable
private fun SharedTransitionScope.movingPhoto(reciter: Reciter, scope: AnimatedVisibilityScope) =
    Modifier.sharedElement(rememberSharedContentState(reciter.key), scope, BoundsTransform { _, _ -> spring(dampingRatio = 0.84f, stiffness = 195f) })

@Composable
private fun ReciterTile(reciter: Reciter, photo: Modifier, modifier: Modifier) {
    val app = LocalContext.current.waqar
    val count = app.library.audio.surahs(reciter).size
    val listed = count > 0
    val spoken = reciter.title + tr("، ") + if (listed) tr("رواية حفص عن عاصم · {} متاحة", surahs(count))
        else tr("غير متوفر في المصدر — لم نعثر على تسجيلات موثّقة لهذا القارئ")
    Column(
        modifier.alpha(if (listed) 1f else 0.5f).clip(RoundedCornerShape(14.dp)).clickable(listed, role = Role.Button) { app.prefs.reciter.value = reciter.key }
            .semantics(mergeDescendants = true) { contentDescription = spoken },
        Arrangement.spacedBy(3.dp), Alignment.CenterHorizontally,
    ) {
        val shape = RoundedCornerShape(14.dp)
        ReciterPhoto(reciter.key, 48.dp, photo.border(1.dp, Horizon.track, shape), shape)
        Column(Modifier.clearAndSetSemantics {}, Arrangement.spacedBy(3.dp), Alignment.CenterHorizontally) {
            Text(shortName(reciter.title), style = Type.caption2.semibold(), color = Horizon.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(if (listed) surahs(count) else tr("غير متاح"), style = Type.caption2.copy(fontSize = 9.5.sp), color = Horizon.muted, maxLines = 1)
            if (reciter in newReciters) NewBadge()
        }
    }
}

/** «114 سورة» */
private fun surahs(count: Int) = "$count ${Arabic.unit(count, "سورة", "سور")}"

/** «الدوسري» from «ياسر الدوسري»; «ابن X» for «… بن X». */
private fun shortName(name: String): String {
    val parts = name.split(" ")
    return if (parts.size >= 3 && parts[parts.size - 2] == "بن") "ابن " + parts.last() else parts.last()
}

@Composable
private fun NewBadge() = Text(tr("جديد"), Modifier.background(Horizon.accent, CircleShape).padding(horizontal = 6.dp),
    style = Type.caption2.bold().copy(fontSize = 8.5.sp, lineHeight = 14.sp), color = Horizon.onAccent)

/** One gold button: the last surah, or the start. The first surah is offered again only when the last one is another. */
@Composable
private fun ReciterCard(reciter: Reciter, photo: Modifier) {
    val app = LocalContext.current.waqar
    val last = app.listening.lastSurah(reciter)
    val first = app.library.firstSurah(reciter)
    fun play(surah: Int) { app.library.audio.track(reciter, surah)?.let { app.listening.play(it) } }
    Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp))) {
        BlurredPhoto(reciter.key, 24.dp, brightness = -0.3f, saturation = 1.15f, shade = 0.12f, Modifier.matchParentSize())
        Row(Modifier.fillMaxWidth().padding(14.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            val shape = RoundedCornerShape(22.dp)
            ReciterPhoto(reciter.key, 84.dp, photo.shadow(8.dp, shape).border(2.dp, Color.White.copy(alpha = 0.6f), shape), shape)
            Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(reciter.title, Modifier.weight(1f, fill = false), style = Type.title3.bold(), color = Horizon.onHero, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    if (reciter in newReciters) NewBadge()
                }
                Text(tr("رواية حفص عن عاصم · {}", surahs(app.library.audio.surahs(reciter).size)), style = Type.caption, color = Horizon.onHero.copy(alpha = 0.8f))
                Row(
                    Modifier.padding(top = 7.dp).heightIn(min = 32.dp).clip(CircleShape).background(playerGold)
                        .clickable(role = Role.Button) { play(last ?: first) }.padding(start = 10.dp, end = 14.dp),
                    Arrangement.spacedBy(4.dp), Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.PlayArrow, null, Modifier.size(17.dp), tint = onPlayerGold)
                    Text(if (last == null) tr("ابدأ الاستماع") else tr("تابع: {}", app.library.plainSurahName(last)), style = Type.caption.bold(), color = onPlayerGold,
                        maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                if (last != null && last != first) Text(tr("أو ابدأ من {}", app.library.plainSurahName(first)),
                    Modifier.clip(CircleShape).clickable(role = Role.Button) { play(first) }.padding(vertical = 5.dp),
                    style = Type.caption.semibold(), color = Horizon.onHero.copy(alpha = 0.8f))
            }
        }
    }
}

private val waveBars = listOf(5, 9, 14, 8, 16, 11, 6, 12, 17, 10, 6, 12, 15, 8, 13, 7, 16, 11, 5, 9)

/**
 * The card while the list scrolls: a small player for this reciter's surah, with how much is left. D253 (owner,
 * 2026-12-25, «اعتمد 5»): «موجة الصوت», a sand card in the light look and the soft surface of «داكن» and «زيتوني», a
 * larger photo, the accent's play button, and a small sound wave whose heard bars take the accent, in the place of
 * the gold progress line.
 */
@Composable
private fun CompactCard(reciter: Reciter) {
    val app = LocalContext.current.waqar
    val listening = app.listening
    val current = listening.currentTrack?.takeIf { it.reciter == reciter.key }
    val surah = current?.surah ?: listening.lastSurah(reciter) ?: app.library.firstSurah(reciter)
    // Where it stopped: the player itself, or else the place kept for this surah.
    val saved = if (current == null) listening.resume?.takeIf { it.reciterKey == reciter.key && it.surah == surah } else null
    val position = if (current != null) listening.position else saved?.position ?: 0.0
    val duration = if (current != null) listening.duration else saved?.duration ?: 0.0
    val playing = current != null && listening.isPlaying
    val known = duration > 0 && position > 0
    val played = if (known) (position / duration).coerceIn(0.0, 1.0) else 0.0
    val quiet = adaptive(0x8FA58F, 0x6E6657)
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(adaptive(0xEFE3CB, 0x2A2620)).heightIn(min = 92.dp).padding(12.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        ReciterPhoto(reciter.key, 68.dp, shape = RoundedCornerShape(16.dp))
        Column(Modifier.weight(1f)) {
            Text(app.library.surahTitle(surah), style = Type.surahName(20), color = Horizon.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(reciter.title + if (known) tr(" · بقي {}", clock((duration - position).coerceAtLeast(0.0))) else "",
                style = Type.caption, color = Horizon.muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
            // The sound wave is the progress: the bars already heard take the accent.
            Row(Modifier.padding(top = 3.dp).height(18.dp), Arrangement.spacedBy(3.dp), Alignment.CenterVertically) {
                waveBars.forEachIndexed { index, bar ->
                    Box(Modifier.width(3.dp).height(bar.dp).background(if (index + 0.5 <= played * waveBars.size) Horizon.accent else quiet, CircleShape))
                }
            }
        }
        IconButton({
            if (current != null) listening.togglePause()
            else if (saved != null) listening.resumeLast()
            else app.library.audio.track(reciter, surah)?.let { listening.play(it) }
        }, Modifier.size(48.dp).background(Horizon.accent, CircleShape)) {
            Icon(playIcon(playing), if (playing) tr("إيقاف مؤقت") else tr("تابع {}", app.library.plainSurahName(surah)), tint = Horizon.onAccent)
        }
    }
}

// Search and filters

@Composable
private fun SearchField(query: String, onChange: (String) -> Unit) = BasicTextField(
    query, onChange, Modifier.fillMaxWidth(), singleLine = true, textStyle = Type.subheadline.copy(color = Horizon.ink), cursorBrush = SolidColor(Horizon.accent),
    decorationBox = { field ->
        Row(
            Modifier.background(Horizon.card, RoundedCornerShape(12.dp)).heightIn(min = 38.dp).padding(horizontal = 10.dp, vertical = 7.dp),
            Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.Search, null, Modifier.size(19.dp), tint = Horizon.muted)
            Box(Modifier.weight(1f)) {
                if (query.isEmpty()) Text(tr("اسم السورة أو رقمها"), style = Type.subheadline, color = Horizon.muted)
                field()
            }
        }
    },
)

@Composable
private fun FilterChip(title: String, on: Boolean, onClick: () -> Unit) = Box(
    Modifier.heightIn(min = 32.dp).clip(CircleShape).background(if (on) Horizon.accent else Horizon.card).clickable(role = Role.Button, onClick = onClick)
        .semantics { selected = on }.padding(horizontal = 12.dp),
    Alignment.Center,
) { Text(title, style = Type.caption.semibold(), color = if (on) Horizon.onAccent else Horizon.ink) }

// The surahs

private val juzOrdinals = listOf("الأول", "الثاني", "الثالث", "الرابع", "الخامس", "السادس", "السابع", "الثامن",
    "التاسع", "العاشر", "الحادي عشر", "الثاني عشر", "الثالث عشر", "الرابع عشر", "الخامس عشر", "السادس عشر",
    "السابع عشر", "الثامن عشر", "التاسع عشر", "العشرون", "الحادي والعشرون", "الثاني والعشرون",
    "الثالث والعشرون", "الرابع والعشرون", "الخامس والعشرون", "السادس والعشرون", "السابع والعشرون",
    "الثامن والعشرون", "التاسع والعشرون", "الثلاثون")

@Composable
private fun JuzSection(group: JuzGroup, reciter: Reciter) {
    val app = LocalContext.current.waqar
    val count = group.surahs.size
    val tracks = group.surahs.map { app.library.audio.track(reciter, it.number) }
    val saved = tracks.count { it?.id in app.listening.downloads.savedIds }
    Column(Modifier.padding(top = 14.dp), Arrangement.spacedBy(6.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(if (Words.isArabic) "الجزء " + juzOrdinals[group.juz - 1] else tr("الجزء {}", group.juz),
                Modifier.background(Horizon.goldSoft, RoundedCornerShape(8.dp)).padding(horizontal = 10.dp, vertical = 3.dp).semantics { heading() },
                style = Type.caption.bold(), color = Horizon.goldInk)
            Text("$count ${Arabic.unit(count, "سورة", "سور")}" + if (saved > 0) tr(" · {} منزّلة", saved) else "",
                Modifier.weight(1f), style = Type.caption2, color = Horizon.muted)
            val playable = tracks.filterNotNull()
            if (playable.isNotEmpty()) Row(
                Modifier.heightIn(min = 32.dp).clip(CircleShape).clickable(role = Role.Button) { app.listening.play(playable.first(), playable.drop(1)) }
                    .padding(horizontal = 6.dp),
                Arrangement.spacedBy(3.dp), Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.PlayArrow, null, Modifier.size(16.dp), tint = Horizon.accent)
                Text(tr("شغّل الجزء"), style = Type.caption2.bold(), color = Horizon.accent)
            }
        }
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Horizon.card)) {
            group.surahs.forEachIndexed { index, surah ->
                if (index > 0) HorizontalDivider(Modifier.padding(start = 12.dp), color = Horizon.track)
                SurahRow(surah, tracks[index])
            }
        }
    }
}

@Composable
private fun SurahRow(surah: SurahInfo, track: AudioTrack?) {
    val listening = LocalContext.current.waqar.listening
    val current = track != null && track == listening.currentTrack
    Row(
        Modifier.fillMaxWidth().background(if (current) Horizon.soft else Color.Transparent).alpha(if (track == null) 0.45f else 1f)
            .padding(start = 10.dp, end = 4.dp, top = 6.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        SurahNumber(surah.number)
        Column(Modifier.weight(1f).padding(horizontal = 10.dp)) {
            Text(surah.title, style = Type.surahName(17), color = Horizon.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(surah.ayahCountText + tr(" · ص {}", surah.firstPage) + if (track == null) tr(" · غير مسجّلة لهذا القارئ") else "",
                style = Type.caption2, color = Horizon.muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        if (track != null) {
            FavoriteButton(surah.number, surah.title)
            DownloadButton(track, surah.title)
            val playing = current && listening.isPlaying
            IconButton({ if (current) listening.togglePause() else listening.play(track) }, Modifier.size(44.dp)) {
                Icon(if (playing) Icons.Rounded.PauseCircle else Icons.Rounded.PlayCircleOutline,
                    if (playing) tr("إيقاف مؤقت {}", surah.title) else tr("تشغيل {}", surah.title), tint = Horizon.accent)
            }
        }
    }
}

@Composable
private fun DownloadButton(track: AudioTrack, title: String) {
    val listening = LocalContext.current.waqar.listening
    val downloads = listening.downloads
    val progress = downloads.running[track.id]
    var menu by remember { mutableStateOf(false) }
    when {
        progress != null -> IconButton({ downloads.cancel(track) }, Modifier.size(44.dp).semantics { contentDescription = tr("جارٍ تنزيل {}، اضغط للإلغاء", title) }) {
            // Turning until the first bytes arrive, then filling.
            if (progress > 0) CircularProgressIndicator({ progress }, Modifier.size(22.dp), Horizon.accent, 2.dp, Horizon.track)
            else CircularProgressIndicator(Modifier.size(22.dp), Horizon.accent, 2.dp)
            Icon(Icons.Rounded.Close, null, Modifier.size(12.dp), tint = Horizon.muted)
        }
        track.id in downloads.savedIds -> Box {
            IconButton({ menu = true }, Modifier.size(44.dp)) { Icon(Icons.Rounded.CheckCircle, tr("{} منزّلة، اضغط للحذف", title), tint = Horizon.accent) }
            DropdownMenu(menu, { menu = false }, containerColor = Horizon.card) {
                DropdownMenuItem({ Text(tr("حذف التنزيل"), style = Type.subheadline, color = adaptive(0xA8402F, 0xE8907F)) }, {
                    menu = false
                    if (track == listening.currentTrack) listening.stop()
                    downloads.delete(track)
                })
            }
        }
        else -> IconButton({ downloads.start(track) }, Modifier.size(44.dp)) {
            Icon(Icons.Outlined.ArrowCircleDown, tr("تنزيل {} للاستماع دون اتصال", title), tint = Horizon.muted)
        }
    }
}

/** Jumps to a juz. With little height there are fewer marks, and with none to spare there are none (D153). */
@Composable
private fun JuzMarks(groups: List<JuzGroup>, list: LazyListState, modifier: Modifier) = BoxWithConstraints(modifier.fillMaxHeight().width(28.dp)) {
    val scope = rememberCoroutineScope()
    val marks = listOf(listOf(1, 3, 5, 8, 10, 13, 15, 18, 20, 23, 25, 28, 30), listOf(1, 10, 20, 30)).firstOrNull { 26.dp * it.size + 20.dp <= maxHeight }
    if (marks != null) Column(Modifier.fillMaxSize().padding(vertical = 10.dp), Arrangement.SpaceBetween, Alignment.CenterHorizontally) {
        for (juz in marks) Box(
            Modifier.size(26.dp).clip(CircleShape).clickable(role = Role.Button) {
                // The first juz shown at or after the mark; item 0 is the empty strip.
                val index = groups.indexOfFirst { it.juz >= juz }
                if (index >= 0) scope.launch { list.animateScrollToItem(index + 1) }
            }.semantics(mergeDescendants = true) { contentDescription = tr("انتقل إلى الجزء {}", juz) },
            Alignment.Center,
        ) { Text("$juz", Modifier.clearAndSetSemantics {}, style = Type.caption2.semibold().copy(fontSize = 10.sp), color = Horizon.muted) }
    }
}
