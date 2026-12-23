package com.saudux.waqar.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalUriHandler
import com.saudux.waqar.core.AppConfig
import com.saudux.waqar.core.PanelOpens
import com.saudux.waqar.core.PanelPlace
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.canOpen
import com.saudux.waqar.data.RemoteConfig

/**
 * D243: a panel `opens` (Home card, More link row, page button, announcement) through the router. A page opens
 * on the tab the person is on, so back comes back to where they tapped. A switch that is off, or a page that is
 * missing or hidden, opens nothing.
 */
fun Router.openPanel(opens: PanelOpens, config: AppConfig, openLink: (String) -> Unit) {
    if (!config.canOpen(opens)) return
    when (opens) {
        PanelOpens.None -> Unit
        is PanelOpens.Link -> openLink(opens.url)
        is PanelOpens.Page -> push(Screen.PanelPage(opens.id))
        is PanelOpens.Place -> when (opens.place) {
            PanelPlace.QURAN -> select(WaqarTab.QURAN)
            PanelPlace.ADHKAR -> select(WaqarTab.ADHKAR)
            PanelPlace.QIBLA -> select(WaqarTab.QIBLA)
            PanelPlace.PRAYER_TIMES -> push(Screen.PrayerTimes)
            PanelPlace.RAMADAN -> push(Screen.Ramadan)
            PanelPlace.UMRAH -> push(Screen.Umrah)
            PanelPlace.SHARE_CARDS -> push(Screen.Share())
            PanelPlace.WALLET_CARDS -> push(Screen.WalletCards)
            PanelPlace.NOTIFICATIONS -> push(Screen.NotificationSettings)
            PanelPlace.ADHAN_SOUND -> push(Screen.PrayerSound)
            PanelPlace.CALENDAR -> push(Screen.HijriCalendar)
        }
    }
}

/** D243: what a tap on a panel item calls, with the config of the moment of the tap. */
@Composable
fun rememberPanelOpener(): (PanelOpens) -> Unit {
    val router = LocalRouter.current
    val browser = LocalUriHandler.current
    return remember(router, browser) {
        { opens: PanelOpens ->
            // A phone without a browser must not crash here.
            router.openPanel(opens, RemoteConfig.config) { link -> try { browser.openUri(link) } catch (_: IllegalArgumentException) {} }
        }
    }
}
