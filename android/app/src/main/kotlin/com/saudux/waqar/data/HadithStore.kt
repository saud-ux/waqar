package com.saudux.waqar.data

import android.content.Context
import android.content.pm.ApplicationInfo
import com.saudux.waqar.core.DailyHadith
import com.saudux.waqar.core.PanelHadith

/** «حديث اليوم» as shown now (D289): the bundled list, and the panel's row `hadith_of_the_day` for whether it shows. */
object HadithStore {
    private var bundled: DailyHadith? = null

    fun load(context: Context) {
        if (bundled == null) bundled = runCatching { DailyHadith.parse(context.assets.open(DailyHadith.ASSET).bufferedReader().use { it.readText() }) }.getOrNull()
    }

    private val panel: PanelHadith get() = PanelHadith.parse(RemoteConfig.config.raw[PanelHadith.KEY])
    val onHome: Boolean get() = panel.onHome

    /** Null while it must stay hidden: as [NamesStore.shown], a store build waits for the panel's word or the list's review. */
    fun shown(context: Context): DailyHadith? {
        val list = bundled ?: return null
        val test = context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        return list.takeIf { test || (panel.visible ?: list.reviewed) }
    }
}
