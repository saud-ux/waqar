package com.saudux.waqar.audio

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.annotation.OptIn
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.net.toUri
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.ForwardingSimpleBasePlayer
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.session.MediaSession
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture
import com.saudux.waqar.MainActivity
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.AudioTrack
import com.saudux.waqar.core.PanelNumbers
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.Library
import com.saudux.waqar.data.Prefs
import com.saudux.waqar.data.decode
import com.saudux.waqar.data.encode
import com.saudux.waqar.widget.Widgets
import kotlin.time.Duration.Companion.minutes
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.Serializable

enum class PlayState { IDLE, LOADING, PLAYING, PAUSED, FINISHED, FAILED }

enum class SleepTimer(private val arabic: String, private val length: PanelNumbers.Number? = null) {
    OFF("مؤقت الإيقاف"), FIFTEEN("15 دقيقة", PanelNumbers.Number.SLEEP_SHORT), THIRTY("30 دقيقة", PanelNumbers.Number.SLEEP_LONG), END_OF_SURAH("نهاية السورة");

    /** The panel can change both lengths (D267). */
    val minutes: Int? get() = length?.let { PanelNumbers.of(it).toInt() }
    val label get() = minutes?.takeIf { it != length?.own?.toInt() }?.let { Arabic.count(it, "دقيقة", "دقيقتين", "دقائق") } ?: tr(arabic)
    val next get() = entries[(ordinal + 1) % entries.size]
}

/** The last recitation and where it stopped, in seconds, under the iPhone's own names. */
@Serializable
data class Resume(val trackID: String, val reciterKey: String, val surah: Int, val position: Double, val duration: Double)

/**
 * The one recitation player of the app, so listening goes on between screens, behind other apps and on
 * the lock screen (D41, D63). Use it on the main thread only.
 */
@OptIn(UnstableApi::class)
class Listening(private val context: Context, private val prefs: Prefs, private val library: Library) {
    var currentTrack by mutableStateOf<AudioTrack?>(null); private set
    var state by mutableStateOf(PlayState.IDLE); private set
    /** True while loading too: the button then offers a pause. */
    val isPlaying get() = state == PlayState.PLAYING || state == PlayState.LOADING
    /** Seconds; the duration is 0 until it is known. */
    var position by mutableDoubleStateOf(0.0); private set
    var duration by mutableDoubleStateOf(0.0); private set
    var repeatOne by mutableStateOf(false)
    var sleep by mutableStateOf(SleepTimer.OFF); private set

    val downloads by lazy { Downloads(context, library) }

    /** What [PlaybackService] shows on the lock screen; null while nothing is loaded. */
    var session: MediaSession? = null; private set
    private var player: Player? = null
    /** Tests put a silent player here. */
    internal var makePlayer: () -> Player = ::exoPlayer

    /** Still to play after the current surah («شغّل الجزء»). */
    private var queue = emptyList<AudioTrack>()
    private val scope = CoroutineScope(Dispatchers.Main)
    private var ticking: Job? = null
    private var sleeping: Job? = null
    /** D263: one ayah for the «دعاء اليوم» sheet, kept out of «متابعة الاستماع» and the last surahs. */
    var playsOneAyah by mutableStateOf(false); private set
    private var ending: Job? = null
    private var lastSaved = 0L

    // Commands

    /** Plays [track] from its start, or continues it when it is the one loaded; then [next] in order. */
    fun play(track: AudioTrack, next: List<AudioTrack> = emptyList()) = start(track, next, from = 0.0)

    /** «متابعة الاستماع»: the last recitation from where it stopped. */
    fun resumeLast() {
        val saved = resume ?: return
        // Not in the last few seconds: that would end the surah at once.
        val from = saved.position.takeIf { it > 3 && it < saved.duration - 5 } ?: 0.0
        library.audio.track(saved.trackID)?.let { start(it, emptyList(), from) }
    }

    /**
     * D263: only the ayah from [from] to [until] seconds of [track], then a pause. Whatever was playing stops first,
     * its place kept.
     */
    fun playAyah(track: AudioTrack, from: Double, until: Double) {
        if (library.audio.track(track.id) != track || until <= from) return
        if (currentTrack != null) stop()
        start(track, emptyList(), from, keep = false)
        ending = scope.launch {
            while (currentTrack == track && playsOneAyah) {
                val player = player ?: break
                if (player.currentPosition >= (until * 1000).toLong()) { player.pause(); break }
                if (state == PlayState.FINISHED || state == PlayState.FAILED) break
                delay(50)
            }
        }
    }

