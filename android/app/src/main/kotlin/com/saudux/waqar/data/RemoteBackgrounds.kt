package com.saudux.waqar.data

import android.annotation.SuppressLint
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** A share-card photo the owner added on the feedback page (D186). */
@Serializable
data class RemoteBackground(
    val id: String,
    val name: String,
    val path: String,
    @SerialName("rights_confirmed") val rightsConfirmed: Boolean,
    /** "waqar" is «ثيم وقار», anything else «صور عامة». */
    val kind: String? = null,
) {
    /** The paths the bucket accepts: no slashes, and no dots before the extension. */
    val hasSafePath: Boolean get() = Regex("[a-z0-9-]+\\.(jpg|png|webp)").matches(path)
}

/**
 * The owner's backgrounds reach the app without an update. Each visit to the share page reads the list;
 * a photo is downloaded once, kept in the cache folder and removed when the owner hides it. Nothing
 * about the user is sent.
 */
object RemoteBackgrounds {
    private const val BASE = "https://oirphxkoynjmqwaloexa.supabase.co"
    internal const val LIST_URL = BASE + "/rest/v1/share_backgrounds" +
        "?select=id,name,path,rights_confirmed,kind&active=is.true&order=position.asc,created_at.asc"
    internal const val PHOTO_URL = "$BASE/storage/v1/object/public/share-backgrounds/"

    /** A mistake on the page cannot fill the phone. */
    const val LIMIT = 40
    private val json = Json { ignoreUnknownKeys = true }
    private val refreshing = Mutex()

    /** Bumped when the share page should read [cached] again. */
    var revision by mutableIntStateOf(0); private set

    /** The body of a 200 answer, or null. Tests put a fake here, so they never use the network. */
    internal var fetch: (url: String, key: String?) -> ByteArray? = ::download

    private fun folder(context: Context) = File(context.cacheDir, "ShareBackgrounds")
    private fun listFile(context: Context) = File(folder(context), "list.json")
    fun file(context: Context, background: RemoteBackground) = File(folder(context), background.path)

    /** The backgrounds whose photo is on the phone, in the owner's order. */
    fun cached(context: Context): List<RemoteBackground> =
        runCatching { decode(listFile(context).readBytes()) }.getOrNull().orEmpty().filter { file(context, it).exists() }

    /** Null when the answer is not the list. */
    internal fun decode(data: ByteArray): List<RemoteBackground>? =
        runCatching { json.decodeFromString<List<RemoteBackground>>(data.decodeToString()) }.getOrNull()
            ?.filter { it.hasSafePath }?.take(LIMIT)

    /** The app's public read-only key, put in the app by the build; without it only the bundled photos show. */
    @SuppressLint("DiscouragedApi")
    private fun publishableKey(context: Context): String? =
        context.resources.getIdentifier("waqar_publishable_key", "string", context.packageName).takeIf { it != 0 }?.let(context::getString)

    /** True when what the share page shows has changed. Any failure keeps what is on the phone. */
    suspend fun refresh(context: Context, key: String? = publishableKey(context)): Boolean {
        if (key == null) return false
        val changed = refreshing.withLock {
            withContext(Dispatchers.IO) {
                val list = fetch(LIST_URL, key)?.let(::decode) ?: return@withContext false
                val before = cached(context)
                try {
                    folder(context).mkdirs()
                    for (background in list) {
                        val file = file(context, background)
                        if (!file.exists()) fetch(PHOTO_URL + background.path, null)?.takeIf { it.isNotEmpty() }?.let { write(file, it) }
                    }
                    val keep = list.map { it.path } + "list.json"
                    folder(context).listFiles { f -> f.name !in keep }?.forEach { it.delete() }
                    write(listFile(context), json.encodeToString(list).encodeToByteArray())
                } catch (_: IOException) {
                    // A full phone: whatever was written in full still shows.
                }
                cached(context) != before
            }
        }
        if (changed) revision++
        return changed
    }

    /** A half-written photo is never left under its real name. */
    private fun write(file: File, data: ByteArray) {
        val part = File(file.path + ".part")
        part.writeBytes(data)
        Files.move(part.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING)
    }

    private fun download(url: String, key: String?): ByteArray? = runCatching {
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 15_000
            connection.readTimeout = 15_000
            connection.useCaches = false
            if (key != null) {
                connection.setRequestProperty("apikey", key)
                connection.setRequestProperty("Accept", "application/json")
            }
            if (connection.responseCode == 200) connection.inputStream.use { it.readBytes() } else null
        } finally {
            connection.disconnect()
        }
    }.getOrNull()
}
