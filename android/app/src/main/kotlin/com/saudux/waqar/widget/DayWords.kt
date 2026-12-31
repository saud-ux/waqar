package com.saudux.waqar.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.ZoneId

/**
 * D293: what «آية اليوم» and «حديث اليوم» stand on, the photo of their card on Home in the app's look, and the hadith's words.
 * [hadith] is null for the verse, and while the hadiths are hidden: the widget then has the verse of the day.
 */
internal class DayWords(val hadith: String?, val photo: Bitmap?) {
    companion object {
        /** The last few photos: a widget is drawn light and dark, and twice for each. */
        private val photos = LinkedHashMap<String, Bitmap?>()

        @Synchronized private fun photo(context: Context, name: String): Bitmap? {
            if (name !in photos && photos.size >= 4) photos.remove(photos.keys.first())
            return photos.getOrPut(name) { runCatching { context.assets.open("Zad/$name.webp").use(BitmapFactory::decodeStream) }.getOrNull() }
        }

        fun of(context: Context, kind: WidgetKind, snapshot: WidgetSnapshot?, now: Instant, dark: Boolean, olive: Boolean): DayWords {
            val hadith = if (kind == WidgetKind.HADITH_DAY) context.waqar.library.hadiths?.ofDay(now, snapshot?.zone ?: ZoneId.systemDefault()) else null
            val look = if (olive) "olive" else if (dark) "dark" else "light"
            return DayWords(hadith?.quote, photo(context, "zad_${look}_${if (hadith != null) "hadith" else "verse"}"))
        }
    }
}
