package com.saudux.waqar.data

import android.content.Context
import android.content.pm.ApplicationInfo
import android.util.AtomicFile
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.core.NameOfAllah
import com.saudux.waqar.core.NamesOfAllah
import com.saudux.waqar.core.PanelFile
import com.saudux.waqar.core.PanelNames
import com.saudux.waqar.waqar
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * «أسماء الله الحسنى» as shown now (D266, D267): the owner's list from the panel once it is on the phone, else the
 * bundled one. A new list is a new file on the panel; until it arrives and passes its checks, the last good one stays.
 */
object NamesStore {
    /** Tests put a fake here, so they never use the network. */
    internal var fetch: (url: String, key: String?) -> ByteArray? = RemoteBackgrounds.fetch

    private var bundled: NamesOfAllah? = null
    /** Compose state: a page that shows a name draws it again when the owner's list arrives. */
    private var owners by mutableStateOf<NamesOfAllah?>(null)
    private var ownersPath: String? = null
    private val syncing = Mutex()

    val panel: PanelNames get() = panelMemo()
    private var parsed: Pair<Any?, PanelNames>? = null
    private fun panelMemo(): PanelNames {
        val value = RemoteConfig.config.raw[PanelNames.KEY]
        parsed?.let { (from, panel) -> if (from === value) return panel }
        return PanelNames.parse(value).also { parsed = value to it }
    }

    /** Not the cache folder: a corrected text must not go back to the old one when the phone frees space. */
    private fun folder(context: Context) = File(context.filesDir, "Names")
    private fun file(context: Context, path: String) = File(folder(context), PanelFile.storedName(path))

    /** At start, before the first screen: the bundled list, and the owner's when it is already on the phone. */
    fun load(context: Context) {
        bundled = runCatching { NamesOfAllah.parse(context.assets.open(NamesOfAllah.ASSET).bufferedReader().use { it.readText() }) }.getOrNull()
        ownersPath = null
        owners = null
        val path = panel.file ?: return
        read(context, path)?.let { owners = it; ownersPath = path }
    }

    private fun read(context: Context, path: String): NamesOfAllah? =
        runCatching { file(context, path).takeIf { it.isFile }?.readText()?.let(NamesOfAllah::parse) }.getOrNull()

    /** After each answer from the panel. */
    suspend fun sync(context: Context) = syncing.withLock {
        val path = panel.file
        if (path == ownersPath) return@withLock
        if (path == null) {
            withContext(Dispatchers.Main) { owners = null }
            ownersPath = null
            withContext(Dispatchers.IO) { folder(context).listFiles()?.forEach { it.delete() } }
            return@withLock
        }
        val new = withContext(Dispatchers.IO) {
            read(context, path) ?: runCatching {
                val data = fetch(PanelFile.url(path), null)?.takeIf { it.size <= NamesOfAllah.MAX_BYTES } ?: return@runCatching null
                NamesOfAllah.parse(data.decodeToString()).also {
                    folder(context).mkdirs()
                    AtomicFile(file(context, path)).run { val out = startWrite(); out.write(data); finishWrite(out) }
                }
            }.getOrNull()
        } ?: return@withLock
        withContext(Dispatchers.Main) { owners = new }
        ownersPath = path
        withContext(Dispatchers.IO) { folder(context).listFiles { f -> f.name != PanelFile.storedName(path) }?.forEach { it.delete() } }
    }

    /**
     * Null while it must stay hidden: a build from the store shows it when the owner says so on the panel, or, with
     * nothing said there, after the scholar's review (`reviewed`). Test builds always show it, so the owner can try it.
     */
    fun shown(context: Context): NamesOfAllah? {
        val list = owners ?: bundled ?: return null
        val test = context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        return list.takeIf { test || (panel.visible ?: list.reviewed) }
    }

    /** The owner's list may have been made before the names had [NameOfAllah.latin]; the bundled one says it then. */
    fun latin(name: NameOfAllah): String? = name.latin ?: bundled?.names?.firstOrNull { it.name == name.name }?.latin

    internal fun reset(context: Context) {
        folder(context).listFiles()?.forEach { it.delete() }
        load(context)
    }
}
