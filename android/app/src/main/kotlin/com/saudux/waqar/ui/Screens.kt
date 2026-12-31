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
import com.saudux.waqar.ui.more.MeaningLanguagesScreen
import com.saudux.waqar.ui.more.MyFeedbackScreen
import com.saudux.waqar.ui.more.PanelPageScreen
import com.saudux.waqar.ui.more.SourceDetailScreen
import com.saudux.waqar.ui.more.SourcesScreen
import com.saudux.waqar.ui.more.WidgetEditorScreen
import com.saudux.waqar.ui.more.WidgetsScreen
import com.saudux.waqar.ui.hadith.AllHadithsScreen
import com.saudux.waqar.ui.hadith.HadithScreen
import com.saudux.waqar.ui.hadith.HadithShareScreen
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

/** The page's name in the panel's `look` (D267); null for the mushaf being read, which the panel never sizes. */
internal fun sizedPage(screen: Screen): String? = when (screen) {
    is Screen.Reader -> null
    Screen.PrayerTimes, Screen.PrayerLocation, Screen.CityPicker -> "prayer"
    Screen.PrayerAdvanced, Screen.PrayerSound, Screen.NotificationSettings, Screen.IqamaSettings, Screen.FocusGuide -> "settings"
    Screen.QuranSearch -> "quran"
    is Screen.Recitations, Screen.Reciters, Screen.FavoriteRecitations -> "listening"
    Screen.Ramadan -> "ramadan"
    Screen.Umrah -> "umrah"
    Screen.HijriCalendar -> "calendar"
    is Screen.Share, is Screen.NameShare, is Screen.HadithShare -> "share"
    is Screen.NameDay, Screen.AllNames, is Screen.HadithDay, is Screen.AllHadiths -> "names"
    Screen.Widgets, is Screen.WidgetEditor -> "widgets"
    Screen.MeaningLanguages, Screen.MyFeedback, Screen.Sources, is Screen.SourceDetail, is Screen.PanelPage -> "more"
}

@Composable
fun TabContent(tab: WaqarTab) = PanelSized(tab.id) { Tab(tab) }

@Composable
private fun Tab(tab: WaqarTab) = when (tab) {
    WaqarTab.HOME -> HomeScreen()
    WaqarTab.QURAN -> QuranScreen()
    WaqarTab.ADHKAR -> AdhkarScreen()
    WaqarTab.QIBLA -> QiblaScreen()
    WaqarTab.MORE -> MoreScreen()
}

@Composable
fun ScreenContent(screen: Screen) = PanelSized(sizedPage(screen)) { Page(screen) }

@Composable
private fun Page(screen: Screen) = when (screen) {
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
    is Screen.HadithDay -> HadithScreen(screen.id)
    is Screen.AllHadiths -> AllHadithsScreen(screen.topic)
    is Screen.HadithShare -> HadithShareScreen(screen.id)
    Screen.MeaningLanguages -> MeaningLanguagesScreen()
    Screen.MyFeedback -> MyFeedbackScreen()
    Screen.Sources -> SourcesScreen()
    is Screen.SourceDetail -> SourceDetailScreen(screen.id)
    is Screen.PanelPage -> PanelPageScreen(screen.id)
    Screen.Widgets -> WidgetsScreen()
    is Screen.WidgetEditor -> WidgetEditorScreen(screen.id)
}
