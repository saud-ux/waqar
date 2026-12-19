package com.saudux.waqar

import android.app.AlarmManager
import android.app.NotificationManager
import android.widget.ImageView
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.IqamaRule
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.notify.AdhanSound
import com.saudux.waqar.notify.NoticeChannel
import com.saudux.waqar.ui.CountdownText
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.PrimaryButton
import com.saudux.waqar.ui.ProgressRing
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.SecondaryButton
import com.saudux.waqar.ui.StatusBadge
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.WaqarTheme
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.horizonCard
import java.time.Instant
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.Shadows.shadowOf

class FoundationTest : Shots() {
    @Test fun bundledContentOpensOnAndroid() {
        assertEquals(30, app.library.quran!!.juzStarts.size)
        assertEquals(286, app.library.quran!!.surahVerses(2).size)
        assertTrue(app.library.quran!!.search("الله").isNotEmpty())
        assertEquals(684, com.saudux.waqar.core.Reciter.entries.sumOf { app.library.audio.surahs(it).size })
        assertTrue(app.library.adhkar.entries.isNotEmpty())
    }

    @Test fun riyadhHasTimesAndTheWidgetsKnowThem() {
        val session = app.session
        assertEquals(3, session.days.size); assertEquals("الرياض", session.city); assertNotNull(session.upcoming)
        val snapshot = WidgetSnapshot.parse(app.prefs.widgetSnapshot.value)!!
        assertEquals(3, snapshot.days.size); assertEquals(42, snapshot.quranPage); assertEquals(7, snapshot.dailyTexts.size)
    }

    @Test fun remindersBecomeAlarmsOnceAndCarryTheChosenSound() {
        val session = app.session
        session.readPermissions()
        assertEquals(NoticeKind.afterFirstGrant, session.enabledKinds)
        session.setIqamaRule(Prayer.ASR, IqamaRule.MinutesAfterAdhan(20))
        session.chooseAdhanSound(AdhanSound.SECOND)
        val alarms = shadowOf(app.getSystemService(AlarmManager::class.java))
        repeat(2) { await { session.replanNow() } }
        val plan = session.plannedNotices()
        assertEquals(plan.map { it.date.toEpochMilli() }.sorted(), alarms.scheduledAlarms.map { it.triggerAtMs }.sorted())
        assertTrue(plan.any { it.kind == NoticeKind.IQAMA })
        assertEquals(NoticeChannel.ADHAN_SECOND, NoticeChannel.of(NoticeKind.ADHAN, Prayer.ASR, AdhanSound.SECOND))
        assertEquals(NoticeChannel.BEFORE_FAJR, NoticeChannel.of(NoticeKind.BEFORE_PRAYER, Prayer.FAJR, AdhanSound.SYSTEM))
        val channels = app.getSystemService(NotificationManager::class.java)
        assertTrue(channels.getNotificationChannel(NoticeChannel.ADHAN_FIRST.id).sound.toString().endsWith("raw/waqar_adhan"))
        for (kind in session.enabledKinds) session.toggleNotice(kind)
        await { session.replanNow() }
        assertEquals(0, alarms.scheduledAlarms.size)
        session.readPermissions()
        assertTrue("turning everything off is remembered", session.enabledKinds.isEmpty())
    }

    @Test fun linksAndTheQuranTabOpenTheRightPage() {
        router.quranHome = { Screen.Reader(42, VerseKey(2, 255), isTabHome = true) }
        router.select(WaqarTab.QURAN); assertEquals(listOf(router.quranHome()), router.stack(WaqarTab.QURAN).toList())
        router.open(DeepLink.parse("waqar://quran/page/604")!!, null)
        assertEquals(listOf(Screen.Reader(604)), router.stack(WaqarTab.QURAN).toList())
        router.open(DeepLink.parse("waqar://prayer/times")!!, null)
        assertEquals(WaqarTab.MORE, router.tab); assertTrue(router.back()); assertTrue(!router.back())
    }

    @Test fun rootPicture() = shot("foundation-root") { WaqarRoot(router) }

    @Test fun aClosedPageOpensFresh() {
        compose.setContent { WaqarTheme { WaqarRoot(router) } }
        fun query() = compose.onNode(hasSetTextAction())
        compose.runOnIdle { router.open(WaqarTab.QURAN, Screen.QuranSearch) }
        query().performTextInput("الرحمن"); query().assertTextContains("الرحمن")
        compose.runOnIdle { router.push(Screen.QuranIndex) }
        compose.runOnIdle { router.back() }
        query().assertTextContains("الرحمن")
        compose.runOnIdle { router.back() }
        compose.runOnIdle { router.push(Screen.QuranSearch) }
        compose.onAllNodes(hasSetTextAction() and hasText("الرحمن", substring = true)).assertCountEquals(0)
    }

    @Test fun iconPicture() = shot("foundation-icon") {
        AndroidView({ ImageView(it).apply { setImageDrawable(it.getDrawable(R.mipmap.ic_launcher)) } }, Modifier.padding(60.dp).size(240.dp))
    }

    @Test fun typePicture() = type("foundation-type", Look.LIGHT)
    @Test fun typePictureOlive() = type("foundation-type-olive", Look.OLIVE)

    private fun type(name: String, look: Look) = shot(name, look) {
        val session = app.session
        Column(Modifier.padding(16.dp).fillMaxWidth().horizonCard().padding(18.dp), Arrangement.spacedBy(12.dp)) {
            Text("القرآن الكريم", style = Type.largeTitle.bold(), color = Horizon.ink)
            Text("قراءة واستماع لكتاب الله", style = Type.subheadline, color = Horizon.muted)
            Text(Arabic.time(session.today!!.time(Prayer.MAGHRIB), session.zone), style = Type.body, color = Horizon.ink)
            CountdownText(Instant.now().plusSeconds(5_145), Type.time(40), Horizon.accent)
            Text(QuranStore.displayText(app.library.quran!!.verse(VerseKey(2, 255))!!.uthmani), Modifier.fillMaxWidth(),
                style = Type.mushaf(23).copy(lineHeight = 44.sp, textAlign = TextAlign.Justify), color = Horizon.ink)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                PrimaryButton("حفظ") {}; SecondaryButton("إلغاء") {}; StatusBadge("قريبًا")
                ProgressRing(0.3, Modifier.size(44.dp)) { Text("30%", style = Type.caption2) }
            }
        }
    }
}
