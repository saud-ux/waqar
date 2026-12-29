package com.saudux.waqar.widget

import android.content.Context
import androidx.compose.runtime.snapshots.Snapshot
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.RecitersPanel
import com.saudux.waqar.core.WidgetDailyText
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.listening.plainArabic
import com.saudux.waqar.ui.listening.plainName
import com.saudux.waqar.ui.qibla.QiblaMath
import com.saudux.waqar.waqar
import java.time.Instant

/**
 * What a few widgets show beyond the snapshot (D238): the adhkar widget's own count and the recitation. D260: the
 * Qibla's bearing from true north for «القبلة» in a saved look, from the place the prayer times use; null without one.
 */
data class WidgetExtras(val adhkarCount: String = "", val listening: WidgetListening? = null, val qibla: Double? = null) {
    companion object {
        /** Read in the widget's composition, so a change of these draws the widget again. */
        fun read(context: Context, kind: WidgetKind): WidgetExtras {
            val app = context.waqar
            return when (kind) {
                WidgetKind.ADHKAR_COUNT, WidgetKind.ADHKAR_COUNT_MEDIUM -> WidgetExtras(adhkarCount = app.prefs.widgetAdhkarCount.value)
                WidgetKind.LISTENING, WidgetKind.LISTENING_SMALL -> WidgetExtras(listening = WidgetListening.of(context))
                WidgetKind.QIBLA -> WidgetExtras(qibla = app.session.place?.point?.let(QiblaMath::bearing))
                else -> WidgetExtras()
            }
        }
    }
}

// D275: surah names in a widget's own face, without the mushaf's marks. Only names: the ayat and the duas stay as they are.
internal val WidgetSnapshot.plainSurah: String? get() = quranSurah?.let(::plainArabic)
internal val WidgetDailyText.plainVerseReference: String get() = plainArabic(verseReference)
internal val WidgetDailyText.plainDuaReference: String get() = plainArabic(duaReference)

/** The recitation the listening widgets show: the one loaded, else the last one, else the chosen reciter's Al-Kahf. */
data class WidgetListening(
    val reciter: String, val reciterName: String, val surah: Int, val surahName: String,
    val playing: Boolean, val started: Boolean, val position: Double, val duration: Double,
    val favorites: List<Pair<Int, String>>, val measuredAt: Long, val endsAt: Instant?,
) {
    val fraction: Float get() = if (duration > 0) (position / duration).toFloat().coerceIn(0f, 1f) else 0f
    val remaining: Long get() = (duration - position).toLong().coerceAtLeast(0)

    companion object {
        /** The five of the approved design, with the short names under their photos. */
        val RECITERS = listOf("yasser_aldossary", "maher_almuaiqly", "badr_alturki", "ali_jaber", "muhammad_alminshawi")
        val SHORT_NAMES = mapOf(
            "yasser_aldossary" to "ياسر", "maher_almuaiqly" to "ماهر", "badr_alturki" to "بدر", "ali_jaber" to "علي جابر", "muhammad_alminshawi" to "المنشاوي",
        )
        /** D243: the five of the design, or the first five in the panel's order when the panel changed the list. */
        val shownReciters: List<String>
            get() = if (RecitersPanel.now().isOwn) RECITERS else Reciter.entries.map { it.key }.take(RECITERS.size)

        /** The panel's name as written, else the design's short name, else the full name. */
        fun shortName(key: String): String =
            Reciter.of(key)?.panelName ?: SHORT_NAMES[key]?.let { tr(it) } ?: Reciter.of(key)?.title.orEmpty()

        /** Al-Kahf, Ya-Sin and Al-Mulk when fewer favourites are kept. */
        val DEFAULT_FAVORITES = listOf(18, 36, 67)

        val EMPTY = WidgetListening("yasser_aldossary", "", 18, "", false, false, 0.0, 0.0, emptyList(), 0, null)

        fun of(context: Context): WidgetListening {
            val app = context.waqar
            val listening = app.listening
            val track = listening.currentTrack
            val saved = listening.resume
            val reciter = track?.reciter ?: saved?.reciterKey ?: app.prefs.reciter.value
            val surah = track?.surah ?: saved?.surah ?: DEFAULT_FAVORITES.first()
            val playing = listening.isPlaying
            // The position moves twice a second: it is read, never followed.
            val (position, duration) = Snapshot.withoutReadObservation {
                if (track != null) listening.position to listening.duration else (saved?.position ?: 0.0) to (saved?.duration ?: 0.0)
            }
            val quran = app.library.quran
            fun name(n: Int) = quran?.surah(n)?.plainName ?: "$n"
            val now = System.currentTimeMillis()
            val left = (duration - position).coerceAtLeast(0.0)
            return WidgetListening(
                reciter, Reciter.of(reciter)?.title.orEmpty(), surah, name(surah), playing, track != null || saved != null, position, duration,
                (listening.favorites + DEFAULT_FAVORITES).distinct().take(3).map { it to name(it) }, now,
                if (playing && duration > 0) Instant.ofEpochMilli(now + (left * 1000).toLong()) else null,
            )
        }
    }
}
