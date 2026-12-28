package com.saudux.waqar.ui.more

import androidx.activity.compose.LocalActivity
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.collectIsDraggedAsState
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.exclude
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.DirectionsWalk
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Contrast
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.FormatSize
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.WatchLater
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.AppConfig
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.MoreBlock
import com.saudux.waqar.core.MoreRow
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.PanelMore
import com.saudux.waqar.core.PanelOpens
import com.saudux.waqar.core.Ramadan
import com.saudux.waqar.core.UmrahProgress
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.canOpen
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.data.appVersion
import com.saudux.waqar.ui.Appearance
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.calendar.CalendarLeaf
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.rememberPanelOpener
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import com.saudux.waqar.widget.Widgets
import java.time.Instant
import java.time.ZoneId

/** D206. False hides «خط ويدجت شاشة القفل», if the app ships without lock screen widgets. */
private const val SHOWS_LOCK_WIDGET_TEXT = false

/** The calendar leaf, then rows in groups, with the appearance and feedback on the page itself (D51). */
@Composable
fun MoreScreen() {
    val scroll = LocalRouter.current.moreScroll
    val focus = LocalFocusManager.current
    val dragged by scroll.interactionSource.collectIsDraggedAsState()
    LaunchedEffect(dragged) { if (dragged) focus.clearFocus() }
    // The tab bar under the page is already part of the keyboard's height.
    var below by remember { mutableIntStateOf(0) }
    val window = LocalWindowInfo.current
    Column(
        Modifier.fillMaxSize().background(Horizon.page)
            .onGloballyPositioned { below = (window.containerSize.height - it.boundsInWindow().bottom.toInt()).coerceAtLeast(0) }
            .windowInsetsPadding(WindowInsets.ime.exclude(WindowInsets(0, 0, 0, below)))
            .statusBarsPadding().verticalScroll(scroll).padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 28.dp),
        Arrangement.spacedBy(14.dp),
    ) {
        Text(tr("المزيد"), Modifier.padding(horizontal = 4.dp).semantics { heading() }, style = Type.largeTitle.bold(), color = Horizon.ink)
        // D243: the panel's rows (`more_rows`) in its order and words; without the key, the app's own page as it was.
        for (block in PanelMore.blocks(shownRows(RemoteConfig.config))) when (block) {
            is MoreBlock.Title -> GroupTitle(tr(block.arabic))
            is MoreBlock.Rows -> Group {
                block.rows.forEachIndexed { index, row ->
                    if (index > 0) GroupDivider()
                    key(row.id) { MoreRowView(row) }
                }
            }
            is MoreBlock.Card -> key(block.row.id) { MoreCard(block.row) }
        }
        val context = LocalContext.current
        val version = remember { Arabic.westernDigits(appVersion(context)) }
        if (PanelSettings.shows(PanelLook.Part.MORE_VERSION)) Text(tr("الإصدار {}", version), Modifier.fillMaxWidth().padding(top = 4.dp), style = Type.footnote, color = Horizon.muted, textAlign = TextAlign.Center)
    }
}

@Composable
private fun GroupTitle(title: String) =
    Text(title, Modifier.padding(start = 6.dp, end = 6.dp, top = 4.dp).offset(y = 3.dp).semantics { heading() }, style = Type.subheadline.bold(), color = Horizon.muted)

@Composable
private fun Group(content: @Composable ColumnScope.() -> Unit) =
    Column(Modifier.fillMaxWidth().horizonCard(22.dp).clip(corners(22.dp)), content = content)

@Composable
private fun GroupDivider() = HorizontalDivider(Modifier.padding(start = 64.dp), color = Horizon.track)

/**
 * D243: the rows the page shows now: a switch that is off hides its row (D240's "more_share_cards" still does),
 * and so do the app's own conditions.
 */
private fun shownRows(config: AppConfig): List<MoreRow> = PanelMore.of(config.raw).filter { row ->
    when (row.id) {
        "ramadan" -> config.allows(PanelFeatures.RAMADAN)
        "umrah" -> config.allows(PanelFeatures.UMRAH)
        // D240: the control panel can hide the share cards row; the share page still opens from Home and the reminder.
        "share_cards" -> config.allows(AppConfig.MORE_SHARE_CARDS)
        "lock_widget_text" -> SHOWS_LOCK_WIDGET_TEXT
        "feedback" -> config.allows(PanelFeatures.FEEDBACK)
        else -> true
    }
}

