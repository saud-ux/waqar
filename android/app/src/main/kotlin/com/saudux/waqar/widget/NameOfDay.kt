package com.saudux.waqar.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Typeface
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.NamesStore
import com.saudux.waqar.data.PanelFiles
import com.saudux.waqar.ui.listening.plainName
import com.saudux.waqar.ui.names.nameFace
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.ZoneId

/** D268: what «اسم اليوم» shows: today's name in its own face over its own photo, and the shortest of its verses. */
internal class NameOfDay(val name: String, val latin: String?, val verse: String?, val place: String?, val tint: Int, val photo: Bitmap?, val face: Typeface, val size: Float) {
    companion object {
        private var memo: Pair<List<Any?>, NameOfDay>? = null

        /** Null while the names are hidden; the widget then has the verse of the day. */
        @Synchronized fun of(context: Context, snapshot: WidgetSnapshot?, now: Instant): NameOfDay? {
            val names = context.waqar.library.names ?: return null
            val name = names.ofDay(now, snapshot?.zone ?: ZoneId.systemDefault())
            val quran = context.waqar.library.quran
            // The owner's photo once a page of the app has downloaded it; the app's own until then.
            val owners = name.image?.let { PanelFiles.file(context, it) }?.takeIf { it.isFile }
            val key = listOf(name, owners?.path, nameFace, NamesStore.panel.nameSize, quran != null, tr("اسم اليوم"))
            memo?.let { (at, kept) -> if (at == key) return kept }
            val verse = name.shortestVerse { quran?.verse(it.key)?.uthmani?.length }
            val photo = owners?.let { BitmapFactory.decodeFile(it.path) } ?: name.photo.ifEmpty { null }?.let {
                runCatching { context.assets.open("Names/$it.webp").use(BitmapFactory::decodeStream) }.getOrNull()
            }
            return NameOfDay(
                name.name, if (Words.language.isRtl) null else NamesStore.latin(name), verse?.let { quran?.verse(it.key)?.uthmani }, verse?.let { v -> quran?.surah(v.surah)?.let { "${it.plainName} ${v.ayah}" } },
                rgb(name.tintRgb.toInt()), photo, nameFace.typeface(context), NamesStore.panel.nameSize,
            ).also { memo = key to it }
        }
    }
}
