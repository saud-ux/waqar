package com.saudux.waqar.data

import android.content.Context
import android.os.Build
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.pm.PackageInfoCompat
import com.saudux.waqar.core.tr
import com.saudux.waqar.waqar
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant
import java.time.OffsetDateTime
import java.util.UUID
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/** Supabase publishable key, meant to ship in clients. With it the table accepts inserts only. */
internal const val PUBLISHABLE_KEY = "sb_publishable_R-BG_tD3-9CVAU3rL2yFwQ_nak88-jo"

enum class FeedbackKind(val id: String, private val arabic: String, private val hint: String) {
    SUGGESTION("suggestion", "اقتراح", "عندك فكرة تجعل وقار أفضل؟ اكتبها هنا…"),
    PROBLEM("problem", "مشكلة", "ماذا حدث؟ وفي أي صفحة؟");

    val title get() = tr(arabic)
    val placeholder get() = tr(hint)
}

/**
 * One note to the owner (D92). Only these fields are sent: no name, account, location, or reading or
 * prayer data. [reference] is random and new for every note, so «ملاحظاتي» can ask for its status (D183).
 */
data class FeedbackNote(
    val kind: FeedbackKind, val message: String, val appVersion: String, val osVersion: String, val device: String,
    val reference: String = UUID.randomUUID().toString(),
) {
    val canSend: Boolean get() = message.isNotBlank() && message.trim().let { it.codePointCount(0, it.length) } <= MAX_LENGTH

    /** Column names are those of `public.feedback`. */
    val body: JsonObject get() = JsonObject(mapOf(
        "kind" to kind.id, "message" to message.trim(), "app_version" to appVersion.take(40),
        "os_version" to osVersion.take(40), "device" to device.take(40), "client_ref" to reference,
    ).mapValues { JsonPrimitive(it.value) })

    companion object {
        /** The table counts Unicode code points, not Java characters. */
        const val MAX_LENGTH = 2000

        fun clamp(text: String): String =
            if (text.codePointCount(0, text.length) <= MAX_LENGTH) text else text.substring(0, text.offsetByCodePoints(0, MAX_LENGTH))
    }
}

/** [step] is the place on «وصلت ← قيد المعالجة ← تمت»; null for a note the owner set aside. */
@Serializable
enum class FeedbackStatus(val id: String, private val arabic: String, val step: Int?) {
    @SerialName("new") NEW("new", "وصلت", 0),
    @SerialName("in_progress") IN_PROGRESS("in_progress", "قيد المعالجة", 1),
    @SerialName("done") DONE("done", "تمت", 2),
    @SerialName("ignored") IGNORED("ignored", "اطّلعنا عليها", null);

    val title get() = tr(arabic)
}

/** A note sent from this phone. A status or a reply the sender has not seen yet marks it «جديد». */
@Serializable
data class SentNote(
    val reference: String,
    val kind: String,
    val message: String,
    val sentAt: Long,
    val status: FeedbackStatus = FeedbackStatus.NEW,
    val seenStatus: FeedbackStatus = FeedbackStatus.NEW,
    val reply: String? = null,
    val repliedAt: Long? = null,
    val seenReply: String? = null,
) {
    val hasUnseenReply: Boolean get() = reply != null && reply != seenReply
    val hasUpdate: Boolean get() = status != seenStatus || hasUnseenReply
    val kindTitle: String get() = FeedbackKind.entries.firstOrNull { it.id == kind }?.title ?: kind
}

/** The list kept on this phone, newest first. */
object SentNotes {
    const val LIMIT = 50
    val serializer = ListSerializer(SentNote.serializer())

    fun adding(note: FeedbackNote, at: Instant, list: List<SentNote>): List<SentNote> =
        (listOf(SentNote(note.reference, note.kind.id, note.message.trim(), at.toEpochMilli())) + list.filter { it.reference != note.reference }).take(LIMIT)

    /** A note the server did not mention keeps what it had; a removed reply disappears. */
    fun applying(answers: Map<String, FeedbackAnswer>, list: List<SentNote>): List<SentNote> =
        list.map { note -> answers[note.reference]?.let { note.copy(status = it.status, reply = it.reply, repliedAt = it.repliedAt) } ?: note }

