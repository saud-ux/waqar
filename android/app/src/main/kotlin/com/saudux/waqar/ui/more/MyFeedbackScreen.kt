package com.saudux.waqar.ui.more

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Eco
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.FeedbackKind
import com.saudux.waqar.data.FeedbackStatus
import com.saudux.waqar.data.FeedbackStore
import com.saudux.waqar.data.SentNote
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.adaptive
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.semibold
import java.time.Instant
import java.time.ZoneId
import kotlinx.coroutines.launch

/** The notes sent from this phone, newest first, each with where it is and the owner's reply (D183, D184). */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MyFeedbackScreen() {
    val context = LocalContext.current
    val store = remember { FeedbackStore.of(context) }
    val scope = rememberCoroutineScope()
    var refreshing by remember { mutableStateOf(false) }
    // The notes that were new when the page opened, outlined for this visit only.
    var highlighted by remember { mutableStateOf(emptySet<String>()) }
    fun updated() = store.notes.filter { it.hasUpdate }.map { it.reference }
    LaunchedEffect(Unit) {
        highlighted = updated().toSet()
        store.refresh(force = true)
        highlighted = highlighted + updated()
        store.markSeen()
    }
    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        WaqarTopBar(tr("ملاحظاتي"))
        PullToRefreshBox(refreshing, { refreshing = true; scope.launch { store.refresh(force = true); refreshing = false } }) {
            LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)) {
                if (store.notes.isEmpty()) item {
                    Text(tr("لم ترسل ملاحظات بعد."), Modifier.fillMaxWidth().padding(top = 40.dp), style = Type.body, color = Horizon.muted, textAlign = TextAlign.Center)
                }
                items(store.notes, { it.reference }) { NoteCard(it, it.reference in highlighted) }
            }
        }
    }
}

@Composable
private fun NoteCard(note: SentNote, isNew: Boolean) {
    val outline = if (isNew) Modifier.border(2.dp, adaptive(0xD94B3D, 0xF07A6E).copy(alpha = 0.45f), RoundedCornerShape(22.dp)) else Modifier
    Column(
        Modifier.fillMaxWidth().horizonCard(22.dp).then(outline).padding(16.dp)
            .semantics(mergeDescendants = true) { stateDescription = tr("الحالة: {}", note.status.title) },
        Arrangement.spacedBy(12.dp),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(8.dp).background(if (note.kind == FeedbackKind.PROBLEM.id) adaptive(0xC4574A, 0xF0A07A) else Horizon.gold, CircleShape))
            Text(note.kindTitle, Modifier.weight(1f), style = Type.subheadline.bold(), color = Horizon.ink)
            Text(dayText(note.sentAt) + tr("، ") + Arabic.time(Instant.ofEpochMilli(note.sentAt), ZoneId.systemDefault()), style = Type.caption, color = Horizon.muted)
        }
        Text(note.message, Modifier.fillMaxWidth(), style = Type.body.copy(lineHeight = 28.sp), color = Horizon.ink)
        val step = note.status.step
        if (step != null) Progress(step)
        else Text(tr("اطّلعنا عليها، شكرًا لك."), Modifier.fillMaxWidth().background(Horizon.chip, RoundedCornerShape(12.dp)).padding(horizontal = 12.dp, vertical = 8.dp),
            style = Type.footnote, color = Horizon.muted)
        note.reply?.let { Reply(it, note.repliedAt) }
    }
}

@Composable
private fun Reply(text: String, at: Long?) = Column(
    Modifier.fillMaxWidth().background(adaptive(0xE5EEE6, 0x22302A), RoundedCornerShape(topStart = 18.dp, topEnd = 18.dp, bottomEnd = 6.dp, bottomStart = 18.dp))
        .padding(horizontal = 14.dp, vertical = 10.dp),
    Arrangement.spacedBy(4.dp),
) {
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        val green = adaptive(0x23472F, 0xCFE3D5)
        Icon(Icons.Rounded.Eco, null, Modifier.size(16.dp), tint = green)
        Text(tr("رد فريق وقار"), Modifier.weight(1f), style = Type.footnote.bold(), color = green)
        if (at != null) Text(dayText(at), style = Type.caption, color = Horizon.muted)
    }
    Text(text, Modifier.fillMaxWidth(), style = Type.body.copy(lineHeight = 28.sp), color = Horizon.ink)
}

/** «وصلت ← قيد المعالجة ← تمت», filled up to the note's step; green once done. */
@Composable
private fun Progress(step: Int) {
    val tint = if (step == 2) adaptive(0x2C6B45, 0x84CFA0) else Horizon.accent
    Row(Modifier.fillMaxWidth().clearAndSetSemantics {}, Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
        FeedbackStatus.entries.filter { it.step != null }.forEachIndexed { index, status ->
            val reached = index <= step
            if (index > 0) Box(Modifier.weight(1f).height(3.dp).background(if (reached) tint else Horizon.track, CircleShape))
            Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(12.dp).background(if (reached) tint else Horizon.card, CircleShape).border(2.dp, if (reached) tint else Horizon.track, CircleShape))
                Text(status.title, style = if (reached) Type.caption.semibold() else Type.caption, color = if (reached) Horizon.ink else Horizon.muted, maxLines = 1)
            }
        }
    }
}

/** «3 ديسمبر» */
private fun dayText(millis: Long): String {
    val date = Instant.ofEpochMilli(millis).atZone(ZoneId.systemDefault()).toLocalDate()
    return "${date.dayOfMonth} ${HijriDay(date).gregorianMonth}"
}
