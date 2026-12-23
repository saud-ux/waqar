package com.saudux.waqar.data

import android.content.Context
import android.graphics.BitmapFactory
import android.util.LruCache
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import com.saudux.waqar.core.PanelFile
import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * D243: files the owner put in the public bucket `panel-files` (Home cards, page images; other D243 parts may
 * use it too). Each path is downloaded once and kept in the cache folder; until it is on the phone, the item shows
 * without it. A new picture needs a new path: the same path is not asked again. Nothing about the person is sent.
 */
object PanelFiles {
    /** Tests put a fake here, so they never use the network. */
    internal var fetch: (url: String, key: String?) -> ByteArray? = RemoteBackgrounds.fetch

    private fun folder(context: Context) = File(context.cacheDir, "PanelFiles")

    /** Where [path] is kept on the phone. */
    fun file(context: Context, path: String) = File(folder(context), PanelFile.storedName(path))

    /** One download per path at a time. */
    private val locks = ConcurrentHashMap<String, Mutex>()

    /**
     * The file for [path], downloaded first when needed; null when the path is not allowed, the download fails or
     * [accepts] refuses the bytes (by default: a jpeg, png or webp of at most 5 MB).
     */
    suspend fun get(context: Context, path: String, accepts: (ByteArray) -> Boolean = PanelFile::isImage): File? {
        if (!PanelFile.isPath(path)) return null
        val file = file(context, path)
        return locks.getOrPut(path) { Mutex() }.withLock {
            withContext(Dispatchers.IO) {
                if (file.exists()) return@withContext file
                val bytes = runCatching { fetch(PanelFile.url(path), null) }.getOrNull()?.takeIf(accepts) ?: return@withContext null
                try {
                    folder(context).mkdirs()
                    val part = File(file.path + ".part")
                    part.writeBytes(bytes)
                    Files.move(part.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING)
                    file
                } catch (_: IOException) {
                    // A full phone: shown without it.
                    null
                }
            }
        }
    }

    /** Pictures already drawn, so a card drawn again does not wait. */
    private val pictures = object : LruCache<String, ImageBitmap>(24 * 1024 * 1024) {
        override fun sizeOf(key: String, value: ImageBitmap) = value.width * value.height * 4
    }

    /** The picture at [path], at most [maxSide] pixels on its long side; null until it can be shown. */
    suspend fun image(context: Context, path: String, maxSide: Int = 1440): ImageBitmap? {
        pictures.get(path)?.let { return it }
        val file = get(context, path) ?: return null
        return withContext(Dispatchers.IO) {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.path, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return@withContext null
            var sample = 1
            while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= maxSide) sample *= 2
            BitmapFactory.decodeFile(file.path, BitmapFactory.Options().apply { inSampleSize = sample })?.asImageBitmap()
        }?.also { pictures.put(path, it) }
    }

    fun cachedImage(path: String?): ImageBitmap? = path?.let { pictures.get(it) }
}

/** D243: the owner's picture at [path] for a screen; null while it is not on the phone (or [path] is null). */
@Composable
fun rememberPanelImage(path: String?): ImageBitmap? {
    val context = LocalContext.current
    val image by produceState(PanelFiles.cachedImage(path), path) {
        value = PanelFiles.cachedImage(path)
        value = path?.let { PanelFiles.image(context, it) }
    }
    return image
}
