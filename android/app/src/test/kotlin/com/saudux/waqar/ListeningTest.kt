package com.saudux.waqar

import android.app.NotificationManager
import android.os.Looper
import androidx.annotation.OptIn
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.SimpleBasePlayer
import androidx.media3.common.util.UnstableApi
import com.github.takahirom.roborazzi.ExperimentalRoborazziApi
import com.github.takahirom.roborazzi.captureScreenRoboImage
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture
import com.saudux.waqar.audio.PlayState
import com.saudux.waqar.audio.PlaybackService
import com.saudux.waqar.audio.SleepTimer
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.listening.FavoriteRecitationsScreen
import com.saudux.waqar.ui.listening.FullPlayer
import com.saudux.waqar.ui.listening.ListeningHome
import com.saudux.waqar.ui.listening.RecitationsScreen
import com.saudux.waqar.ui.listening.RecitersScreen
import java.io.ByteArrayInputStream
import java.io.IOException
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL
import java.time.Duration
import java.util.concurrent.CountDownLatch
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.robolectric.Robolectric
import org.robolectric.Shadows.shadowOf

/** The player tells its listeners on the next turn of the main thread. */
private fun settle() = shadowOf(Looper.getMainLooper()).idle()

/** A player without sound or network; the test says what happens to it. */
@OptIn(UnstableApi::class)
internal class SilentPlayer : SimpleBasePlayer(Looper.getMainLooper()) {
    var item: MediaItem? = null
    var status = STATE_IDLE
    var wants = false
    var error: PlaybackException? = null
    var at = 0L
    var length = 0L
    var suppressed = PLAYBACK_SUPPRESSION_REASON_NONE

    fun ready(seconds: Long) { length = seconds * 1000; status = STATE_READY; invalidateState(); settle() }
    fun reach(millis: Long) { at = millis; invalidateState(); settle() }
    fun end() { at = length; status = STATE_ENDED; invalidateState(); settle() }
    fun fail() { error = PlaybackException("offline", null, PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED); status = STATE_IDLE; invalidateState(); settle() }
    fun losesSound() { suppressed = PLAYBACK_SUPPRESSION_REASON_TRANSIENT_AUDIO_FOCUS_LOSS; invalidateState(); settle() }

    override fun getState(): State {
        val state = State.Builder().setAvailableCommands(Player.Commands.Builder().addAllCommands().build())
            .setPlaybackState(status).setPlayWhenReady(wants, PLAY_WHEN_READY_CHANGE_REASON_USER_REQUEST).setPlayerError(error)
            .setPlaybackSuppressionReason(suppressed).setContentPositionMs(at)
        item?.let {
            state.setPlaylist(listOf(MediaItemData.Builder(it.mediaId).setMediaItem(it).setMediaMetadata(it.mediaMetadata)
                .setIsSeekable(true).setDurationUs(if (length > 0) length * 1000 else androidx.media3.common.C.TIME_UNSET).build()))
        }
        return state.build()
    }

    private fun done(change: () -> Unit): ListenableFuture<*> { change(); return Futures.immediateVoidFuture() }
    override fun handleSetMediaItems(mediaItems: List<MediaItem>, startIndex: Int, startPositionMs: Long) =
        done { item = mediaItems.single(); at = startPositionMs.coerceAtLeast(0); length = 0; error = null; if (status != STATE_IDLE) status = STATE_BUFFERING }
    override fun handlePrepare() = done { error = null; status = STATE_BUFFERING }
    override fun handleSetPlayWhenReady(playWhenReady: Boolean) = done { wants = playWhenReady; if (playWhenReady) suppressed = PLAYBACK_SUPPRESSION_REASON_NONE }
    override fun handleSeek(mediaItemIndex: Int, positionMs: Long, seekCommand: Int) = done { at = positionMs; if (status == STATE_ENDED) status = STATE_READY }
    override fun handleRelease() = done {}
}

/** Answers a download without the network. */
private class Answer(url: URL, val body: InputStream, val code: Int = 200) : HttpURLConnection(url) {
    override fun getResponseCode() = code
    override fun getContentType() = "audio/mpeg"
    override fun getInputStream() = body
    override fun connect() = Unit
    override fun disconnect() = Unit
    override fun usingProxy() = false
}

