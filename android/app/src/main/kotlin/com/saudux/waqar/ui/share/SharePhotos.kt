package com.saudux.waqar.ui.share

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.LruCache
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import com.saudux.waqar.data.RemoteBackgrounds
import com.saudux.waqar.ui.hex
import java.io.InputStream
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** The template photos, read away from the main thread: full size for the card, small for the strips. */
object SharePhotos {
    private const val SMALL = 300
    private val cache = object : LruCache<String, Bitmap>(40 * 1024) {
        override fun sizeOf(key: String, value: Bitmap) = value.byteCount / 1024
    }

    private fun key(template: ShareTemplate, small: Boolean) = template.id + if (small) "|small" else ""
    fun cached(template: ShareTemplate, small: Boolean): Bitmap? = cache.get(key(template, small))

    /** Null when an owner's photo is damaged; the card then has a plain dark ground. */
    suspend fun load(context: Context, template: ShareTemplate, small: Boolean): Bitmap? =
        cached(template, small) ?: withContext(Dispatchers.IO) {
            val photo = runCatching { decode(context, template, if (small) SMALL else CardArt.WIDTH) }.getOrNull() ?: return@withContext null
            val shown = if (small && photo.width > SMALL) Bitmap.createScaledBitmap(photo, SMALL, photo.height * SMALL / photo.width, true) else photo
            shown.also { cache.put(key(template, small), it) }
        }

    private fun decode(context: Context, template: ShareTemplate, width: Int): Bitmap? {
        fun open(): InputStream = template.remote?.let { RemoteBackgrounds.file(context, it).inputStream() }
            ?: context.assets.open("ShareBackground-${template.id}.imageset/${template.id}.jpg")
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        open().use { BitmapFactory.decodeStream(it, null, options) }
        options.inJustDecodeBounds = false
        options.inSampleSize = 1
        while (options.outWidth / (options.inSampleSize * 2) >= width) options.inSampleSize *= 2
        return open().use { BitmapFactory.decodeStream(it, null, options) }
    }
}

@Composable
fun rememberSharePhoto(template: ShareTemplate, small: Boolean): Bitmap? {
    val context = LocalContext.current
    var photo by remember(template, small) { mutableStateOf(SharePhotos.cached(template, small)) }
    LaunchedEffect(template, small) { if (photo == null) photo = SharePhotos.load(context, template, small) }
    return photo
}

/** The photo's average colour, darkened so white text reads on it: the folded button's ground (D172). */
object ShareTint {
    /** Waqar green, until the colour is known or when the photo cannot be read. */
    val fallback = hex(0x254D32)
    private val known = ConcurrentHashMap<String, Color>()

    suspend fun of(context: Context, template: ShareTemplate): Color = known[template.id] ?: run {
        val photo = SharePhotos.load(context, template, small = true)
        (if (photo == null) fallback else withContext(Dispatchers.Default) { darkAverage(photo) }).also { known[template.id] = it }
    }

    private fun darkAverage(photo: Bitmap): Color {
        val pixels = IntArray(photo.width * photo.height)
        photo.getPixels(pixels, 0, photo.width, 0, 0, photo.width, photo.height)
        val (r, g, b) = listOf(16, 8, 0).map { shift -> pixels.sumOf { (it shr shift and 0xFF).toLong() } / (255f * pixels.size) }
        val luminance = 0.2126f * r + 0.7152f * g + 0.0722f * b
        val scale = if (luminance > 0.22f) 0.22f / luminance else 1f
        return Color(r * scale, g * scale, b * scale)
    }
}

/** Worked out ahead of time, so folding the buttons never waits on a photo. */
@Composable
fun rememberShareTint(template: ShareTemplate): Color {
    val context = LocalContext.current
    var tint by remember(template) { mutableStateOf(ShareTint.fallback) }
    LaunchedEffect(template) { tint = ShareTint.of(context, template) }
    return tint
}
