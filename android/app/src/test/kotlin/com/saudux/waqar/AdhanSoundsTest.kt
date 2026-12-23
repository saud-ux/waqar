package com.saudux.waqar

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Looper
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.core.content.FileProvider
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.AdhanSounds
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.notify.AdhanSound
import com.saudux.waqar.notify.NoticeChannel
import com.saudux.waqar.notify.NoticeReceiver
import com.saudux.waqar.ui.prayer.PrayerSoundScreen
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.Implementation
import org.robolectric.annotation.Implements

/** D242: muezzins from the panel join the app's own sounds, each with its own channel; without the key nothing changes. */
@Config(shadows = [AdhanPathFileProvider::class])
class AdhanSoundsTest : Shots() {
    private val session get() = app.session
    private val channels get() = app.getSystemService(NotificationManager::class.java)
    private val alarms get() = shadowOf(app.getSystemService(AlarmManager::class.java))

    private var rows: String? = null
    private var recording: ByteArray? = wav(4_000)
    private val asked = mutableListOf<String>()

    @Before fun serve() {
        app.prefs.lockNotice.value = false
        app.prefs.ramadanNotice.value = false
        RemoteConfig.fetch = { _, _ -> rows?.encodeToByteArray() }
        AdhanSounds.fetch = { url, key ->
            assertNull("a public file: no key", key)
            asked += url
            recording
        }
    }

    private fun publish(sounds: String) {
        rows = """[{"key":"adhan_sounds","value":$sounds}]"""
        await { RemoteConfig.refresh(app, "test-key", force = true) }
    }

    private val haram = """{"id":"m-k3x9","name":"أذان الحرم","seconds":27.4,"file":"m-k3x9-5f2c1a.wav"}"""
    private val file get() = File(app.filesDir, "AdhanSounds/m-k3x9-5f2c1a.wav")
    private val channelId = "adhan.remote.m-k3x9-5f2c1a"
    private fun ids() = AdhanSounds.list.map { it.id }
    private fun adhanChannels(): Set<String?> = alarms.scheduledAlarms.map { shadowOf(it.operation).savedIntent }
        .filter { it.getStringExtra(NoticeReceiver.KIND) == NoticeKind.ADHAN.id }.map { it.getStringExtra(NoticeReceiver.CHANNEL) }.toSet()

    @Test fun withoutTheKeyTheSoundsAreTheAppsOwn() {
        rows = "[]"
        await { RemoteConfig.refresh(app, "test-key", force = true) }
        assertEquals(listOf("first", "second", "system"), ids())
        assertEquals(AdhanSound.FIRST, session.adhanSound.builtIn)
        assertTrue("nothing to download", asked.isEmpty())
        assertTrue(channels.notificationChannels.none { it.id.startsWith(NoticeChannel.REMOTE_PREFIX) })
    }

    @Test fun aNewMuezzinIsDownloadedOnceAndHasItsOwnChannel() {
        publish("""[$haram,{"id":"first"},{"id":"second","hidden":true}]""")
        assertEquals(listOf("m-k3x9", "first", "system"), ids())
        assertTrue(file.exists())
        assertEquals(listOf(AdhanSounds.FILE_URL + "m-k3x9-5f2c1a.wav"), asked)
        val channel = channels.getNotificationChannel(channelId)
        assertEquals(tr("الأذان ({})", "أذان الحرم"), channel.name)
        assertEquals("content://com.saudux.waqar.shared/adhan/m-k3x9-5f2c1a.wav", channel.sound.toString())
        assertEquals(NotificationManager.IMPORTANCE_HIGH, channel.importance)
        publish("""[$haram,{"id":"first"},{"id":"second","hidden":true}]""")
        assertEquals("a file on the phone is not downloaded again", 1, asked.size)

        session.readPermissions()
        session.chooseAdhanSound("m-k3x9")
        assertEquals("m-k3x9", app.prefs.adhanSound.value)
        assertEquals("أذان الحرم", session.adhanSound.title)
        assertEquals(27.4, session.adhanSound.seconds, 0.0)
        assertTrue(session.adhanSound.hasClip)
        assertEquals(channelId, NoticeChannel.idOf(NoticeKind.ADHAN, Prayer.ASR, session.adhanSound))
        assertEquals(NoticeChannel.BEFORE_FAJR.id, NoticeChannel.idOf(NoticeKind.BEFORE_PRAYER, Prayer.FAJR, session.adhanSound))
        assertEquals(NoticeChannel.REMINDERS.id, NoticeChannel.idOf(NoticeKind.IQAMA, Prayer.ASR, session.adhanSound))
        await { session.replanNow() }
        assertEquals(setOf(channelId), adhanChannels())
    }

