package com.saudux.waqar.core

import java.io.File
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.util.UUID
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

@Serializable
enum class AdhkarPeriod { MORNING, EVENING }

@Serializable
data class ReadingPosition(val surah: Int, val ayah: Int, val page: Int, val updatedAtMillis: Long) {
    val isValid get() = surah in 1..114 && ayah > 0 && page in 1..604
}

@Serializable
data class Bookmark(val id: String, val label: String, val position: ReadingPosition, val createdAtMillis: Long)

/** Private, offline-first state. Day keys are local days in the prayer location's zone; old days are kept. */
@Serializable
data class LocalState(
    val schemaVersion: Int = SCHEMA,
    val readingPosition: ReadingPosition? = null,
    val bookmarks: List<Bookmark> = emptyList(),
    val adhkar: Map<AdhkarPeriod, Map<String, Map<String, Int>>> = emptyMap(),
    val confirmedPages: Set<Int> = emptySet(),
    val performed: Map<String, Set<Prayer>> = emptyMap(),
) {
    fun adhkarCount(id: String, period: AdhkarPeriod, day: String): Int = adhkar[period]?.get(day)?.get(id) ?: 0
    fun wasPerformed(prayer: Prayer, day: String): Boolean = prayer in performed[day].orEmpty()
    fun performedCount(day: String): Int = performed[day]?.size ?: 0
    val khatmaFraction: Double get() = confirmedPages.size / 604.0

    internal val isValid: Boolean
        get() = readingPosition?.isValid != false && bookmarks.all { it.position.isValid } &&
            bookmarks.map { it.id }.toSet().size == bookmarks.size && confirmedPages.all { it in 1..604 } &&
            adhkar.values.all { days -> days.values.all { bucket -> bucket.values.all { it >= 0 } } }

    companion object { const val SCHEMA = 1 }
}

class UnsupportedStateVersion(val version: Int) : Exception("state schema $version is newer than this app")

/** One instance per directory. Every change is on disk, atomically, before it is visible. */
class LocalStateStore(directory: File) {
    private val file = File(directory, "waqar-local-state.json")
    /** Set when an unreadable file was set aside; its original bytes are kept there. */
    val quarantinedFile: File?
    @Volatile var state: LocalState
        private set

    init {
        directory.mkdirs()
        var quarantined: File? = null
        state = if (!file.exists()) LocalState() else {
            val loaded = runCatching { json.decodeFromString<LocalState>(file.readText()) }.getOrNull()
            if (loaded != null && loaded.schemaVersion > LocalState.SCHEMA) throw UnsupportedStateVersion(loaded.schemaVersion)
            loaded?.takeIf { it.isValid } ?: LocalState().also {
                quarantined = File(directory, "waqar-local-state.corrupt-${UUID.randomUUID()}.json")
                Files.move(file.toPath(), quarantined.toPath())
            }
        }
        quarantinedFile = quarantined
    }

    @Synchronized
    private fun update(edit: (LocalState) -> LocalState): LocalState {
        val next = edit(state)
        if (next == state) return state
        val temp = File(file.parentFile, file.name + ".tmp")
        temp.writeText(json.encodeToString(next))
        Files.move(temp.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE)
        state = next
        return next
    }

    fun saveReadingPosition(position: ReadingPosition) {
        require(position.isValid)
        update { it.copy(readingPosition = position) }
    }

    fun addBookmark(label: String, position: ReadingPosition, nowMillis: Long): LocalState {
        require(position.isValid)
        return update { s ->
            if (s.bookmarks.any { it.position.surah == position.surah && it.position.ayah == position.ayah }) s
            else s.copy(bookmarks = s.bookmarks + Bookmark(UUID.randomUUID().toString(), label.trim().ifEmpty { "علامة مرجعية" }, position, nowMillis))
        }
    }

    fun removeBookmark(id: String) = update { s -> s.copy(bookmarks = s.bookmarks.filterNot { it.id == id }) }

    /** Puts back a bookmark just removed, where it was; nothing when its verse has one again. */
    fun restoreBookmark(bookmark: Bookmark, index: Int) = update { s ->
        if (s.bookmarks.any { it.id == bookmark.id || it.position.surah == bookmark.position.surah && it.position.ayah == bookmark.position.ayah }) s
        else s.copy(bookmarks = s.bookmarks.toMutableList().apply { add(index.coerceIn(0, size), bookmark) })
    }

    /** One deliberate tap = one increment, capped at the approved repetition count. */
    fun incrementAdhkar(id: String, period: AdhkarPeriod, target: Int, day: String): LocalState {
        require(id.isNotBlank() && target > 0)
        return update { s ->
            val days = s.adhkar[period].orEmpty()
            val count = minOf(target, s.adhkarCount(id, period, day) + 1)
            s.copy(adhkar = s.adhkar + (period to (days + (day to (days[day].orEmpty() + (id to count))))))
        }
    }

    /** Explicit user confirmation ONLY; browsing or scrolling must never call this. */
    fun confirmKhatmaPage(page: Int) = update { if (page in 1..604) it.copy(confirmedPages = it.confirmedPages + page) else it }
    fun undoKhatmaPage(page: Int) = update { it.copy(confirmedPages = it.confirmedPages - page) }

    fun setPerformed(performed: Boolean, prayer: Prayer, day: String) = update { s ->
        val set = s.performed[day].orEmpty()
        s.copy(performed = s.performed + (day to if (performed) set + prayer else set - prayer))
    }

    private companion object {
        val json = Json { ignoreUnknownKeys = true; encodeDefaults = true; prettyPrint = true }
    }
}
