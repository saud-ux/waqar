package com.saudux.waqar.ui

import androidx.compose.foundation.ScrollState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshots.SnapshotStateList
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.vector.ImageVector
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.ReadingPosition
import com.saudux.waqar.core.ShareItem
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.TimedAdhkar
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WaqarTab

/** Every page that opens on top of a tab. `ui/Screens.kt` says which composable draws each one. */
sealed interface Screen {
    // Prayer
    data object PrayerTimes : Screen
    data object PrayerLocation : Screen
    data object PrayerAdvanced : Screen
    data object PrayerSound : Screen
    data object NotificationSettings : Screen
    data object IqamaSettings : Screen
    data object CityPicker : Screen
    /** The iPhone's Focus guide, as Android's Do Not Disturb. */
    data object FocusGuide : Screen

    // Quran
    /** [isTabHome]: opened by the Quran tab itself, so it has a menu button instead of a back button (D21). */
    data class Reader(val page: Int, val focus: VerseKey? = null, val isTabHome: Boolean = false) : Screen
    /** The index with its search field ready. */
    data object QuranSearch : Screen
    /** The chosen reciter's surahs, or only the [downloaded] ones; [openPlayer] shows the full player at once. */
    data class Recitations(val openPlayer: Boolean = false, val downloaded: Boolean = false) : Screen
    data object Reciters : Screen
    data object FavoriteRecitations : Screen

    // More
    data object Ramadan : Screen
    data object Umrah : Screen
    data object HijriCalendar : Screen
    data class Share(val kind: ShareKind = ShareKind.AYAH, val pinned: ShareItem? = null) : Screen
    /** D266: today's name with the strip of all of them, or [id] alone when it was opened from the list. */
    data class NameDay(val id: Int? = null) : Screen
    data object AllNames : Screen
    /** D266: the share card of a name with the verse that was on screen. */
    data class NameShare(val id: Int, val verse: Int = 0) : Screen
    /** D289: today's hadith with the topics, or [id] alone when it was opened from the list. */
    data class HadithDay(val id: Int? = null) : Screen
    /** D289: the hadiths of a topic, or all of them. */
    data class AllHadiths(val topic: Int? = null) : Screen
    data class HadithShare(val id: Int) : Screen
    /** D281: «لغة معاني القرآن», every translation there is. */
    data object MeaningLanguages : Screen
    data object MyFeedback : Screen
    data object Sources : Screen
    data class SourceDetail(val id: String) : Screen
    /** D243: one of the owner's pages from the panel, by its id. */
    data class PanelPage(val id: String) : Screen
    /** D260: «الويدجت», the Lock Screen and every Home Screen widget. */
    data object Widgets : Screen
    /** D260: one widget's editor, by its id in `WidgetCatalog`. */
    data class WidgetEditor(val id: String) : Screen
}

/** A Home shortcut's icon, which flies to the title corner of the page it opens (D20). */
data class FlyingIcon(val frame: Rect, val icon: ImageVector)

/** Where the user is: one tab, and a stack of pages on each tab. */
class Router {
    var tab by mutableStateOf(WaqarTab.HOME); private set
    /** D291: where on the screen the card of «زاد اليوم» stands that opened the page over Home; null for any other way in. */
    var card: Rect? = null
    private val stacks = WaqarTab.entries.associateWith { mutableStateListOf<Screen>() }
    fun stack(tab: WaqarTab): SnapshotStateList<Screen> = stacks.getValue(tab)