@OptIn(UnstableApi::class)
@kotlin.OptIn(ExperimentalRoborazziApi::class)
class ListeningTest : Shots() {
    private val listening get() = app.listening
    private lateinit var sound: SilentPlayer
    private val state get() = settle().let { listening.state }
    private val playing get() = settle().let { listening.isPlaying }
    private fun track(surah: Int, reciter: Reciter = Reciter.YASSER) = app.library.audio.track(reciter, surah)!!

    @Before fun silence() { listening.makePlayer = { SilentPlayer().also { sound = it } } }
    @After fun stop() = listening.stop()

    private fun play(surah: Int, reciter: Reciter = Reciter.YASSER, seconds: Long = 600, at: Long = 0) {
        listening.play(track(surah, reciter))
        sound.ready(seconds)
        sound.reach(at)
    }

    /** A body of the right length that starts like a recording. */
    private fun recording(surah: Int) = ByteArray(track(surah).bytes.toInt()).also { "ID3".toByteArray().copyInto(it) }

    // Playing

    @Test fun playsPausesSeeksAndStops() {
        val track = track(67)
        listening.play(track)
        assertEquals(PlayState.LOADING, state); assertTrue(playing)
        assertEquals(track.url, sound.item!!.localConfiguration!!.uri.toString())
        sound.ready(500)
        assertEquals(PlayState.PLAYING, state); assertEquals(500.0, listening.duration, 0.0)
        listening.togglePause(); assertEquals(PlayState.PAUSED, state); assertFalse(sound.wants)
        listening.togglePause(); assertEquals(PlayState.PLAYING, state)
        listening.seek(900.0); assertEquals("not past the end", 500_000, sound.at)
        listening.stop()
        assertNull(listening.currentTrack); assertNull(listening.session); assertEquals(PlayState.IDLE, state)
    }

    @Test fun onlyTheVerifiedListPlays() {
        listening.play(track(1).copy(url = "https://cdn.mp3quran.net/audio/other/001.mp3"))
        listening.play(track(1).copy(reciter = "someone"))
        assertNull(listening.currentTrack); assertNull(listening.session)
    }

