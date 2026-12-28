package com.saudux.waqar.ui.share

import android.graphics.Bitmap
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.PhotoCamera
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.PhotoCamera
import androidx.compose.material.icons.rounded.SaveAlt
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.RecentShare
import com.saudux.waqar.core.RecentShares
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.Prefs
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.waqar
import kotlinx.coroutines.launch

/** Adds a shared card to «الأخيرة» (D109). [text] is for a text that is not in the share lists (D112). */
internal fun Prefs.remember(card: ShareCard, text: String? = null) {
    val share = RecentShare(card.kind.id, card.item.id, card.template.id, card.font.id, text)
    recentShares.value = RecentShares.toJson(RecentShares.adding(share, RecentShares.parse(recentShares.value)))
}

/** «مشاركة», then a round button for each other place (D224). Snapchat and Instagram show only when installed. */
@Composable
internal fun ShareDock(card: ShareCard, page: SharePage, modifier: Modifier, onNotice: (String) -> Unit) {
    val context = LocalContext.current
    ShareDock(modifier, onNotice, { CardArt.picture(context, card, page.shift) }) {
        context.waqar.prefs.remember(card, card.item.text.takeIf { card.item == page.extra })
    }
}

/** The same buttons for another [picture] of 1080 x 1920 (D266); [onUsed] runs once it has been drawn. */
@Composable
internal fun ShareDock(modifier: Modifier, onNotice: (String) -> Unit, picture: suspend () -> Bitmap, onUsed: () -> Unit = {}) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var busy by remember { mutableStateOf(false) }
    val failed = tr("لم تُحفظ، حاول مرة أخرى")
    fun saved(done: Boolean) = onNotice(if (done) tr("حُفظت في الصور") else failed)

    /** Draws the picture away from the main thread, remembers the card, then hands the picture over. */
    fun use(then: suspend (ByteArray) -> Unit) {
        if (busy) return
        busy = true
        scope.launch {
            try {
                val jpeg = runCatching { ShareTargets.jpeg(picture()) }.getOrNull()
                if (jpeg == null) onNotice(failed) else { onUsed(); then(jpeg) }
            } finally { busy = false }
        }
    }
    suspend fun link(jpeg: ByteArray) = runCatching { ShareTargets.link(context, jpeg) }.getOrElse { onNotice(failed); null }

    // Before Android 10 an app may add a photo only with a permission for all of them, so the user picks the place.
    var waiting by remember { mutableStateOf<ByteArray?>(null) }
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("image/jpeg")) { place ->
        val jpeg = waiting
        waiting = null
        if (place != null && jpeg != null) scope.launch { saved(ShareTargets.write(context, place, jpeg)) }
    }

    Row(modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 10.dp, bottom = 14.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        Row(
            Modifier.weight(1f).heightIn(min = 54.dp).clip(CircleShape).background(Horizon.accent).clickable(role = Role.Button) {
                use { link(it)?.let { picture -> ShareTargets.openSheet(context, picture) } }
            }.padding(horizontal = 12.dp),
            Arrangement.spacedBy(9.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.Share, null, Modifier.size(22.dp), tint = Horizon.onAccent)
            Text(tr("مشاركة"), style = Type.headline.bold(), color = Horizon.onAccent, maxLines = 1)
        }
        if (remember { ShareTargets.isInstalled(context, ShareTargets.SNAPCHAT) } && PanelSettings.shows(PanelLook.Part.SHARE_SNAPCHAT)) {
            RoundButton(Icons.Rounded.PhotoCamera, tr("سناب شات"), Color.Black, SolidColor(hex(0xFFFC00))) {
                use { link(it)?.let { picture -> if (!ShareTargets.openSnapchat(context, picture)) onNotice(tr("لم نتمكن من فتح سناب شات")) } }
            }
        }
        if (remember { ShareTargets.isInstalled(context, ShareTargets.INSTAGRAM) } && PanelSettings.shows(PanelLook.Part.SHARE_INSTAGRAM)) {
            RoundButton(Icons.Outlined.PhotoCamera, tr("ستوري إنستقرام"), Color.White, instagramColours) {
                use {
                    val picture = link(it) ?: return@use
                    if (!ShareTargets.openInstagram(context, picture)) ShareTargets.openSheet(context, picture)
                    else if (ShareTargets.storeLink != null) onNotice(tr("الرابط منسوخ، أضفه بملصق الرابط"))
                }
            }
        }
        RoundButton(Icons.Rounded.SaveAlt, tr("حفظ الصورة"), Horizon.ink, SolidColor(Horizon.card), Horizon.muted.copy(alpha = 0.25f)) {
            use {
                if (Build.VERSION.SDK_INT >= 29) saved(ShareTargets.save(context, it))
                else { waiting = it; picker.launch("waqar.jpg") }
            }
        }
    }
}

private val instagramColours = Brush.linearGradient(
    listOf(hex(0xF9CE34), hex(0xEE2A7B), hex(0x6228D7)), start = Offset(0f, Float.POSITIVE_INFINITY), end = Offset(Float.POSITIVE_INFINITY, 0f),
)

@Composable
private fun RoundButton(icon: ImageVector, label: String, ink: Color, ground: Brush, edge: Color = Color.Transparent, onClick: () -> Unit) = Box(
    Modifier.size(54.dp).clip(CircleShape).background(ground).border(1.dp, edge, CircleShape).clickable(role = Role.Button, onClick = onClick),
    Alignment.Center,
) { Icon(icon, label, Modifier.size(25.dp), tint = ink) }