    @Test fun aRemovedMuezzinLeavesThePhoneAndTheAdhanPlaysTheFirstSound() {
        publish("[$haram]")
        session.readPermissions()
        session.chooseAdhanSound("m-k3x9")
        publish("[]")
        assertEquals(listOf("first", "second", "system"), ids())
        assertFalse("its file is deleted", file.exists())
        assertNull("and its channel", channels.getNotificationChannel(channelId))
        assertEquals(AdhanSound.FIRST, session.adhanSound.builtIn)
        assertEquals("the choice itself is kept", "m-k3x9", app.prefs.adhanSound.value)
        await { session.replanNow() }
        assertEquals(setOf(NoticeChannel.ADHAN_FIRST.id), adhanChannels())
        publish("[$haram]")
        assertEquals("back on the list: the choice plays again", "m-k3x9", session.adhanSound.id)
    }

    @Test fun onlyAWholeWaveFileIsKept() {
        for (bad in listOf(null, "<html>not found</html>".encodeToByteArray(), wav(AdhanSounds.MAX_BYTES / 2 + 10))) {
            recording = bad
            publish("[$haram]")
            assertEquals(listOf("first", "second", "system"), ids())
            assertFalse(file.exists())
            assertTrue(File(app.filesDir, "AdhanSounds").listFiles().orEmpty().isEmpty())
        }
        recording = wav(4_000)
        publish("[$haram]")
        assertEquals("shown once its file is on the phone", "m-k3x9", ids().first())
    }

    @Test fun aHiddenChoiceWaitsAsTheFirstSound() {
        session.chooseAdhanSound(AdhanSound.SECOND)
        publish("""[{"id":"second","hidden":true}]""")
        assertEquals(listOf("first", "system"), ids())
        assertEquals("first", session.adhanSound.id)
        assertEquals("second", app.prefs.adhanSound.value)
        publish("""[{"id":"system","name":"تنبيه"},{"id":"second"}]""")
        assertEquals(listOf("system", "second", "first"), ids())
        assertEquals("second", session.adhanSound.id)
        assertEquals("تنبيه", AdhanSounds.list.first().title)
    }

    @Test fun aNoticeForARemovedChannelComesWithTheFirstAdhan() {
        shadowOf(app).grantPermissions(Manifest.permission.POST_NOTIFICATIONS)
        session.readPermissions()
        assertTrue(NoticeKind.ADHAN in session.enabledKinds)
        channels.cancelAll()
        val notices = shadowOf(channels)
        app.sendBroadcast(
            Intent(app, NoticeReceiver::class.java).setAction("waqar.test.adhan")
                .putExtra(NoticeReceiver.TITLE, "حان وقت صلاة العصر").putExtra(NoticeReceiver.KIND, NoticeKind.ADHAN.id)
                .putExtra(NoticeReceiver.TIME, System.currentTimeMillis()).putExtra(NoticeReceiver.UNTIL, System.currentTimeMillis() + 60_000)
                .putExtra(NoticeReceiver.CHANNEL, "adhan.remote.gone"),
        )
        repeat(500) { if (notices.allNotifications.isEmpty()) { shadowOf(Looper.getMainLooper()).idle(); Thread.sleep(10) } }
        assertEquals(NoticeChannel.ADHAN_FIRST.id, notices.allNotifications.single().channelId)
    }

    @Test fun theSoundPageChangesWhileItIsOpen() {
        compose.mainClock.autoAdvance = false
        shot("prayer-sound-panel") { PrayerSoundScreen() }
        fun dots(name: String) = compose.onAllNodesWithContentDescription(name).fetchSemanticsNodes().size
        assertEquals(0, dots("أذان الحرم"))
        publish("[$haram]")
        compose.mainClock.advanceTimeBy(1_000)
        assertEquals("the new sound is listed without leaving the page", 1, dots("أذان الحرم"))
        again("prayer-sound-panel-live")
        publish("[]")
        compose.mainClock.advanceTimeBy(1_000)
        assertEquals(0, dots("أذان الحرم"))
    }

    /** One channel of 16-bit samples at 22050 Hz, as the panel makes them. */
    private fun wav(samples: Int): ByteArray {
        val data = ByteBuffer.allocate(samples * 2).order(ByteOrder.LITTLE_ENDIAN).apply { repeat(samples) { putShort(((it % 50) * 400).toShort()) } }.array()
        val head = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        head.put("RIFF".toByteArray()).putInt(36 + data.size).put("WAVE".toByteArray())
        head.put("fmt ".toByteArray()).putInt(16).putShort(1).putShort(1).putInt(22050).putInt(44100).putShort(2).putShort(16)
        head.put("data".toByteArray()).putInt(data.size)
        return ByteArrayOutputStream().apply { write(head.array()); write(data) }.toByteArray()
    }
}

/** As AnyPathFileProvider in ShareTest: Android's own provider refuses every file on Windows. */
@Implements(FileProvider::class)
class AdhanPathFileProvider {
    companion object {
        @JvmStatic @Implementation
        fun getUriForFile(context: Context, authority: String, file: File): Uri {
            check(file.parentFile == File(context.filesDir, "AdhanSounds"))
            return Uri.parse("content://$authority/adhan/${file.name}")
        }
    }
}