    @Test fun theJuzGoesOnRepeatHoldsAndTheSleepTimerStops() {
        listening.play(track(112), next = listOf(track(113), track(114)))
        sound.ready(20); sound.end()
        assertEquals(113, listening.currentTrack!!.surah); assertTrue(playing)
        sound.ready(20)
        listening.repeatOne = true; sound.end()
        assertEquals("repeated from its start", 0, sound.at); assertEquals(113, listening.currentTrack!!.surah); assertTrue(playing)
        listening.repeatOne = false
        listening.chooseSleep(SleepTimer.END_OF_SURAH); sound.end()
        assertEquals(PlayState.FINISHED, state); assertEquals(SleepTimer.OFF, listening.sleep); assertEquals(113, listening.currentTrack!!.surah)
        listening.togglePause(); assertEquals("a finished surah starts again", 0, sound.at); assertTrue(playing)
        sound.ready(20)
        listening.chooseSleep(SleepTimer.FIFTEEN)
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMinutes(14)); assertTrue(playing)
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMinutes(2)); assertEquals(PlayState.PAUSED, state)
        assertEquals(SleepTimer.OFF, listening.sleep)
    }

    @Test fun losingTheSoundPausesAndNeverStartsAgainAlone() {
        play(2)
        sound.losesSound()
        assertEquals(PlayState.PAUSED, state); assertFalse(sound.wants)
    }

    @Test fun aFailureCanBeTriedAgainInPlace() {
        play(2, at = 90_000)
        sound.fail(); assertEquals(PlayState.FAILED, state)
        listening.togglePause(); assertEquals(PlayState.LOADING, state); assertEquals(90_000, sound.at)
    }

    @Test fun thePlaceIsKeptAndResumed() {
        play(67, seconds = 500, at = 120_000)
        listening.togglePause(); listening.stop()
        val saved = listening.resume!!
        assertEquals(listOf(67, 120.0, 500.0), listOf(saved.surah, saved.position, saved.duration))
        assertTrue("the iPhone's own names", app.prefs.recitationPosition.value.contains("\"trackID\":\"yasser_aldossary__92__67\""))
        assertEquals(67, listening.lastSurah(Reciter.YASSER)); assertNull(listening.lastSurah(Reciter.MAHER))
        listening.resumeLast(); assertEquals(120_000, sound.at); assertEquals(67, listening.currentTrack!!.surah)
        sound.ready(500); sound.reach(498_000); listening.stop()
        listening.resumeLast(); assertEquals("not in the last seconds", 0, sound.at)
        app.prefs.recitationPosition.value = app.prefs.recitationPosition.value.replace("yasser_aldossary__92", "hazza_albalushi__231")
        assertNull("a track no longer in the list is dropped", listening.resume)
    }

    @Test fun theLockScreenShowsAndSteersTheRecitation() {
        play(2)
        val remote = listening.session!!.player
        settle()
        assertEquals("سورة " + app.library.quran!!.surah(2)!!.name, remote.mediaMetadata.title.toString())
        assertEquals("ياسر الدوسري", remote.mediaMetadata.artist.toString()); assertNotNull(remote.mediaMetadata.artworkData)
        remote.seekToNext(); settle(); assertEquals(3, listening.currentTrack!!.surah)
        remote.seekToPrevious(); settle(); remote.seekToPrevious(); settle(); assertEquals(1, listening.currentTrack!!.surah)
        assertFalse("nothing before al-Fatihah", remote.isCommandAvailable(Player.COMMAND_SEEK_TO_PREVIOUS))
        assertTrue(remote.isCommandAvailable(Player.COMMAND_SEEK_TO_NEXT))
        assertFalse("nothing else can be put in", remote.isCommandAvailable(Player.COMMAND_SET_MEDIA_ITEM))
        sound.ready(100)
        remote.seekTo(30_000); assertEquals(30.0, listening.position, 0.0)
        remote.pause(); assertEquals(PlayState.PAUSED, state)
        remote.play(); assertTrue(playing)
    }

    @Test fun theServiceHoldsTheSessionAndShowsANotification() {
        play(2)
        assertEquals(PlaybackService::class.java.name, shadowOf(app).nextStartedService.component!!.className)
        val service = Robolectric.buildService(PlaybackService::class.java).create()
        assertEquals(listOf(listening.session), service.get().sessions)
        val notices = shadowOf(app.getSystemService(NotificationManager::class.java))
        await { while (notices.allNotifications.isEmpty()) kotlinx.coroutines.delay(20) }
        assertEquals("recitation.v1", notices.allNotifications.single().channelId)
        service.destroy()
    }

    @Test fun theRealPlayerCanBeMade() {
        app.library.quran
        val real = com.saudux.waqar.audio.Listening(app, app.prefs, app.library)
        real.makePlayer().release()
    }

    // Downloads

    @Test fun aDownloadIsCheckedKeptPlayedAndDeleted() {
        val downloads = listening.downloads
        val track = track(108)
        downloads.connect = { Answer(it, ByteArrayInputStream(recording(108))) }
        downloads.start(track); assertTrue(track.id in downloads.running)
        await { while (downloads.running.isNotEmpty()) kotlinx.coroutines.delay(5) }
        assertTrue(track.id in downloads.savedIds); assertFalse(downloads.failed)
        listening.play(track)
        assertEquals("the saved copy plays", "file", sound.item!!.localConfiguration!!.uri.scheme)
        downloads.delete(track); assertNull(downloads.file(track)); assertFalse(track.id in downloads.savedIds)
    }

    @Test fun aBrokenDownloadIsReportedAndLeavesNothing() {
        val downloads = listening.downloads
        val answers = listOf<(URL) -> HttpURLConnection>(
            { throw IOException("no network") },
            { Answer(it, ByteArrayInputStream(recording(108)), code = 302) },
            { Answer(it, ByteArrayInputStream(recording(108).copyOf(5_000))) },
        )
        for (answer in answers) {
            downloads.connect = answer
            downloads.start(track(108))
            await { while (downloads.running.isNotEmpty()) kotlinx.coroutines.delay(5) }
            assertTrue(downloads.failed); assertTrue(downloads.savedIds.isEmpty()); assertNull(downloads.file(track(108)))
            downloads.failed = false
        }
    }

    @Test fun aDownloadCanBeCancelled() {
        val downloads = listening.downloads
        val release = CountDownLatch(1)
        downloads.connect = { url ->
            Answer(url, object : InputStream() {
                override fun read(): Int = error("read in blocks")
                override fun read(b: ByteArray, off: Int, len: Int): Int { release.await(); return len }
            })
        }
        downloads.start(track(108)); downloads.start(track(109))
        downloads.cancel(track(108)); release.countDown()
        downloads.connect = { Answer(it, ByteArrayInputStream(recording(109))) }
        await { while (downloads.running.isNotEmpty()) kotlinx.coroutines.delay(5) }
        assertEquals("the one that waited goes on", setOf(track(109).id), downloads.savedIds); assertFalse(downloads.failed)
        downloads.delete(track(109))
    }

    // Screens

    @Test fun homePictureAndItsWaysIn() {
        shot("listening-home-first") { ListeningHome() }
        compose.onNodeWithText("سورة الفاتحة").assertIsDisplayed()
        compose.onNodeWithText("استمع").performClick()
        assertEquals(track(1), listening.currentTrack)
        play(67, seconds = 500, at = 200_000)
        again("listening-home-playing")
        compose.onNodeWithText("سورة الملك · 3:20 من 8:20").assertIsDisplayed()
        compose.onNodeWithText("إيقاف مؤقت").performClick(); assertEquals(PlayState.PAUSED, state)
        compose.onNodeWithText("تابع الاستماع").assertIsDisplayed()
        // The reciter at the side comes to the middle first; the pages behind the buttons then open in that voice.
        compose.onNodeWithContentDescription("محمد صديق المنشاوي").performClick(); compose.waitForIdle()
        assertEquals(track(67), listening.currentTrack); compose.onNodeWithText("استمع").assertIsDisplayed(); again("listening-home-next")
        compose.onNodeWithText("التنزيلات").performClick()
        assertEquals(Screen.Recitations(downloaded = true), router.stack(router.tab).last()); assertEquals("muhammad_alminshawi", app.prefs.reciter.value)
        compose.onNodeWithText("استمع").performClick(); assertEquals("muhammad_alminshawi", listening.currentTrack!!.reciter)
    }

    @Test fun homePictureOlive() { play(67, seconds = 500, at = 200_000); shot("listening-home-olive", Look.OLIVE) { ListeningHome() } }

    @Test fun recitersPictureAndChoice() {
        play(18, Reciter.BADR)
        shot("listening-reciters") { RecitersScreen() }
        compose.onNodeWithContentDescription("تشغيل ماهر المعيقلي").performClick()
        assertEquals(track(1, Reciter.MAHER), listening.currentTrack); assertEquals("maher_almuaiqly", app.prefs.reciter.value)
        compose.onNodeWithText("علي جابر").performClick()
        assertEquals("ali_jaber", app.prefs.reciter.value); assertEquals(Screen.Recitations(), router.stack(router.tab).last())
    }

    @Test fun indexPictures() {
        app.prefs.lastPlayed.value = "yasser_aldossary:18"
        shot("listening-index") { RecitationsScreen(false) }
        play(2, seconds = 7000, at = 900_000)
        compose.onNode(hasScrollToIndexAction()).performScrollToIndex(2)
        again("listening-index-compact")
        compose.onNodeWithText("جزء عمّ").performClick()
        compose.onNode(hasScrollToIndexAction()).performScrollToIndex(0)
        again("listening-index-amma")
        compose.onNodeWithContentDescription("ماهر المعيقلي، رواية حفص عن عاصم · 114 سورة متاحة").performClick()
        again("listening-index-maher")
        assertEquals("maher_almuaiqly", app.prefs.reciter.value)
    }

    @Test fun indexPictureCharcoalWithADownload() {
        val downloads = listening.downloads
        downloads.connect = { Answer(it, ByteArrayInputStream(recording(1))) }
        downloads.start(track(1))
        await { while (downloads.running.isNotEmpty()) kotlinx.coroutines.delay(5) }
        downloads.running[track(2).id] = 0.4f
        shot("listening-index-charcoal", Look.CHARCOAL) { RecitationsScreen(false) }
        compose.onNodeWithText("المنزّلة").performClick()
        again("listening-index-downloaded")
        compose.onNodeWithContentDescription(app.library.quran!!.surah(1)!!.title + " منزّلة، اضغط للحذف").performClick()
        compose.onNodeWithText("حذف التنزيل").performClick()
        compose.onNodeWithText("لم تنزّل سورًا لهذا القارئ بعد. اضغط ↓ بجانب أي سورة.").assertIsDisplayed()
    }

    @Test fun searchFindsByNameAndNumber() {
        shot("listening-index-search") { RecitationsScreen(false) }
        compose.onNode(hasSetTextAction()).performTextInput("الانعام")
        compose.onNodeWithText(app.library.quran!!.surah(6)!!.title).assertIsDisplayed()
        again("listening-index-search")
        compose.onNodeWithContentDescription("إضافة ${app.library.quran!!.surah(6)!!.title} إلى المفضلة").performClick()
        assertEquals(listOf(6), listening.favorites)
        compose.onNode(hasSetTextAction()).performTextInput("ء")
        compose.onNodeWithText("لا توجد سورة بهذا الاسم.").assertIsDisplayed()
    }

    @Test fun aFailedDownloadSaysSo() {
        shot("listening-download-failed") { RecitationsScreen(false) }
        listening.downloads.failed = true
        compose.onNodeWithText("تعذّر التنزيل").assertIsDisplayed()
        captureScreenRoboImage("build/shots/listening-download-failed.png")
        compose.onNodeWithText("حسنًا").performClick(); assertFalse(listening.downloads.failed)
    }

    @Test fun favoritesPictures() {
        shot("listening-favorites-empty") { FavoriteRecitationsScreen() }
        listOf(18, 67, 36).forEach(listening::toggleFavorite)
        assertEquals("18,67,36", app.prefs.favoriteRecitations.value)
        again("listening-favorites")
        val title = app.library.quran!!.surah(67)!!.title
        compose.onNodeWithContentDescription("تشغيل $title").performClick(); assertEquals(track(67), listening.currentTrack)
        compose.onNodeWithContentDescription("إزالة $title من المفضلة").performClick(); assertEquals(listOf(18, 36), listening.favorites)
    }

    @Test fun playerPictureFollowsTheVerses() {
        play(67, seconds = 500)
        val starts = app.library.timings.of(track(67), 30)!!.starts
        sound.reach(starts[4] + 500L)
        shot("listening-player-verses") { FullPlayer() }
        sound.reach(starts[12] + 500L); compose.mainClock.advanceTimeBy(1_000)
        again("listening-player-verses-later")
        compose.onNodeWithContentDescription("تقديم ٥ ثوانٍ").performClick(); assertEquals(starts[12] + 5_500L, sound.at)
        compose.onNodeWithContentDescription("السورة التالية").performClick(); assertEquals(68, listening.currentTrack!!.surah)
        compose.onNodeWithContentDescription("تكرار السورة").performClick(); assertTrue(listening.repeatOne)
        compose.onNodeWithContentDescription("مؤقت الإيقاف").performClick(); assertEquals(SleepTimer.FIFTEEN, listening.sleep)
        listening.repeatOne = false
    }

    @Test fun playerPictureWithoutTimings() {
        play(60, Reciter.MAHER, seconds = 400, at = 65_000)
        listening.chooseSleep(SleepTimer.THIRTY)
        shot("listening-player-opening") { FullPlayer() }
        sound.fail()
        again("listening-player-failed")
        compose.onNodeWithContentDescription("إعادة المحاولة").performClick(); assertTrue(playing)
    }

    @Test fun theBarOpensThePlayerFromAnyTab() {
        play(18, Reciter.MINSHAWI, seconds = 900, at = 30_000)
        shot("listening-bar") { WaqarRoot(router) }
        compose.onNodeWithText("محمد صديق المنشاوي").performClick()
        assertEquals(WaqarTab.QURAN, router.tab); assertEquals(Screen.Recitations(openPlayer = true), router.stack(WaqarTab.QURAN).last()); assertTrue(router.showsPlayer)
        compose.waitForIdle()
        compose.onNodeWithContentDescription("السورة التالية").assertIsDisplayed()
        captureScreenRoboImage("build/shots/listening-player-sheet.png")
        router.showsPlayer = false; compose.waitForIdle()
        compose.onAllNodesWithText("محمد صديق المنشاوي").onFirst()
        router.openPlayer()
        assertTrue("again on the same page", router.showsPlayer); assertEquals(1, router.stack(WaqarTab.QURAN).size)
        router.showsPlayer = false; compose.waitForIdle()
        compose.onNodeWithContentDescription("إيقاف التلاوة").performClick()
        assertNull(listening.currentTrack)
    }

    @Test fun barPictureDarkAndFailed() {
        play(18, Reciter.MINSHAWI); sound.fail()
        shot("listening-bar-failed", Look.CHARCOAL) { Column { WaqarRoot(router) } }
    }

    @Test fun largeTextIndex() = largeText("index") { RecitationsScreen(false) }
    @Test fun largeTextPlayer() = largeText("player") { FullPlayer() }
    @Test fun largeTextHome() = largeText("home") { ListeningHome() }

    private fun largeText(name: String, content: @Composable () -> Unit) {
        play(67, seconds = 500, at = 60_000)
        shot("listening-large-$name") {
            CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, fontScale = 1.6f), content = content)
        }
    }
}
