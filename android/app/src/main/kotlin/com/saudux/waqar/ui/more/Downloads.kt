package com.saudux.waqar.ui.more

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ArrowCircleDown
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.EncItem
import com.saudux.waqar.core.EncKind
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.EncStore
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.waqar
import kotlinx.coroutines.launch

/** The colours of the place it stands in: a page of the app, or the mushaf being read. */
internal data class DownloadInk(val accent: Color, val onAccent: Color, val text: Color, val track: Color)

/**
 * D281: a published text that is not on the phone yet: the button with its size, then the part received and a way to stop,
 * and after a failure the reason and «إعادة المحاولة». Nothing is downloaded before the tap.
 */
@Composable
internal fun DownloadBlock(kind: EncKind, id: String, action: String, ink: DownloadInk, modifier: Modifier = Modifier, onReady: () -> Unit = {}) {
    val store = LocalContext.current.waqar.enc
    val scope = rememberCoroutineScope()
    val item = store.index?.item(kind, id)
    LaunchedEffect(item == null) { if (item == null) store.refresh() }
    Column(modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp), Alignment.CenterHorizontally) {
        val progress = store.progress(kind, id)
        when {
            item == null && store.isRefreshing -> Note(tr("جارٍ تحميل القائمة…"), ink)
            item == null -> {
                Note(tr("تعذّر عرض القائمة. تحقّق من الاتصال ثم أعد المحاولة."), ink)
                Pill(tr("إعادة المحاولة"), true, ink) { scope.launch { store.refresh(force = true) } }
            }
            progress != null -> DownloadProgress(kind, item, progress, ink)
            else -> {
                val failure = store.failure(kind, id)
                val failed = failure != null
                when (failure) {
                    null -> {}
                    EncStore.Failure.NO_SPACE -> Note(tr("لا توجد مساحة كافية على الجوال."), ink)
                    EncStore.Failure.DAMAGED -> Note(tr("الملف تالف. نزّله مرة أخرى."), ink)
                    EncStore.Failure.OTHER -> Note(tr("تعذّر التنزيل") + ". " + tr("تحقّق من الاتصال ثم أعد المحاولة."), ink)
                }
                Pill((if (failed) tr("إعادة المحاولة") else action) + " · " + sizeText(item), failed, ink) { store.download(kind, item, onReady) }
            }
        }
    }
}

@Composable
internal fun DownloadProgress(kind: EncKind, item: EncItem, progress: Float, ink: DownloadInk) {
    val store = LocalContext.current.waqar.enc
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        Column(Modifier.weight(1f), Arrangement.spacedBy(6.dp)) {
            Text(tr("جارٍ التنزيل… {}", "${(progress * 100).toInt()}%"), style = Type.footnote, color = ink.text)
            LinearProgressIndicator({ progress }, Modifier.fillMaxWidth(), color = ink.accent, trackColor = ink.track, drawStopIndicator = {})
        }
        IconButton({ store.cancel(kind, item.id) }) { Icon(Icons.Rounded.Close, tr("إلغاء التنزيل"), tint = ink.text) }
    }
}

@Composable
private fun Note(text: String, ink: DownloadInk) = Text(text, Modifier.fillMaxWidth(), style = Type.footnote, color = ink.text, textAlign = TextAlign.Center)

@Composable
private fun Pill(text: String, again: Boolean, ink: DownloadInk, onClick: () -> Unit) = Box(
    Modifier.clip(CircleShape).background(ink.accent).clickable(role = Role.Button, onClick = onClick).heightIn(min = 48.dp).padding(horizontal = 18.dp, vertical = 8.dp), Alignment.Center,
) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(if (again) Icons.Rounded.Refresh else Icons.Outlined.ArrowCircleDown, null, Modifier.size(20.dp), tint = ink.onAccent)
        Text(text, Modifier.weight(1f, fill = false), style = Type.subheadline.bold(), color = ink.onAccent, textAlign = TextAlign.Center)
    }
}

/** «1.4 م.ب», kept in its own order inside a line of any direction. */
internal fun sizeText(item: EncItem): String = tr("{} م.ب", item.megabytes).let { size ->
    // A right-to-left mark keeps the number from joining a Latin word before it.
    if (size.any { it in '\u0621'..'\u06D3' }) "\u200F$size" else "\u2066$size\u2069"
}