/** One row in a group. A null title or subtitle from the panel keeps the app's own words. */
@Composable
private fun MoreRowView(row: MoreRow) {
    val app = LocalContext.current.waqar
    val session = app.session
    when (row.id) {
        "prayer_times" -> Destination(row.title?.let(::tr) ?: tr("مواقيت الصلاة"), row.subtitle?.let(::tr) ?: tr("أوقات اليوم والسنن الرواتب"), Icons.Rounded.WatchLater, 0xD6A954, 0xA5742C, Screen.PrayerTimes)
        "location" -> Destination(row.title?.let(::tr) ?: tr("الموقع"), row.subtitle?.let(::tr) ?: locationDetail(session), Icons.Rounded.LocationOn, 0x3F8A63, 0x1F4A35, Screen.PrayerLocation)
        "notifications" -> {
            val scheduled = app.prefs.scheduledIds.value.split(',').count { it.isNotEmpty() }
            val status = when {
                session.notificationsAllowed -> tr("مسموح · المجدول الآن: {}", scheduled)
                app.prefs.askedForNotifications.value -> tr("متوقفة من إعدادات أندرويد")
                else -> tr("لم يُطلب الإذن بعد")
            }
            Destination(row.title?.let(::tr) ?: tr("التنبيهات"), row.subtitle?.let(::tr) ?: status, Icons.Rounded.Notifications, 0xE0858A, 0xB04E63, Screen.NotificationSettings)
        }
        "adhan_sound" -> Destination(row.title?.let(::tr) ?: tr("صوت الأذان"), row.subtitle?.let(::tr) ?: session.adhanSound.title, Icons.AutoMirrored.Rounded.VolumeUp, 0x58B0AC, 0x27727A, Screen.PrayerSound)
        // D30: all year, a countdown before the month and the board during it.
        "ramadan" -> Destination(row.title?.let(::tr) ?: tr("رمضان"), row.subtitle?.let(::tr) ?: ramadanDetail(session.clock, session.zone), Icons.Rounded.NightsStay, 0x5B5FA3, 0x2D2F66, Screen.Ramadan)
        "umrah" -> Destination(row.title?.let(::tr) ?: tr("العمرة"), row.subtitle?.let(::tr) ?: umrahDetail(app.prefs.umrah.value), Icons.AutoMirrored.Rounded.DirectionsWalk, 0xD6A954, 0xA5742C, Screen.Umrah)
        "share_cards" -> Destination(row.title?.let(::tr) ?: tr("بطاقات للمشاركة"), row.subtitle?.let(::tr) ?: tr("آية أو دعاء أو ذكر بصورة للستوري"), Icons.Rounded.Share, 0xE0858A, 0xB04E63, Screen.Share())
        // D260: the Lock Screen and every widget, last of «التطبيق».
        "widgets" -> Destination(row.title?.let(::tr) ?: tr("الويدجت"), row.subtitle?.let(::tr) ?: tr("شاشة القفل وكل ويدجتات وقار"), WidgetsGlyph, 0x3F8A63, 0x1F4A35, Screen.Widgets, badge = tr("جديد").takeIf { PanelSettings.look.isNew("widgets", own = true) })
        "licenses" -> Destination(row.title?.let(::tr) ?: tr("الحقوق والتراخيص"), row.subtitle?.let(::tr) ?: tr("القرآن، التلاوات، الأذكار، المدن والخطوط"), Icons.Rounded.Description, 0x58B0AC, 0x27727A, Screen.Sources)
        else -> if (row.isLink) LinkRow(row)
    }
}

/** A card of its own on the page. */
@Composable
private fun MoreCard(row: MoreRow) {
    when (row.id) {
        "calendar" -> CalendarLeaf()
        "language" -> LanguageCard(row.title?.let(::tr))
        "appearance" -> AppearanceCard(row.title?.let(::tr), row.subtitle?.let(::tr))
        "lock_widget_text" -> LockWidgetTextCard(row.title, row.subtitle)
        "feedback" -> FeedbackCard(row.title?.let(::tr), row.subtitle?.let(::tr))
    }
}

/** D243: a row the owner added (`link-…`): its words as written, and where it opens through the panel's `opens`. */
@Composable
private fun LinkRow(row: MoreRow) {
    val open = rememberPanelOpener()
    val opens = row.opens ?: PanelOpens.None
    val canOpen = RemoteConfig.config.canOpen(opens)
    Row(
        Modifier.fillMaxWidth().then(if (canOpen) Modifier.clickable { open(opens) } else Modifier).padding(horizontal = 14.dp, vertical = 12.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        RowIcon(if (opens is PanelOpens.Link) Icons.Rounded.Language else Icons.Rounded.AutoAwesome, 0x7C8FB5, 0x4A5C86)
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            Text(tr(row.title.orEmpty()), style = Type.body.semibold(), color = Horizon.ink)
            row.subtitle?.let { Text(tr(it), style = Type.caption, color = Horizon.muted, maxLines = 2, overflow = TextOverflow.Ellipsis) }
        }
        if (canOpen) Chevron()
    }
}