    fun markingSeen(list: List<SentNote>): List<SentNote> = list.map { it.copy(seenStatus = it.status, seenReply = it.reply) }
}

/** What the server says about one note: its status and the owner's reply, if any (D184). */
data class FeedbackAnswer(val status: FeedbackStatus, val reply: String? = null, val repliedAt: Long? = null)

/** The owner's Supabase project «waqar», exactly as the iPhone app calls it. */
object FeedbackServer {
    class Request(val url: String, val headers: Map<String, String>, val body: String)
    class Reply(val status: Int, val body: String)

    private const val BASE = "https://oirphxkoynjmqwaloexa.supabase.co/rest/v1/"

    /** The only door to the network; tests put a fake here. */
    var transport: (Request) -> Reply = ::overHttp

    private fun request(path: String, body: JsonObject, vararg more: Pair<String, String>) =
        Request(BASE + path, mapOf("apikey" to PUBLISHABLE_KEY, "Content-Type" to "application/json", *more), body.toString())

    /** The key cannot read the table back, so no row is asked for in the reply. */
    fun noteRequest(note: FeedbackNote): Request {
        require(note.canSend) { "an empty or too long note" }
        return request("feedback", note.body, "Prefer" to "return=minimal")
    }

    fun statusRequest(references: List<String>) = request("rpc/feedback_status", refs(references))
    /** The replies the sender has now seen, for «فتحه المرسل» on the owner's board. */
    fun seenRequest(references: List<String>) = request("rpc/feedback_reply_seen", refs(references))
    /** Where a reply notification for these notes goes. See [FeedbackStore.registerPush]. */
    fun pushRequest(references: List<String>, token: String) =
        request("rpc/feedback_register_push", JsonObject(refs(references) + ("token" to JsonPrimitive(token))))

    /** The server answers for at most 100 references. */
    private fun refs(references: List<String>) = JsonObject(mapOf("refs" to JsonArray(references.take(100).map(::JsonPrimitive))))

    suspend fun send(request: Request): String = withContext(Dispatchers.IO) {
        val reply = transport(request)
        if (reply.status !in 200..299) throw IOException("status ${reply.status}")
        reply.body
    }

    /** Rows with an unknown status or a wrong reference are skipped, and an empty reply counts as none. */
    fun answers(body: String): Map<String, FeedbackAnswer> {
        val rows = runCatching { Json.parseToJsonElement(body) as? JsonArray }.getOrNull() ?: return emptyMap()
        return rows.mapNotNull { row ->
            fun text(key: String) = ((row as? JsonObject)?.get(key) as? JsonPrimitive)?.contentOrNull
            val reference = text("client_ref")?.let { runCatching { UUID.fromString(it).toString() }.getOrNull() } ?: return@mapNotNull null
            val status = FeedbackStatus.entries.firstOrNull { it.id == text("status") } ?: return@mapNotNull null
            reference to FeedbackAnswer(status, text("reply")?.trim()?.ifEmpty { null }, text("replied_at")?.let(::time))
        }.toMap()
    }

    /** Postgres writes `2026-12-03T05:12:44.123456+00:00`. */
    private fun time(text: String): Long? = runCatching { OffsetDateTime.parse(text).toInstant().toEpochMilli() }.getOrNull()

    private fun overHttp(request: Request): Reply {
        val connection = URL(request.url).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = "POST"
            connection.connectTimeout = 20_000
            connection.readTimeout = 20_000
            connection.doOutput = true
            request.headers.forEach(connection::setRequestProperty)
            connection.outputStream.use { it.write(request.body.toByteArray()) }
            val status = connection.responseCode
            return Reply(status, if (status in 200..299) connection.inputStream.use { it.readBytes().decodeToString() } else "")
        } finally {
            connection.disconnect()
        }
    }
}

/** The note being written and the notes sent from this phone. It outlives the page, so leaving «المزيد» never stops a note halfway. */
class FeedbackStore private constructor(private val context: Context) {
    enum class Phase { EDITING, SENDING, SENT, FAILED }

