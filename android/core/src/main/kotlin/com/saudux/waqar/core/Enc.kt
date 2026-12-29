package com.saudux.waqar.core

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.security.MessageDigest
import java.util.zip.GZIPInputStream
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/** D281: what the app can download from the published texts of the IslamHouse sites. */
enum class EncKind(val id: String) { MEANINGS("meanings"), TAFSIRS("tafsirs"), ADHKAR("adhkar"), NAMES("names") }

/** One file in `index.json`. [bytes] and [sha256] are of the zipped file, as it is downloaded. */
@Serializable
data class EncItem(
    val id: String, val language: String, val native: String = "", val english: String = "", val dir: String = "ltr",
    val title: String = "", val version: String, val publisher: String = "", val source: String = "", val url: String = "",
    val file: String, val bytes: Long, val sha256: String,
    /** The one that a language starts with. */
    @SerialName("default") val isDefault: Boolean = false,
) {
    val isRtl: Boolean get() = dir == "rtl"

    /** 0.1 for the smallest: «1.4». */
    val megabytes: String get() = Enc.megabytes(bytes)

    internal fun isSafe(kind: EncKind): Boolean =
        encPath.matches(file) && file.startsWith("${kind.id}/") && encHash.matches(sha256) && bytes in 1..Enc.MAX_BYTES && id.isNotBlank() && language.isNotBlank() && version.isNotBlank()
}

private val encPath = Regex("[a-z]+/[A-Za-z0-9_-][A-Za-z0-9._-]*\\.json\\.gz")
private val encHash = Regex("[0-9a-fA-F]{64}")

/** The list of all files, `index.json`. An entry that is not whole or safe is left out; another format is refused. */
class EncIndex private constructor(val made: String, private val items: Map<EncKind, List<EncItem>>) {
    fun items(kind: EncKind): List<EncItem> = items[kind].orEmpty()
    fun item(kind: EncKind, id: String): EncItem? = items(kind).firstOrNull { it.id == id }
    fun ofLanguage(kind: EncKind, code: String): EncItem? = items(kind).filter { it.language == code }.let { all -> all.firstOrNull { it.isDefault } ?: all.firstOrNull() }

    companion object {
        const val FORMAT = 1
        private val json = Json { ignoreUnknownKeys = true; isLenient = false; coerceInputValues = true }

        fun parse(text: String): EncIndex? = runCatching {
            val root = Json.parseToJsonElement(text).jsonObject
            require(root["format"]?.jsonPrimitive?.contentOrNull == "$FORMAT")
            EncIndex((root["made"] as? JsonPrimitive)?.contentOrNull.orEmpty(), EncKind.entries.associateWith { kind ->
                (root[kind.id] as? JsonArray).orEmpty().mapNotNull { runCatching { json.decodeFromJsonElement(EncItem.serializer(), it) }.getOrNull() }
                    .filter { it.isSafe(kind) }.distinctBy { it.id }
            })
        }.getOrNull()
    }
}

object Enc {
    /** Where the files are, for both apps. */
    const val BASE = "https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/panel-files/enc/"
    const val INDEX = "index.json"
    const val MAX_BYTES = 30L * 1024 * 1024
    private const val MAX_OPEN_BYTES = 120L * 1024 * 1024

    fun megabytes(bytes: Long): String = "%.1f".format(java.util.Locale.ROOT, (bytes / 1_000_000.0).coerceAtLeast(0.1))

    /** «1.10» is newer than «1.9». */
    fun isNewer(version: String, than: String): Boolean {
        fun parts(v: String) = v.trim().removePrefix("v").split('.', '-').map { it.toIntOrNull() ?: 0 }
        val (a, b) = parts(version) to parts(than)
        for (i in 0 until maxOf(a.size, b.size)) (a.getOrElse(i) { 0 }).compareTo(b.getOrElse(i) { 0 }).let { if (it != 0) return it > 0 }
        return false
    }

    /** The JSON inside [data], only if it is exactly the file [item] names; anything else is an [IOException]. */
    fun open(item: EncItem, data: ByteArray): ByteArray {
        if (data.size.toLong() != item.bytes) throw IOException("${item.file}: ${data.size} bytes, not ${item.bytes}")
        val sha = MessageDigest.getInstance("SHA-256").digest(data).joinToString("") { "%02x".format(it) }
        if (!sha.equals(item.sha256, ignoreCase = true)) throw IOException("${item.file}: another sha256")
        val out = ByteArrayOutputStream(data.size * 4)
        GZIPInputStream(ByteArrayInputStream(data)).use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                out.write(buffer, 0, read)
                if (out.size() > MAX_OPEN_BYTES) throw IOException("${item.file}: too large")
            }
        }
        return out.toByteArray()
    }

    /** True when [text] is a file of that [kind] that the app can read whole. */
    fun reads(kind: EncKind, text: String): Boolean = runCatching {
        when (kind) {
            EncKind.MEANINGS, EncKind.TAFSIRS -> QuranMeanings.parse(text).isWhole
            EncKind.ADHKAR -> AdhkarMeanings.parse(text).count > 0
            EncKind.NAMES -> NamesMeanings.parse(text).count > 0
        }
    }.getOrDefault(false)

    /** The contract's credit: the work's name, its version, and where it is from. */
    fun credit(title: String, version: String, source: String): String =
        listOf(title, if (version.isBlank()) "" else "v$version", if (source.isBlank()) "" else "Source: $source").filter { it.isNotBlank() }.joinToString(" · ")
}

