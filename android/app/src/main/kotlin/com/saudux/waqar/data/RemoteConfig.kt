package com.saudux.waqar.data

import android.content.Context
import android.os.SystemClock
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.core.AppConfig
import com.saudux.waqar.core.PanelReader
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.widget.Widgets
import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * D240: the control panel's settings (the Supabase table `app_config`, docs/backend/app-config/app_config.sql).
 * At start the app reads the last good answer kept on the phone; Home asks for a new one in the background.
 * D242: while the app is open, [LiveUpdates] asks again the moment the owner presses «انشر».
 * With nothing kept, no network, or an answer that is not the rows, the app is exactly as without the panel.
 * Nothing about the user is sent.
 */
object RemoteConfig {
    private const val BASE = "https://oirphxkoynjmqwaloexa.supabase.co"
    internal const val URL = "$BASE/rest/v1/app_config?select=key,value"
    /** A mistake on the panel cannot fill the phone. */
    private const val MAX_BYTES = 1024 * 1024
    /** Home opens often; the settings are asked for at most this often. D242: was ten minutes, now each return to the app. */
    private const val PAUSE_MS = 15 * 1000L

    /** What the screens show now. Compose state, so Home redraws when a new answer comes. */
    var config by mutableStateOf(AppConfig.DEFAULT); private set

    /** D242: moves when the owner's words change, and every tr() reads it, so a word on screen is drawn again. */
    private var words by mutableIntStateOf(0)

    init {
        Words.watch = { words }
        // D243: part B (adhkar, share texts, daily, occasions, reciters, languages) reads its keys from here.
        PanelReader.read = { config.raw[it] }
    }

    /** Tests put a fake here, so they never use the network. */
    internal var fetch: (url: String, key: String?) -> ByteArray? = RemoteBackgrounds.fetch

    private val refreshing = Mutex()
    private var lastAsked: Long? = null

    /** Not the cache folder: the owner's choices must not vanish when the phone frees space. */
    private fun file(context: Context) = File(File(context.filesDir, "AppConfig"), "config.json")

    /** At start, before the first screen: the last good answer on the phone, or the app's own defaults. */
    fun load(context: Context) {
        val kept = runCatching { file(context).takeIf { it.exists() }?.readText()?.let(AppConfig::parse) }.getOrNull()
        use(kept ?: AppConfig.DEFAULT)
        // D243: part C takes its values (the Umrah points); nothing is planned before the app starts.
        PanelSettings.applied(context, atStart = true)
        NamesStore.load(context)
        HadithStore.load(context)
    }

    /** True when what the app shows has changed. Any failure keeps what it had. */
    suspend fun refresh(context: Context, key: String = PUBLISHABLE_KEY, force: Boolean = false): Boolean {
        val (changed, fresh) = ask(context, key, force)
        // D242: the adhan sounds the answer lists are downloaded, and those it no longer lists are removed.
        fresh?.let { AdhanSounds.sync(context, it.adhanSounds) }
        // D243: part B downloads its language files and reciter photos, and draws the widgets again when its keys changed.
        fresh?.let { PanelContentSync.sync(context) }
        // D267: the owner's list of the names, when it changed.
        fresh?.let { NamesStore.sync(context); Widgets.nameOfDay(context, mayHide = true) }
        // D243: reminders, prayer offsets, cities, colours and the widget follow the new answer.
        fresh?.let { PanelSettings.applied(context) }
        return changed
    }

    private suspend fun ask(context: Context, key: String, force: Boolean): Pair<Boolean, AppConfig?> = refreshing.withLock {
        val now = SystemClock.elapsedRealtime()
        if (!force && lastAsked?.let { now - it < PAUSE_MS } == true) return@withLock false to null
        lastAsked = now
        val fresh = withContext(Dispatchers.IO) {
            val data = fetch(URL, key)?.takeIf { it.size <= MAX_BYTES } ?: return@withContext null
            val parsed = AppConfig.parse(data.decodeToString()) ?: return@withContext null
            try {
                write(file(context), data)
            } catch (_: IOException) {
                // A full phone: this answer still shows until the app closes.
            }
            parsed
        } ?: return@withLock false to null
        val changed = fresh != config
        use(fresh)
        changed to fresh
    }

    /** Tests start from the app's own defaults. */
    internal fun reset() {
        lastAsked = null
        use(AppConfig.DEFAULT)
    }

    private fun use(new: AppConfig) {
        val wordsChanged = new.strings != config.strings
        config = new
        Words.usePanelWords(new.strings)
        if (wordsChanged) words++
    }

    private fun write(file: File, data: ByteArray) {
        file.parentFile?.mkdirs()
        val part = File(file.path + ".part")
        part.writeBytes(data)
        Files.move(part.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING)
    }
}
