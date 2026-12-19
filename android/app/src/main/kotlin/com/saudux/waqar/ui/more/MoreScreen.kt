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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.DirectionsWalk
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material.icons.rounded.Contrast
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.FormatSize
import androidx.compose.material.icons.rounded.IosShare
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.Wallet
import androidx.compose.material.icons.rounded.WatchLater
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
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
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.Ramadan
import com.saudux.waqar.core.UmrahProgress
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.data.appVersion
import com.saudux.waqar.ui.Appearance
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.calendar.CalendarLeaf
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import com.saudux.waqar.widget.Widgets
import java.time.Instant
import java.time.ZoneId

/** «بطاقات المحفظة» waits for a Google Wallet issuer account. False hides its row. */
private const val SHOWS_WALLET_CARDS = true
/** D206. False hides «خط ويدجت شاشة القفل», if the app ships without lock screen widgets. */
private const val SHOWS_LOCK_WIDGET_TEXT = false

/** The calendar leaf, then rows in groups, with the appearance and feedback on the page itself (D51). */
@Composable
fun MoreScreen() {
    val scroll = rememberScrollState()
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
        Text("المزيد", Modifier.padding(horizontal = 4.dp).semantics { heading() }, style = Type.largeTitle.bold(), color = Horizon.ink)
        CalendarLeaf()
        GroupTitle("الصلاة")
        PrayerGroup()
        GroupTitle("المواسم والأماكن")
        SeasonsGroup()
        GroupTitle("التطبيق")
        ShareCardsGroup()
        AppearanceCard()
        if (SHOWS_LOCK_WIDGET_TEXT) LockWidgetTextCard()
        FeedbackCard()
        Group {
            Destination("الحقوق والتراخيص", "القرآن، التلاوات، الأذكار، المدن والخطوط", Icons.Rounded.Description, 0x58B0AC, 0x27727A, Screen.Sources)
        }
        val context = LocalContext.current
        val version = remember { Arabic.westernDigits(appVersion(context)) }
        Text("الإصدار $version", Modifier.fillMaxWidth().padding(top = 4.dp), style = Type.footnote, color = Horizon.muted, textAlign = TextAlign.Center)
    }
}

@Composable
private fun GroupTitle(title: String) =
    Text(title, Modifier.padding(start = 6.dp, end = 6.dp, top = 4.dp).offset(y = 3.dp).semantics { heading() }, style = Type.subheadline.bold(), color = Horizon.muted)

@Composable
private fun Group(content: @Composable ColumnScope.() -> Unit) =
    Column(Modifier.fillMaxWidth().horizonCard(22.dp).clip(RoundedCornerShape(22.dp)), content = content)

@Composable
private fun GroupDivider() = HorizontalDivider(Modifier.padding(start = 64.dp), color = Horizon.track)

@Composable
private fun PrayerGroup() {
    val app = LocalContext.current.waqar
    val session = app.session
    Group {
        Destination("مواقيت الصلاة", "أوقات اليوم والسنن الرواتب", Icons.Rounded.WatchLater, 0xD6A954, 0xA5742C, Screen.PrayerTimes)
        GroupDivider()
        Destination("الموقع", locationDetail(session), Icons.Rounded.LocationOn, 0x3F8A63, 0x1F4A35, Screen.PrayerLocation)
        GroupDivider()
        val scheduled = app.prefs.scheduledIds.value.split(',').count { it.isNotEmpty() }
        val status = when {
            session.notificationsAllowed -> "مسموح · المجدول الآن: $scheduled"
            app.prefs.askedForNotifications.value -> "متوقفة من إعدادات أندرويد"
            else -> "لم يُطلب الإذن بعد"
        }
        Destination("التنبيهات", status, Icons.Rounded.Notifications, 0xE0858A, 0xB04E63, Screen.NotificationSettings)
        GroupDivider()
        Destination("صوت الأذان", session.adhanSound.arabicName, Icons.AutoMirrored.Rounded.VolumeUp, 0x58B0AC, 0x27727A, Screen.PrayerSound)
    }
}

