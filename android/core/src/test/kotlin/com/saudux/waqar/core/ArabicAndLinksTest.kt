package com.saudux.waqar.core

import java.time.Instant
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** The iPhone PresentationTests and the deep link part of WidgetDataTests. */
class ArabicAndLinksTest {
    private fun check(vararg pairs: Pair<String, String>) = pairs.forEach { (actual, expected) -> assertEquals(expected, actual) }

    @Test fun digitsAndPercent() = check(
        Arabic.westernDigits("٢٨٪") to "28%", Arabic.westernDigits("٤:٥٠ ص") to "4:50 ص", Arabic.westernDigits("—") to "—",
        Arabic.westernDigits("٠١٢٣٤٥٦٧٨٩") to "0123456789",
        Arabic.percent(0.28) to "28%", Arabic.percent(0.0) to "0%", Arabic.percent(1.7) to "100%", Arabic.percent(Double.NaN) to "0%",
    )

    @Test fun khatmaProgressNeverExaggerates() = check(
        Arabic.progressPercent(0.0) to "0%", Arabic.progressPercent(1.0 / 604) to "أقل من 1%", Arabic.progressPercent(6.0 / 604) to "أقل من 1%",
        Arabic.progressPercent(7.0 / 604) to "1%", Arabic.progressPercent(302.0 / 604) to "50%", Arabic.progressPercent(603.0 / 604) to "99%",
        Arabic.progressPercent(1.0) to "100%", Arabic.progressPercent(Double.NaN) to "0%",
    )

    @Test fun countdown() = check(
        Arabic.countdownClock(1514) to "25:14", Arabic.countdownClock(5114) to "1:25:14", Arabic.countdownClock(36_000) to "10:00:00",
        Arabic.countdownClock(3599) to "59:59", Arabic.countdownClock(5) to "0:05", Arabic.countdownClock(-3) to "0:00",
    )

    @Test fun countedNouns() = check(
        Arabic.pages(1) to "صفحة واحدة", Arabic.pages(2) to "صفحتان", Arabic.pages(3) to "3 صفحات", Arabic.pages(10) to "10 صفحات",
        Arabic.pages(11) to "11 صفحة", Arabic.pages(100) to "100 صفحة", Arabic.pages(604) to "604 صفحات", Arabic.pages(0) to "0 صفحة",
        Arabic.ayahs(7) to "7 آيات", Arabic.ayahs(110) to "110 آيات", Arabic.ayahs(286) to "286 آية", Arabic.ayahs(6236) to "6236 آية",
        Arabic.ayahs(1) to "آية واحدة", Arabic.ayahs(2) to "آيتان",
    )

    @Test fun relativeTimes() = check(
        Arabic.relativeTime(8100) to "بعد ساعتين و15 دقيقة", Arabic.relativeTime(-(3 * 3600L + 5 * 60 + 59)) to "منذ 3 ساعات و5 دقائق",
        Arabic.relativeTime(3600) to "بعد ساعة", Arabic.relativeTime(3660) to "بعد ساعة ودقيقة", Arabic.relativeTime(-3720) to "منذ ساعة ودقيقتين",
        Arabic.relativeTime(11 * 3600L) to "بعد 11 ساعة", Arabic.relativeTime(-(18 * 3600L + 40 * 60)) to "منذ 18 ساعة و40 دقيقة",
        Arabic.relativeTime(600) to "بعد 10 دقائق", Arabic.relativeTime(59) to "بعد أقل من دقيقة", Arabic.relativeTime(0) to "بعد أقل من دقيقة",
        Arabic.relativeTime(-30) to "منذ أقل من دقيقة",
    )

    @Test fun clockTimesUseTheLocationsZone() {
        val at = Instant.parse("2026-10-26T11:55:00Z")
        val riyadh = ZoneId.of("Asia/Riyadh")
        check(Arabic.time(at, riyadh) to "2:55 م", Arabic.time(at, ZoneId.of("Asia/Tokyo")) to "8:55 م", Arabic.clock(at, riyadh) to "2:55",
            Arabic.time(Instant.parse("2026-10-25T21:05:00Z"), riyadh) to "12:05 ص", Arabic.time(Instant.parse("2026-10-26T09:10:00Z"), riyadh) to "12:10 م")
    }

    @Test fun links() {
        fun tab(t: WaqarTab) = DeepLink.Tab(t)
        val links = listOf(DeepLink.QuranPage(77), DeepLink.QuranResume, DeepLink.PrayerTimes, DeepLink.DailyDua("2026-11-06"), DeepLink.NameOfDay, DeepLink.HadithOfDay) +
            WaqarTab.entries.map(::tab) + TimedAdhkar.entries.map { DeepLink.Adhkar(it) }
        links.forEach { assertEquals(it, DeepLink.parse(it.url)) }
        val expected = mapOf(
            "waqar://quran/page/1" to DeepLink.QuranPage(1), "waqar://quran/page/604" to DeepLink.QuranPage(604), "WAQAR://Quran" to tab(WaqarTab.QURAN),
            "waqar://prayer" to tab(WaqarTab.HOME), "waqar://unknown" to tab(WaqarTab.HOME), "waqar:" to tab(WaqarTab.HOME),
            "waqar://adhkar/noon" to tab(WaqarTab.ADHKAR), "waqar://adhkar/evening/extra" to tab(WaqarTab.ADHKAR),
            "waqar://user:pass@quran/page/5" to tab(WaqarTab.HOME), "waqar://quran:8080/page/5" to tab(WaqarTab.HOME),
            "waqar://" + "a".repeat(400) to tab(WaqarTab.HOME), "waqar://evil.example.com/quran/page/5" to tab(WaqarTab.HOME),
        ) + listOf("page/0", "page/605", "page/-1", "page/abc", "page/012", "page/1e3", "page/50/extra", "page/%D9%A5%D9%A0",
            "page/99999999999999999999", "../../etc").associate { "waqar://quran/$it" to tab(WaqarTab.QURAN) } +
            listOf("not-a-date", "2026-00-06", "2026-11-00", "2026-11-06/other").associate { "waqar://dua/$it" to tab(WaqarTab.HOME) }
        expected.forEach { (link, target) -> assertEquals(target, DeepLink.parse(link), link) }
        assertEquals(WaqarTab.MORE, DeepLink.PrayerTimes.tab); assertEquals(WaqarTab.HOME, DeepLink.DailyDua("2026-11-06").tab)
        listOf("https://quran", "https://waqar/quran/page/5", "javascript:alert(1)", "mailto:quran@example.org", "waqar").forEach { assertNull(DeepLink.parse(it), it) }
    }
}
