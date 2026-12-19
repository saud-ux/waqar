package com.saudux.waqar.ui.share

import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.PhotoCamera
import androidx.compose.material.icons.rounded.IosShare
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
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.RecentShare
import com.saudux.waqar.core.RecentShares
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

/** One row of named round buttons, like a share sheet (D151). Snapchat and Instagram show only when installed. */
@Composable
internal fun ShareDock(card: ShareCard, page: SharePage, modifier: Modifier, onNotice: (String) -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var busy by remember { mutableStateOf(false) }
    val failed = "ما انحفظت، حاول مرة ثانية"
    fun saved(done: Boolean) = onNotice(if (done) "انحفظت في الصور" else failed)

    /** Draws the picture away from the main thread, remembers the card, then hands the picture over. */
    fun use(then: suspend (ByteArray) -> Unit) {
        page.peek = false
        if (busy) return
        busy = true
        val text = card.item.text.takeIf { page.pinned != null }
        scope.launch {
            try {
                val jpeg = runCatching { ShareTargets.jpeg(CardArt.picture(context, card, page.shift)) }.getOrNull()
                if (jpeg == null) onNotice(failed) else { context.waqar.prefs.remember(card, text); then(jpeg) }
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

    Row(
        modifier.fillMaxWidth().background(Horizon.card.copy(alpha = 0.97f)).padding(horizontal = 16.dp, vertical = 10.dp),
        Arrangement.spacedBy(4.dp),
    ) {
        if (remember { ShareTargets.isInstalled(context, ShareTargets.SNAPCHAT) }) {
            DockButton(Icons.Rounded.PhotoCamera, "سناب", "سناب شات", Color.Black, SolidColor(hex(0xFFFC00))) {
                use { link(it)?.let { picture -> if (!ShareTargets.openSnapchat(context, picture)) onNotice("ما قدرنا نفتح سناب شات") } }
            }
        }
        if (remember { ShareTargets.isInstalled(context, ShareTargets.INSTAGRAM) }) {
            DockButton(Icons.Outlined.PhotoCamera, "ستوري", "ستوري إنستقرام", Color.White, instagramColours) {
                use {
                    val picture = link(it) ?: return@use
                    if (!ShareTargets.openInstagram(context, picture)) ShareTargets.openSheet(context, picture)
                    else if (ShareTargets.storeLink != null) onNotice("الرابط منسوخ، أضفه بملصق الرابط")
                }
            }
        }
        DockButton(Icons.Rounded.IosShare, "مشاركة", "مشاركة", Horizon.onAccent, SolidColor(Horizon.accent)) {
            use { link(it)?.let { picture -> ShareTargets.openSheet(context, picture) } }
        }
        DockButton(Icons.Rounded.SaveAlt, "حفظ", "حفظ الصورة", Horizon.ink, SolidColor(Horizon.track)) {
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

/** A round button with its name under it; the whole column is the tap target. */
@Composable
private fun RowScope.DockButton(icon: ImageVector, title: String, label: String, ink: Color, ground: Brush, onClick: () -> Unit) = Column(
    Modifier.weight(1f).clip(RoundedCornerShape(16.dp)).clickable(role = Role.Button, onClick = onClick),
    Arrangement.spacedBy(5.dp), Alignment.CenterHorizontally,
) {
    Box(Modifier.size(52.dp).background(ground, CircleShape), Alignment.Center) { Icon(icon, null, tint = ink) }
    Text(title, Modifier.clearAndSetSemantics { contentDescription = label }, style = Type.caption, color = Horizon.ink,
        maxLines = 1, overflow = TextOverflow.Ellipsis)
}

/** D172, above the tab bar: the small photo, «مشاركة» and the text's name, in white on the photo's own colour. */
@Composable
internal fun FoldedAccessory(card: ShareCard, tint: Color, onClick: () -> Unit) =
    Box(Modifier.fillMaxWidth().padding(start = 12.dp, end = 12.dp, top = 8.dp, bottom = 2.dp)) {
        FoldedButton(card, tint, Modifier.fillMaxWidth(), photoWidth = 18, onClick)
    }

/** The same button on the page, while the recitation player has the place above the tab bar. */
@Composable
internal fun FloatingShareButton(card: ShareCard, tint: Color, onClick: () -> Unit) =
    FoldedButton(card, tint, Modifier.shadow(10.dp, CircleShape), photoWidth = 16, onClick)

@Composable
private fun FoldedButton(card: ShareCard, tint: Color, modifier: Modifier, photoWidth: Int, onClick: () -> Unit) = Row(
    modifier.heightIn(min = 48.dp).clip(CircleShape).background(tint)
        .clickable(onClickLabel = "يفتح أزرار المشاركة", role = Role.Button, onClick = onClick)
        .semantics { contentDescription = "مشاركة البطاقة" }.padding(horizontal = 14.dp, vertical = 8.dp),
    Arrangement.spacedBy(7.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
) {
    val shape = RoundedCornerShape(4.dp)
    rememberSharePhoto(card.template, small = true)?.let {
        Image(remember(it) { it.asImageBitmap() }, null,
            Modifier.size(photoWidth.dp, (photoWidth * 5 / 3).dp).clip(shape).border(1.dp, Color.White.copy(alpha = 0.6f), shape),
            contentScale = ContentScale.Crop)
    }
    Icon(Icons.Rounded.IosShare, null, Modifier.size(17.dp), tint = Color.White)
    Text("مشاركة", Modifier.clearAndSetSemantics {}, style = Type.subheadline.bold(), color = Color.White, maxLines = 1)
    Text(card.item.reference ?: card.kind.title, Modifier.weight(1f, fill = false).clearAndSetSemantics {}, style = Type.caption,
        color = Color.White.copy(alpha = 0.72f), maxLines = 1, overflow = TextOverflow.Ellipsis)
}
