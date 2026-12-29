package com.saudux.waqar.data

import android.content.Context
import android.util.AtomicFile
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.core.Enc
import com.saudux.waqar.core.EncIndex
import com.saudux.waqar.core.EncItem
import com.saudux.waqar.core.EncKind
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.job
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * D281: the published texts the app does not carry: the meanings of the Quran in every language, the tafsirs, and the
 * meanings of the adhkar and of the names. Each is one file, downloaded only when the person asks, checked against the
 * list's own size and sha256 before it is used, and kept on the phone, so it works without a connection from then on.
 * A download that breaks leaves what was there before. Nothing about the person is sent.
 */
class EncStore(private val context: Context) {
    /** Tests put their own server here, or false for none. */
    internal var base = Enc.BASE
    internal var allowsNetwork = true
    internal var connect: (URL) -> HttpURLConnection = { it.openConnection() as HttpURLConnection }

    /** The list of everything there is, as last received; null until one came. */
    var index by mutableStateOf<EncIndex?>(null); private set
    var isRefreshing by mutableStateOf(false); private set
    /** The list was asked for and did not come, and there is none from before. */
    var indexFailed by mutableStateOf(false); private set

    private val kept = mutableStateMapOf<String, EncItem>()
    /** The part received so far, 0 to 1. */
    private val running = mutableStateMapOf<String, Float>()
    private val failed = mutableStateMapOf<String, Boolean>()

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val jobs = HashMap<String, Job>()
    private val refreshing = Mutex()
    private val keeping = Mutex()

    private val folder get() = File(context.filesDir, "Enc")
    private val indexFile get() = File(folder, "index.json")
    private val listFile get() = File(folder, "installed.json")
    private fun file(item: EncItem) = File(folder, item.file.removeSuffix(".gz"))
    private fun key(kind: EncKind, id: String) = "${kind.id}/$id"

    init { load() }

    /** The small list of what is on the phone; the texts themselves are read later, off the main thread. */
    private fun load() {
        kept.clear()
        val list = runCatching { listFile.takeIf { it.isFile }?.readText()?.let(EncIndex::parse) }.getOrNull()
        for (kind in EncKind.entries) list?.items(kind).orEmpty().filter { file(it).isFile }.forEach { kept[key(kind, it.id)] = it }
        index = runCatching { indexFile.takeIf { it.isFile }?.readText()?.let(EncIndex::parse) }.getOrNull()
    }

    fun installed(kind: EncKind, id: String): EncItem? = kept[key(kind, id)]
    fun installed(kind: EncKind): List<EncItem> = kept.entries.filter { it.key.startsWith("${kind.id}/") }.map { it.value }.sortedBy { it.id }
    fun installedOf(kind: EncKind, language: String): EncItem? = installed(kind).filter { it.language == language }.let { all -> all.firstOrNull { it.isDefault } ?: all.firstOrNull() }

    /** The list's newer edition of what is on the phone in [version]. */
    fun update(kind: EncKind, id: String, version: String? = installed(kind, id)?.version): EncItem? =
        index?.item(kind, id)?.takeIf { version != null && Enc.isNewer(it.version, version) }

    fun progress(kind: EncKind, id: String): Float? = running[key(kind, id)]
    fun hasFailed(kind: EncKind, id: String): Boolean = failed[key(kind, id)] == true

    /** The text of a file on the phone; not for the main thread. */
    fun text(kind: EncKind, id: String): String? = installed(kind, id)?.let { runCatching { file(it).readText() }.getOrNull() }

    /** Asks for the list again, at most twice a day unless [force]. */
    suspend fun refresh(force: Boolean = false) = refreshing.withLock {
        if (!force && index != null && System.currentTimeMillis() - indexFile.lastModified() in 0..HALF_DAY) return@withLock
        isRefreshing = true
        try {
            val data = receive(Enc.INDEX, MAX_INDEX, null) {}
            val new = EncIndex.parse(data.decodeToString()) ?: throw IOException("not the list")
            withContext(Dispatchers.IO) { write(indexFile, data) }
            index = new
            indexFailed = false
        } catch (_: IOException) {
            indexFailed = index == null
        } finally {
            isRefreshing = false
        }
    }

