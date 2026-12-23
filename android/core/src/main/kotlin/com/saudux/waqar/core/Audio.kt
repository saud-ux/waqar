package com.saudux.waqar.core

import java.io.File
import java.io.IOException
import java.io.InputStream
import java.net.URI
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

private val json = Json { ignoreUnknownKeys = true }

/** One surah of one reciter at its exact, checked address. An address is never built from a surah number. */
@Serializable
data class AudioTrack(val reciter: String, val moshaf: Int, val surah: Int, val url: String, val bytes: Long = 0) {
    val id get() = "${reciter}__${moshaf}__$surah"
}

/**
 * The owner's reciters, in the owner's order (D28, D132, D175, D207). D243: a class, not an enum, so the panel
 * can rename one ([panelName], shown as written), give it a photo ([image] in `panel-files`), or add one by its
 * mp3quran folder ([base]). Two are the same reciter when their keys are.
 */
class Reciter(
    val key: String,
    private val arabic: String?,
    val panelName: String? = null,
    val base: String? = null,
    val image: String? = null,
) {
    /** As the panel names it now, even on a copy kept from before the change. */
    val title: String
        get() = (RecitersPanel.now().all.firstOrNull { it.key == key } ?: this).let { it.panelName ?: it.arabic?.let { arabic -> tr(arabic) } ?: key }

    /** D243: the panel's changes on one of the app's own. */
    internal fun panelCopy(name: String?, image: String?) = Reciter(key, arabic, name, base, image)

    override fun equals(other: Any?): Boolean = other is Reciter && other.key == key
    override fun hashCode(): Int = key.hashCode()
    override fun toString(): String = key

    companion object {
        val YASSER = Reciter("yasser_aldossary", "ياسر الدوسري")
        val MINSHAWI = Reciter("muhammad_alminshawi", "محمد صديق المنشاوي")
        val BADR = Reciter("badr_alturki", "بدر التركي")
        val MAHER = Reciter("maher_almuaiqly", "ماهر المعيقلي")
        val BUAYJAN = Reciter("abdullah_albuayjan", "عبدالله البعيجان")
        val ALI_JABER = Reciter("ali_jaber", "علي جابر")

        /** The app's own, in the owner's order. */
        val OWN = listOf(YASSER, MINSHAWI, BADR, MAHER, BUAYJAN, ALI_JABER)

        /** D243: the reciters shown, in the panel's order and without the hidden; the app's own without the panel. */
        val entries: List<Reciter> get() = RecitersPanel.now().shown

        /** Hidden ones too, so a recitation already on the phone keeps its name. */
        fun of(key: String): Reciter? = RecitersPanel.now().all.firstOrNull { it.key == key }
    }
}

/** Only tracks in the verified list can play: each was checked to answer with audio and no redirect. */
class AudioCatalog private constructor(tracks: List<AudioTrack>) {
    private val byId = tracks.associateBy { it.id }
    private val bySurah = tracks.groupBy { it.reciter }.mapValues { (_, list) -> list.sortedBy { it.surah }.associateBy { it.surah } }

    fun track(id: String): AudioTrack? = byId[id] ?: panelTrack(id)
    fun track(reciter: Reciter, surah: Int): AudioTrack? = bySurah[reciter.key]?.get(surah) ?: panelTrack(reciter.key, surah)
    fun surahs(reciter: Reciter): List<Int> =
        bySurah[reciter.key]?.keys?.toList() ?: if (panelBase(reciter.key) != null) (1..114).toList() else emptyList()

    /** The reciter's surah [step] places after [track], skipping any that was not verified. */
    fun neighbour(track: AudioTrack, step: Int): AudioTrack? {
        val list = bySurah[track.reciter]?.values?.toList() ?: return panelTrack(track.reciter, track.surah + step)
        return list.getOrNull(list.indexOf(track) + step)
    }

    /** D243: a reciter the panel added, by its folder as the panel says now; null for the app's own. */
    private fun panelBase(key: String): String? = if (key in bySurah) null else Reciter.of(key)?.base

    /** D243: `<base><nnn>.mp3`, under the same address rule as the verified tracks. */
    private fun panelTrack(key: String, surah: Int): AudioTrack? {
        val base = panelBase(key) ?: return null
        if (surah !in 1..114) return null
        return AudioTrack(key, PANEL_MOSHAF, surah, base + surah.toString().padStart(3, '0') + ".mp3").takeIf { isPlayable(it) }
    }

    private fun panelTrack(id: String): AudioTrack? {
        val parts = id.split("__")
        if (parts.size != 3 || parts[1] != PANEL_MOSHAF.toString()) return null
        return panelTrack(parts[0], parts[2].toIntOrNull() ?: return null)
    }

