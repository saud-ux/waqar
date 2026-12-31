package com.saudux.waqar.ui

import android.Manifest
import android.os.Build
import androidx.compose.foundation.layout.Row
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.NotificationsActive
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.pointer.pointerInput
import com.saudux.waqar.ui.prayer.CityPickerScreen
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.tween
import com.saudux.waqar.ui.hadith.ZadOpened
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ContentTransform
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.lerp
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.res.vectorResource
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.R
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.LocationDriver
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.home.DailyDuaSheet
import com.saudux.waqar.ui.listening.ListeningBar
import com.saudux.waqar.ui.more.MeaningsQuestion
import com.saudux.waqar.waqar
import kotlin.math.roundToInt
import kotlinx.coroutines.delay

val WaqarTab.icon: ImageVector
    @Composable get() = when (this) {
        WaqarTab.HOME -> Icons.Rounded.Home
        WaqarTab.QURAN -> ImageVector.vectorResource(R.drawable.ic_mushaf)
        WaqarTab.ADHKAR -> Icons.Rounded.AutoAwesome
        WaqarTab.QIBLA -> Icons.Rounded.Explore
        WaqarTab.MORE -> Icons.Rounded.GridView
    }

/** The five tabs, the page on top of each, and what floats over them all. */
@Composable
fun WaqarRoot(router: Router) = CompositionLocalProvider(LocalRouter provides router) {
    val app = LocalContext.current.waqar
    val session = app.session
    val messages = remember { SnackbarHostState() }
    LaunchedEffect(session.errorMessage) {
        session.errorMessage?.let { session.errorMessage = null; messages.showSnackbar(it) }
    }
    BackHandler(router.stack(router.tab).isNotEmpty() || router.tab != WaqarTab.HOME) {
        if (!router.back()) router.select(WaqarTab.HOME)
    }
    Box(Modifier.fillMaxSize()) {
        Scaffold(
            containerColor = Horizon.page,
            contentWindowInsets = WindowInsets(0),
            snackbarHost = { SnackbarHost(messages) },
            bottomBar = {
                // The Umrah page and the share cards (D224) have the whole screen, as on the iPhone.
                when (router.stack(router.tab).lastOrNull()) {
                    // So has the widgets' editor: its controls need the height (D286).
                    Screen.Umrah, is Screen.WidgetEditor -> Spacer(Modifier.navigationBarsPadding())
                    is Screen.Share, is Screen.NameDay, Screen.AllNames, is Screen.NameShare, is Screen.HadithDay, is Screen.AllHadiths, is Screen.HadithShare -> {}
                    else -> BottomBar(router)
                }
            },
        ) { inner -> Pages(router, Modifier.padding(inner)) }
        CitySheet(router)
        router.flight?.let { FlyingShortcut(it) { router.flight = null } }
    }
    if (!app.prefs.didShowLocationChoice.value) {
        if (app.languages.isChosen) LocationChoice(router) else LanguageWelcome()
    } else MeaningsQuestion()
    router.dailyDuaDay?.let { DailyDuaSheet(it) { router.dailyDuaDay = null } }
}

/** The pages the cards of «زاد اليوم» open. */
private val Screen.isOfTheDay: Boolean get() = this == Screen.HadithDay() || this == Screen.NameDay()

/** Between Home itself and one of those pages, either way. */
private fun isCardPage(from: List<Screen>, to: List<Screen>): Boolean =
    minOf(from.size, to.size) == 0 && (from + to).singleOrNull()?.isOfTheDay == true

private fun pageKey(tab: WaqarTab, pages: List<Screen>) = "${tab.id}/${pages.size}/${pages.lastOrNull()}"