/** D31, D129: chosen on the page; the change fades softly, «تلاشي هادئ» (D231). */
@Composable
private fun AppearanceCard(title: String? = null, subtitle: String? = null) {
    val context = LocalContext.current
    val prefs = context.waqar.prefs
    val activity = LocalActivity.current
    val deviceIsDark = isSystemInDarkTheme()
    val chosen = Appearance.of(prefs.appearance.value)
    ChoiceCard(title ?: tr("المظهر"), subtitle, Icons.Rounded.Contrast, 0xC39A72, 0x87592F) {
        SegmentedChoice(tr("المظهر"), Appearance.entries.map { it to it.title }, chosen) { new ->
            // The widgets follow the look too (design 96).
            val apply = { prefs.appearance.value = new.id; Widgets.refresh(context) }
            if (new.look(deviceIsDark) == chosen.look(deviceIsDark)) apply() else changeLook(activity, apply)
        }
    }
}

/** D206: one text size for every lock screen widget. «كبير» is the standard. */
@Composable
private fun LockWidgetTextCard(title: String? = null, subtitle: String? = null) {
    val context = LocalContext.current
    val saved = context.waqar.prefs.lockWidgetTextSize
    val sizes = listOf("small" to tr("صغير"), "medium" to tr("متوسط"), "large" to tr("كبير"))
    val chosen = sizes.firstOrNull { it.first == saved.value }?.first ?: "large"
    ChoiceCard(title ?: tr("خط ويدجت شاشة القفل"), subtitle ?: tr("لكل ويدجتات وقار على شاشة القفل"), Icons.Rounded.FormatSize, 0x7C8FB5, 0x4A5C86) {
        SegmentedChoice(tr("خط ويدجت شاشة القفل"), sizes, chosen) { saved.value = it; Widgets.refresh(context) }
    }
}

@Composable
internal fun ChoiceCard(title: String, detail: String?, icon: ImageVector, top: Long, bottom: Long, choice: @Composable () -> Unit) =
    Column(Modifier.fillMaxWidth().horizonCard(22.dp).padding(horizontal = 14.dp, vertical = 12.dp), Arrangement.spacedBy(10.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            RowIcon(icon, top, bottom)
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(title, style = Type.body.semibold(), color = Horizon.ink)
                if (detail != null) Text(detail, style = Type.caption, color = Horizon.muted)
            }
        }
        choice()
    }

@Composable
private fun Destination(title: String, detail: String, icon: ImageVector, top: Long, bottom: Long, screen: Screen, badge: String? = null) {
    val router = LocalRouter.current
    Row(
        Modifier.fillMaxWidth().clickable { router.push(screen) }.padding(horizontal = 14.dp, vertical = 12.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        RowIcon(icon, top, bottom)
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            if (badge == null) Text(title, style = Type.body.semibold(), color = Horizon.ink)
            else Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(title, style = Type.body.semibold(), color = Horizon.ink)
                NewBadge(badge)
            }
            Text(detail, style = Type.caption, color = Horizon.muted, maxLines = if (badge == null) 2 else 1, overflow = TextOverflow.Ellipsis)
        }
        Chevron()
    }
}

private fun locationDetail(session: WaqarSession): String {
    val city = session.city ?: return tr("لم يُحدّد الموقع بعد")
    return city + " · " + if (session.isAutomatic) tr("تلقائي") else tr("مدينة مختارة")
}

internal fun ramadanDetail(now: Instant, zone: ZoneId): String {
    Ramadan.day(now, zone)?.let { return tr("اليوم {} · عدّاد الإفطار وورد اليوم", it.day) }
    return tr("رمضان {} · خطة الختمة", HijriCalendar.distance(Ramadan.untilRamadan(now, zone).second))
}

/** The saved place in the Umrah, so the row says where a tap resumes. */
internal fun umrahDetail(saved: String): String {
    val progress = UmrahProgress.parse(saved) ?: UmrahProgress()
    if (progress.finished) return tr("تمّت العمرة")
    if (progress == UmrahProgress()) return tr("خطوات العمرة وعدّاد أشواط الطواف والسعي")
    progress.currentRound?.let { return tr("{} · الشوط {} من 7", progress.step.fullName, it) }
    return tr("متابعة: {}", progress.step.fullName)
}
