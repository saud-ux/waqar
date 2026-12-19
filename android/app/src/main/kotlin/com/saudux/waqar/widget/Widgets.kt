package com.saudux.waqar.widget

import android.content.Context

object Widgets {
    /** The session calls this after it saves a new snapshot in `prefs.widgetSnapshot`, and at each prayer time. */
    fun refresh(context: Context) = Unit
}
