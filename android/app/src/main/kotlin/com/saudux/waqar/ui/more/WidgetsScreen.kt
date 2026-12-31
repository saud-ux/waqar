package com.saudux.waqar.ui.more

import android.Manifest
import android.content.Intent
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.PanelLists
import com.saudux.waqar.core.WidgetCatalog
import com.saudux.waqar.core.WidgetCategory
import com.saudux.waqar.core.WidgetEntry
import com.saudux.waqar.core.WidgetLook
import com.saudux.waqar.core.WidgetSize
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.tr
import com.saudux.waqar.notify.LockNotice
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.WaqarPage
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.prayer.openSettings
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import com.saudux.waqar.widget.WidgetLooks
import com.saudux.waqar.widget.Widgets
import java.time.Instant

/**
 * D260 «الويدجت»: the Lock Screen first, then every Home Screen widget by category, each drawn by the widget's own
 * code in its saved look. A tap opens its editor. The page follows «المظهر».
 */
@Composable
fun WidgetsScreen() {
    val context = LocalContext.current
    val saved = WidgetLooks.saved(context)
    val placed = remember { Widgets.placedKinds(context) }
    val hidden = setOfNotNull(WidgetCatalog.NAME.takeIf { context.waqar.library.names == null }, WidgetCatalog.HADITH.takeIf { context.waqar.library.hadiths == null })
    val now = rememberMinute()
    val second = rememberSecond()
    WaqarPage(tr("الويدجت"), background = Horizon.page) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            SectionTitle(tr("شاشة القفل"))
            LockScreenCard(now)
        }
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            SectionTitle(tr("الشاشة الرئيسية"), tr("اضغط أي ويدجت وعدّلها"))
            for (category in WidgetCategory.entries) {
                val entries = PanelLists.arranged(PanelLists.Order.WIDGETS, WidgetCatalog.ALL) { it.id }.filter { it.category == category && it.id !in hidden }
                SectionTitle(category.title, "${entries.size}", top = 8)
                for (row in rows(entries)) {
                    val height = row.maxOf { previewHeight(it) }
                    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp)) {
                        for (entry in row) {
                            val kind = WidgetLooks.kind(entry) ?: continue
                            WidgetCard(entry, saved[entry.id], kind in placed, height, now, second, Modifier.weight(1f))
                        }
                        if (row.size == 1 && row[0].size != WidgetSize.MEDIUM) Spacer(Modifier.weight(1f))
                    }
                }
            }
        }
    }
}

/** The design's grid: two columns, a medium widget across both, in order without filling gaps. */
internal fun rows(entries: List<WidgetEntry>): List<List<WidgetEntry>> {
    val rows = mutableListOf<MutableList<WidgetEntry>>()
    for (entry in entries) {
        val last = rows.lastOrNull()
        if (entry.size != WidgetSize.MEDIUM && last != null && last.size == 1 && last[0].size != WidgetSize.MEDIUM) last += entry
        else rows += mutableListOf(entry)
    }
    return rows
}

/** How big a card's picture is: small .62, medium .66, large .42 of the widget. */
private fun cardScale(entry: WidgetEntry) = when (entry.size) { WidgetSize.SMALL -> 0.62f; WidgetSize.MEDIUM -> 0.66f; WidgetSize.LARGE -> 0.42f }

private fun previewHeight(entry: WidgetEntry): Float {
    val kind = WidgetLooks.kind(entry) ?: return 124f
    return maxOf(124f, kind.sheet.second * cardScale(entry) + 24)
}

@Composable
private fun SectionTitle(title: String, detail: String? = null, top: Int = 0) = Row(
    Modifier.fillMaxWidth().padding(start = 8.dp, end = 8.dp, top = top.dp), Arrangement.SpaceBetween, Alignment.Bottom,
) {
    Text(title, Modifier.semantics { heading() }, style = Type.footnote.bold().copy(fontFamily = WaqarFonts.headings, fontSize = 13.5.sp), color = Horizon.muted)
    if (detail != null) Text(detail, style = Type.caption, color = Horizon.muted)
}

