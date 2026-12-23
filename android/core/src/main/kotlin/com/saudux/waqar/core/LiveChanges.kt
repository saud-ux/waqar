package com.saudux.waqar.core

import java.net.URLEncoder
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.addJsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray
import kotlinx.serialization.json.putJsonObject

/** What one message from the server means to the app (D242). */
sealed interface LiveFrame {
    /** The server took the join: changes will come. */
    data object Joined : LiveFrame
    /** The server refused or closed the channel: connect again later. */
    data object Refused : LiveFrame
    /** The owner changed [table]; the app reads it again the normal way. */
    data class Changed(val table: String) : LiveFrame
    data object Other : LiveFrame
}

/**
 * D242: the Supabase Realtime messages that tell an open app the panel changed something
 * (docs/backend/app-config/D242-apps.md). Only the table's name is used, never the row in the message.
 */
object LiveChanges {
    const val TOPIC = "realtime:waqar-live"
    val TABLES = listOf("app_config", "home_backgrounds", "share_backgrounds")
    const val HEARTBEAT_MS = 25_000L
    /** One «انشر» often writes several rows: the app waits this long, then reads once. */
    const val SETTLE_MS = 1_000L
    private const val JOIN_REF = "1"

    fun url(base: String, key: String): String =
        base.replaceFirst("https://", "wss://") + "/realtime/v1/websocket?apikey=" + URLEncoder.encode(key, "UTF-8") + "&vsn=1.0.0"

    fun join(key: String): String = buildJsonObject {
        put("topic", TOPIC)
        put("event", "phx_join")
        put("ref", JOIN_REF)
        putJsonObject("payload") {
            putJsonObject("config") {
                putJsonObject("broadcast") { put("self", false) }
                putJsonObject("presence") { put("key", "") }
                putJsonArray("postgres_changes") {
                    for (table in TABLES) addJsonObject { put("event", "*"); put("schema", "public"); put("table", table) }
                }
            }
            put("access_token", key)
        }
    }.toString()

    fun heartbeat(ref: Int): String = """{"topic":"phoenix","event":"heartbeat","payload":{},"ref":"$ref"}"""

    fun read(frame: String): LiveFrame {
        val fields = runCatching { Json.parseToJsonElement(frame) }.getOrNull() as? JsonObject ?: return LiveFrame.Other
        if (fields.text("topic") != TOPIC) return LiveFrame.Other
        val payload = fields["payload"] as? JsonObject
        return when (fields.text("event")) {
            "phx_reply" -> when {
                fields.text("ref") != JOIN_REF -> LiveFrame.Other
                payload?.text("status") == "ok" -> LiveFrame.Joined
                else -> LiveFrame.Refused
            }
            "phx_error", "phx_close" -> LiveFrame.Refused
            // «Subscribed to PostgreSQL» is ok; an error there means no change would ever come.
            "system" -> if (payload?.text("status") == "error") LiveFrame.Refused else LiveFrame.Other
            "postgres_changes" -> ((payload?.get("data") as? JsonObject)?.text("table"))?.takeIf { it in TABLES }
                ?.let { LiveFrame.Changed(it) } ?: LiveFrame.Other
            else -> LiveFrame.Other
        }
    }

    /** After a close or an error: 2, 4, 8 … seconds, never more than a minute. */
    fun retryAfterMs(attempt: Int): Long = minOf(60_000L, 2_000L shl attempt.coerceIn(0, 5))

    private fun JsonObject.text(name: String): String? = (this[name] as? JsonPrimitive)?.takeIf { it.isString }?.content
}

/** D242: the panel's adhan recordings are WAV files, 16-bit PCM. */
object Wav {
    /** «RIFF» … «WAVE»: anything else is not played or kept. */
    fun looksRight(data: ByteArray): Boolean =
        data.size >= 44 && data.ascii(0) == "RIFF" && data.ascii(8) == "WAVE"

    /**
     * How loud the recording is in [count] steps, 7 to 34, like the measured bars of the app's own clips;
     * null when the file has no 16-bit samples.
     */
    fun bars(data: ByteArray, count: Int = 32): List<Int>? {
        if (!looksRight(data) || count <= 0) return null
        var bits = 0
        var at = 12
        while (at + 8 <= data.size) {
            val id = data.ascii(at)
            val size = data.int(at + 4).toLong().coerceAtLeast(0)
            val start = at + 8
            when (id) {
                "fmt " -> if (start + 16 <= data.size) bits = data.short(start + 14)
                "data" -> {
                    if (bits != 16) return null
                    val end = minOf(data.size.toLong(), start + size).toInt()
                    val samples = (end - start) / 2
                    if (samples < count) return null
                    val loud = DoubleArray(count)
                    val per = samples / count
                    for (step in 0 until count) {
                        var sum = 0.0
                        for (i in 0 until per) {
                            val value = data.short(start + (step * per + i) * 2).toShort().toDouble()
                            sum += value * value
                        }
                        loud[step] = kotlin.math.sqrt(sum / per)
                    }
                    val top = loud.max().takeIf { it > 0 } ?: return List(count) { 7 }
                    return loud.map { 7 + Math.round(27 * it / top).toInt() }
                }
            }
            // Chunks are padded to an even length.
            at = (start + size + (size and 1)).coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
        }
        return null
    }

    private fun ByteArray.ascii(at: Int) = String(this, at, 4, Charsets.US_ASCII)
    private fun ByteArray.short(at: Int) = (this[at].toInt() and 0xFF) or ((this[at + 1].toInt() and 0xFF) shl 8)
    private fun ByteArray.int(at: Int) = short(at) or (short(at + 2) shl 16)
}
