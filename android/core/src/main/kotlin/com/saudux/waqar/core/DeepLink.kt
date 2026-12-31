package com.saudux.waqar.core

import java.net.URI
import java.time.LocalDate

/** The five tabs (D23). Prayer times live on Home. */
enum class WaqarTab(val id: String, private val arabic: String) {
    HOME("home", "الرئيسية"),
    QURAN("quran", "القرآن"),
    ADHKAR("adhkar", "الأذكار"),
    QIBLA("qibla", "القبلة"),
    MORE("more", "المزيد");

    val title get() = tr(arabic)
}

/**
 * Routes of the `waqar://` scheme, used by widgets, notices and outside links, and the dhikr links of
 * waqarapp.com (D230). Foreign schemes and other web addresses give null; a malformed `waqar://` link opens
 * a plain tab, never a guessed page.
 */
sealed interface DeepLink {
    val tab: WaqarTab
    val url: String

    data class Tab(override val tab: WaqarTab) : DeepLink { override val url get() = "waqar://${tab.id}" }
    data object QuranResume : DeepLink { override val tab get() = WaqarTab.QURAN; override val url get() = "waqar://quran/resume" }
    data class QuranPage(val page: Int) : DeepLink { override val tab get() = WaqarTab.QURAN; override val url get() = "waqar://quran/page/$page" }
    data object PrayerTimes : DeepLink { override val tab get() = WaqarTab.MORE; override val url get() = "waqar://prayer/times" }
    /** The dua the widget showed on that local day. */
    data class DailyDua(val day: String) : DeepLink { override val tab get() = WaqarTab.HOME; override val url get() = "waqar://dua/$day" }
    /** «اسم اليوم» (D268), for the name of the day's widget; Home while the names are hidden. */
    data object NameOfDay : DeepLink { override val tab get() = WaqarTab.HOME; override val url get() = "waqar://name" }
    /** «حديث اليوم» (D293), for its widget; Home while the hadiths are hidden. */
    data object HadithOfDay : DeepLink { override val tab get() = WaqarTab.HOME; override val url get() = "waqar://hadith" }
    data class Adhkar(val section: TimedAdhkar) : DeepLink { override val tab get() = WaqarTab.ADHKAR; override val url get() = "waqar://adhkar/${section.id}" }
    /** `https://waqarapp.com/d/<id>`, a dhikr someone shared (D230). An id the app does not know opens the adhkar tab. */
    data class Dhikr(val id: String) : DeepLink { override val tab get() = WaqarTab.ADHKAR; override val url get() = DhikrLinks.url(id) }

    companion object {
        private const val MAX_LENGTH = 256
        private val pageNumber = Regex("[1-9][0-9]{0,2}")
        private val dayKey = Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}")

        fun parse(link: String): DeepLink? {
            DhikrLinks.parse(link)?.let { return Dhikr(it) }
            if (!link.substringBefore(':').equals("waqar", ignoreCase = true) || ':' !in link) return null
            val home = Tab(WaqarTab.HOME)
            if (link.length > MAX_LENGTH) return home
            val uri = runCatching { URI(link) }.getOrNull() ?: return home
            if (uri.rawUserInfo != null || uri.port != -1) return home
            val parts = uri.path.orEmpty().split('/').filter { it.isNotEmpty() }
            return when (uri.host?.lowercase()) {
                "quran" -> when {
                    parts == listOf("resume") -> QuranResume
                    parts.size == 2 && parts[0] == "page" && pageNumber.matches(parts[1]) && parts[1].toInt() <= 604 -> QuranPage(parts[1].toInt())
                    else -> Tab(WaqarTab.QURAN)
                }
                "adhkar" -> TimedAdhkar.entries.firstOrNull { parts == listOf(it.id) }?.let(::Adhkar) ?: Tab(WaqarTab.ADHKAR)
                "prayer" -> if (parts == listOf("times")) PrayerTimes else home
                "dua" -> parts.singleOrNull()?.takeIf { dayKey.matches(it) && runCatching { LocalDate.parse(it) }.isSuccess }?.let(::DailyDua) ?: home
                "name" -> if (parts.isEmpty()) NameOfDay else home
                "hadith" -> if (parts.isEmpty()) HadithOfDay else home
                "qibla" -> Tab(WaqarTab.QIBLA)
                "more" -> Tab(WaqarTab.MORE)
                else -> home
            }
        }
    }
}