/** Where a published text is from, and its page. */
data class EncCredit(val text: String, val url: String?)

private fun JsonObject.text(name: String): String = (this[name] as? JsonPrimitive)?.contentOrNull.orEmpty()

/** What stands under a dhikr: words from a book, or the meaning of the verses it is. */
sealed interface DhikrMeaning {
    /** [evening]: how the book says it is worded in the evening, for a dhikr whose text is the morning's. */
    data class Published(val text: String, val credit: EncCredit, val evening: List<String> = emptyList()) : DhikrMeaning
    data class Quran(val verses: List<VerseKey>) : DhikrMeaning
}

/** `adhkar/<language>`: the meanings of the app's adhkar from the books of IslamHouse.com, by the dhikr's own id. */
class AdhkarMeanings private constructor(val language: String, val isRtl: Boolean, val books: List<EncCredit>, private val items: Map<String, DhikrMeaning>) {
    val count: Int get() = items.size

    /** Null when no book has it; then nothing is shown. */
    fun meaning(id: String): DhikrMeaning? = items[id]

    companion object {
        fun parse(json: String): AdhkarMeanings {
            val root = Json.parseToJsonElement(json).jsonObject
            val books = (root["books"] as? JsonArray).orEmpty().map { it.jsonObject }.map { book ->
                EncCredit(Enc.credit(book.text("title"), book.text("version"), book.text("source")), book.text("url").takeIf { it.startsWith("https://") })
            }
            val items = root.getValue("items").jsonObject.mapNotNull { (id, value) -> meaning(value as? JsonObject ?: return@mapNotNull null, books)?.let { id to it } }.toMap()
            return AdhkarMeanings(root.text("language"), root.text("dir") == "rtl", books, items)
        }

        private fun meaning(item: JsonObject, books: List<EncCredit>): DhikrMeaning? {
            verses(item["quran"])?.let { return DhikrMeaning.Quran(it) }
            val text = item.text("text").takeIf { it.isNotBlank() } ?: return null
            // A text without its book is not shown: its source must stand with it.
            val credit = books.getOrNull(item.text("book").toIntOrNull() ?: 0) ?: return null
            return DhikrMeaning.Published(text, credit, (item["notes"] as? JsonArray).orEmpty().mapNotNull { (it as? JsonPrimitive)?.contentOrNull?.ifBlank { null } })
        }

        /** "2:285-286", or more than one passage with commas between. */
        private fun verses(value: JsonElement?): List<VerseKey>? {
            val text = (value as? JsonPrimitive)?.contentOrNull ?: return null
            return text.split(',').flatMap { part ->
                val (surah, from, to) = passage.matchEntire(part.trim())?.destructured ?: return null
                val first = from.toInt()
                val last = to.toIntOrNull() ?: first
                if (surah.toInt() !in 1..114 || first !in 1..286 || last !in first..286) return null
                (first..last).map { VerseKey(surah.toInt(), it) }
            }
        }

        private val passage = Regex("(\\d{1,3}):(\\d{1,3})(?:-(\\d{1,3}))?")
    }
}

data class NameMeaning(val name: String, val meaning: String, val credit: EncCredit, val sharedWith: List<String> = emptyList())

/** `names/<language>`: the names of Allah and their meanings in another language, by the name's id. */
class NamesMeanings private constructor(val language: String, val isRtl: Boolean, val credit: EncCredit, private val items: Map<String, NameMeaning>) {
    val count: Int get() = items.size
    fun of(id: Int): NameMeaning? = items["$id"]

    companion object {
        fun parse(json: String): NamesMeanings {
            val root = Json.parseToJsonElement(json).jsonObject
            fun page(o: JsonObject) = o.text("url").takeIf { it.startsWith("https://") }
            val credit = EncCredit(Enc.credit("", "", root.text("source")), page(root))
            val items = root.getValue("items").jsonObject.mapNotNull { (id, value) ->
                val item = value as? JsonObject ?: return@mapNotNull null
                val (name, meaning) = item.text("name") to item.text("meaning")
                if (name.isBlank() && meaning.isBlank()) return@mapNotNull null
                // A name may have its own page.
                val own = EncCredit(if (item.text("source").isBlank()) credit.text else Enc.credit("", "", item.text("source")), page(item) ?: credit.url)
                val shared = when (val with = item["sharedWith"]) {
                    is JsonArray -> with.mapNotNull { (it as? JsonPrimitive)?.contentOrNull }
                    is JsonPrimitive -> listOfNotNull(with.contentOrNull)
                    else -> emptyList()
                }
                id to NameMeaning(name, meaning, own, shared)
            }.toMap()
            return NamesMeanings(root.text("language"), root.text("dir") == "rtl", credit, items)
        }
    }
}

/** The Arabic tafsirs, in the order of the card's switch (D281). */
enum class Tafsir(val key: String, private val arabic: String) {
    MOYASSAR("arabic_moyassar", "الميسر"), SAADI("arabic_saadi", "السعدي"), YASEER("arabic_yaseer", "بيان المعاني");

    val title: String get() = tr(arabic)

    /** In the words of the permission, in every language of the app. */
    val credit: String get() = when (this) {
        MOYASSAR -> MOYASSAR_CREDIT
        SAADI -> "تفسير السعدي · عبد الرحمن بن ناصر السعدي"
        YASEER -> "بيان معاني القرآن الكريم · المصدر: QuranEnc.com"
    }

    companion object {
        const val MOYASSAR_CREDIT = "التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف"
        fun of(key: String): Tafsir? = entries.firstOrNull { it.key == key }
    }
}
