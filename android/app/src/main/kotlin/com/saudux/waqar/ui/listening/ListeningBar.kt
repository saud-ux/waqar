package com.saudux.waqar.ui.listening

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.saudux.waqar.audio.PlayState
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.waqar

/** Said when a recording cannot be loaded. */
internal val LOAD_FAILED: String get() = tr("تعذّر تحميل التسجيل. تحقّق من الاتصال ثم أعد المحاولة.")

/** The recitation player above the tab bar, on every page (D78). */
@Composable
fun ListeningBar(onOpen: () -> Unit) {
    val app = LocalContext.current.waqar
    val listening = app.listening
    val track = listening.currentTrack ?: return
    val failed = listening.state == PlayState.FAILED
    Row(
        Modifier.padding(start = 10.dp, end = 10.dp, top = 8.dp).fillMaxWidth().heightIn(min = 52.dp).clip(CircleShape).background(Horizon.chip).padding(end = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            Modifier.weight(1f).clickable(onClickLabel = tr("يفتح شاشة التشغيل الكاملة"), onClick = onOpen).padding(start = 12.dp, top = 6.dp, bottom = 6.dp),
            Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
        ) {
            ReciterPhoto(track.reciter, 34.dp)
            Column {
                Text(app.library.surahLabel(track.surah), style = Type.subheadline.bold(), color = Horizon.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(if (failed) LOAD_FAILED else Reciter.of(track.reciter)?.title.orEmpty(), style = Type.caption2, color = Horizon.muted,
                    maxLines = if (failed) 2 else 1, overflow = TextOverflow.Ellipsis)
            }
        }
        IconButton(listening::togglePause, Modifier.size(44.dp)) {
            Icon(playIcon(listening.isPlaying), when { listening.isPlaying -> tr("إيقاف مؤقت"); failed -> tr("إعادة المحاولة"); else -> tr("متابعة") },
                Modifier.size(26.dp), tint = Horizon.ink)
        }
        IconButton(listening::stop, Modifier.size(44.dp)) { Icon(Icons.Rounded.Close, tr("إيقاف التلاوة"), Modifier.size(19.dp), tint = Horizon.ink) }
    }
}
