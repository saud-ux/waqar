package com.saudux.waqar.data

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.audio.Listening
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.RecitersPanel
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * D243: a reciter's photo. The panel's (key `reciters`, `image` in `panel-files`, kept by [PanelFiles]) once it is
 * on the phone, else the owner's photo in the app (D35), else none: a reciter the panel added shows a plain
 * square until then. Nothing about the user is sent.
 */
object ReciterPhotos {
    /** Moves when a photo arrives, so a screen showing it draws again. */
    var version by mutableIntStateOf(0); private set

    /** The panel's photo of [key] when it is on the phone. Reads the panel and [version], so a screen follows them. */
    fun panelFile(context: Context, key: String): File? {
        if (version < 0) return null
        val path = Reciter.of(key)?.image ?: return null
        return PanelFiles.file(context, path).takeIf { it.isFile }
    }

    /** The bytes of the photo to show, or null when the reciter has none yet. */
    fun bytes(context: Context, key: String): ByteArray? =
        panelFile(context, key)?.let { runCatching { it.readBytes() }.getOrNull() }
            ?: runCatching { context.assets.open(Listening.photoAsset(key)).use { it.readBytes() } }.getOrNull()

    /** At most [maxSide] pixels on its long side: a photo from the panel may be large. */
    fun bitmap(context: Context, key: String, maxSide: Int = 600): Bitmap? {
        val data = bytes(context, key) ?: return null
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(data, 0, data.size, bounds)
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= maxSide) sample *= 2
        return BitmapFactory.decodeByteArray(data, 0, data.size, BitmapFactory.Options().apply { inSampleSize = sample })
    }

    /** For the player's notice: small, since it crosses to the system (the app's own photos already are). */
    fun artwork(context: Context, key: String): ByteArray? {
        if (panelFile(context, key) == null) return bytes(context, key)
        val small = bitmap(context, key, maxSide = 512) ?: return null
        return java.io.ByteArrayOutputStream().use { out -> small.compress(Bitmap.CompressFormat.JPEG, 85, out); out.toByteArray() }
    }

    /** After each good answer from the panel: the photos it lists are downloaded (again when the phone cleared them). */
    suspend fun sync(context: Context) {
        val wanted = RecitersPanel.now().all.mapNotNull { it.image }.distinct()
        var arrived = false
        for (path in wanted) {
            if (PanelFiles.file(context, path).isFile) continue
            if (PanelFiles.get(context, path) != null) arrived = true
        }
        if (arrived) withContext(Dispatchers.Main) { version++ }
    }
}
