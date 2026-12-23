package com.saudux.waqar.data

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.LanguagesPanel
import com.saudux.waqar.core.PanelFile
import com.saudux.waqar.core.Words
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
 * D243: the languages the owner adds on the panel (key `languages`). Each file of words is downloaded once
 * from `panel-files` and kept by its language's code; the language shows in the picker only once its file is
 * on the phone, and a file no longer listed is deleted. A new path on the panel is a new upload, downloaded
 * again; until it arrives, the last good file stays. Nothing about the user is sent.
 */
object PanelLanguageFiles {
    /** Tests put a fake here, so they never use the network. */
    internal var fetch: (url: String, key: String?) -> ByteArray? = RemoteBackgrounds.fetch

    /** Moves when the languages on the phone change; the language list and every word read it. */
    private var version by mutableIntStateOf(0)

    private val syncing = Mutex()

    /** Not the cache folder: the person's language must not vanish when the phone frees space. */
    private fun folder(context: Context) = File(context.filesDir, "PanelLanguages")
    private fun wordsFile(context: Context, code: String) = File(folder(context), "$code.json")
    private fun listFile(context: Context) = File(folder(context), "list.tsv")

    /** At start, before the language is chosen: the languages whose file is already on the phone. */
    fun load(context: Context) {
        Language.watch = { version }
        Language.downloaded = kept(context)
    }

    /** The words of a language the panel added; empty when its file is gone. */
    fun words(context: Context, language: Language): Map<String, String> =
        runCatching { LanguagesPanel.words(wordsFile(context, language.code).readText()) }.getOrNull().orEmpty()

    /** After each good answer from the panel: downloads what is missing, deletes what is no longer listed. */
    suspend fun sync(context: Context) {
        syncing.withLock {
            val wanted = LanguagesPanel.now()
            val (ready, renewed) = withContext(Dispatchers.IO) { download(context, wanted) }
            withContext(Dispatchers.Main) {
                val before = Language.downloaded
                Language.downloaded = ready
                val app = context.waqar
                val current = Words.language.code
                // The chosen language removed: back to the app's own; its file renewed: its new words.
                if (current in renewed) app.languages.reload()
                if (app.languages.follow() || current in renewed) app.languageChanged()
                if (ready.map(::line) != before.map(::line) || renewed.isNotEmpty()) version += 1
            }
        }
    }

    private fun download(context: Context, wanted: List<Language>): Pair<List<Language>, Set<String>> {
        val folder = folder(context)
        val before = keptLines(context).associateBy { it.code }
        val ready = ArrayList<Language>()
        val renewed = HashSet<String>()
        try {
            if (wanted.isNotEmpty()) folder.mkdirs()
            for (language in wanted) {
                val file = wordsFile(context, language.code)
                val old = before[language.code]?.takeIf { file.isFile }
                if (old?.file == language.file) { ready += language; continue }
                val data = fetch(PanelFile.url(language.file.orEmpty()), null)?.takeIf { it.size <= LanguagesPanel.MAX_FILE_BYTES }
                if (data != null && LanguagesPanel.words(data.decodeToString())?.isNotEmpty() == true) {
                    write(file, data)
                    ready += language
                    if (old != null) renewed += language.code
                } else if (old != null) {
                    // The last good file, under its old path, so the new one is asked for again next time.
                    ready += Language(language.code, language.ownName, null, language.isRtl, old.file)
                }
            }
            write(listFile(context), ready.joinToString("\n", transform = ::line).toByteArray())
        } catch (_: IOException) {
            // A full phone: the files written in full still show.
        }
        val keep = ready.map { "${it.code}.json" }.toSet() + listFile(context).name
        folder.listFiles { f -> f.name !in keep }?.forEach { it.delete() }
        return ready to renewed
    }

    private fun kept(context: Context): List<Language> = keptLines(context).filter { wordsFile(context, it.code).isFile }

    private fun keptLines(context: Context): List<Language> = runCatching {
        listFile(context).takeIf { it.isFile }?.readLines().orEmpty().mapNotNull { row ->
            val parts = row.split('\t')
            if (parts.size != 4) return@mapNotNull null
            Language(parts[0], parts[1], null, parts[2] == "rtl", parts[3])
        }
    }.getOrNull().orEmpty()

    /** code, name, direction, path: none of them has a tab or a new line. */
    private fun line(language: Language) =
        listOf(language.code, language.ownName.replace(Regex("[\\t\\n\\r]"), " "), if (language.isRtl) "rtl" else "ltr", language.file.orEmpty()).joinToString("\t")

    private fun write(file: File, data: ByteArray) {
        file.parentFile?.mkdirs()
        val part = File(file.path + ".part")
        part.writeBytes(data)
        Files.move(part.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING)
    }
}
