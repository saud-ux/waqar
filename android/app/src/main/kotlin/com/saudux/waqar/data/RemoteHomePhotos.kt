package com.saudux.waqar.data

import android.content.Context
import android.content.pm.ApplicationInfo
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * The Home photo the owner chose on the feedback page for one look (D223). The page uploads the scene
 * ready-made: the photo as the owner placed it, with its own sky above it, 1170 px wide, its bottom edge
 * where the photo ends on Home. The app adds its own veil and fade, as for its own photo.
 */
@Serializable
data class RemoteHomePhoto(
    val id: String,
    val path: String,
    /** "light" or "dark". */
    val look: String,
    /** The colour along the photo's top, for the space above it when Home is pulled down. */
    val sky: String = "#e9d4cc",
    @SerialName("rights_confirmed") val rightsConfirmed: Boolean,
) {
    val hasSafePath: Boolean get() = Regex("[a-z0-9-]+\\.(jpg|png|webp)").matches(path)
    val skyColor: Long? get() = Regex("#([0-9a-fA-F]{6})").matchEntire(sky)?.groupValues?.get(1)?.toLong(16)?.or(0xFF000000)
}

/**
 * The owner's Home photos reach the app without an update. Home reads the list each time it opens; a photo
 * is downloaded once, kept in the cache folder and removed when the owner hides or deletes it. With no photo
 * for a look, Home keeps the app's own. Nothing about the user is sent.
 */
object RemoteHomePhotos {
    private const val BASE = "https://oirphxkoynjmqwaloexa.supabase.co"
    internal const val LIST_URL = BASE + "/rest/v1/home_backgrounds" +
        "?select=id,path,look,sky,rights_confirmed&active=is.true&order=created_at.desc"
    internal const val PHOTO_URL = "$BASE/storage/v1/object/public/home-backgrounds/"

    private val json = Json { ignoreUnknownKeys = true }
    private val refreshing = Mutex()

    /** Bumped when Home should read [current] again. */
    var revision by mutableIntStateOf(0); private set

    /** Tests put a fake here, so they never use the network. */
    internal var fetch: (url: String, key: String?) -> ByteArray? = RemoteBackgrounds.fetch

    private fun folder(context: Context) = File(context.cacheDir, "HomePhotos")
    private fun listFile(context: Context) = File(folder(context), "list.json")
    fun file(context: Context, photo: RemoteHomePhoto) = File(folder(context), photo.path)

    /** At most one per look: the newest the page shows. */
    internal fun decode(data: ByteArray): List<RemoteHomePhoto>? =
        runCatching { json.decodeFromString<List<RemoteHomePhoto>>(data.decodeToString()) }.getOrNull()
            ?.filter { it.hasSafePath && it.look in setOf("light", "dark") }?.distinctBy { it.look }

    /** The photo for this look, if it is on the phone. App Store builds show only photos whose rights are confirmed. */
    fun current(context: Context, dark: Boolean): Pair<RemoteHomePhoto, File>? {
        val debug = context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        val list = runCatching { decode(listFile(context).readBytes()) }.getOrNull().orEmpty()
        val photo = list.firstOrNull { it.look == (if (dark) "dark" else "light") && (it.rightsConfirmed || debug) } ?: return null
        return file(context, photo).takeIf { it.exists() }?.let { photo to it }
    }

    /** Any failure keeps what is on the phone. */
    suspend fun refresh(context: Context, key: String = PUBLISHABLE_KEY): Boolean {
        val changed = refreshing.withLock {
            withContext(Dispatchers.IO) {
                val list = fetch(LIST_URL, key)?.let(::decode) ?: return@withContext false
                val before = runCatching { listFile(context).readBytes().decodeToString() }.getOrNull()
                var downloaded = false
                try {
                    folder(context).mkdirs()
                    for (photo in list) {
                        val file = file(context, photo)
                        if (!file.exists()) fetch(PHOTO_URL + photo.path, null)?.takeIf { it.isNotEmpty() }?.let { write(file, it); downloaded = true }
                    }
                    val keep = list.map { it.path } + "list.json"
                    folder(context).listFiles { f -> f.name !in keep }?.forEach { it.delete() }
                    write(listFile(context), json.encodeToString(list).encodeToByteArray())
                } catch (_: IOException) {
                    // A full phone: Home keeps what it had.
                }
                downloaded || runCatching { listFile(context).readBytes().decodeToString() }.getOrNull() != before
            }
        }
        if (changed) revision++
        return changed
    }

    private fun write(file: File, data: ByteArray) {
        val part = File(file.path + ".part")
        part.writeBytes(data)
        Files.move(part.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING)
    }
}