    private val prefs = context.waqar.prefs
    private val scope = CoroutineScope(Dispatchers.Main.immediate + SupervisorJob())
    private var lastRefresh: Instant? = null

    var kind by mutableStateOf(FeedbackKind.SUGGESTION)
    var phase by mutableStateOf(Phase.EDITING); private set
    var message by mutableStateOf(""); private set
    var notes by mutableStateOf(prefs.feedbackNotes.decode(SentNotes.serializer).orEmpty()); private set

    val hasUpdate: Boolean get() = notes.any { it.hasUpdate }
    val canSend: Boolean get() = phase != Phase.SENDING && draft().canSend

    fun write(text: String) {
        // Only a real edit clears the error; while the note is on its way, an edit would be lost.
        if (text == message || phase == Phase.SENDING) return
        message = FeedbackNote.clamp(text)
        if (phase == Phase.FAILED) phase = Phase.EDITING
    }

    fun writeAnother() { phase = Phase.EDITING }

    private fun draft() = FeedbackNote(kind, message, appVersion(context), "Android ${Build.VERSION.RELEASE}", "${Build.MANUFACTURER} ${Build.MODEL}")

    /** [flight] is how long the note takes to leave the page; the thanks waits for it. */
    fun send(flight: Long) {
        if (!canSend) return
        val note = draft()
        phase = Phase.SENDING
        scope.launch {
            val started = System.nanoTime()
            val sent = runCatching { FeedbackServer.send(FeedbackServer.noteRequest(note)) }.isSuccess
            if (!sent) { phase = Phase.FAILED; return@launch }
            save(SentNotes.adding(note, Instant.now(), notes))
            delay(flight - (System.nanoTime() - started) / 1_000_000)
            message = ""
            kind = FeedbackKind.SUGGESTION
            phase = Phase.SENT
        }
    }

    /** Asks for the latest statuses, at most once a minute unless [force]. Offline, the last known ones stay. */
    suspend fun refresh(force: Boolean = false) {
        if (notes.isEmpty()) return
        val now = Instant.now()
        if (!force && lastRefresh?.let { now < it.plusSeconds(60) } == true) return
        lastRefresh = now
        val body = runCatching { FeedbackServer.send(FeedbackServer.statusRequest(notes.map { it.reference })) }.getOrNull() ?: return
        save(SentNotes.applying(FeedbackServer.answers(body), notes))
    }

    /** Opening «ملاحظاتي» clears «جديد» and tells the server which replies were opened. */
    fun markSeen() {
        if (!hasUpdate) return
        val opened = notes.filter { it.hasUnseenReply }.map { it.reference }
        save(SentNotes.markingSeen(notes))
        if (opened.isNotEmpty()) tell(FeedbackServer.seenRequest(opened))
    }

    /**
     * The one place for this phone's notification address (D184). Nothing calls it yet: Firebase's
     * `onNewToken` will, once the server accepts Firebase tokens (today it ignores all but Apple's).
     * Asking for the notification permission after the first note belongs here too.
     */
    fun registerPush(token: String) {
        val references = notes.map { it.reference }
        if (references.isNotEmpty()) tell(FeedbackServer.pushRequest(references, token))
    }

    /** Offline, nothing is said to the user: these calls are not theirs. */
    private fun tell(request: FeedbackServer.Request) {
        scope.launch { try { FeedbackServer.send(request) } catch (_: IOException) {} }
    }

    private fun save(list: List<SentNote>) {
        notes = list
        prefs.feedbackNotes.encode(SentNotes.serializer, list)
    }

    companion object {
        private var shared: FeedbackStore? = null

        /** One for the app. Tests start a new app for each test, which gets its own. */
        fun of(context: Context): FeedbackStore {
            val app = context.applicationContext
            return shared?.takeIf { it.context === app } ?: FeedbackStore(app).also { shared = it }
        }
    }
}

/** "1.0.0 (1)" */
fun appVersion(context: Context): String {
    val info = context.packageManager.getPackageInfo(context.packageName, 0)
    return "${info.versionName} (${PackageInfoCompat.getLongVersionCode(info)})"
}