@Composable
private fun Pages(router: Router, modifier: Modifier) {
    val states = rememberSaveableStateHolder()
    // A closed page forgets its place, so it opens fresh the next time.
    val open = WaqarTab.entries.flatMap { tab -> (0..router.stack(tab).size).map { pageKey(tab, router.stack(tab).take(it)) } }.toSet()
    val known = remember { mutableSetOf<String>() }
    LaunchedEffect(open) { (known - open).forEach(states::removeState); known.clear(); known += open }
    // «تلاشي هادئ»: 300 ms, with no movement (D205).
    Crossfade(router.tab, modifier, tween(300, easing = LinearOutSlowInEasing), label = "tab") { tab ->
        val stack = router.stack(tab)
        val forward = if (LocalLayoutDirection.current == LayoutDirection.Rtl) -1 else 1
        // D237: the city picker slides up over the page it was opened from (`CitySheet`).
        AnimatedContent(
            stack.toList().let { if (it.lastOrNull() == Screen.CityPicker) it.dropLast(1) else it }, label = "page",
            transitionSpec = {
                val push = targetState.size > initialState.size
                val from = if (push) forward else -forward
                // D291: a card of «زاد اليوم» opens into its page and closes back; Home stays under it until then.
                if (router.card != null && isCardPage(initialState, targetState)) ContentTransform(
                    EnterTransition.None, ExitTransition.KeepUntilTransitionsFinished, targetContentZIndex = targetState.size.toFloat(), sizeTransform = null,
                ) else (slideInHorizontally(tween(280)) { from * it / 4 } + fadeIn(tween(220))) togetherWith
                    (slideOutHorizontally(tween(280)) { -from * it / 8 } + fadeOut(tween(160)))
            },
        ) { pages ->
            // A page keeps its scroll place while another page is open above it.
            states.SaveableStateProvider(pageKey(tab, pages)) {
                val card = router.card.takeIf { tab == WaqarTab.HOME && pages.size == 1 && pages[0].isOfTheDay }
                if (card != null) ZadOpened(card) { ScreenContent(pages[0]) }
                else Box(Modifier.fillMaxSize().background(Horizon.page)) { pages.lastOrNull()?.let { ScreenContent(it) } ?: TabContent(tab) }
            }
        }
    }
}

/**
 * D237: the owner's «تنزلق بنعومة» (design 93 «١»): the city picker slides up softly over a dimmed page
 * and goes down when a city is chosen, closed, or Back is pressed. It is still `Screen.CityPicker` on top
 * of the tab's stack.
 */
@Composable
private fun CitySheet(router: Router) {
    val open = router.stack(router.tab).lastOrNull() == Screen.CityPicker
    val dim by animateFloatAsState(if (open) 1f else 0f, tween(450), label = "city-dim")
    if (dim > 0f) Box(
        Modifier.fillMaxSize().background(hex(0x181E1A).copy(alpha = 0.28f * dim))
            .then(if (open) Modifier.pointerInput(Unit) { detectTapGestures { router.back() } } else Modifier),
    )
    val ease = CubicBezierEasing(0.22f, 1f, 0.36f, 1f)
    val statusBar = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    AnimatedVisibility(
        open, Modifier.fillMaxSize().padding(top = statusBar + 10.dp),
        enter = slideInVertically(tween(550, easing = ease)) { it },
        exit = slideOutVertically(tween(450, easing = CubicBezierEasing(0.4f, 0f, 0.6f, 1f))) { it },
    ) {
        Box(Modifier.fillMaxSize().clip(corners(topStart = 24.dp, topEnd = 24.dp)).background(Horizon.page)
            .pointerInput(Unit) { detectTapGestures { } }) { CityPickerScreen() }
    }
}

@Composable
private fun BottomBar(router: Router) {
    val playing = LocalContext.current.waqar.listening.currentTrack != null
    val shared = router.adhkarShareItem
    Column(Modifier.background(Horizon.card)) {
        // The player wins the place of «شارك هذا الذكر» (D78, D112). It opens «شارك الذكر» (D230).
        if (playing) ListeningBar { router.openPlayer() }
        // D243: the panel's "dhikr_share" switch takes «شارك هذا الذكر» away.
        else if (router.tab == WaqarTab.ADHKAR && shared != null && RemoteConfig.config.allows(PanelFeatures.DHIKR_SHARE)) TextButton({ router.showsDhikrShare = true }, Modifier.fillMaxWidth()) {
            Icon(Icons.Rounded.Share, null, Modifier.size(18.dp), tint = Horizon.accent)
            Text(tr("شارك هذا الذكر"), Modifier.padding(start = 8.dp), style = Type.subheadline.semibold(), color = Horizon.accent)
        }
        NavigationBar(containerColor = Horizon.card) {
            WaqarTab.entries.forEach { tab ->
                NavigationBarItem(
                    selected = tab == router.tab, onClick = { router.select(tab) },
                    icon = { Icon(tab.icon, null) }, label = { Text(tab.title, style = Type.caption2.semibold()) },
                    colors = NavigationBarItemDefaults.colors(
                        selectedIconColor = Horizon.accent, selectedTextColor = Horizon.accent, indicatorColor = Horizon.soft,
                        unselectedIconColor = Horizon.muted, unselectedTextColor = Horizon.muted,
                    ),
                )
            }
        }
    }
}

