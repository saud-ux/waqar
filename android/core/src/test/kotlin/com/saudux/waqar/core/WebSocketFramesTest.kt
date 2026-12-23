package com.saudux.waqar.core

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class WebSocketFramesTest {
    @Test fun acceptKeyMatchesTheRfcExample() {
        assertEquals("s3pPLMBiTxaQ9kYGzzhZRbK+xOo=", WebSocketFrames.accept("dGhlIHNhbXBsZSBub25jZQ=="))
    }

    @Test fun upgradeIsAcceptedOnlyWithTheRightKey() {
        val key = "dGhlIHNhbXBsZSBub25jZQ=="
        val ok = "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nsec-websocket-accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo="
        assertTrue(WebSocketFrames.accepted(ok, key))
        assertFalse(WebSocketFrames.accepted(ok.replace("101", "400"), key))
        assertFalse(WebSocketFrames.accepted(ok.replace("xOo=", "xOq="), key))
    }

    @Test fun aMaskedClientFrameReadsBackAsTheSameText() {
        val mask = byteArrayOf(1, 2, 3, 4)
        for (n in listOf(5, 200, 70000)) {
            val text = "و".repeat(n).toByteArray()
            val frame = WebSocketFrames.encode(WebSocketFrames.TEXT, text, mask)
            assertEquals(0x81, frame[0].toInt() and 0xFF)
            assertTrue(frame[1].toInt() and 0x80 != 0)
            val read = WebSocketFrames.Reader(ByteArrayInputStream(frame)).next()
            assertEquals(WebSocketFrames.TEXT, read.opcode)
            assertContentEquals(text, read.payload)
        }
    }

    @Test fun piecesAreJoinedAndAPingBetweenThemComesFirst() {
        val out = ByteArrayOutputStream()
        out.write(byteArrayOf(0x01, 3)); out.write("abc".toByteArray())      // text, not final
        out.write(byteArrayOf(0x89.toByte(), 1)); out.write(byteArrayOf(7))  // ping
        out.write(byteArrayOf(0x80.toByte(), 2)); out.write("de".toByteArray()) // final continuation
        val input = WebSocketFrames.Reader(ByteArrayInputStream(out.toByteArray()))
        val ping = input.next()
        assertEquals(WebSocketFrames.PING, ping.opcode)
        val text = input.next()
        assertEquals("abcde", String(text.payload))
    }

    @Test fun headersEndAtTheEmptyLine() {
        val input = ByteArrayInputStream("HTTP/1.1 101 OK\r\nA: b\r\n\r\n\u0081\u0000".toByteArray(Charsets.ISO_8859_1))
        assertEquals("HTTP/1.1 101 OK\r\nA: b", WebSocketFrames.readHeaders(input))
        assertEquals(0x81, input.read())
    }
}
