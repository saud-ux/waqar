package com.saudux.waqar.audio

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.core.AudioTrack
import com.saudux.waqar.core.OfflineAudio
import com.saudux.waqar.data.Library
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.isActive
import kotlinx.coroutines.job
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** The surahs kept for listening without a connection. [OfflineAudio] checks every file before it counts as saved. */
class Downloads(context: Context, private val library: Library) {
    private val files by lazy { OfflineAudio(context.filesDir) }
    var savedIds by mutableStateOf(emptySet<String>()); private set
    /** The downloads asked for and not finished, by track: the part received so far, 0 to 1. */
    val running = mutableStateMapOf<String, Float>()
    /** The last download failed; the screen says so once and sets it back. */
    var failed by mutableStateOf(false)

    /** Tests answer here instead of the network. */
    internal var connect: (URL) -> HttpURLConnection = { it.openConnection() as HttpURLConnection }

    private val scope = CoroutineScope(Dispatchers.Main)
    private val jobs = HashMap<String, Job>()
    /** One file at a time: the others wait for their turn. */
    private val turn = Mutex()

    init { scope.launch { turn.withLock { readSaved() } } }

    fun file(track: AudioTrack): File? = files.localFile(track)

    fun start(track: AudioTrack) {
        if (track.id in running || track.id in savedIds) return
        running[track.id] = 0f
        val job = scope.launch {
            try {
                turn.withLock { receive(track); readSaved() }
            } catch (_: IOException) {
                if (isActive) failed = true
            } finally {
                if (jobs[track.id] == coroutineContext.job) forget(track)
            }
        }
        jobs[track.id] = job
    }

    fun cancel(track: AudioTrack) {
        jobs[track.id]?.cancel()
        forget(track)
    }

    fun delete(track: AudioTrack) {
        files.delete(track)
        savedIds -= track.id
    }

    private fun forget(track: AudioTrack) { jobs.remove(track.id); running.remove(track.id) }

    private suspend fun readSaved() {
        savedIds = withContext(Dispatchers.IO) { files.savedIds().filter { id -> library.audio.track(id)?.let(files::localFile) != null }.toSet() }
    }

    private suspend fun receive(track: AudioTrack) = withContext(Dispatchers.IO) {
        val connection = connect(URL(track.url))
        // An address that redirects may lead to another reciter, so it counts as a failure.
        connection.instanceFollowRedirects = false
        connection.connectTimeout = 30_000
        connection.readTimeout = 120_000
        connection.setRequestProperty("Accept", "audio/mpeg")
        coroutineScope {
            // Closing the connection is what stops a read that is waiting, when the user cancels.
            val closer = launch { try { awaitCancellation() } finally { connection.disconnect() } }
            try {
                var shown = 0
                files.save(track, connection.responseCode, connection.contentType, connection.inputStream) { bytes ->
                    ensureActive()
                    val percent = (bytes * 100 / track.bytes.coerceAtLeast(1)).toInt().coerceAtMost(100)
                    if (percent != shown) { shown = percent; scope.launch { if (track.id in running) running[track.id] = percent / 100f } }
                }
            } finally {
                closer.cancel()
            }
        }
    }
}
