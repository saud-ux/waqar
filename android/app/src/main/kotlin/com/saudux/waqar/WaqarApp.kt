package com.saudux.waqar

import android.app.Application
import android.content.Context
import com.saudux.waqar.audio.Listening
import com.saudux.waqar.data.Library
import com.saudux.waqar.data.Prefs
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.notify.NoticeChannel
import com.saudux.waqar.ui.WaqarFonts

/** Holds the one copy of everything the screens, alarms and widgets share. */
class WaqarApp : Application() {
    val prefs by lazy { Prefs(this) }
    val library by lazy { Library(this) }
    val session by lazy { WaqarSession(this, prefs, library) }
    val listening by lazy { Listening(this, prefs, library) }

    override fun onCreate() {
        super.onCreate()
        WaqarFonts.install(assets)
        NoticeChannel.createAll(this)
    }
}

val Context.waqar: WaqarApp get() = applicationContext as WaqarApp
