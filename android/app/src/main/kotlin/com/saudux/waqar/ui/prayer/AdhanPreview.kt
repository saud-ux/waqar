package com.saudux.waqar.ui.prayer

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.notify.AdhanSound

/** Plays a clip once inside the app, so a choice is heard before the next prayer. It never changes what a notice plays. */
class AdhanPreview(private val context: Context) {
    var playing by mutableStateOf<AdhanSound?>(null); private set
    /** Seconds heard so far; the page calls [tick] while a clip plays. */
    var elapsed by mutableDoubleStateOf(0.0); private set
    val fraction: Double get() = playing?.let { (elapsed / it.seconds).coerceIn(0.0, 1.0) } ?: 0.0

    private var player: MediaPlayer? = null
    private val audio = context.getSystemService(AudioManager::class.java)
    private val attributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()
    /** A recitation pauses for the clip, and a call or another app stops the clip. */
    private val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT).setAudioAttributes(attributes)
        .setOnAudioFocusChangeListener { if (it < 0) stop() }.build()

    /** Starts [sound], or stops it when it is the one playing. The system sound has no clip. */
    fun toggle(sound: AdhanSound) {
        val wasPlaying = playing == sound
        stop()
        val clip = sound.clip
        if (wasPlaying || clip == null) return
        if (audio.requestAudioFocus(focus) != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) return
        val next = MediaPlayer.create(context, clip, attributes, AudioManager.AUDIO_SESSION_ID_GENERATE)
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