    /** Pauses or continues what is loaded; a finished surah starts again and a failed one is tried again. */
    fun togglePause() {
        val track = currentTrack ?: return
        // Going on past the ayah is listening like any other.
        if (state == PlayState.PAUSED) endOneAyah()
        when (state) {
            PlayState.PLAYING, PlayState.LOADING -> player?.pause()
            PlayState.PAUSED -> goOn()
            PlayState.FAILED -> { player?.prepare(); goOn() }
            else -> play(track, queue)
        }
    }

    fun stop() {
        save()
        endOneAyah()
        queue = emptyList()
        chooseSleep(SleepTimer.OFF)
        ticking?.cancel()
        player?.removeListener(events)
        session?.release()
        player?.release()
        session = null; player = null
        currentTrack = null; state = PlayState.IDLE; position = 0.0; duration = 0.0
        context.stopService(Intent(context, PlaybackService::class.java))
        tellWidgets()
    }

    fun seek(seconds: Double) {
        if (duration <= 0) return
        position = seconds.coerceIn(0.0, duration)
        player?.seekTo((position * 1000).toLong())
    }

    /** The same reciter's next (1) or previous (-1) verified surah. */
    fun step(direction: Int) { neighbour(direction)?.let { play(it) } }

    fun chooseSleep(option: SleepTimer) {
        sleep = option
        sleeping?.cancel()
        val minutes = option.minutes ?: return
        sleeping = scope.launch {
            delay(minutes.minutes)
            player?.pause()
            sleep = SleepTimer.OFF
        }
    }

    private fun neighbour(direction: Int) = currentTrack?.let { library.audio.neighbour(it, direction) }

    private fun endOneAyah() {
        ending?.cancel()
        playsOneAyah = false
    }

    private fun start(track: AudioTrack, next: List<AudioTrack>, from: Double, keep: Boolean = true) {
        // Only the verified list may play, whoever asks (D28).
        if (library.audio.track(track.id) != track) return
        queue = next
        if (track == currentTrack) when (state) {
            PlayState.PLAYING, PlayState.LOADING -> return
            PlayState.PAUSED, PlayState.FAILED -> return togglePause()
            else -> Unit
        }
        save()
        if (keep) endOneAyah() else playsOneAyah = true
        currentTrack = track; position = from; duration = 0.0; state = PlayState.LOADING
        if (keep) remember(track)
        save()
        val player = player ?: open()
        player.setMediaItem(describe(track), (from * 1000).toLong())
        player.prepare()
        goOn()
        tellWidgets()
    }

    private var told: Pair<String?, Boolean>? = null

    /** The listening widgets show the surah and its play button (D238). */
    private fun tellWidgets() {
        val now = currentTrack?.id to isPlaying
        if (now == told) return
        told = now
        Widgets.listeningChanged(context)
    }

    private fun goOn() {
        player?.play()
        try {
            context.startService(Intent(context, PlaybackService::class.java))
        } catch (_: IllegalStateException) {
            // Android refuses a start from the background; the service that is already running holds the session.
        }
    }

    // The player

    private fun open(): Player = makePlayer().also {
        player = it
        it.addListener(events)
        val app = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        session = MediaSession.Builder(context, Remote(it)).setSessionActivity(app).build()
    }

