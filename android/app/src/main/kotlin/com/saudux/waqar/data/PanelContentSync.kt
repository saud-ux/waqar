package com.saudux.waqar.data

import android.content.Context
import com.saudux.waqar.waqar
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonElement

/**
 * D243, part B: after each good answer from the panel, the language files and reciter photos it lists are
 * downloaded, and the widgets are drawn again when the adhkar, daily verses, occasions or reciters changed.
 * The screens need nothing here: they read the keys themselves (core `PanelReader`).
 */
object PanelContentSync {
    private val keys = listOf("adhkar", "daily", "occasions", "reciters", "languages")
    private var last: Map<String, JsonElement?>? = null

    suspend fun sync(context: Context) {
        PanelLanguageFiles.sync(context)
        ReciterPhotos.sync(context)
        val now = keys.associateWith { RemoteConfig.config.raw[it] }
        val before = last
        last = now
        if (before != now) withContext(Dispatchers.Main) { context.waqar.session.panelChanged(times = false) }
    }
}
