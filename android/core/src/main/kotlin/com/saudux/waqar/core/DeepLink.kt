package com.saudux.waqar.core

import java.net.URI
import java.time.LocalDate

/** The five tabs (D23). Prayer times live on Home. */
enum class WaqarTab(val id: String, val title: String) {
    HOME("home", "الرئيسية"),
    QURAN("quran", "القرآن"),
    ADHKAR("adhkar", "الأذكار"),
    QIBLA("qibla", "القبلة"),
    MORE("more", "المزيد"),
}

/**
 * Routes of the `waqar://` scheme, used by widgets, notices and outside links. Foreign schemes give
 * null; a malformed `waqar://` link opens a plain tab, never a guessed page.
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
    data class Adhkar(val section: TimedAdhkar) : DeepLink { override val tab get() = WaqarTab.ADHKAR; override val url get() = "waqar://adhkar/${section.id}" }

    companion object {
        private const val MAX_LENGTH = 256
        private val pageNumber = Regex("[1-9][0-9]{0,2}")
        private val dayKey = Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}")

        fun parse(link: String): DeepLink? {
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
                "qibla" -> Tab(WaqarTab.QIBLA)
                "more" -> Tab(WaqarTab.MORE)
                else -> home
            }
        }
    }
}
