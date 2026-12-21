package com.saudux.waqar

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.DhikrMessage
import com.saudux.waqar.core.MessageChoices
import com.saudux.waqar.core.ShareContent
import com.saudux.waqar.core.ShareItem
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.adhkar.AdhkarScreen
import com.saudux.waqar.ui.adhkar.DhikrShareContent
import com.saudux.waqar.ui.adhkar.DhikrTextPage
import com.saudux.waqar.ui.adhkar.DhikrToShare
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** D230: «شارك الذكر» (design 51 «ب»), «خصّص الكلام» (design 52 way 3) and the dhikr links. */
class DhikrShareTest : Shots() {
    private fun share(id: String, section: AdhkarSection = AdhkarSection.MORNING): DhikrToShare {
        val item = app.library.adhkar.released(section, true).first { it.id == id }
        return DhikrToShare(
            id, DhikrMessage.words(item, section, app.library.quran)!!, item.repeatCount, section.title, DhikrMessage.sourceLine(item),
            ShareContent.item(item, section, app.library.quran!!),
        )
    }

    @Composable
    private fun Sheet(share: DhikrToShare, page: Int = 0, onCard: (ShareItem) -> Unit = {}) =
        Box(Modifier.fillMaxSize().background(Horizon.muted), Alignment.BottomCenter) {
            Column(Modifier.background(Horizon.page, RoundedCornerShape(topStart = 32.dp, topEnd = 32.dp))) {
                DhikrShareContent(share, onClose = {}, onCustomiseText = {}, onCustomiseCard = onCard, pager = remember { PagerState(page) { 2 } })
            }
        }

    @Test fun theSheetShowsTheWordsFirstThenTheCard() {
        val h86 = share("MORNING_H86")
        shot("dhikr-share-text") { Sheet(h86) }
        compose.onNodeWithText("كلام").assertIsDisplayed()
        compose.onNodeWithText("خصّص الكلام").assertIsDisplayed()
        compose.onNodeWithText("شارك الكلام").assertIsDisplayed()
        compose.onNodeWithText("https://waqarapp.com/d/MORNING_H86", substring = true).assertIsDisplayed()
    }

    @Test fun theSheetInTheDarkWithALongDhikr() {
        shot("dhikr-share-text-dark", Look.CHARCOAL) { Sheet(share("MORNING_H75")) }
        compose.onNodeWithText("شارك الكلام").assertIsDisplayed()
    }

    @Test fun theCardSlideOpensTheCardsPageWithThisDhikr() {
        val h86 = share("MORNING_H86")
        var opened: ShareItem? = null
        shot("dhikr-share-card") { Sheet(h86, page = 1) { opened = it } }
        compose.onNodeWithText("بطاقة وقار").assertIsDisplayed()
        compose.onNodeWithText("شارك البطاقة").assertIsDisplayed()
        compose.onNodeWithText("خصّص البطاقة").performClick()
        assertEquals("MORNING_H86", opened!!.id)
    }

    @Test fun theCardSlideInTheDark() = shot("dhikr-share-card-dark", Look.CHARCOAL) { Sheet(share("MORNING_H86"), page = 1) }

    @Test fun theWordsPageBuildsTheMessageFromTheChoicesAndKeepsThem() {
        app.prefs.dhikrMessage.value = ""
        val h91 = share("MORNING_H91")
        shot("dhikr-text-page") { DhikrTextPage(h91) {} }
        compose.onNodeWithText("وش يكون في الرسالة").assertIsDisplayed()
        compose.onNodeWithText("100 مرة · أذكار الصباح").assertIsDisplayed()
        compose.onNodeWithText("التشكيل").performClick()
        compose.onNodeWithText("اسم الورد").performClick()
        compose.onNodeWithText("المصدر").performClick()
        compose.onNodeWithText("تذكير لي ولك").performClick()
        compose.onNodeWithText("🌿").performClick()
        compose.waitForIdle()
        compose.onNodeWithText("🌿 سبحان الله وبحمده 🌿").assertIsDisplayed()
        compose.onNodeWithText("100 مرة").assertIsDisplayed()
        compose.onNodeWithText("من حصن المسلم").assertIsDisplayed()
        compose.onNodeWithText("الرابط والعدّاد").performClick()
        compose.onNodeWithText("بدون الرابط ما يوصله العدّاد، ولا يفتح الذكر").assertIsDisplayed()
        again("dhikr-text-page-chosen")
        val kept = MessageChoices.parse(app.prefs.dhikrMessage.value)
        assertEquals(MessageChoices(tashkeel = false, section = false, source = true, link = false, note = "تذكير لي ولك", decoration = "🌿"), kept)
        assertEquals("تذكير لي ولك\n\n🌿 سبحان الله وبحمده 🌿\n\n100 مرة\n\nمن حصن المسلم", h91.message(kept).text)
        compose.onNodeWithText("✎ اكتب سطرك").performClick()
        compose.waitForIdle()
        assertTrue(MessageChoices.parse(app.prefs.dhikrMessage.value).ownNote)
        again("dhikr-text-page-own-line")
        app.prefs.dhikrMessage.value = ""
    }

    @Test fun theWordsPageInTheDark() {
        app.prefs.dhikrMessage.value = MessageChoices(source = true, note = "لا تنساني من دعائك", decoration = "✦").toJson()
        shot("dhikr-text-page-dark", Look.CHARCOAL) { DhikrTextPage(share("MORNING_H75")) {} }
        // A long dhikr scrolls inside the preview, so its last lines are there but below the fold.
        compose.onNodeWithText("من حصن المسلم").assertExists()
        app.prefs.dhikrMessage.value = ""
    }

    @Test fun aDhikrLinkOpensThatDhikrInItsOwnList() {
        val link = DeepLink.parse("https://waqarapp.com/d/EVENING_H91")!!
        router.open(link, null)
        assertEquals(WaqarTab.ADHKAR, router.tab)
        shot("dhikr-link-opened") { AdhkarScreen() }
        assertNull(router.adhkarDhikr)
        compose.onNodeWithText("وصلك هذا الذكر").assertIsDisplayed()
        assertEquals("EVENING_H91", router.adhkarShareItem!!.id)
        // Then «مشاركة» opens the sheet, and «خصّص البطاقة» opens the cards page on this tab, so back comes here.
        router.showsDhikrShare = true
        compose.waitForIdle()
        compose.onNodeWithText("شارك الذكر").assertIsDisplayed()
        router.showsDhikrShare = false
        // An after-prayer dhikr picks a prayer it is said after.
        router.open(DeepLink.parse("https://waqarapp.com/d/AFTER_PRAYER_H73")!!, null)
        compose.waitForIdle()
        assertEquals("AFTER_PRAYER_H73", router.adhkarShareItem!!.id)
        again("dhikr-link-after-fajr")
        // A dhikr this phone does not have leaves the page as it was.
        router.open(DeepLink.Dhikr("MORNING_H999"), null)
        compose.waitForIdle()
        assertEquals("AFTER_PRAYER_H73", router.adhkarShareItem!!.id)
        assertFalse(router.stack(WaqarTab.ADHKAR).any { it is Screen.Share })
    }

    @Test fun customisingTheCardOpensTheCardsPageOverTheDhikr() {
        val item = share("MORNING_H86").card!!
        router.open(WaqarTab.ADHKAR)
        router.push(Screen.Share(ShareKind.DHIKR, item))
        assertEquals(listOf(Screen.Share(ShareKind.DHIKR, item)), router.stack(WaqarTab.ADHKAR).toList())
        assertTrue(router.back())
        assertEquals(WaqarTab.ADHKAR, router.tab)
    }
}
