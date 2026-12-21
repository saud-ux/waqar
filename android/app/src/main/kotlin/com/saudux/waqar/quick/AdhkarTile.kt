package com.saudux.waqar.quick

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import com.saudux.waqar.R
import com.saudux.waqar.ui.adhkar.TasbihActivity

/**
 * «أذكار وقار» among the buttons that come down from the top of the screen (D235). One tap opens the quick
 * tasbih. On a locked phone Android asks to unlock first, so nothing of the app opens over the lock screen.
 */
class AdhkarTile : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        val tile = qsTile ?: return
        tile.label = getString(R.string.tile_adhkar)
        if (Build.VERSION.SDK_INT >= 29) tile.subtitle = getString(R.string.tile_adhkar_subtitle)
        tile.state = Tile.STATE_INACTIVE
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()
        if (isLocked) unlockAndRun(::open) else open()
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun open() {
        if (Build.VERSION.SDK_INT >= 34) startActivityAndCollapse(PendingIntent.getActivity(this, 0, counter(this), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        else @Suppress("DEPRECATION") startActivityAndCollapse(counter(this))
    }

    companion object {
        fun counter(context: Context): Intent = Intent(context, TasbihActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
}
