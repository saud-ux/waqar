package com.saudux.waqar.audio

import androidx.annotation.OptIn
import androidx.media3.common.util.UnstableApi
import androidx.media3.session.DefaultMediaNotificationProvider
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import com.saudux.waqar.R
import com.saudux.waqar.waqar

/** Keeps the recitation going outside the app, with its controls in the notification and on the lock screen. [Listening] owns the player. */
@OptIn(UnstableApi::class)
class PlaybackService : MediaSessionService() {
    override fun onCreate() {
        super.onCreate()
        setMediaNotificationProvider(
            DefaultMediaNotificationProvider.Builder(this).setChannelId("recitation.v1").setChannelName(R.string.recitation_channel).build()
                .apply { setSmallIcon(R.drawable.ic_notice) },
        )
        // Null when Android starts the service again after closing the app: there is nothing to play then.
        waqar.listening.session?.let(::addSession) ?: stopSelf()
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? = waqar.listening.session
}
