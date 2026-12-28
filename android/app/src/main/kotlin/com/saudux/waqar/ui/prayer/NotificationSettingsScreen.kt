package com.saudux.waqar.ui.prayer

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material.icons.rounded.NotificationsOff
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.HapticFeedbackConstantsCompat
import androidx.core.view.ViewCompat
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.PlannedNotice
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.notify.LockNotice
import com.saudux.waqar.notify.RamadanNotice
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.PrimaryButton
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.SecondaryButton
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Three rows: the prayer, adhkar and Quran, the night and the days. */
private val kinds = listOf(
    NoticeKind.BEFORE_PRAYER, NoticeKind.ADHAN, NoticeKind.IQAMA,
    NoticeKind.MORNING_ADHKAR, NoticeKind.EVENING_ADHKAR, NoticeKind.DAILY_QURAN,
    NoticeKind.LAST_THIRD, NoticeKind.FRIDAY, NoticeKind.IFTAR,
)

/**
 * «التنبيهات» as a quiet lock screen (D128): the date, the next notice's time as the clock, that notice, and
 * nine tiles. A tap turns a kind on or off; a long press opens its settings. The clock and the notice come
 * from the planner that sets the alarms, so they change the moment a tile does.
 */
@Composable
fun NotificationSettingsScreen() {
    val app = LocalContext.current.waqar
    val router = LocalRouter.current
    val session = app.session
    val night = app.prefs.settingsNight.value
    var editing by remember { mutableStateOf<NoticeKind?>(null) }
    // Moves when the notice on screen has come, so the one after it takes its place.
    var arrived by remember { mutableIntStateOf(0) }
    val next = remember(arrived, session.days, session.enabledKinds, session.reminderOptions, session.iqamaRules, session.fastingDays, PanelSettings.reminders) {
        session.plannedNotices().firstOrNull()
    }
    LaunchedEffect(next) {
        if (next != null) { delay(Duration.between(Instant.now(), next.date).toMillis().coerceAtLeast(0) + 500); arrived++ }
    }

    ReminderLockPage(tr("التنبيهات"), night, tr("خيارات التنبيهات"), menu = { close ->
        MenuLine(tr("شغّل كل التنبيهات"), Icons.Rounded.NotificationsNone) {
            close(); kinds.filter { it !in session.enabledKinds }.forEach(session::toggleNotice)
        }
        MenuLine(tr("أوقف كل التنبيهات"), Icons.Rounded.NotificationsOff) {
            close(); kinds.filter { it in session.enabledKinds }.forEach(session::toggleNotice)
        }
        BackgroundLine(close)
    }, top = {
        // Only while something is missing, with its fix (D124).
        if (!session.notificationsAllowed) PermissionCard() else if (!session.exactAlarmsAllowed) ExactAlarmCard()
        Text(ReminderWords.date(Instant.now(), session.zone), Modifier.padding(top = 8.dp), style = Type.subheadline.semibold(), color = SettingsSky.ink(night).copy(alpha = 0.75f))
        val time = next?.let { Arabic.time(it.date, session.zone) }
        ReminderRollingText(time ?: "--:--", Type.time(80, FontWeight.Bold), SettingsSky.ink(night),
            Modifier.clearAndSetSemantics { contentDescription = if (time == null) tr("لا تنبيهات قادمة") else tr("التنبيه القادم، {}", time) }, shrinkTo = 40)
        if (next != null) NextNotice(next, night, session.zone)
        else Text(tr("لا توجد تنبيهات قادمة"), Modifier.padding(top = 14.dp), style = Type.footnote, color = SettingsSky.ink(night).copy(alpha = 0.6f))
    }, bottom = {
        Text(tr("اضغط مطوّلاً للإعداد"), Modifier.padding(bottom = 8.dp), style = Type.caption2, color = SettingsSky.ink(night).copy(alpha = 0.5f))
        Column(verticalArrangement = Arrangement.spacedBy(9.dp)) {
            kinds.chunked(3).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(9.dp)) {
                    row.forEach { kind ->
                        Tile(kind, kind in session.enabledKinds, night, Modifier.weight(1f), { session.toggleNotice(kind) }) {
                            when (kind) {
                                // These two have a whole page of their own (D201, D202).
                                NoticeKind.ADHAN -> router.push(Screen.PrayerSound)
                                NoticeKind.IQAMA -> router.push(Screen.IqamaSettings)
                                else -> editing = kind
                            }
                        }
                    }
                }
            }
        }
        CustomReminderRows(night)
        LockNoticeRow(night)
        if (RemoteConfig.config.allows(PanelFeatures.RAMADAN)) RamadanNoticeRow(night)
    })
    editing?.let { kind -> KindSheet(kind) { editing = null } }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun KindSheet(kind: NoticeKind, onDismiss: () -> Unit) {
    val form = kind in setOf(NoticeKind.BEFORE_PRAYER, NoticeKind.FRIDAY, NoticeKind.IFTAR)
    val state = rememberModalBottomSheetState(skipPartiallyExpanded = kind != NoticeKind.BEFORE_PRAYER)
    val scope = rememberCoroutineScope()
    ModalBottomSheet(onDismiss, sheetState = state, containerColor = if (form) Horizon.page else WaqarPalette.cream) {
        ReminderKindSettings(kind) { scope.launch { state.hide(); onDismiss() } }
    }
}

