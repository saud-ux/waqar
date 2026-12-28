package com.saudux.waqar.data

import android.content.Context
import android.graphics.Typeface
import android.os.Build
import android.util.LruCache
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.core.PrintFontManifest
import com.saudux.waqar.core.PrintedMushaf
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext

/**
 * D261: the 604 page fonts of the 1421H print (QPC V2), which are not in the app. A page's font is downloaded when the
 * page is shown (with the two pages on each side), checked against `waqar_madinah_1421_fonts.json`, and kept in the
 * app's own folder, never backed up. Until a page has its font the reader draws that page with the Hafs text, so a
 * phone without a connection, or before the files are online, reads exactly as before. Nothing about the user is sent.
 *
 * «تنزيل المصحف كاملًا» downloads the rest while the app is open (a coroutine, not WorkManager, which the app does not
 * use); leaving the app stops it, and it carries on from where it was the next time.
 */
class MushafFonts(context: Context, private val library: Library) {
    private val folder = File(context.noBackupFilesDir, "mushaf_1421")
    /** A file that cannot be read or kept is only a page drawn with the Hafs text: nothing here may stop the app. */
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main + CoroutineExceptionHandler { _, _ -> })
    /** Two files at a time, so the page being read is not kept waiting behind the whole mushaf. */
    private val gate = Semaphore(2)
    private val jobs = HashMap<Int, Job>()
    private val failedAt = HashMap<Int, Long>()
    private val faces = LruCache<Int, Typeface>(16)

    /** The pages whose font is on the phone, read once from the folder. */
    private val saved: MutableSet<Int> by lazy {
        ConcurrentHashMap.newKeySet<Int>().apply {
            val manifest = library.printFonts ?: return@apply
            for (page in 1..PrintedMushaf.PAGES) if (file(page).length() == manifest.entry(page)?.bytes) add(page)
        }
    }

    /** Bumped when a font arrives or the fonts are deleted, so the pages on screen are drawn again. */
    var revision by mutableIntStateOf(0); private set
    /** The pages being downloaded one by one. */
    var loading by mutableStateOf(emptySet<Int>()); private set
    /** While the whole mushaf is downloading: how many pages have their font, of 604. Null otherwise. */
    var whole by mutableStateOf<Int?>(null); private set
    var savedCount by mutableIntStateOf(0); private set
    val isComplete get() = savedCount == PrintedMushaf.PAGES
    private var wholeJob: Job? = null

    /** Tests answer here instead of the network. */
    internal var connect: (URL) -> HttpURLConnection = { it.openConnection() as HttpURLConnection }
    /** Unit tests never reach the network unless they ask for it. */
    internal var allowsNetwork = Build.FINGERPRINT != "robolectric"

    init { scope.launch { savedCount = withContext(Dispatchers.IO) { saved.size } } }

    fun file(page: Int) = File(folder, PrintFontManifest.fileName(page))

    fun has(page: Int): Boolean = page in saved

    /** The page's font, or null while it is not on the phone (or the file cannot be read: it is then fetched again). */
    fun face(page: Int): Typeface? {
        faces.get(page)?.let { return it }
        if (!has(page)) return null
        val face = runCatching { Typeface.createFromFile(file(page)) }.getOrNull()
        if (face == null) { forget(page); return null }
        faces.put(page, face)
        return face
    }

    /** The page is on screen: its font, then the pages around it. Fails quietly and tries again a minute later. */
    fun want(page: Int) {
        for (near in listOf(page, page + 1, page - 1, page + 2, page - 2)) if (near in 1..PrintedMushaf.PAGES) fetch(near)
    }

    fun downloadAll() {
        if (wholeJob != null || isComplete) return
        whole = savedCount
        wholeJob = scope.launch {
            try {
                for (page in 1..PrintedMushaf.PAGES) {
                    if (has(page)) continue
                    // The page being read may already be on its way.
                    jobs[page]?.join()
                    if (!has(page)) gate.withPermit { receive(page) }
                    whole = savedCount
                }
            } catch (_: IOException) {
                // Offline or not online yet: what arrived is kept, and the button is there again.
            } finally {
                wholeJob = null
                whole = null
            }
        }
    }

    fun cancelAll() { wholeJob?.cancel() }

    /** «حذف الخطوط»: the pages are drawn with the Hafs text again until they are opened. */
    fun deleteAll(): Job {
        cancelAll()
        jobs.values.forEach { it.cancel() }
        return scope.launch {
            withContext(Dispatchers.IO) { folder.deleteRecursively() }
            saved.clear()
            faces.evictAll()
            failedAt.clear()
            savedCount = 0
            revision++
        }
    }

    private fun forget(page: Int) {
        saved.remove(page)
        file(page).delete()
        savedCount = saved.size
    }

    private fun fetch(page: Int) {
        if (!allowsNetwork || has(page) || page in jobs || library.printFonts == null) return
        val failed = failedAt[page]
        if (failed != null && System.currentTimeMillis() - failed < RETRY) return
        loading = loading + page
        jobs[page] = scope.launch {
            try {
                gate.withPermit { receive(page) }
            } catch (_: IOException) {
                failedAt[page] = System.currentTimeMillis()
            } finally {
                jobs.remove(page)
                loading = loading - page
            }
        }
    }

    /** Downloads, checks and keeps one page's font; any failure is an [IOException] and leaves nothing behind. */
    private suspend fun receive(page: Int) {
        val manifest = library.printFonts ?: throw IOException("no manifest")
        val expected = manifest.entry(page)?.bytes ?: throw IOException("no entry")
        if (!allowsNetwork) throw IOException("offline")
        val data = withContext(Dispatchers.IO) {
            val connection = connect(URL(BASE_URL + PrintFontManifest.fileName(page)))
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 20_000
            connection.readTimeout = 60_000
            coroutineScope {
                // Closing the connection is what stops a read that is waiting, when it is cancelled.
                val closer = launch { try { awaitCancellation() } finally { connection.disconnect() } }
                try {
                    if (connection.responseCode != 200) throw IOException("answer ${connection.responseCode}")
                    connection.inputStream.use { input ->
                        val out = ByteArrayOutputStream(expected.toInt())
                        val buffer = ByteArray(32 * 1024)
                        while (true) {
                            ensureActive()
                            val read = input.read(buffer)
                            if (read < 0) break
                            out.write(buffer, 0, read)
                            if (out.size() > expected) throw IOException("too long")
                        }
                        out.toByteArray()
                    }
                } finally {
                    closer.cancel()
                }
            }
        }
        keep(page, data)
    }

    /** Keeps a font that matches the manifest; anything else is refused with an [IOException]. */
    internal suspend fun keep(page: Int, data: ByteArray) {
        val manifest = library.printFonts ?: throw IOException("no manifest")
        if (!manifest.matches(page, data)) throw IOException("p$page does not match the manifest")
        withContext(Dispatchers.IO) {
            folder.mkdirs()
            val part = File(folder, PrintFontManifest.fileName(page) + ".part")
            part.writeBytes(data)
            if (!part.renameTo(file(page))) { part.delete(); throw IOException("could not keep p$page") }
        }
        saved.add(page)
        savedCount = saved.size
        failedAt.remove(page)
        revision++
    }

    companion object {
        /** Where the fonts are served, `p1.ttf` to `p604.ttf`. */
        const val BASE_URL = "https://pub-b65956e3c4e0418b9abaa394bc1072b8.r2.dev/qpc-v2/"
        private const val RETRY = 60_000L
    }
}
