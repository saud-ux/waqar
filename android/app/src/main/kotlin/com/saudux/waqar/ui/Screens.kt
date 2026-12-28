package com.saudux.waqar.ui

import androidx.compose.runtime.Composable
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.ui.adhkar.AdhkarScreen
import com.saudux.waqar.ui.calendar.HijriCalendarScreen
import com.saudux.waqar.ui.home.HomeScreen
import com.saudux.waqar.ui.listening.FavoriteRecitationsScreen
import com.saudux.waqar.ui.listening.RecitationsScreen
import com.saudux.waqar.ui.listening.RecitersScreen
import com.saudux.waqar.ui.more.MoreScreen
import com.saudux.waqar.ui.more.MyFeedbackScreen
import com.saudux.waqar.ui.more.PanelPageScreen
import com.saudux.waqar.ui.more.SourceDetailScreen
import com.saudux.waqar.ui.more.SourcesScreen
import com.saudux.waqar.ui.more.WidgetEditorScreen
import com.saudux.waqar.ui.more.WidgetsScreen
import com.saudux.waqar.ui.names.AllNamesScreen
import com.saudux.waqar.ui.names.NameScreen
import com.saudux.waqar.ui.names.NameShareScreen
import com.saudux.waqar.ui.prayer.CityPickerScreen
import com.saudux.waqar.ui.prayer.FocusGuideScreen
import com.saudux.waqar.ui.prayer.IqamaSettingsScreen
import com.saudux.waqar.ui.prayer.NotificationSettingsScreen
import com.saudux.waqar.ui.prayer.PrayerAdvancedScreen
import com.saudux.waqar.ui.prayer.PrayerLocationScreen
import com.saudux.waqar.ui.prayer.PrayerSoundScreen
import com.saudux.waqar.ui.prayer.PrayerTimesScreen
import com.saudux.waqar.ui.qibla.QiblaScreen
import com.saudux.waqar.ui.quran.QuranScreen
import com.saudux.waqar.ui.quran.QuranSearchScreen
import com.saudux.waqar.ui.quran.ReaderScreen
import com.saudux.waqar.ui.ramadan.RamadanScreen
import com.saudux.waqar.ui.share.ShareScreen
import com.saudux.waqar.ui.umrah.UmrahScreen

@Composable
fun TabContent(tab: WaqarTab) = when (tab) {
    WaqarTab.HOME -> HomeScreen()
    WaqarTab.QURAN -> QuranScreen()
    WaqarTab.ADHKAR -> AdhkarScreen()
    WaqarTab.QIBLA -> QiblaScreen()
    WaqarTab.MORE -> MoreScreen()
}

@Composable
fun ScreenContent(screen: Screen) = when (screen) {
    Screen.PrayerTimes -> PrayerTimesScreen()
    Screen.PrayerLocation -> PrayerLocationScreen()
    Screen.PrayerAdvanced -> PrayerAdvancedScreen()
    Screen.PrayerSound -> PrayerSoundScreen()
    Screen.NotificationSettings -> NotificationSettingsScreen()
    Screen.IqamaSettings -> IqamaSettingsScreen()
    Screen.CityPicker -> CityPickerScreen()
    Screen.FocusGuide -> FocusGuideScreen()
    is Screen.Reader -> ReaderScreen(screen.page, screen.focus, screen.isTabHome)
    Screen.QuranSearch -> QuranSearchScreen()
    is Screen.Recitations -> RecitationsScreen(screen.openPlayer)
    Screen.Reciters -> RecitersScreen()
    Screen.FavoriteRecitations -> FavoriteRecitationsScreen()
    Screen.Ramadan -> RamadanScreen()
    Screen.Umrah -> UmrahScreen()
    Screen.HijriCalendar -> HijriCalendarScreen()
    is Screen.Share -> ShareScreen(screen.kind, screen.pinned)
    is Screen.NameDay -> NameScreen(screen.id)
    Screen.AllNames -> AllNamesScreen()
    is Screen.NameShare -> NameShareScreen(screen.id, screen.verse)
    Screen.MyFeedback -> MyFeedbackScreen()
    Screen.Sources -> SourcesScreen()
    is Screen.SourceDetail -> SourceDetailScreen(screen.id)
    is Screen.PanelPage -> PanelPageScreen(screen.id)
    Screen.Widgets -> WidgetsScreen()
    is Screen.WidgetEditor -> WidgetEditorScreen(screen.id)
}
