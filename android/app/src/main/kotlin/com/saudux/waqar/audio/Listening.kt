package com.saudux.waqar.audio

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.core.AudioTrack
import com.saudux.waqar.data.Library
import com.saudux.waqar.data.Prefs

/** The one recitation player of the app, so listening goes on between screens. */
class Listening(private val context: Context, private val prefs: Prefs, private val library: Library) {
    var currentTrack by mutableStateOf<AudioTrack?>(null); private set
    var isPlaying by mutableStateOf(false); private set

    fun play(track: AudioTrack) { currentTrack = track; isPlaying = true }
    fun togglePause() { isPlaying = !isPlaying }
    fun stop() { currentTrack = null; isPlaying = false }
}
