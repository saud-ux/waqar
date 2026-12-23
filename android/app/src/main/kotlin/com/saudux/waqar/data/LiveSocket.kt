package com.saudux.waqar.data

import com.saudux.waqar.core.WebSocketFrames
import java.io.BufferedInputStream
import java.io.OutputStream
import java.net.InetSocketAddress
import java.net.Socket
import java.net.URI
import java.security.SecureRandom
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLSocket
import javax.net.ssl.SSLSocketFactory

/**
 * D242: one secure WebSocket (wss) for the live socket, on the phone's own TLS, so no library is added. It
 * connects on its own thread; [send] never blocks the caller. The server's name is checked like any https
 * page. Any failure, or 70 s without a word (Realtime answers the 25 s heartbeat), closes it once: [onClosed].
 */
class LiveSocket(
    url: String,
    private val onOpen: () -> Unit,
    private val onText: (String) -> Unit,
    private val onClosed: () -> Unit,
) {
    private val uri = URI(url)
    private val random = SecureRandom()
    private val writer = Executors.newSingleThreadExecutor { Thread(it, "waqar-live-send").apply { isDaemon = true } }
    private val closed = AtomicBoolean(false)
    @Volatile private var socket: Socket? = null
    @Volatile private var out: OutputStream? = null

    init {
        Thread({ run() }, "waqar-live").apply { isDaemon = true }.start()
    }

    fun send(text: String) {
        if (closed.get()) return
        writer.execute { write(WebSocketFrames.TEXT, text.toByteArray(Charsets.UTF_8)) }
    }

    /** Closes it now; [onClosed] is still called once. */
    fun cancel() = finish()

    private fun run() {
        try {
            val host = uri.host
            val port = if (uri.port > 0) uri.port else 443
            val plain = Socket().apply { connect(InetSocketAddress(host, port), 15_000); soTimeout = 15_000 }
            socket = plain
            val tls = (SSLSocketFactory.getDefault() as SSLSocketFactory).createSocket(plain, host, port, true) as SSLSocket
            socket = tls
            tls.startHandshake()
            if (!HttpsURLConnection.getDefaultHostnameVerifier().verify(host, tls.session)) error("wrong server")
            val path = (uri.rawPath.ifEmpty { "/" }) + (uri.rawQuery?.let { "?$it" } ?: "")
            val key = WebSocketFrames.newKey(ByteArray(16).also(random::nextBytes))
            val output = tls.getOutputStream()
            output.write(WebSocketFrames.handshake(host, path, key)); output.flush()
            val input = BufferedInputStream(tls.getInputStream())
            if (!WebSocketFrames.accepted(WebSocketFrames.readHeaders(input), key)) error("not upgraded")
            out = output
            val reader = WebSocketFrames.Reader(input)
            tls.soTimeout = 70_000
            if (closed.get()) return
            onOpen()
            while (!closed.get()) {
                val frame = reader.next()
                when (frame.opcode) {
                    WebSocketFrames.TEXT -> onText(String(frame.payload, Charsets.UTF_8))
                    WebSocketFrames.PING -> writer.execute { write(WebSocketFrames.PONG, frame.payload) }
                    WebSocketFrames.CLOSE -> { write(WebSocketFrames.CLOSE, ByteArray(0)); return }
                }
            }
        } catch (_: Exception) {
            // Any failure ends this socket; LiveUpdates opens a new one later.
        } finally {
            finish()
        }
    }

    @Synchronized private fun write(opcode: Int, payload: ByteArray) {
        val o = out ?: return
        try {
            o.write(WebSocketFrames.encode(opcode, payload, ByteArray(4).also(random::nextBytes))); o.flush()
        } catch (_: Exception) {
            finish()
        }
    }

    private fun finish() {
        if (!closed.compareAndSet(false, true)) return
        try { socket?.close() } catch (_: Exception) {}
        writer.shutdown()
        onClosed()
    }
}