/** What a long press on a tile opens. */
@Composable
internal fun ReminderKindSettings(kind: NoticeKind, close: () -> Unit) = when (kind) {
    NoticeKind.MORNING_ADHKAR -> AdhkarReminderSheet(morning = true, close)
    NoticeKind.EVENING_ADHKAR -> AdhkarReminderSheet(morning = false, close)
    NoticeKind.DAILY_QURAN -> WirdReminderSheet(close)
    NoticeKind.LAST_THIRD -> LastThirdReminderSheet(close)
    else -> ReminderForm(kind)
}

/** The frame of the two lock-screen pages: [top] and [bottom] keep apart, and the page scrolls when large text needs it. */
@Composable
internal fun ReminderLockPage(
    title: String, night: Boolean, menuLabel: String, modifier: Modifier = Modifier,
    menu: @Composable ColumnScope.(close: () -> Unit) -> Unit, top: @Composable ColumnScope.() -> Unit, bottom: @Composable ColumnScope.() -> Unit,
) = Column(modifier.fillMaxSize().settingsSky(night)) {
    SkyStatusBar(night)
    var open by remember { mutableStateOf(false) }
    WaqarTopBar(title, tint = SettingsSky.ink(night)) {
        Box {
            IconButton({ open = true }) { Icon(Icons.Rounded.MoreHoriz, menuLabel, tint = SettingsSky.ink(night)) }
            DropdownMenu(open, { open = false }, containerColor = Horizon.card) { menu { open = false } }
        }
    }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).heightIn(min = maxHeight).padding(start = 16.dp, end = 16.dp, bottom = 12.dp),
            Arrangement.SpaceBetween,
        ) {
            Column(Modifier.fillMaxWidth().padding(bottom = 16.dp), Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally, content = top)
            Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, content = bottom)
        }
    }
}

@Composable
internal fun MenuLine(text: String, icon: ImageVector?, onClick: () -> Unit) = DropdownMenuItem(
    { Text(text, style = Type.subheadline, color = Horizon.ink) }, onClick,
    leadingIcon = { if (icon != null) Icon(icon, null, Modifier.size(20.dp), tint = Horizon.ink) },
)

@Composable
internal fun BackgroundLine(close: () -> Unit) {
    val night = LocalContext.current.waqar.prefs.settingsNight
    MenuLine(if (night.value) tr("خلفية فاتحة") else tr("خلفية داكنة"), if (night.value) Icons.Rounded.LightMode else Icons.Rounded.DarkMode) {
        close(); night.value = !night.value
    }
}

