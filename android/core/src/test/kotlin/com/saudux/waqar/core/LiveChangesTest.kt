package com.saudux.waqar.core

import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/** D242: the messages an open app sends and hears, and the adhan recordings it accepts. */
class LiveChangesTest {
    @Test fun theAddressAndTheJoinAreTheAgreedOnes() {
        assertEquals(
            "wss://oirphxkoynjmqwaloexa.supabase.co/realtime/v1/websocket?apikey=sb_publishable_x-1&vsn=1.0.0",
            LiveChanges.url("https://oirphxkoynjmqwaloexa.supabase.co", "sb_publishable_x-1"),
        )
        val join = Json.parseToJsonElement(LiveChanges.join("KEY")).jsonObject
        assertEquals("realtime:waqar-live", join["topic"]!!.jsonPrimitive.content)
        assertEquals("phx_join", join["event"]!!.jsonPrimitive.content)
        assertEquals("1", join["ref"]!!.jsonPrimitive.content)
        val payload = join["payload"]!!.jsonObject
        assertEquals("KEY", payload["access_token"]!!.jsonPrimitive.content)
        val changes = payload["config"]!!.jsonObject["postgres_changes"]!!.jsonArray.map { it.jsonObject }
        assertEquals(listOf("app_config", "home_backgrounds", "share_backgrounds"), changes.map { it["table"]!!.jsonPrimitive.content })
        assertTrue(changes.all { it["event"]!!.jsonPrimitive.content == "*" && it["schema"]!!.jsonPrimitive.content == "public" })
        assertEquals("""{"topic":"phoenix","event":"heartbeat","payload":{},"ref":"7"}""", LiveChanges.heartbeat(7))
    }

    @Test fun onlyAChangeToOneOfTheThreeTablesIsRead() {
        val topic = "\"topic\":\"realtime:waqar-live\""
        assertEquals(LiveFrame.Joined, LiveChanges.read("""{"event":"phx_reply","payload":{"response":{},"status":"ok"},"ref":"1",$topic}"""))
        assertEquals(LiveFrame.Refused, LiveChanges.read("""{"event":"phx_reply","payload":{"response":{},"status":"error"},"ref":"1",$topic}"""))
        assertEquals(LiveFrame.Other, LiveChanges.read("""{"event":"phx_reply","payload":{"status":"ok"},"ref":"5","topic":"phoenix"}"""), "a heartbeat's answer")
        assertEquals(LiveFrame.Other, LiveChanges.read("""{"event":"system","payload":{"status":"ok","message":"Subscribed to PostgreSQL"},$topic}"""))
        assertEquals(LiveFrame.Refused, LiveChanges.read("""{"event":"system","payload":{"status":"error"},$topic}"""))
        assertEquals(LiveFrame.Refused, LiveChanges.read("""{"event":"phx_error","payload":{},$topic}"""))
        for (table in LiveChanges.TABLES) {
            assertEquals(
                LiveFrame.Changed(table),
                LiveChanges.read("""{"event":"postgres_changes","payload":{"data":{"table":"$table","type":"UPDATE","record":{}},"ids":[1]},"ref":null,$topic}"""),
            )
        }
        assertEquals(LiveFrame.Other, LiveChanges.read("""{"event":"postgres_changes","payload":{"data":{"table":"feedback"}},$topic}"""))
        assertEquals(LiveFrame.Other, LiveChanges.read("""{"event":"postgres_changes","payload":{"data":{"table":"app_config"}},"topic":"realtime:other"}"""))
        for (bad in listOf("", "<html>", "[]", "null", "{\"event\":7}")) assertEquals(LiveFrame.Other, LiveChanges.read(bad), bad)
    }

    @Test fun reconnectingWaitsLongerEachTimeUpToAMinute() {
        assertEquals(listOf(2_000L, 4_000L, 8_000L, 16_000L, 32_000L, 60_000L, 60_000L), (0..6).map(LiveChanges::retryAfterMs))
        assertEquals(60_000L, LiveChanges.retryAfterMs(100))
    }

    private fun wav(samples: ShortArray, bits: Int = 16): ByteArray {
        val data = ByteBuffer.allocate(samples.size * 2).order(ByteOrder.LITTLE_ENDIAN).apply { samples.forEach { putShort(it) } }.array()
        val head = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        head.put("RIFF".toByteArray()).putInt(36 + data.size).put("WAVE".toByteArray())
        head.put("fmt ".toByteArray()).putInt(16).putShort(1).putShort(1).putInt(22050).putInt(22050 * 2).putShort(2).putShort(bits.toShort())
        head.put("data".toByteArray()).putInt(data.size)
        return ByteArrayOutputStream().apply { write(head.array()); write(data) }.toByteArray()
    }

    @Test fun aRecordingIsAWaveFileAndItsBarsFollowItsLoudness() {
        val quietThenLoud = ShortArray(3200) { if (it < 1600) 100 else 10_000 }
        val file = wav(quietThenLoud)
        assertTrue(Wav.looksRight(file))
        assertFalse(Wav.looksRight("RIFF....AVI ".toByteArray() + ByteArray(40)))
        assertFalse(Wav.looksRight("<html>".toByteArray()))
        val bars = Wav.bars(file, 32)!!
        assertEquals(32, bars.size)
        assertTrue(bars.all { it in 7..34 })
        assertEquals(34, bars.last())
        assertTrue(bars.first() < 10)
        assertEquals(List(4) { 7 }, Wav.bars(wav(ShortArray(100)), 4), "silence is flat")
        assertNull(Wav.bars(wav(ShortArray(100), bits = 8)), "only 16-bit samples")
        assertNull(Wav.bars(wav(ShortArray(2))), "too short")
    }
}
