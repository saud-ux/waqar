package com.saudux.waqar

import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import androidx.core.app.NotificationManagerCompat
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.WidgetCatalog
import com.saudux.waqar.core.allows
import com.saudux.waqar.data.LiveUpdates
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.Appearance
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.WaqarTheme

class MainActivity : ComponentActivity() {
    private val router get() = waqar.router

    override fun onCreate(savedInstanceState: Bundle?) {
        val app = waqar
        setTheme(Appearance.of(app.prefs.appearance.value).window)
        super.onCreate(savedInstanceState)
        router.quranHome = {
            app.library.quran?.let {
                val at = app.session.readingPosition
                Screen.Reader(at?.page ?: 1, at?.let { p -> VerseKey(p.surah, p.ayah) }, isTabHome = true)
            }
        }
        setContent {
            val look = Appearance.of(app.prefs.appearance.value).look(isSystemInDarkTheme())
            // The next opening starts in the chosen look, not in the phone's.
            if (Build.VERSION.SDK_INT >= 31) LaunchedEffect(app.prefs.appearance.value) {
                splashScreen.setSplashScreenTheme(Appearance.of(app.prefs.appearance.value).window)
            }
            LaunchedEffect(look) {
                val clear = android.graphics.Color.TRANSPARENT
                val bars = if (look.isDark) SystemBarStyle.dark(clear) else SystemBarStyle.light(clear, clear)
                enableEdgeToEdge(bars, bars)
            }
            // Every word is read again in the new language.
            key(app.languages.current) { WaqarTheme(look) { WaqarRoot(router) } }
        }
        // After a rotation or a restore, the link that first opened the app was already followed.
        if (savedInstanceState == null) follow(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        follow(intent)
    }

    /** The language was changed in the phone's own settings while the app was open. */
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (waqar.languages.follow()) waqar.languageChanged()
    }

    /** D240, D242: the panel's settings are read again each time the app comes to the front, and heard live while it stays there. */
    override fun onStart() {
        super.onStart()
        LiveUpdates.foreground(this)
    }

    override fun onStop() {
        super.onStop()
        LiveUpdates.background()
    }

    override fun onResume() {
        super.onResume()
        waqar.session.refreshWhenOpened()
    }

    private fun follow(intent: Intent) {
        intent.getStringExtra(NOTICE)?.let { NotificationManagerCompat.from(this).cancel(it, 1) }
        when (intent.action) {
            // D243: with "share_cards" off, the Friday notice opens Home, where the Friday card is.
            ACTION_SHARE_FRIDAY -> if (RemoteConfig.config.allows(PanelFeatures.SHARE_CARDS)) router.openShare(ShareKind.FRIDAY) else router.open(WaqarTab.HOME)
            ACTION_OPEN_KAHF -> waqar.library.quran?.surah(18)?.let { router.openQuran(it.firstPage, VerseKey(18, 1)) }
            ACTION_MY_FEEDBACK -> router.open(WaqarTab.MORE, Screen.MyFeedback)
            // The next prayer on the lock screen (D235).
            ACTION_OPEN_HOME -> router.open(WaqarTab.HOME)
            // D260: «تعديل الويدجت» from the Home Screen opens that widget's editor, over «الويدجت».
            ACTION_EDIT_WIDGET -> intent.getStringExtra(WIDGET)?.takeIf { WidgetCatalog.of(it) != null }?.let {
                router.open(WaqarTab.MORE, Screen.Widgets, Screen.WidgetEditor(it))
            }
            // D266: the name's daily reminder.
            ACTION_OPEN_NAME -> if (waqar.library.names != null) router.open(WaqarTab.HOME, Screen.NameDay()) else router.open(WaqarTab.HOME)
            else -> intent.dataString?.let(DeepLink::parse)?.let { if (it == DeepLink.NameOfDay && waqar.library.names == null) DeepLink.Tab(WaqarTab.HOME) else it }?.let { router.open(it, waqar.session.readingPosition) }
        }
    }

    companion object {
        const val NOTICE = "notice"
        const val ACTION_SHARE_FRIDAY = "com.saudux.waqar.SHARE_FRIDAY"
        const val ACTION_OPEN_KAHF = "com.saudux.waqar.OPEN_KAHF"
        const val ACTION_MY_FEEDBACK = "com.saudux.waqar.MY_FEEDBACK"
        const val ACTION_OPEN_NAME = "com.saudux.waqar.OPEN_NAME"
        const val ACTION_OPEN_HOME = "com.saudux.waqar.OPEN_HOME"
        const val ACTION_EDIT_WIDGET = "com.saudux.waqar.EDIT_WIDGET"
        /** The widget's id in «الويدجت» (`WidgetCatalog`). */
        const val WIDGET = "widget"
    }
}