    /** On Wi-Fi or mobile data: the person saw its size and asked for it. [onReady] runs once it is on the phone. */
    fun download(kind: EncKind, item: EncItem, onReady: () -> Unit = {}): Job {
        val key = key(kind, item.id)
        jobs[key]?.takeIf { it.isActive }?.let { return it }
        failed.remove(key)
        running[key] = 0f
        val job = scope.launch {
            try {
                val data = receive(item.file, item.bytes, item.bytes) { part -> scope.launch { if (key in running) running[key] = part } }
                keep(kind, item, data)
                onReady()
            } catch (_: IOException) {
                failed[key] = true
            } finally {
                if (jobs[key] === coroutineContext.job) { jobs.remove(key); running.remove(key) }
            }
        }
        if (job.isActive) jobs[key] = job
        return job
    }

    fun cancel(kind: EncKind, id: String) {
        val key = key(kind, id)
        jobs.remove(key)?.cancel()
        running.remove(key)
    }

    fun delete(kind: EncKind, id: String): Job {
        cancel(kind, id)
        val item = kept.remove(key(kind, id))
        return scope.launch {
            keeping.withLock {
                withContext(Dispatchers.IO) { writeList(); item?.let { file(it).delete() } }
            }
        }
    }

    /** Only the exact file of the list goes further; it is unzipped, read once whole, and then put in its place. */
    private suspend fun keep(kind: EncKind, item: EncItem, data: ByteArray) = keeping.withLock {
        withContext(Dispatchers.IO) {
            val text = Enc.open(item, data)
            if (!Enc.reads(kind, text.decodeToString())) throw IOException("${item.file} is not a file of ${kind.id}")
            write(file(item), text)
        }
        val old = kept.put(key(kind, item.id), item)
        withContext(Dispatchers.IO) {
            writeList()
            if (old != null && old.file != item.file) file(old).delete()
        }
    }

    private fun writeList() {
        val items = ListSerializer(EncItem.serializer())
        val list = JsonObject(mapOf("format" to JsonPrimitive(EncIndex.FORMAT)) + EncKind.entries.associate { it.id to json.encodeToJsonElement(items, installed(it)) })
        folder.mkdirs()
        AtomicFile(listFile).run { val out = startWrite(); try { out.write(list.toString().toByteArray()); finishWrite(out) } catch (e: IOException) { failWrite(out); throw e } }
    }

    private fun write(file: File, data: ByteArray) {
        file.parentFile?.mkdirs()
        val part = File(file.path + ".part")
        try {
            part.writeBytes(data)
            Files.move(part.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING)
        } finally {
            part.delete()
        }
    }

    private suspend fun receive(path: String, most: Long, whole: Long?, onPart: (Float) -> Unit): ByteArray = withContext(Dispatchers.IO) {
        if (!allowsNetwork) throw IOException("no network")
        val connection = connect(URL(base + path))
        connection.instanceFollowRedirects = false
        connection.connectTimeout = 20_000
        connection.readTimeout = 60_000
        connection.useCaches = false
        coroutineScope {
            // Closing the connection is what stops a read that is waiting, when the person cancels.
            val closer = launch { try { awaitCancellation() } finally { connection.disconnect() } }
            try {
                if (connection.responseCode != 200) throw IOException("answer ${connection.responseCode}")
                connection.inputStream.use { input ->
                    val out = ByteArrayOutputStream()
                    val buffer = ByteArray(32 * 1024)
                    var shown = 0
                    while (true) {
                        ensureActive()
                        val read = input.read(buffer)
                        if (read < 0) break
                        out.write(buffer, 0, read)
                        if (out.size() > most) throw IOException("$path: too long")
                        if (whole != null) (out.size() * 100L / whole).toInt().let { if (it != shown) { shown = it; onPart(it / 100f) } }
                    }
                    if (whole != null && out.size().toLong() != whole) throw IOException("$path: cut short")
                    out.toByteArray()
                }
            } finally {
                closer.cancel()
            }
        }
    }

    /** For tests: as on a phone where nothing was downloaded, or, with [files] kept, as after a restart. */
    internal fun reset(files: Boolean = false) {
        jobs.values.forEach { it.cancel() }
        jobs.clear(); running.clear(); failed.clear()
        indexFailed = false
        if (!files) folder.deleteRecursively()
        load()
    }

    private companion object {
        const val HALF_DAY = 12 * 60 * 60 * 1000L
        const val MAX_INDEX = 2L * 1024 * 1024
        val json = Json { encodeDefaults = true }
    }
}
