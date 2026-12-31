package com.saudux.waqar

import android.app.Application
import android.content.Context
import com.saudux.waqar.audio.Listening
import com.saudux.waqar.core.Language
import com.saudux.waqar.data.AdhanSounds
import com.saudux.waqar.data.EncStore
import com.saudux.waqar.data.Languages
import com.saudux.waqar.data.Library
import com.saudux.waqar.data.MushafFonts
import com.saudux.waqar.data.Prefs
import com.saudux.waqar.data.PublishedTexts
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.notify.NoticeChannel
import com.saudux.waqar.widget.Widgets
import com.saudux.waqar.ui.Router
import com.saudux.waqar.ui.WaqarFonts

/** Holds the one copy of everything the screens, alarms and widgets share. */
class WaqarApp : Application() {
    val prefs by lazy { Prefs(this) }
    val languages by lazy { Languages(this, prefs) }
    val library by lazy { Library(this) }
    /** D281: the published texts downloaded on request, and which of them is shown. */
    val enc by lazy { EncStore(this) }
    val texts by lazy { PublishedTexts(this, prefs, enc) }
    val session by lazy { WaqarSession(this, prefs, library) }
    val listening by lazy { Listening(this, prefs, library) }
    /** D261: the 1421H print's page fonts, downloaded as the pages are read. */
    val mushafFonts by lazy { MushafFonts(this, library) }

    /** Kept here so a rotation or a change of theme does not close the open pages. */
    val router by lazy { Router() }

    override fun onCreate() {
        super.onCreate()
        WaqarFonts.install(assets)
        // Before anything is written: alarms and widgets wake the app without a screen.
        languages.follow()
        // D240: the control panel's last settings kept on the phone, or the app's own.
        RemoteConfig.load(this)
        // D242: the panel's adhan sounds already on the phone, before their channels are made.
        AdhanSounds.load(this)
        NoticeChannel.createAll(this)
        // D268, D293: «اسم اليوم» and «حديث اليوم» in the phone's list of widgets, while they are shown.
        Widgets.ofTheDay(this, mayHide = false)
    }

    fun choose(language: Language) {
        if (languages.isChosen && language == languages.current) return
        languages.choose(language)
        languageChanged()
    }

    /** Names the notice channels, the place, the waiting notices and the widgets again. */
    fun languageChanged() {
        NoticeChannel.createAll(this)
        session.languageChanged()
    }
}

val Context.waqar: WaqarApp get() = applicationContext as WaqarApp
