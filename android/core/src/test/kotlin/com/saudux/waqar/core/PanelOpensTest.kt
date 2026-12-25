package com.saudux.waqar.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.serialization.json.Json

/** D243: where a panel item opens, the panel's files, the announcement's `opens` and the new switches. */
class PanelOpensTest {
    private fun json(text: String) = Json.parseToJsonElement(text)

    @Test fun opensKnowsTheAppsPlacesPagesAndSafeLinks() {
        assertEquals(PanelOpens.Place(PanelPlace.QURAN), PanelOpens.parse("quran"))
        assertEquals(PanelOpens.Place(PanelPlace.ADHAN_SOUND), PanelOpens.parse(" adhan_sound "))
        for (place in PanelPlace.entries) assertEquals(PanelOpens.Place(place), PanelOpens.parse(place.id))
        assertEquals(PanelOpens.Page("eid-2027"), PanelOpens.parse("page:eid-2027"))
        assertEquals(PanelOpens.Link("https://waqarapp.com/eid?x=1"), PanelOpens.parse("https://waqarapp.com/eid?x=1"))
        for (bad in listOf(null, "", "none", "mars", "QURAN", "page:", "page:Eid", "page:a b", "http://waqarapp.com", "javascript:alert(1)",
            "https://", "https://a b.com", "https://x.com/" + "a".repeat(500))) {
            assertEquals(PanelOpens.None, PanelOpens.parse(bad), bad.toString())
        }
        assertEquals(PanelOpens.None, PanelOpens.of(json("7")))
        assertEquals(PanelOpens.None, PanelOpens.of(null))
        assertEquals(PanelOpens.Place(PanelPlace.UMRAH), PanelOpens.of(json("\"umrah\"")))
    }

    /** The wallet cards are the iPhone's alone: on Android the panel's `wallet_cards` is an unknown place, so no tap. */
    @Test fun walletCardsIsNotAPlaceHere() {
        assertEquals(PanelOpens.None, PanelOpens.parse("wallet_cards"))
        assertEquals(PanelOpens.None, PanelOpens.of(json("\"wallet_cards\"")))
        assertFalse(AppConfig.parse("[]")!!.canOpen(PanelOpens.parse("wallet_cards")))
        assertTrue(PanelPlace.entries.none { it.id == "wallet_cards" })
        assertFalse("wallet_cards" in PanelMore.OWN)
        assertFalse("wallet_cards" in PanelFeatures.NAMES)
    }

    @Test fun panelFilePathsAndImages() {
        assertTrue(PanelFile.isPath("home/eid-2027.webp"))
        assertTrue(PanelFile.isPath("a.jpg"))
        for (bad in listOf(null, "", "../x.jpg", "a/../b.png", "a b.jpg", "صورة.jpg", "a?.jpg", "x".repeat(121))) assertFalse(PanelFile.isPath(bad), bad.toString())
        assertEquals("https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/panel-files/home/a.png", PanelFile.url("home/a.png"))
        assertEquals("home~a.png", PanelFile.storedName("home/a.png"))

        val jpeg = byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte()) + ByteArray(20)
        val png = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47) + ByteArray(20)
        val webp = "RIFF".toByteArray() + ByteArray(4) + "WEBP".toByteArray() + ByteArray(8)
        for (good in listOf(jpeg, png, webp)) assertTrue(PanelFile.isImage(good))
        assertFalse(PanelFile.isImage("<html>not a picture</html>".toByteArray()))
        assertFalse(PanelFile.isImage(ByteArray(4)))
        assertFalse(PanelFile.isImage(jpeg + ByteArray(PanelFile.MAX_IMAGE_BYTES)), "over 5 MB")
    }

    @Test fun theAnnouncementsOpensIsReadOnlyWhenThere() {
        assertNull(PanelAnnouncement.parse(null))
        assertNull(PanelAnnouncement.parse(json("""{"id":"a","active":true,"title":"t","link":"https://waqarapp.com"}""")))
        assertEquals(PanelOpens.Page("eid"), PanelAnnouncement.parse(json("""{"id":"a","active":true,"title":"t","opens":"page:eid","link":"https://x.com"}""")))
        assertEquals(PanelOpens.None, PanelAnnouncement.parse(json("""{"id":"a","opens":"mars"}""")), "there, but unknown: no button")
    }

    @Test fun newSwitchesAreOnUnlessFalse() {
        assertEquals(emptySet(), PanelFeatures.parse(null))
        assertEquals(emptySet(), PanelFeatures.parse(json("[false]")))
        assertEquals(
            setOf(PanelFeatures.UMRAH, PanelFeatures.RECITATIONS),
            PanelFeatures.parse(json("""{"umrah":false,"recitations":false,"feedback":true,"ramadan":"false","mars":false,"verse_share":false}""")),
        )
    }

    @Test fun newSwitchesCoverTheD240Ones() {
        fun config(features: String) = AppConfig.parse("""[{"key":"features","value":$features}]""")!!
        val plain = config("{}")
        for (name in AppConfig.FEATURES + PanelFeatures.NAMES) assertTrue(plain.allows(name), name)
        val noSharing = config("""{"share_cards":false}""")
        assertFalse(noSharing.allows(AppConfig.VERSE_SHARE))
        assertFalse(noSharing.allows(AppConfig.MORE_SHARE_CARDS))
        assertTrue(noSharing.allows(AppConfig.RAMADAN_HOME_CARD))
        assertFalse(config("""{"ramadan":false}""").allows(AppConfig.RAMADAN_HOME_CARD))
        assertFalse(config("""{"verse_share":false}""").allows(AppConfig.VERSE_SHARE), "the D240 name keeps working")
        assertTrue(config("""{"verse_share":false}""").allows(AppConfig.MORE_SHARE_CARDS))
    }

    @Test fun aTapThatWouldOpenNothingShowsNoButton() {
        val config = AppConfig.parse(
            """[{"key":"features","value":{"umrah":false}},{"key":"pages","value":[{"id":"eid","title":"t"},{"id":"off","title":"t","hidden":true}]}]""",
        )!!
        assertTrue(config.canOpen(PanelOpens.Page("eid")))
        assertFalse(config.canOpen(PanelOpens.Page("off")))
        assertFalse(config.canOpen(PanelOpens.Page("mars")))
        assertFalse(config.canOpen(PanelOpens.Place(PanelPlace.UMRAH)))
        assertTrue(config.canOpen(PanelOpens.Place(PanelPlace.QIBLA)))
        assertTrue(config.canOpen(PanelOpens.Link("https://waqarapp.com")))
        assertFalse(config.canOpen(PanelOpens.None))
        assertFalse(config.canOpen(null))
    }
}