    companion object {
        /** D243: the recording number of a reciter the panel added. */
        const val PANEL_MOSHAF = 1

        @Serializable
        private data class Verified(
            @SerialName("grant_evidence_url") val evidence: String,
            @SerialName("approved_by") val approvedBy: String,
            val scopes: List<String>,
            val tracks: List<AudioTrack>,
        )

        fun parse(text: String): AudioCatalog {
            val file = json.decodeFromString<Verified>(text)
            val granted = isHttps(file.evidence) && file.approvedBy.isNotBlank() && "streaming" in file.scopes
            return AudioCatalog(if (granted) file.tracks.filter(::isPlayable) else emptyList())
        }

        fun isPlayable(track: AudioTrack): Boolean =
            Reciter.of(track.reciter) != null && track.moshaf > 0 && track.surah in 1..114 && isProviderAddress(track.url)

        private fun isHttps(url: String) = runCatching { URI(url) }.getOrNull()?.let { it.scheme == "https" && it.host != null } ?: false

        internal fun isProviderAddress(url: String): Boolean {
            val uri = runCatching { URI(url) }.getOrNull() ?: return false
            val host = uri.host?.lowercase() ?: return false
            return uri.scheme == "https" && uri.rawUserInfo == null && uri.port == -1 && uri.rawQuery == null && uri.rawFragment == null &&
                (host == "mp3quran.net" || host.endsWith(".mp3quran.net"))
        }
    }
}

/** Verse timings, only for reciters whose timed recording is the very one the app plays. */
class AyahTimings private constructor(private val reciters: Map<String, Timed>) {
    /** Milliseconds: each ayah's start, and the last one's end. */
    @Serializable
    data class Surah(val starts: List<Int>, val end: Int) {
        /** Null before ayah 1, during the isti'adha and Basmala. */
        fun ayahAt(millis: Long): Int? = starts.indexOfLast { it <= millis }.takeIf { it >= 0 }?.plus(1)
    }

    @Serializable
    private data class Timed(val moshaf: Int, val surahs: Map<String, Surah>)

    @Serializable
    private data class TimingFile(val reciters: Map<String, Timed>)

    /** Null unless there is one timing per ayah: al-Minshawi's at-Tawbah has 128 of 129, which would mark the wrong ayah. */
    fun of(track: AudioTrack, ayahCount: Int): Surah? =
        reciters[track.reciter]?.takeIf { it.moshaf == track.moshaf }?.surahs?.get(track.surah.toString())?.takeIf { it.starts.size == ayahCount }

    companion object {
        fun parse(text: String) = AyahTimings(json.decodeFromString<TimingFile>(text).reciters)
    }
}

/**
 * Downloaded recitations. A file is either complete and under its own name, or absent: downloads
 * are written beside it and renamed only after every check.
 */
class OfflineAudio(root: File) {
    private val folder = File(root, "recitations")

    init {
        folder.mkdirs()
        folder.listFiles { f -> f.name.endsWith(PART) }?.forEach { it.delete() }
    }

    private fun fileFor(track: AudioTrack) = File(folder, track.id + ".mp3")

    fun localFile(track: AudioTrack): File? = fileFor(track).takeIf { it.isFile && isMp3(it) }
    fun savedIds(): Set<String> = folder.list().orEmpty().filter { it.endsWith(".mp3") }.map { it.removeSuffix(".mp3") }.toSet()
    fun usedBytes(): Long = folder.listFiles().orEmpty().sumOf { it.length() }
    fun delete(track: AudioTrack) { fileFor(track).delete() }

    /** [onBytes] gets the running total. Throws, leaving any earlier copy alone, when a check fails. */
    @Synchronized
    fun save(track: AudioTrack, status: Int, mime: String?, body: InputStream, onBytes: (Long) -> Unit = {}): File {
        require(AudioCatalog.isPlayable(track))
        if (status != 200) throw IOException("status $status")
        if (mime != null && mime.substringBefore(';').trim().lowercase() !in audioTypes) throw IOException("type $mime")
        val part = File(folder, track.id + PART)
        try {
            var total = 0L
            part.outputStream().use { out ->
                val buffer = ByteArray(64 * 1024)
                while (true) {
                    val read = body.read(buffer)
                    if (read < 0) break
                    total += read
                    if (total > MAX_TRACK) throw IOException("track too large")
                    out.write(buffer, 0, read)
                    onBytes(total)
                }
            }
            if (total <= 100 || !isMp3(part)) throw IOException("not a recording")
            // A cut connection can end quietly, so the length must match the one recorded when the track was checked.
            if (track.bytes > 0 && total != track.bytes) throw IOException("incomplete: $total of ${track.bytes}")
            if (usedBytes() - fileFor(track).length() > MAX_TOTAL) throw IOException("storage limit")
            Files.move(part.toPath(), fileFor(track).toPath(), StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE)
            return fileFor(track)
        } finally {
            part.delete()
        }
    }

    private fun isMp3(file: File): Boolean {
        val head = file.inputStream().use { input -> ByteArray(3).also { if (input.read(it) < 3) return false } }
        if (String(head, Charsets.US_ASCII) == "ID3") return true
        val second = head[1].toInt()
        return head[0] == 0xFF.toByte() && second and 0xE0 == 0xE0 && second and 0x06 != 0
    }

    private companion object {
        const val PART = ".part"
        const val MAX_TRACK = 150_000_000L
        const val MAX_TOTAL = 3_000_000_000L
        val audioTypes = setOf("audio/mpeg", "audio/mp3", "application/octet-stream")
    }
}
