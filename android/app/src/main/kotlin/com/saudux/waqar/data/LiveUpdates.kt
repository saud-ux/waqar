package com.saudux.waqar.data

import android.content.Context
import com.saudux.waqar.core.LiveChanges
import com.saudux.waqar.core.LiveFrame
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * D242: while the app is in front, one WebSocket to Supabase Realtime tells it the moment the owner presses
 * «انشر» (docs/backend/app-config/D242-apps.md). The app then reads that table again the normal way, so what
 * the screens show changes where the person is, without closing a page. In the background it is closed.
 * Only the public key is sent, nothing about the user.
 */
object LiveUpdates {
    private const val BASE = "https://oirphxkoynjmqwaloexa.supabase.co"

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var job: Job? = null

    /** Tests turn the socket off, so they never use the network. */
    internal var connects = true

    /** What a change makes the app read again. */
    internal var reread: suspend (Context, String) -> Unit = { context, table ->
        when (table) {
            "app_config" -> RemoteConfig.refresh(context, force = true)
            "home_backgrounds" -> RemoteHomePhotos.refresh(context)
            "share_backgrounds" -> RemoteBackgrounds.refresh(context)
        }
    }

    /** The app came to the front: the settings are read again, and the socket opens. From the main thread. */
    fun foreground(context: Context) {
        val app = context.applicationContext
        scope.launch { RemoteConfig.refresh(app) }
        if (!connects || job?.isActive == true) return
        job = scope.launch { listen(app) }
    }

    /** The app went to the background: the socket closes, and a read still waiting is dropped. */
    fun background() {
        job?.cancel()
        job = null
    }

    private suspend fun listen(context: Context) = coroutineScope {
        val waiting = HashMap<String, Job>()
        fun changed(table: String) {
            if (waiting[table]?.isActive == true) return
            waiting[table] = launch {
                delay(LiveChanges.SETTLE_MS)
                // A change during the read below asks again.
                waiting.remove(table)
                reread(context, table)
            }
        }
        var attempt = 0
        var joinedBefore = false
        while (true) {
            val joined = connect(
                onJoined = {
                    // Back after a break: a change made meanwhile was not heard.
                    if (joinedBefore) LiveChanges.TABLES.forEach(::changed)
                    joinedBefore = true
                },
                onChange = ::changed,
            )
            if (joined) attempt = 0
            delay(LiveChanges.retryAfterMs(attempt++))
        }
    }

    private sealed interface Event {
        data object Open : Event
        data class Text(val text: String) : Event
    }

    /** One socket, until it closes or fails. True when the server took the join. */
    private suspend fun connect(onJoined: () -> Unit, onChange: (String) -> Unit): Boolean {
        val events = Channel<Event>(Channel.UNLIMITED)
        // A dead network shows as 70 s of silence (LiveSocket), and the socket is opened again.
        val socket = LiveSocket(
            LiveChanges.url(BASE, PUBLISHABLE_KEY),
            onOpen = { events.trySend(Event.Open) },
            onText = { events.trySend(Event.Text(it)) },
            onClosed = { events.close() },
        )
        var joined = false
        try {
            coroutineScope {
                var beat: Job? = null
                for (event in events) {
                    if (event is Event.Open) {
                        socket.send(LiveChanges.join(PUBLISHABLE_KEY))
                        beat = launch {
                            var ref = 2
                            while (true) { delay(LiveChanges.HEARTBEAT_MS); socket.send(LiveChanges.heartbeat(ref++)) }
                        }
                        continue
                    }
                    val frame = LiveChanges.read((event as Event.Text).text)
                    if (frame == LiveFrame.Refused) break
                    if (frame == LiveFrame.Joined) { joined = true; onJoined() }
                    if (frame is LiveFrame.Changed) onChange(frame.table)
                }
                beat?.cancel()
            }
        } finally {
            socket.cancel()
        }
        return joined
    }
}