@Composable
private fun SeasonsGroup() {
    val app = LocalContext.current.waqar
    Group {
        // D30: all year, a countdown before the month and the board during it.
        Destination("رمضان", ramadanDetail(app.session.clock, app.session.zone), Icons.Rounded.NightsStay, 0x5B5FA3, 0x2D2F66, Screen.Ramadan)
        GroupDivider()
        Destination("العمرة", umrahDetail(app.prefs.umrah.value), Icons.AutoMirrored.Rounded.DirectionsWalk, 0xD6A954, 0xA5742C, Screen.Umrah)
    }
}

@Composable
private fun ShareCardsGroup() = Group {
    Destination("بطاقات للمشاركة", "آية أو دعاء أو ذكر بصورة للستوري", Icons.Rounded.IosShare, 0xE0858A, 0xB04E63, Screen.Share())
    if (SHOWS_WALLET_CARDS) {
        GroupDivider()
        Destination("بطاقات المحفظة", "أذكار على بطاقات في محفظة Google، قريبًا", Icons.Rounded.Wallet, 0x2F7A66, 0x0A5D4D, Screen.WalletCards)
    }
}

/** D31, D129: chosen on the page; the change animates with «عمق» (D174). */
@Composable
private fun AppearanceCard() {
    val prefs = LocalContext.current.waqar.prefs
    val activity = LocalActivity.current
    val deviceIsDark = isSystemInDarkTheme()
    val chosen = Appearance.of(prefs.appearance.value)
    ChoiceCard("المظهر", null, Icons.Rounded.Contrast, 0xC39A72, 0x87592F) {
        SegmentedChoice("المظهر", Appearance.entries.map { it to it.title }, chosen) { new ->
            val apply = { prefs.appearance.value = new.id }
            if (new.look(deviceIsDark) == chosen.look(deviceIsDark)) apply() else changeLook(activity, apply)
        }
    }
}

/** D206: one text size for every lock screen widget. «كبير» is the standard. */
@Composable
private fun LockWidgetTextCard() {
    val context = LocalContext.current
    val saved = context.waqar.prefs.lockWidgetTextSize
    val sizes = listOf("small" to "صغير", "medium" to "متوسط", "large" to "كبير")
    val chosen = sizes.firstOrNull { it.first == saved.value }?.first ?: "large"
    ChoiceCard("خط ويدجت شاشة القفل", "لكل ويدجتات وقار على شاشة القفل", Icons.Rounded.FormatSize, 0x7C8FB5, 0x4A5C86) {
        SegmentedChoice("خط ويدجت شاشة القفل", sizes, chosen) { saved.value = it; Widgets.refresh(context) }
    }
}

@Composable
private fun ChoiceCard(title: String, detail: String?, icon: ImageVector, top: Long, bottom: Long, choice: @Composable () -> Unit) =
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
private fun Destination(title: String, detail: String, icon: ImageVector, top: Long, bottom: Long, screen: Screen) {
    val router = LocalRouter.current
    Row(
        Modifier.fillMaxWidth().clickable { router.push(screen) }.padding(horizontal = 14.dp, vertical = 12.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        RowIcon(icon, top, bottom)
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            Text(title, style = Type.body.semibold(), color = Horizon.ink)
            Text(detail, style = Type.caption, color = Horizon.muted, maxLines = 2, overflow = TextOverflow.Ellipsis)
        }
        Chevron()
    }
}

private fun locationDetail(session: WaqarSession): String {
    val city = session.city ?: return "لم يُحدّد الموقع بعد"
    return city + " · " + if (session.isAutomatic) "تلقائي" else "مدينة مختارة"
}

internal fun ramadanDetail(now: Instant, zone: ZoneId): String {
    Ramadan.day(now, zone)?.let { return "اليوم ${it.day} · عدّاد الإفطار وورد اليوم" }
    return "رمضان ${HijriCalendar.distance(Ramadan.untilRamadan(now, zone).second)} · خطة الختمة"
}

/** The saved place in the Umrah, so the row says where a tap resumes. */
internal fun umrahDetail(saved: String): String {
    val progress = UmrahProgress.parse(saved) ?: UmrahProgress()
    if (progress.finished) return "تمّت العمرة"
    if (progress == UmrahProgress()) return "خطوات العمرة وعدّاد أشواط الطواف والسعي"
    progress.currentRound?.let { return "${progress.step.fullName} · الشوط $it من 7" }
    return "متابعة: ${progress.step.fullName}"
}