/** «طيران الأيقونة» (D20): a Home shortcut's icon grows and lands in the title corner of the new page. */
@Composable
private fun FlyingShortcut(flight: FlyingIcon, onEnd: () -> Unit) {
    val move = remember(flight) { Animatable(0f) }
    val fade = remember(flight) { Animatable(1f) }
    LaunchedEffect(flight) { move.animateTo(1f, tween(620, easing = CubicBezierEasing(0.32f, 0.72f, 0f, 1f))); onEnd() }
    LaunchedEffect(flight) { delay(480); fade.animateTo(0f, tween(140)) }
    val density = LocalDensity.current
    val window = LocalWindowInfo.current.containerSize
    val target = with(density) {
        val x = if (LocalLayoutDirection.current == LayoutDirection.Rtl) window.width - 52.dp.toPx() else 52.dp.toPx()
        Offset(x, WindowInsets.statusBars.getTop(density) + 48.dp.toPx())
    }
    val center = lerp(flight.frame.center, target, move.value)
    // The frame is in window pixels from the left, so this layer is laid out left to right.
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        Box(
            Modifier.offset { IntOffset((center.x - flight.frame.width / 2).roundToInt(), (center.y - flight.frame.height / 2).roundToInt()) }
                .size(with(density) { flight.frame.width.toDp() }, with(density) { flight.frame.height.toDp() })
                .graphicsLayer { alpha = fade.value; scaleX = 1 + 0.25f * move.value; scaleY = scaleX }
                .background(Horizon.soft, corners(18.dp)),
            Alignment.Center,
        ) { Icon(flight.icon, null, tint = Horizon.accent) }
    }
}

/**
 * D276 (owner, 2026-12-29: «تطلب الاذونات من اول شيء الاشعارات الموقع»): what the app asks the phone for, and why, at the first
 * launch. «متابعة» brings Android's own two questions, one after the other; nothing is asked before it.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun LocationChoice(router: Router) {
    val app = LocalContext.current.waqar
    var chosen by remember { mutableStateOf(false) }
    var byHand by rememberSaveable { mutableStateOf(false) }
    fun finish() { app.prefs.didShowLocationChoice.value = true }
    val askLocation = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        app.session.useCurrentLocation()
        finish()
    }
    fun next() { if (byHand) { finish(); router.push(Screen.CityPicker) } else askLocation.launch(LocationDriver.PERMISSION) }
    val askNotices = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        app.prefs.askedForNotifications.value = true
        app.session.refreshWhenOpened()
        next()
    }
    fun ask(hand: Boolean) {
        byHand = hand
        chosen = true
        // Before Android 13 notifications need no question.
        if (Build.VERSION.SDK_INT >= 33 && !app.session.notificationsAllowed) askNotices.launch(Manifest.permission.POST_NOTIFICATIONS) else next()
    }
    if (chosen) return
    // Fully open: half of it would cut the last choice.
    ModalBottomSheet(::finish, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = Horizon.page) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(start = 25.dp, end = 25.dp, bottom = 32.dp), Arrangement.spacedBy(16.dp)) {
            Text(tr("قبل أن تبدأ"), Modifier.semantics { heading() }, style = Type.title2.bold(), color = WaqarPalette.ink)
            Permission(Icons.Rounded.NotificationsActive, tr("الإشعارات"), tr("لتصلك تنبيهات الأذان والأذكار في وقتها."))
            Permission(Icons.Rounded.LocationOn, tr("الموقع"), tr("لمواقيت الصلاة واتجاه القبلة في مدينتك."))
            Text(tr("سيسألك الجوال عن كل إذن، ويمكنك تغييره لاحقًا من الإعدادات."), style = Type.footnote, color = WaqarPalette.muted)
            PrimaryButton(tr("متابعة"), Modifier.fillMaxWidth()) { ask(hand = false) }
            SecondaryButton(tr("اختيار المدينة يدويًا"), Modifier.fillMaxWidth()) { ask(hand = true) }
            TextButton(::finish, Modifier.fillMaxWidth()) { Text(tr("ليس الآن"), style = Type.subheadline, color = WaqarPalette.muted) }
        }
    }
}

@Composable
private fun Permission(icon: ImageVector, title: String, why: String) =
    Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
        Box(Modifier.size(44.dp).background(Horizon.soft, corners(13.dp)), Alignment.Center) { Icon(icon, null, tint = Horizon.accent) }
        Column {
            Text(title, style = Type.headline.bold(), color = WaqarPalette.ink)
            Text(why, style = Type.subheadline, color = WaqarPalette.muted)
        }
    }