    /** Set by the root, which knows the reading position; null while the mushaf is not available. */
    var quranHome: () -> Screen.Reader? = { null }
    /** Kept here so that choosing a language on «المزيد» leaves the page where it was. */
    val moreScroll = ScrollState(0)
    /** The icon in flight, drawn by the root. */
    var flight by mutableStateOf<FlyingIcon?>(null)
    /** Bumped when Home is tapped while open: Home scrolls to its top. */
    var homeReselected by mutableIntStateOf(0); private set
    /** The adhkar page selects it once, then sets it to null (D185). */
    var adhkarSection by mutableStateOf<TimedAdhkar?>(null)
    /** The dua of that local day, shown over any page; the root shows and clears it. */
    var dailyDuaDay by mutableStateOf<String?>(null)
    /** The dhikr on the adhkar page that can be shared now (D112). */
    var adhkarShareItem by mutableStateOf<ShareItem?>(null)
    /** «شارك الذكر» is open over the adhkar page (D230). */
    var showsDhikrShare by mutableStateOf(false)
    /** A dhikr link's id (D230); the adhkar page opens that dhikr once, then sets it to null. */
    var adhkarDhikr by mutableStateOf<String?>(null)

    /** The full player is open over the recitations page. */
    var showsPlayer by mutableStateOf(false)

    fun push(screen: Screen) {
        if (screen is Screen.Recitations) showsPlayer = screen.openPlayer
        stack(tab).add(screen)
    }

    /** False when there is nothing to go back from on this tab. */
    fun back(): Boolean = stack(tab).removeLastOrNull() != null

    /** A tap on the tab bar or a Home shortcut. The Quran tab opens on the mushaf where reading stopped (D21). */
    fun select(target: WaqarTab, icon: FlyingIcon? = null) {
        if (target == tab) {
            stack(target).clear()
            if (target == WaqarTab.HOME) homeReselected++
            return
        }
        flight = icon
        if (target == WaqarTab.QURAN && stack(target).isEmpty()) quranHome()?.let(stack(target)::add)
        tab = target
    }

    /** Replaces the tab's pages with [screens]. */
    fun open(target: WaqarTab, vararg screens: Screen) {
        tab = target
        stack(target).clear()
        stack(target).addAll(screens)
    }

    /** Opens [screen] on this tab with a Home shortcut's icon flying to it. */
    fun fly(screen: Screen, icon: FlyingIcon?) { flight = icon; push(screen) }

    fun openShare(kind: ShareKind, pinned: ShareItem? = null) = open(WaqarTab.MORE, Screen.Share(kind, pinned))
    fun openQuran(page: Int, focus: VerseKey? = null) = open(WaqarTab.QURAN, Screen.Reader(page, focus))
    /** Opens it over the recitations page already on screen, or on the Quran tab (D78). */
    fun openPlayer() {
        if (stack(tab).lastOrNull() !is Screen.Recitations) tab = WaqarTab.QURAN
        if (stack(tab).lastOrNull() !is Screen.Recitations) push(Screen.Recitations(openPlayer = true))
        showsPlayer = true
    }

    fun open(link: DeepLink, reading: ReadingPosition?) {
        dailyDuaDay = null
        when (link) {
            is DeepLink.QuranPage -> openQuran(link.page)
            is DeepLink.QuranResume -> reading?.let { openQuran(it.page, VerseKey(it.surah, it.ayah)) } ?: open(WaqarTab.QURAN)
            is DeepLink.PrayerTimes -> open(WaqarTab.MORE, Screen.PrayerTimes)
            is DeepLink.DailyDua -> { open(WaqarTab.HOME); dailyDuaDay = link.day }
            // MainActivity asks for these only while they are shown (Library.allowed).
            is DeepLink.NameOfDay -> open(WaqarTab.HOME, Screen.NameDay())
            is DeepLink.HadithOfDay -> open(WaqarTab.HOME, Screen.HadithDay())
            is DeepLink.Adhkar -> { open(WaqarTab.ADHKAR); adhkarSection = link.section }
            is DeepLink.Dhikr -> { open(WaqarTab.ADHKAR); showsDhikrShare = false; adhkarDhikr = link.id }
            is DeepLink.Tab -> open(link.tab)
        }
    }
}

val LocalRouter = staticCompositionLocalOf<Router> { error("no router") }
