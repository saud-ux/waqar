package com.saudux.waqar.ui.share

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.annotation.RequiresApi
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext

/** Where a story card can go (D101). Nothing on the card itself says how to get the app. */
object ShareTargets {
    /** The Google Play page once the app is published there; sent beside the picture where that is possible. */
    val storeLink: String? = null

    const val INSTAGRAM = "com.instagram.android"
    const val SNAPCHAT = "com.snapchat.android"
    /** The public number of the Meta app «waqar», which Instagram asks for (D149). */
    private const val META_APP_ID = "4435585309918743"
    private const val JPEG = "image/jpeg"

    fun isInstalled(context: Context, app: String): Boolean =
        runCatching { context.packageManager.getApplicationInfo(app, 0).enabled }.getOrDefault(false)

    suspend fun jpeg(picture: Bitmap): ByteArray = withContext(Dispatchers.Default) {
        ByteArrayOutputStream().also { picture.compress(Bitmap.CompressFormat.JPEG, 95, it) }.toByteArray()
    }

    /** The picture as a link other apps may read, from the only folder they can ever be given. */
    suspend fun link(context: Context, jpeg: ByteArray): Uri = withContext(Dispatchers.IO) {
        val folder = File(context.cacheDir, "shared_cards").apply { mkdirs() }
        val now = System.currentTimeMillis()
        // An app may still be reading the last picture, so only old ones go.
        folder.listFiles { f -> now - f.lastModified() > 3_600_000 }?.forEach { it.delete() }
        val file = File(folder, "waqar-$now.jpg").apply { writeBytes(jpeg) }
        FileProvider.getUriForFile(context, context.packageName + ".shared", file)
    }

    /**
     * Opens the card in Instagram's story editor. Instagram cannot attach a link for other apps, so the
     * store link is copied for the user to paste into a link sticker.
     */
    fun openInstagram(context: Context, picture: Uri): Boolean {
        val intent = Intent("com.instagram.share.ADD_TO_STORY").setPackage(INSTAGRAM).setDataAndType(picture, JPEG)
            .putExtra("source_application", META_APP_ID).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        storeLink?.let { context.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText(it, it)) }
        return open(context, intent)
    }

    fun openSnapchat(context: Context, picture: Uri): Boolean = open(context, send(picture).setPackage(SNAPCHAT))

    fun openSheet(context: Context, picture: Uri): Boolean =
        open(context, Intent.createChooser(send(picture).apply { storeLink?.let { putExtra(Intent.EXTRA_TEXT, it) } }, null))

    private fun send(picture: Uri) = Intent(Intent.ACTION_SEND).setType(JPEG).putExtra(Intent.EXTRA_STREAM, picture)
        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION).apply { clipData = ClipData.newRawUri(null, picture) }

    private fun open(context: Context, intent: Intent): Boolean =
        try { context.startActivity(intent); true } catch (_: ActivityNotFoundException) { false }

    /** Adds the picture to the phone's photos. Needs no permission on Android 10 and later. */
    @RequiresApi(Build.VERSION_CODES.Q)
    suspend fun save(context: Context, jpeg: ByteArray): Boolean = withContext(NonCancellable + Dispatchers.IO) {
        val photos = context.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "waqar-${System.currentTimeMillis()}.jpg")
            put(MediaStore.Images.Media.MIME_TYPE, JPEG)
            put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/Waqar")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val place = runCatching { photos.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values) }.getOrNull() ?: return@withContext false
        val saved = write(context, place, jpeg) && runCatching {
            photos.update(place, ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }, null, null)
        }.isSuccess
        if (!saved) runCatching { photos.delete(place, null, null) }
        saved
    }

    suspend fun write(context: Context, place: Uri, jpeg: ByteArray): Boolean = withContext(NonCancellable + Dispatchers.IO) {
        runCatching { context.contentResolver.openOutputStream(place)!!.use { it.write(jpeg) } }.isSuccess
    }
}
