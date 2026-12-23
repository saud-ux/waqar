package com.saudux.waqar.core

import java.io.ByteArrayOutputStream
import java.io.EOFException
import java.io.InputStream
import java.security.MessageDigest
import java.util.Base64

/**
 * D242: the little of RFC 6455 the live socket needs (text frames, ping/pong, close), so the app needs no
 * extra library for one connection to Supabase Realtime. Pure code, tested in WebSocketFramesTest.
 */
object WebSocketFrames {
    const val TEXT = 1
    const val CLOSE = 8
    const val PING = 9
    const val PONG = 10
    private const val CONTINUATION = 0
    private const val GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

    /** A message bigger than this ends the connection: Realtime sends a few hundred bytes. */
    const val MAX_MESSAGE = 1 shl 20

    class Frame(val opcode: Int, val payload: ByteArray)

    /** The value the server must send back in Sec-WebSocket-Accept for this key. */
    fun accept(key: String): String =
        Base64.getEncoder().encodeToString(MessageDigest.getInstance("SHA-1").digest((key + GUID).toByteArray(Charsets.US_ASCII)))

    fun newKey(random: ByteArray): String = Base64.getEncoder().encodeToString(random)

    /** The opening request for `path` (with its query) on `host`. */
    fun handshake(host: String, path: String, key: String): ByteArray =
        ("GET $path HTTP/1.1\r\nHost: $host\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n" +
            "Sec-WebSocket-Key: $key\r\nSec-WebSocket-Version: 13\r\nUser-Agent: Waqar\r\n\r\n").toByteArray(Charsets.US_ASCII)

    /** True when the reply headers (status line first) accept the upgrade for `key`. */
    fun accepted(headers: String, key: String): Boolean {
        val lines = headers.split("\r\n")
        if (lines.isEmpty() || !Regex("^HTTP/1\\.1 101\\b").containsMatchIn(lines[0])) return false
        val want = accept(key)
        return lines.drop(1).any { line ->
            val i = line.indexOf(':')
            i > 0 && line.substring(0, i).trim().equals("Sec-WebSocket-Accept", ignoreCase = true) && line.substring(i + 1).trim() == want
        }
    }

    /** One client frame: always final and masked, as the protocol asks of a client. */
    fun encode(opcode: Int, payload: ByteArray, mask: ByteArray): ByteArray {
        require(mask.size == 4)
        val out = ByteArrayOutputStream(payload.size + 14)
        out.write(0x80 or opcode)
        val n = payload.size
        when {
            n < 126 -> out.write(0x80 or n)
            n < 65536 -> { out.write(0x80 or 126); out.write(n ushr 8); out.write(n and 0xFF) }
            else -> { out.write(0x80 or 127); for (s in 56 downTo 0 step 8) out.write(((n.toLong() ushr s) and 0xFF).toInt()) }
        }
        out.write(mask)
        for (i in 0 until n) out.write(payload[i].toInt() xor mask[i and 3].toInt())
        return out.toByteArray()
    }

    /** Reads one frame. Throws at the end of the stream or on a frame bigger than [MAX_MESSAGE]. */
    fun readFrame(input: InputStream): Pair<Boolean, Frame> {
        val b0 = byte(input)
        val b1 = byte(input)
        val fin = b0 and 0x80 != 0
        val opcode = b0 and 0x0F
        val masked = b1 and 0x80 != 0
        var len = (b1 and 0x7F).toLong()
        if (len == 126L) len = ((byte(input) shl 8) or byte(input)).toLong()
        else if (len == 127L) { len = 0; repeat(8) { len = (len shl 8) or byte(input).toLong() } }
        if (len < 0 || len > MAX_MESSAGE) throw IllegalStateException("frame too big")
        val mask = if (masked) ByteArray(4).also { fill(input, it) } else null
        val payload = ByteArray(len.toInt()).also { fill(input, it) }
        if (mask != null) for (i in payload.indices) payload[i] = (payload[i].toInt() xor mask[i and 3].toInt()).toByte()
        return fin to Frame(opcode, payload)
    }

    /**
     * Reads one connection's messages: a text message is joined from its pieces; ping, pong and close come
     * back as they are, also when they arrive between the pieces (the pieces read so far are kept).
     */
    class Reader(private val input: InputStream) {
        private var parts: ByteArrayOutputStream? = null
        private var kind = -1

        fun next(): Frame {
            while (true) {
                val (fin, frame) = readFrame(input)
                if (frame.opcode >= CLOSE) return frame
                if (frame.opcode != CONTINUATION) { kind = frame.opcode; parts = ByteArrayOutputStream() }
                val p = parts ?: continue // a stray continuation: skip it
                p.write(frame.payload)
                if (p.size() > MAX_MESSAGE) throw IllegalStateException("message too big")
                if (fin) { parts = null; return Frame(kind, p.toByteArray()) }
            }
        }
    }

    /** The reply headers up to the empty line, at most 16 KB. */
    fun readHeaders(input: InputStream): String {
        val out = ByteArrayOutputStream()
        var last4 = 0
        while (true) {
            val c = byte(input)
            out.write(c)
            last4 = (last4 shl 8) or c
            if (last4 == 0x0D0A0D0A) return out.toString(Charsets.ISO_8859_1.name()).removeSuffix("\r\n\r\n")
            if (out.size() > 16384) throw IllegalStateException("headers too long")
        }
    }

    private fun byte(input: InputStream): Int { val c = input.read(); if (c < 0) throw EOFException(); return c }
    private fun fill(input: InputStream, into: ByteArray) {
        var off = 0
        while (off < into.size) { val n = input.read(into, off, into.size - off); if (n < 0) throw EOFException(); off += n }
    }
}
