package com.saudux.waqar.ui.listening

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.PersonOutline
import androidx.compose.material.icons.rounded.VerticalAlignBottom
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.quran.Shelf
import com.saudux.waqar.ui.quran.ShelfButton
import com.saudux.waqar.ui.quran.ShelfCaption
import com.saudux.waqar.ui.quran.ShelfDots
import com.saudux.waqar.ui.quran.ShelfTool
import com.saudux.waqar.ui.quran.ShelfTools
import com.saudux.waqar.waqar
import kotlinx.coroutines.launch

/** «التلاوات» on the Quran tab (owner, 2026-12-20, «الرف»): the reciters side by side, the one last heard in the middle, and four ways in. */
@Composable
fun ListeningHome() = Column {
    val app = LocalContext.current.waqar
    val router = LocalRouter.current
    val scope = rememberCoroutineScope()
    val listening = app.listening
    val library = app.library
    // D243: not remembered, so the panel's order and names show at once.
    val reciters = Reciter.entries.filter { library.audio.surahs(it).isNotEmpty() }
    if (reciters.isEmpty()) return@Column
    val saved = listening.resume
    val start = remember { reciters.indexOfFirst { it.key == (listening.currentTrack?.reciter ?: saved?.reciterKey ?: app.prefs.reciter.value) }.coerceAtLeast(0) }
    val state = rememberPagerState(start) { reciters.size }
    val reciter = reciters[state.currentPage.coerceAtMost(reciters.lastIndex)]
    val current = listening.currentTrack?.takeIf { it.reciter == reciter.key }
    val stopped = saved?.takeIf { current == null && it.reciterKey == reciter.key }
    val surah = current?.surah ?: stopped?.surah ?: listening.lastSurah(reciter) ?: library.firstSurah(reciter)

    fun listen() {
        app.prefs.reciter.value = reciter.key
        when {
            current != null -> listening.togglePause()
            stopped != null -> listening.resumeLast()
            else -> library.audio.track(reciter, surah)?.let { listening.play(it) }
        }
    }
    /** The pages behind the buttons open in the voice that is shown. */
    fun open(screen: Screen) { app.prefs.reciter.value = reciter.key; router.push(screen) }

    Shelf(state, { reciters[it].key }) { index ->
        // As tall as the page on the other side, so nothing moves when the side changes.
        Box(Modifier.height(343.dp), Alignment.Center) {
            ReciterPhoto(reciters[index].key, 224.dp, Modifier.padding(bottom = 24.dp).shadow(12.dp, CircleShape, ambientColor = Horizon.shadow.copy(alpha = 0.5f), spotColor = Horizon.shadow.copy(alpha = 0.6f))
                .background(Horizon.card, CircleShape).clip(CircleShape)
                .clickable(role = Role.Button) { if (index == state.currentPage) listen() else scope.launch { state.animateScrollToPage(index) } }
                .semantics { contentDescription = reciters[index].title }.padding(6.dp), CircleShape)
        }
    }
    val position = if (current != null) listening.position else stopped?.position ?: 0.0
    val duration = if (current != null) listening.duration else stopped?.duration ?: 0.0
    ShelfCaption(reciter.title, library.surahLabel(surah) + if (duration > 0) " · " + tr("{} من {}", clock(position), clock(duration)) else "")
    ShelfDots(reciters.size, state.currentPage)
    val playing = current != null && listening.isPlaying
    ShelfButton(when { playing -> tr("إيقاف مؤقت"); current != null || stopped != null -> tr("تابع الاستماع"); else -> tr("استمع") }, playIcon(playing), ::listen)
    Spacer(Modifier.height(24.dp))
    ShelfTools(
        ShelfTool(tr("السور"), Icons.AutoMirrored.Rounded.FormatListBulleted) { open(Screen.Recitations()) },
        ShelfTool(tr("القراء"), Icons.Rounded.PersonOutline) { router.push(Screen.Reciters) },
        ShelfTool(tr("المفضلة"), Icons.Rounded.FavoriteBorder) { open(Screen.FavoriteRecitations) },
        ShelfTool(tr("التنزيلات"), Icons.Rounded.VerticalAlignBottom) { open(Screen.Recitations(downloaded = true)) },
    )
}