/** The next notice as it will arrive, with the app's icon (D86). */
@Composable
private fun NextNotice(notice: PlannedNotice, night: Boolean, zone: ZoneId) {
    val shape = corners(20.dp)
    Row(
        Modifier.padding(top = 14.dp).fillMaxWidth().semantics(mergeDescendants = true) {}.testTag("notifications.nextNotice")
            .shadow(if (night) 10.dp else 4.dp, shape).background(if (night) hex(0xE9EAE9) else Color.White, shape).padding(12.dp),
        Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
    ) {
        ReminderAppIcon(34.dp)
        Column(Modifier.weight(1f)) {
            Row {
                Text(tr("وقار"), Modifier.weight(1f), style = Type.caption, color = hex(0x5F5F5F))
                Text(Arabic.time(notice.date, zone), style = Type.caption, color = hex(0x5F5F5F))
            }
            Text(notice.title, style = Type.subheadline.bold(), color = hex(0x111111), maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

@Composable
private fun Tile(kind: NoticeKind, on: Boolean, night: Boolean, modifier: Modifier, toggle: () -> Unit, settings: () -> Unit) {
    val shape = corners(20.dp)
    val view = LocalView.current
    val fill = if (night) hex(0xF1EBDD).copy(alpha = 0.14f) else hex(0xFFFDF8)
    val shown by animateColorAsState(if (on) fill else fill.copy(alpha = 0f), label = "tile")
    Column(
        modifier.then(if (on && !night) Modifier.shadow(3.dp, shape) else Modifier).clip(shape).background(shown)
            .border(1.dp, if (on) Color.Transparent else SettingsSky.ink(night).copy(alpha = 0.22f), shape)
            .combinedClickable(
                role = Role.Switch, onClickLabel = tr("التشغيل أو الإيقاف"), onLongClickLabel = tr("الإعداد"), onLongClick = settings,
                onClick = {
                    ViewCompat.performHapticFeedback(view, HapticFeedbackConstantsCompat.SEGMENT_TICK)
                    toggle()
                },
            )
            .semantics { contentDescription = kind.reminderLabel; stateDescription = if (on) tr("يعمل") else tr("متوقف") }.testTag("notice.${kind.id}")
            .heightIn(min = 74.dp).padding(horizontal = 4.dp, vertical = 8.dp),
        Arrangement.spacedBy(6.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
    ) {
        Icon(kind.reminderIcon, null, Modifier.size(22.dp), tint = if (on) SettingsSky.gold(night) else SettingsSky.ink(night).copy(alpha = 0.5f))
        val text = Type.caption.semibold()
        // Short enough for a third of the screen.
        Text(if (kind == NoticeKind.LAST_THIRD) tr("الثلث الأخير") else kind.reminderLabel, Modifier.clearAndSetSemantics {}, maxLines = 1, softWrap = false,
            style = text, color = SettingsSky.ink(night).copy(alpha = if (on) 1f else 0.6f), autoSize = TextAutoSize.StepBased(8.sp, text.fontSize, 0.5.sp))
    }
}

/** D243: the panel's own reminders, each with a switch; on until the person turns it off here. */
@Composable
private fun CustomReminderRows(night: Boolean) {
    val session = LocalContext.current.waqar.session
    val shape = corners(20.dp)
    val fill = if (night) hex(0xF1EBDD).copy(alpha = 0.14f) else hex(0xFFFDF8)
    for (reminder in PanelSettings.customReminders.filter { it.active }) {
        val on = reminder.id !in session.customRemindersOff
        val minutes = reminder.time.hour * 60 + reminder.time.minute
        Row(
            Modifier.padding(top = 12.dp).fillMaxWidth().then(if (night) Modifier else Modifier.shadow(3.dp, shape)).clip(shape).background(fill)
                .toggleable(on, role = Role.Switch) { session.toggleCustomReminder(reminder.id) }
                .testTag("notifications.custom.${reminder.id}").heightIn(min = 64.dp).padding(horizontal = 14.dp, vertical = 10.dp),
            Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.NotificationsNone, null, Modifier.size(22.dp), tint = SettingsSky.gold(night))
            Column(Modifier.weight(1f)) {
                Text(reminder.title, style = Type.subheadline.semibold(), color = SettingsSky.ink(night))
                Text("${ReminderDayMarks.clock(minutes)} ${ReminderDayMarks.half(minutes)} · ${reminder.daysText}",
                    style = Type.caption, color = SettingsSky.ink(night).copy(alpha = 0.65f))
            }
            Switch(on, null, colors = SwitchDefaults.colors(
                checkedThumbColor = Color.White, checkedTrackColor = SettingsSky.gold(night), checkedBorderColor = Color.Transparent,
                uncheckedThumbColor = SettingsSky.ink(night).copy(alpha = 0.55f), uncheckedTrackColor = Color.Transparent,
                uncheckedBorderColor = SettingsSky.ink(night).copy(alpha = 0.35f),
            ))
        }
    }
}

/**
 * D235: the next prayer on the lock screen, on until it is turned off here («مع مفتاح يطفي الإشعار»).
 * Without Android's permission the switch stays off and asks for it, or opens the phone's page.
 */
@Composable
private fun LockNoticeRow(night: Boolean) {
    val context = LocalContext.current
    val app = context.waqar
    // Read so the row redraws when the app comes back from the phone's settings.
    app.session.notificationsAllowed
    val allowed = LockNotice.isAllowed(context)
    val on = app.prefs.lockNotice.value && allowed
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        app.prefs.askedForNotifications.value = true
        app.session.refreshWhenOpened()
    }
    val shape = corners(20.dp)
    val fill = if (night) hex(0xF1EBDD).copy(alpha = 0.14f) else hex(0xFFFDF8)
    Row(
        Modifier.padding(top = 12.dp).fillMaxWidth().then(if (night) Modifier else Modifier.shadow(3.dp, shape)).clip(shape).background(fill)
            .toggleable(on, role = Role.Switch) { want ->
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
            }
            .testTag("notifications.lockNotice").heightIn(min = 64.dp).padding(horizontal = 14.dp, vertical = 10.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Icon(Icons.Rounded.Lock, null, Modifier.size(22.dp), tint = SettingsSky.gold(night))
        Column(Modifier.weight(1f)) {
            Text(tr("الصلاة القادمة على شاشة القفل"), style = Type.subheadline.semibold(), color = SettingsSky.ink(night))
            Text(if (allowed) tr("إشعار ثابت بدون صوت، يعرض الوقت المتبقي") else tr("يحتاج إذن الإشعارات"),
                style = Type.caption, color = SettingsSky.ink(night).copy(alpha = 0.65f))
        }
        Switch(on, null, colors = SwitchDefaults.colors(
            checkedThumbColor = Color.White, checkedTrackColor = SettingsSky.gold(night), checkedBorderColor = Color.Transparent,
            uncheckedThumbColor = SettingsSky.ink(night).copy(alpha = 0.55f), uncheckedTrackColor = Color.Transparent,
            uncheckedBorderColor = SettingsSky.ink(night).copy(alpha = 0.35f),
        ))
    }
}

/**
 * Design 107: «عدّاد الإفطار على شاشة القفل», the Ramadan countdown on the lock screen, on until it is turned off here.
 * Like the next prayer's row, without Android's permission the switch stays off and asks for it, or opens the phone's page.
 */
@Composable
private fun RamadanNoticeRow(night: Boolean) {
    val context = LocalContext.current
    val app = context.waqar
    // Read so the row redraws when the app comes back from the phone's settings.
    app.session.notificationsAllowed
    val allowed = LockNotice.isAllowed(context)
    val on = app.prefs.ramadanNotice.value && allowed
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        app.prefs.askedForNotifications.value = true
        app.session.refreshWhenOpened()
    }
    val shape = corners(20.dp)
    val fill = if (night) hex(0xF1EBDD).copy(alpha = 0.14f) else hex(0xFFFDF8)
    Row(
        Modifier.padding(top = 8.dp).fillMaxWidth().then(if (night) Modifier else Modifier.shadow(3.dp, shape)).clip(shape).background(fill)
            .toggleable(on, role = Role.Switch) { want ->
                when {
                    !want -> RamadanNotice.turnOff(context)
                    allowed -> RamadanNotice.turnOn(context)
                    Build.VERSION.SDK_INT >= 33 && !app.prefs.askedForNotifications.value -> {
                        app.prefs.ramadanNotice.value = true
                        ask.launch(Manifest.permission.POST_NOTIFICATIONS)
                    }
                    else -> {
                        app.prefs.ramadanNotice.value = true
                        context.openSettings(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName))
                    }
                }
            }
            .testTag("notifications.ramadanNotice").heightIn(min = 64.dp).padding(horizontal = 14.dp, vertical = 10.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Icon(Icons.Rounded.DarkMode, null, Modifier.size(22.dp), tint = SettingsSky.gold(night))
        Column(Modifier.weight(1f)) {
            Text(tr("عدّاد الإفطار على شاشة القفل"), style = Type.subheadline.semibold(), color = SettingsSky.ink(night))
            Text(if (allowed) tr("يظهر في رمضان ويعدّ للإفطار ثم للفجر.") else tr("يحتاج إذن الإشعارات"),
                style = Type.caption, color = SettingsSky.ink(night).copy(alpha = 0.65f))
        }
        Switch(on, null, colors = SwitchDefaults.colors(
            checkedThumbColor = Color.White, checkedTrackColor = SettingsSky.gold(night), checkedBorderColor = Color.Transparent,
            uncheckedThumbColor = SettingsSky.ink(night).copy(alpha = 0.55f), uncheckedTrackColor = Color.Transparent,
            uncheckedBorderColor = SettingsSky.ink(night).copy(alpha = 0.35f),
        ))
    }
}

// What Android still has to allow

/** A light card on either background, so its colours are the light look's. */
@Composable
private fun AskCard(text: String, button: @Composable () -> Unit) = CompositionLocalProvider(LocalLook provides Look.LIGHT) {
    Column(Modifier.fillMaxWidth().background(hex(0xF4F2EC), corners(18.dp)).padding(14.dp), Arrangement.spacedBy(10.dp)) {
        Text(text, style = Type.subheadline.semibold(), color = WaqarPalette.ink)
        button()
    }
}

/** Android's own question once, after a tap; when it was refused, the phone's settings page (D124). */
@Composable
private fun PermissionCard() {
    val context = LocalContext.current
    val app = context.waqar
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        app.prefs.askedForNotifications.value = true
        app.session.refreshWhenOpened()
    }
    if (Build.VERSION.SDK_INT >= 33 && !app.prefs.askedForNotifications.value) AskCard(tr("لم يُطلب الإذن بعد.")) {
        PrimaryButton(tr("طلب إذن الإشعارات")) { ask.launch(Manifest.permission.POST_NOTIFICATIONS) }
    }
    else AskCard(tr("الإشعارات متوقفة لوقار من إعدادات الجهاز؛ لا تُجدول أي تذكيرات.")) {
        SecondaryButton(tr("فتح إعدادات الجهاز"), icon = Icons.Rounded.Settings) {
            context.openSettings(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName))
        }
    }
}

/** Android 14 and later leave exact alarms off until the user allows them, and the adhan may then come late. */
@Composable
private fun ExactAlarmCard() {
    val context = LocalContext.current
    AskCard(tr("قد يتأخر الأذان والتنبيهات عن وقتها. اسمح لوقار بالمنبّهات لتصلك في وقتها.")) {
        PrimaryButton(tr("السماح بالمنبّهات")) {
            if (Build.VERSION.SDK_INT >= 31) context.openSettings(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, context.packageUri))
        }
    }
}

private val Context.packageUri: Uri get() = Uri.fromParts("package", packageName, null)

/** A few phones lack one of these pages; the app's own page always exists. The answer is read when the user comes back. */
internal fun Context.openSettings(page: Intent) = try {
    startActivity(page)
} catch (_: ActivityNotFoundException) {
    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri))
}
