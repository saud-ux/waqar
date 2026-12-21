package com.saudux.waqar.ui.listening

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.PauseCircle
import androidx.compose.material.icons.rounded.PlayCircleOutline
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPage
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/** «قائمة القراء»: a row opens the surahs in that voice (D136); its button plays at once. */
@Composable
fun RecitersScreen() {
    val app = LocalContext.current.waqar
    val router = LocalRouter.current
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).statusBarsPadding().padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 24.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            IconButton({ router.back() }, Modifier.size(44.dp)) { Icon(Icons.AutoMirrored.Rounded.ArrowBack, tr("رجوع"), tint = Horizon.ink) }
            Text(tr("التلاوات"), Modifier.semantics { heading() }, style = Type.title.bold(), color = Horizon.ink)
        }
        Text(tr("استمع إلى القرآن بأصوات قراء معتمدين"), Modifier.padding(start = 4.dp, top = 6.dp), style = Type.subheadline, color = Horizon.muted)
        val shape = RoundedCornerShape(20.dp)
        Column(Modifier.padding(top = 20.dp).fillMaxWidth().background(Horizon.card, shape).border(1.dp, Horizon.track, shape).padding(6.dp)) {
            Reciter.entries.filter { app.library.audio.surahs(it).isNotEmpty() }.forEachIndexed { index, reciter ->
                if (index > 0) HorizontalDivider(Modifier.padding(horizontal = 10.dp), color = Horizon.track)
                ReciterRow(reciter)
            }
        }
        Row(
            Modifier.padding(start = 8.dp, end = 8.dp, top = 24.dp).fillMaxWidth().heightIn(min = 52.dp).clip(CircleShape).background(Horizon.accent)
                .clickable(role = Role.Button) { router.push(Screen.Recitations()) }.padding(horizontal = 22.dp),
            Arrangement.SpaceBetween, Alignment.CenterVertically,
        ) {
            Text(tr("اختيار سورة للاستماع"), style = Type.subheadline.bold(), color = Horizon.onAccent)
            Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = Horizon.onAccent)
        }
    }
}

@Composable
private fun ReciterRow(reciter: Reciter) {
    val app = LocalContext.current.waqar
    val router = LocalRouter.current
    val listening = app.listening
    val loaded = listening.currentTrack?.reciter
    val playing = loaded == reciter.key && listening.isPlaying
    val highlighted = reciter.key == (loaded ?: app.prefs.reciter.value)
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(if (highlighted) Horizon.soft else Color.Transparent)
            .clickable(onClickLabel = tr("يفتح السور لاختيار ما تسمعه بصوته"), role = Role.Button) {
                app.prefs.reciter.value = reciter.key
                router.push(Screen.Recitations())
            }
            .semantics { selected = highlighted }.padding(horizontal = 10.dp, vertical = 9.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        ReciterPhoto(reciter.key, 50.dp)
        Text(reciter.title, Modifier.weight(1f), style = Type.body.semibold(), color = Horizon.ink)
        IconButton({
            app.prefs.reciter.value = reciter.key
            // The reciter already loaded pauses or goes on; another one starts at their last surah.
            if (loaded == reciter.key) listening.togglePause()
            else app.library.audio.track(reciter, listening.lastSurah(reciter) ?: app.library.firstSurah(reciter))?.let { listening.play(it) }
        }, Modifier.size(44.dp)) {
            Box(Modifier.size(40.dp).background(if (playing) Horizon.accent else Horizon.soft, CircleShape), Alignment.Center) {
                Icon(playIcon(playing), if (playing) tr("إيقاف {}", reciter.title) else tr("تشغيل {}", reciter.title), Modifier.size(22.dp),
                    tint = if (playing) Horizon.onAccent else Horizon.accent)
            }
        }
    }
}

/** «المفضلة»: the surahs marked ♡, in the chosen reciter's voice. */
@Composable
fun FavoriteRecitationsScreen() = WaqarPage(tr("المفضلة"), Horizon.page) {
    val app = LocalContext.current.waqar
    val reciter = app.library.chosenReciter(app.prefs.reciter.value)
    val favorites = app.listening.favorites
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        if (reciter != null) Text(tr("بصوت {}", reciter.title), style = Type.subheadline, color = Horizon.muted)
        if (favorites.isEmpty()) Column(Modifier.fillMaxWidth().padding(vertical = 40.dp), Arrangement.spacedBy(10.dp), Alignment.CenterHorizontally) {
            Icon(Icons.Rounded.FavoriteBorder, null, Modifier.size(40.dp), tint = Horizon.gold)
            Text(tr("لا توجد سور في المفضلة بعد"), style = Type.headline, color = Horizon.ink)
            Text(tr("اضغط ♡ بجانب أي سورة في «فهرس السور» لتظهر هنا."), style = Type.subheadline, color = Horizon.muted, textAlign = TextAlign.Center)
        }
        else Column(Modifier.fillMaxWidth().background(Horizon.card, RoundedCornerShape(18.dp))) {
            favorites.forEachIndexed { index, surah ->
                if (index > 0) HorizontalDivider(Modifier.padding(horizontal = 10.dp), color = Horizon.track)
                FavoriteRow(surah, reciter)
            }
        }
    }
}

@Composable
private fun FavoriteRow(surah: Int, reciter: Reciter?) {
    val app = LocalContext.current.waqar
    val listening = app.listening
    val title = app.library.surahTitle(surah)
    val track = reciter?.let { app.library.audio.track(it, surah) }
    Row(Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
        SurahNumber(surah)
        Text(title, Modifier.weight(1f).padding(horizontal = 10.dp), style = Type.mushaf(17), color = Horizon.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
        FavoriteButton(surah, title)
        val playing = track != null && track == listening.currentTrack && listening.isPlaying
        IconButton({ if (playing) listening.togglePause() else track?.let { listening.play(it) } }, Modifier.size(44.dp), enabled = track != null) {
            Icon(if (playing) Icons.Rounded.PauseCircle else Icons.Rounded.PlayCircleOutline, if (playing) tr("إيقاف مؤقت {}", title) else tr("تشغيل {}", title),
                tint = if (track != null) Horizon.accent else Horizon.muted)
        }
    }
}

@Composable
internal fun FavoriteButton(surah: Int, title: String) {
    val listening = LocalContext.current.waqar.listening
    val marked = surah in listening.favorites
    IconButton({ listening.toggleFavorite(surah) }, Modifier.size(44.dp)) {
        Icon(if (marked) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
            if (marked) tr("إزالة {} من المفضلة", title) else tr("إضافة {} إلى المفضلة", title), Modifier.size(21.dp), tint = if (marked) Horizon.gold else Horizon.muted)
    }
}
