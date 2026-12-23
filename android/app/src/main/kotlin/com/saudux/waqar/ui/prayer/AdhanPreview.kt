package com.saudux.waqar.ui.prayer

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.notify.AdhanOption

/** Plays a clip once inside the app, so a choice is heard before the next prayer. It never changes what a notice plays. */
class AdhanPreview(private val context: Context) {
    var playing by mutableStateOf<AdhanOption?>(null); private set
    /** Seconds heard so far; the page calls [tick] while a clip plays. */
    var elapsed by mutableDoubleStateOf(0.0); private set
    val fraction: Double get() = playing?.let { (elapsed / it.seconds).coerceIn(0.0, 1.0) } ?: 0.0

    private var player: MediaPlayer? = null
    private val audio = context.getSystemService(AudioManager::class.java)
    private val attributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()
    /** A recitation pauses for the clip, and a call or another app stops the clip. */
    private val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT).setAudioAttributes(attributes)
        .setOnAudioFocusChangeListener { if (it < 0) stop() }.build()

    /** True while [sound] plays; by id, so a new copy of the list from the panel does not stop it. */
    fun isPlaying(sound: AdhanOption) = playing?.id == sound.id

    /** Starts [sound], or stops it when it is the one playing. The system sound has no clip. */
    fun toggle(sound: AdhanOption) {
        val wasPlaying = isPlaying(sound)
        stop()
        if (wasPlaying || !sound.hasClip) return
        if (audio.requestAudioFocus(focus) != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) return
        // D242: a muezzin from the panel plays from the same file the notice uses.
        val file = sound.file
        val clip = sound.builtIn?.clip
        val next = when {
            file != null -> MediaPlayer.create(context, Uri.fromFile(file), null, attributes, AudioManager.AUDIO_SESSION_ID_GENERATE)
            clip != null -> MediaPlayer.create(context, clip, attributes, AudioManager.AUDIO_SESSION_ID_GENERATE)
            else -> null
        }
        if (next == null) { audio.abandonAudioFocusRequest(focus); return }
        next.setOnCompletionListener { stop() }
        next.setOnErrorListener { _, _, _ -> stop(); true }
        player = next
        playing = sound
        next.start()
    }

    fun tick() { player?.let { elapsed = it.currentPosition / 1000.0 } }

    fun stop() {
        player?.let { it.release(); audio.abandonAudioFocusRequest(focus) }
        player = null
        playing = null
        elapsed = 0.0
    }
}