    /** MUSIC, not SPEECH: another app's notification sound then lowers the recitation for a moment instead of stopping it. */
    private fun exoPlayer(): Player = ExoPlayer.Builder(context)
        .setAudioAttributes(AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MUSIC).build(), true)
        .setHandleAudioBecomingNoisy(true)
        .setWakeMode(C.WAKE_MODE_NETWORK)
        .build()

    private fun describe(track: AudioTrack): MediaItem {
        val details = MediaMetadata.Builder()
            .setTitle(library.quran?.surah(track.surah)?.let { tr("سورة {}", it.shownName) }.orEmpty())
            .setArtist(Reciter.of(track.reciter)?.title).setAlbumTitle(tr("وقار"))
        // D243: the panel's photo, or the app's; a reciter the panel added may have none yet.
        com.saudux.waqar.data.ReciterPhotos.artwork(context, track.reciter)?.let { details.setArtworkData(it, MediaMetadata.PICTURE_TYPE_FRONT_COVER) }
        return MediaItem.Builder().setMediaId(track.id).setMediaMetadata(details.build())
            .setUri(downloads.file(track)?.toUri() ?: track.url.toUri()).build()
    }

    private val events = object : Player.Listener {
        override fun onPlaybackStateChanged(playbackState: Int) { if (playbackState == Player.STATE_ENDED) finished() }

        override fun onPlaybackSuppressionReasonChanged(reason: Int) {
            // A call or another app took the sound. The recitation never starts again on its own (D63).
            if (reason == Player.PLAYBACK_SUPPRESSION_REASON_TRANSIENT_AUDIO_FOCUS_LOSS) player?.pause()
        }

        override fun onEvents(player: Player, events: Player.Events) = read(player)
    }

    private fun finished() {
        val next = queue.firstOrNull()
        when {
            sleep == SleepTimer.END_OF_SURAH -> { chooseSleep(SleepTimer.OFF); player?.pause() }
            repeatOne -> player?.seekTo(0)
            next != null -> start(next, queue.drop(1), from = 0.0)
            else -> player?.pause()
        }
    }

    private fun read(player: Player) {
        if (player !== this.player) return
        state = when {
            player.playerError != null -> PlayState.FAILED
            player.playbackState == Player.STATE_ENDED -> PlayState.FINISHED
            !player.playWhenReady -> PlayState.PAUSED
            player.playbackState == Player.STATE_READY -> PlayState.PLAYING
            else -> PlayState.LOADING
        }
        if (player.duration > 0) duration = player.duration / 1000.0
        position = if (state == PlayState.FINISHED) duration else player.currentPosition / 1000.0
        tellWidgets()
        if (state != PlayState.PLAYING) { ticking?.cancel(); save() }
        else if (ticking?.isActive != true) ticking = scope.launch {
            while (true) {
                delay(500)
                position = player.currentPosition / 1000.0
                if (System.currentTimeMillis() - lastSaved > 5_000) save()
            }
        }
    }

    /** What the lock screen, the notification and headphones can do. Nothing outside the app can choose another recording. */
    private inner class Remote(player: Player) : ForwardingSimpleBasePlayer(player) {
        override fun getState(): State {
            val commands = Player.Commands.Builder().addAll(
                Player.COMMAND_PLAY_PAUSE, Player.COMMAND_SEEK_IN_CURRENT_MEDIA_ITEM, Player.COMMAND_GET_CURRENT_MEDIA_ITEM,
                Player.COMMAND_GET_TIMELINE, Player.COMMAND_GET_METADATA, Player.COMMAND_GET_AUDIO_ATTRIBUTES,
            )
            if (neighbour(1) != null) commands.addAll(Player.COMMAND_SEEK_TO_NEXT, Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM)
            if (neighbour(-1) != null) commands.addAll(Player.COMMAND_SEEK_TO_PREVIOUS, Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM)
            return super.getState().buildUpon().setAvailableCommands(commands.build()).build()
        }

        override fun handleSetPlayWhenReady(playWhenReady: Boolean): ListenableFuture<*> {
            if (playWhenReady != isPlaying) togglePause()
            return Futures.immediateVoidFuture()
        }

        override fun handleSeek(mediaItemIndex: Int, positionMs: Long, seekCommand: Int): ListenableFuture<*> {
            when (seekCommand) {
                Player.COMMAND_SEEK_TO_NEXT, Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM -> step(1)
                Player.COMMAND_SEEK_TO_PREVIOUS, Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM -> step(-1)
                else -> seek(positionMs / 1000.0)
            }
            return Futures.immediateVoidFuture()
        }
    }

    // What is kept on the phone

    /** A place whose track is no longer in the verified list is dropped. */
    val resume: Resume? get() = prefs.recitationPosition.decode(Resume.serializer())?.takeIf { library.audio.track(it.trackID) != null }

    private fun save() {
        val track = currentTrack ?: return
        if (playsOneAyah) return
        val saved = resume?.takeIf { it.trackID == track.id }
        if (position <= 0 && saved != null) return
        lastSaved = System.currentTimeMillis()
        prefs.recitationPosition.encode(
            Resume.serializer(),
            Resume(track.id, track.reciter, track.surah, position, if (duration > 0) duration else saved?.duration ?: 0.0),
        )
    }

    val favorites: List<Int> get() = prefs.favoriteRecitations.value.split(",").mapNotNull(String::toIntOrNull)

    fun toggleFavorite(surah: Int) {
        val now = favorites
        prefs.favoriteRecitations.value = (if (surah in now) now - surah else now + surah).joinToString(",")
    }

    /** The last surah played by each reciter, as "key:surah" entries joined by ",". */
    fun lastSurah(reciter: Reciter): Int? = prefs.lastPlayed.value.split(",").firstOrNull { it.startsWith(reciter.key + ":") }
        ?.substringAfter(":")?.toIntOrNull()?.takeIf { library.audio.track(reciter, it) != null }

    private fun remember(track: AudioTrack) {
        val others = prefs.lastPlayed.value.split(",").filter { it.isNotEmpty() && !it.startsWith(track.reciter + ":") }
        prefs.lastPlayed.value = (others + "${track.reciter}:${track.surah}").joinToString(",")
    }

    companion object {
        /** The owner's photo of a reciter (D35). */
        fun photoAsset(key: String) = "Reciter-$key.imageset/$key.jpg"
    }
}
