package com.saudux.waqar.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import com.saudux.waqar.MainActivity

/**
 * D260: the launcher's «تعديل الويدجت» on a placed prayer widget (Android 12 and later, `widgetFeatures`
 * reconfigurable and optional at placing). It opens the app straight into that kind's editor in «الويدجت» and
 * tells the launcher all is well; it draws nothing itself.
 */
class WidgetEditActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val id = intent?.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID) ?: AppWidgetManager.INVALID_APPWIDGET_ID
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        val receiver = if (id == AppWidgetManager.INVALID_APPWIDGET_ID) null
            else AppWidgetManager.getInstance(this)?.getAppWidgetInfo(id)?.provider?.className
        val entry = Widgets.kindOf(receiver)?.let(WidgetLooks::entry)
        if (entry != null) {
            startActivity(Intent(this, MainActivity::class.java).setAction(MainActivity.ACTION_EDIT_WIDGET)
                .putExtra(MainActivity.WIDGET, entry.id).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
        finish()
    }
}
