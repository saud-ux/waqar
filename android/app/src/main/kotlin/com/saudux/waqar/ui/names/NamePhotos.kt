package com.saudux.waqar.ui.names

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.LruCache
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import com.saudux.waqar.core.NameOfAllah
import com.saudux.waqar.data.PanelFiles
import com.saudux.waqar.ui.hex
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Each name's own photo (D266), 1290 x 2027, read away from the main thread; [small] is half of it, for the Home tile. */
internal object NamePhotos {
    /** Width over height, the same for all of them. */
    const val SHAPE = 7f / 11f
    private val cache = object : LruCache<String, Bitmap>(48 * 1024) {
        override fun sizeOf(key: String, value: Bitmap) = value.byteCount / 1024
    }

    private fun key(name: NameOfAllah, small: Boolean) = (name.image ?: name.photo) + if (small) "|small" else ""
    fun cached(name: NameOfAllah, small: Boolean): Bitmap? = cache.get(key(name, small))

    /** D267: the owner's photo when the name has one and it can be downloaded, else the app's own; null for neither. */
    suspend fun load(context: Context, name: NameOfAllah, small: Boolean): Bitmap? = cached(name, small) ?: withContext(Dispatchers.IO) {
        val options = BitmapFactory.Options().apply { inSampleSize = if (small) 2 else 1 }
        name.image?.let { PanelFiles.get(context, it) }?.let { BitmapFactory.decodeFile(it.path, options) }?.let { return@withContext it.also { photo -> cache.put(key(name, small), photo) } }
        bundled(context, name, options)?.also { if (name.image == null) cache.put(key(name, small), it) }
    }

    private fun bundled(context: Context, name: NameOfAllah, options: BitmapFactory.Options): Bitmap? = name.photo.ifEmpty { null }?.let {
        runCatching { context.assets.open("Names/$it.webp").use { file -> BitmapFactory.decodeStream(file, null, options) } }.getOrNull()
    }
}

@Composable
internal fun rememberNamePhoto(name: NameOfAllah, small: Boolean = false): Bitmap? {
    val context = LocalContext.current
    var photo by remember(name, small) { mutableStateOf(NamePhotos.cached(name, small)) }
    LaunchedEffect(name, small) { if (photo == null) photo = NamePhotos.load(context, name, small) }
    return photo
}

private val veil = hex(0x08120E)

/** The whole photo at the page's width, never enlarged, under a light veil; its end melts into the page's colour, taken from it. */
@Composable
internal fun NamePhoto(name: NameOfAllah, modifier: Modifier = Modifier) {
    val photo = rememberNamePhoto(name)
    val page = hex(name.tintRgb)
    Box(modifier.fillMaxWidth().aspectRatio(NamePhotos.SHAPE)) {
        if (photo != null) Image(photo.asImageBitmap(), null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
        Box(Modifier.fillMaxSize().background(veil.copy(alpha = name.veil)))
        Box(Modifier.fillMaxSize().background(Brush.verticalGradient(0.45f to page.copy(alpha = 0f), 1f to page)))
    }
}
