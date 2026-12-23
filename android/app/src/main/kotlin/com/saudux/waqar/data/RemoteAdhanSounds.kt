package com.saudux.waqar.data

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.core.PanelAdhanSound
import com.saudux.waqar.core.Wav
import com.saudux.waqar.notify.AdhanOption
import com.saudux.waqar.notify.AdhanSound
import com.saudux.waqar.notify.NoticeChannel
import com.saudux.waqar.waqar
import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * D242: the adhan sounds the person chooses from, as the panel's key `adhan_sounds` orders them
 * (docs/backend/app-config/D242-apps.md). A muezzin the owner added is downloaded once and shows only when
 * its file is on the phone; a file no longer listed is deleted, with its notice channel. Nothing about the
 * user is sent.
 */
object AdhanSounds {
    private const val BASE = "https://oirphxkoynjmqwaloexa.supabase.co"
    internal const val FILE_URL = "$BASE/storage/v1/object/public/adhan-sounds/"
    /** The bucket allows 3 MB; a recording is about 1.3 MB. */
    const val MAX_BYTES = 3 * 1024 * 1024

    /** What the sound page shows now, in order. Compose state, so the page redraws when the panel changes it. */
    var list by mutableStateOf(own()); private set

    /** Tests put a fake here, so they never use the network. */
    internal var fetch: (url: String, key: String?) -> ByteArray? = RemoteBackgrounds.fetch

    private val syncing = Mutex()

    /** Not the cache folder: Android plays the notice from here, so the phone must not clear it. */
    fun folder(context: Context) = File(context.filesDir, "AdhanSounds")

    /** The person's choice, or the first adhan while it is hidden, removed or not on the phone yet. The choice itself is kept. */
    fun resolve(id: String): AdhanOption =
        list.firstOrNull { it.id == id } ?: list.firstOrNull { it.id == AdhanSound.FIRST.id } ?: AdhanOption.of(AdhanSound.FIRST)

    /** At start, before the channels are made: the panel's last list kept on the phone, with the files already there. */
    fun load(context: Context) {
        list = available(context, RemoteConfig.config.adhanSounds)
    }

    /**
     * After each good answer from the panel: downloads what is missing, deletes what is no longer listed, then
     * makes the channels again and plans the adhan notices again when the list changed. True when it changed.
     */
    suspend fun sync(context: Context, sounds: List<PanelAdhanSound>): Boolean = syncing.withLock {
        withContext(Dispatchers.IO) {
            val folder = folder(context)
            val wanted = sounds.mapNotNull { it.file }.toSet()
            try {
                if (wanted.isNotEmpty()) folder.mkdirs()
                for (name in wanted) {
                    val file = File(folder, name)
                    if (file.exists()) continue
                    val data = fetch(FILE_URL + name, null) ?: continue
                    if (data.size <= MAX_BYTES && Wav.looksRight(data)) write(file, data)
                }
            } catch (_: IOException) {
                // A full phone: the sounds written in full still show.
            }
            folder.listFiles { f -> f.name !in wanted }?.forEach { it.delete() }
        }
        val fresh = available(context, sounds)
        if (fresh == list) return@withLock false
        withContext(Dispatchers.Main) {
            list = fresh
            NoticeChannel.createAll(context)
            context.waqar.session.adhanSoundsChanged()
        }
        true
    }

    /** Tests start from the app's own list. */
    internal fun reset() { list = own() }

    private fun own() = AdhanSound.entries.map { AdhanOption.of(it) }

    /** The panel's order, minus the new sounds whose file is not on the phone; never empty. */
    private fun available(context: Context, sounds: List<PanelAdhanSound>): List<AdhanOption> {
        val folder = folder(context)
        return sounds.mapNotNull { sound ->
            val file = sound.file
            if (file == null) AdhanSound.entries.firstOrNull { it.id == sound.id }?.let { AdhanOption.of(it, sound.name) }
            else File(folder, file).takeIf { it.isFile }?.let { AdhanOption(sound.id, sound.name, null, it, sound.seconds) }
        }.ifEmpty { listOf(AdhanOption.of(AdhanSound.FIRST)) }
    }

    /** A half-written recording is never left under its real name. */
    private fun write(file: File, data: ByteArray) {
        val part = File(file.path + ".part")
        part.writeBytes(data)
        Files.move(part.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING)
    }
}