@Composable
private fun WidgetCard(entry: WidgetEntry, look: WidgetLook?, placed: Boolean, height: Float, now: Instant, second: Instant, modifier: Modifier) {
    val router = LocalRouter.current
    val kind = WidgetLooks.kind(entry) ?: return
    val scale = cardScale(entry)
    val picture = rememberWidgetPicture(kind, look, scale, now)
    val changed = look != null && !look.isDefault(entry)
    Column(
        modifier.clip(corners(18.dp)).background(Horizon.card)
            .clickable(role = Role.Button, onClickLabel = tr("عدّل")) { router.push(Screen.WidgetEditor(entry.id)) }
            .semantics(mergeDescendants = true) {},
    ) {
        Box(Modifier.fillMaxWidth().height(height.dp).background(WidgetBackdrop), Alignment.Center) {
            WidgetImage(picture, kind.sheet, scale, now = second)
            if (placed) CardBadge(tr("في جوالك"), filled = false, Modifier.align(Alignment.TopStart))
            if (changed) CardBadge(tr("معدّلة"), filled = true, Modifier.align(Alignment.TopEnd))
        }
        Column(Modifier.padding(horizontal = 12.dp, vertical = 9.dp)) {
            Text(entry.name, style = Type.footnote.semibold(), color = Horizon.ink, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Text(entry.size.title, style = Type.caption.copy(fontSize = 11.5.sp), color = Horizon.muted)
        }
    }
}

@Composable
private fun CardBadge(text: String, filled: Boolean, modifier: Modifier) {
    val dark = LocalLook.current.isDark
    val (ground, ink) = when {
        dark -> Color.Black.copy(alpha = 0.6f) to hex(0xD9B56E)
        filled -> Horizon.accent to Horizon.onAccent
        else -> Color.White.copy(alpha = 0.92f) to Horizon.accent
    }
    Text(text, modifier.padding(7.dp).background(ground, corners(9.dp)).padding(horizontal = 7.dp, vertical = 1.dp),
        style = Type.caption2.bold().copy(fontSize = 10.5.sp), color = ink, maxLines = 1)
}

/**
 * Android's Lock Screen has the next prayer's notice only: the same switch as in «التنبيهات» (D235), one setting
 * in two places. Without Android's permission the switch stays off and asks for it, or opens the phone's page.
 */
@Composable
private fun LockScreenCard(now: Instant) {
    val context = LocalContext.current
    val app = context.waqar
    // Read so the card redraws when the app comes back from the phone's settings.
    app.session.notificationsAllowed
    val allowed = LockNotice.isAllowed(context)
    val on = app.prefs.lockNotice.value && allowed
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        app.prefs.askedForNotifications.value = true
        app.session.refreshWhenOpened()
    }
    Column(Modifier.fillMaxWidth().horizonCard(22.dp).padding(horizontal = 14.dp, vertical = 12.dp), Arrangement.spacedBy(10.dp)) {
        Row(
            Modifier.fillMaxWidth().clip(corners(12.dp)).toggleable(on, role = Role.Switch) { want ->
                when {
                    !want -> LockNotice.turnOff(context)
                    allowed -> LockNotice.turnOn(context)
                    Build.VERSION.SDK_INT >= 33 && !app.prefs.askedForNotifications.value -> {
                        app.prefs.lockNotice.value = true
                        ask.launch(Manifest.permission.POST_NOTIFICATIONS)
                    }
                    else -> {
                        app.prefs.lockNotice.value = true
                        context.openSettings(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName))
                    }
                }
            }.heightIn(min = 48.dp),
            Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
        ) {
            RowIcon(Icons.Rounded.Notifications, 0x7C8FB5, 0x4A5C86)
            Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                Text(tr("الصلاة القادمة على شاشة القفل"), style = Type.body.semibold(), color = Horizon.ink)
                Text(if (allowed) tr("إشعار ثابت بدون صوت") else tr("يحتاج إذن الإشعارات"), style = Type.caption, color = Horizon.muted)
            }
            Switch(on, null, colors = SwitchDefaults.colors(
                checkedThumbColor = Color.White, checkedTrackColor = Horizon.accent, checkedBorderColor = Color.Transparent,
                uncheckedThumbColor = Color.White, uncheckedTrackColor = WidgetEditorColors.switchOff, uncheckedBorderColor = Color.Transparent,
            ))
        }
        if (on) {
            val stored = app.prefs.widgetSnapshot.value
            val content = remember(stored, now) { LockNotice.content(WidgetSnapshot.parse(stored), now) }
            if (content != null) {
                Box(Modifier.fillMaxWidth().clip(corners(18.dp)).background(Brush.verticalGradient(listOf(hex(0x22406F), hex(0x6C86AE)))).padding(horizontal = 12.dp, vertical = 10.dp)) {
                    Column(Modifier.fillMaxWidth().background(Color.White.copy(alpha = 0.88f), corners(16.dp)).padding(horizontal = 12.dp, vertical = 9.dp)) {
                        Text(content.title, style = Type.subheadline.bold().copy(fontFamily = WaqarFonts.headings, fontSize = 13.5.sp), color = hex(0x25372B), maxLines = 1)
                        Text(content.text, style = Type.caption.copy(fontSize = 12.5.sp), color = hex(0x25372B).copy(alpha = 0.75f), maxLines = 1)
                    }
                }
            }
        }
        Text(tr("في أندرويد تعرض شاشة القفل إشعارًا فقط، ويحدد الجوال حجم نصه."), style = Type.caption, color = Horizon.muted)
    }
}
