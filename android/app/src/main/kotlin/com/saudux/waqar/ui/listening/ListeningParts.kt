package com.saudux.waqar.ui.listening

import android.graphics.Bitmap
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.GenericShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.audio.Listening
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.SurahInfo
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.Library
import com.saudux.waqar.data.ReciterPhotos
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.rememberAssetImage

/** The gold of the dark cards and the player, the same in every look. */
internal val playerGold = hex(0xD9B56E)
internal val onPlayerGold = hex(0x1A1407)

/** Letters only, without harakat and Quranic marks: «الأَنۡعَامِ» is «الأنعام». */
internal fun plainArabic(text: String): String = buildString {
    for (c in text.replace("\u0627\u0653", "\u0622")) when (c) {
        in '\u064B'..'\u065F', '\u0670', in '\u06D6'..'\u06ED', '\u0640' -> Unit
        '\u0671' -> append('ا')
        else -> append(c)
    }
}.replace(Regex("بإ(?= |$)"), "بأ")

/** For looking a name up: however its hamza, its «ة» and its «ى» are typed, «الانعام» finds «الأنعام». */
internal fun searchable(text: String): String = buildString {
    for (c in plainArabic(text).trim().lowercase()) append(when (c) { 'أ', 'إ', 'آ' -> 'ا'; 'ة' -> 'ه'; 'ى' -> 'ي'; else -> c })
}

/** «الملك», or «Al-Mulk» in another language. The file has the names after «سورة», so «سبإ» is «سبأ» when it stands alone. */
internal val SurahInfo.plainName: String get() = if (Words.isArabic) plainArabic(name).let { if (it.endsWith('إ')) it.dropLast(1) + 'أ' else it } else shownName

/** «الملك» */
internal fun Library.plainSurahName(number: Int): String = quran?.surah(number)?.plainName.orEmpty()

/** «سورة الملك» */
internal fun Library.surahLabel(number: Int): String = plainSurahName(number).let { if (it.isEmpty()) tr("السورة {}", number) else tr("سورة {}", it) }

/** The title as the mushaf writes it; for the mushaf font. */
internal fun Library.surahTitle(number: Int): String = quran?.surah(number)?.title ?: tr("السورة {}", number)

internal val SurahInfo.ayahCountText get() = "$ayahCount ${Arabic.unit(ayahCount, "آية", "آيات")}"

/** The chosen reciter, or the first one when that choice is not in the verified list any more. */
internal fun Library.chosenReciter(key: String): Reciter? =
    Reciter.entries.filter { audio.surahs(it).isNotEmpty() }.let { listed -> listed.firstOrNull { it.key == key } ?: listed.firstOrNull() }

/** Al-Fatihah for every reciter in the list today. */
internal fun Library.firstSurah(reciter: Reciter): Int = audio.surahs(reciter).firstOrNull() ?: 1

/** 305.7 seconds → "5:05". */
internal fun clock(seconds: Double): String = seconds.toInt().let { "${it / 60}:${(it % 60).toString().padStart(2, '0')}" }

/** D243: the panel's photo once it is on the phone, else the owner's in the app, else a plain square. */
@Composable
internal fun reciterImage(key: String): ImageBitmap {
    val context = LocalContext.current
    val file = ReciterPhotos.panelFile(context, key)
    if (file == null && Reciter.OWN.any { it.key == key }) return rememberAssetImage(Listening.photoAsset(key))
    return remember(key, file?.path) {
        ReciterPhotos.bitmap(context, key)?.asImageBitmap()
            ?: Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888).apply { eraseColor(0xFFD9D2C3.toInt()) }.asImageBitmap()
    }
}

/** The owner's photo of a reciter in a rounded square (D35). */
@Composable
fun ReciterPhoto(key: String, size: Dp, modifier: Modifier = Modifier, shape: Shape = RoundedCornerShape(size / 4)) =
    Image(reciterImage(key), null, modifier.size(size).clip(shape), contentScale = ContentScale.Crop)

internal fun playIcon(playing: Boolean): ImageVector = if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow

/** A surah number in the eight-sided frame of the mushaf index. */
@Composable
internal fun SurahNumber(number: Int) = Box(Modifier.size(30.dp).background(Horizon.goldSoft, octagon).clearAndSetSemantics {}, Alignment.Center) {
    Text("$number", style = Type.caption2.bold().copy(fontSize = 11.sp), color = Horizon.goldInk)
}

private val octagon = GenericShape { size, _ ->
    val c = size.minDimension * 0.3f
    moveTo(c, 0f); lineTo(size.width - c, 0f); lineTo(size.width, c); lineTo(size.width, size.height - c)
    lineTo(size.width - c, size.height); lineTo(c, size.height); lineTo(0f, size.height - c); lineTo(0f, c)
    close()
}
