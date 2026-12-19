package com.saudux.waqar.ui.listening

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.rounded.BookmarkBorder
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.VerticalAlignBottom
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.waqar
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/** «التلاوات» on the Quran tab (D41): where listening stopped, four ways in, and a verse about the Quran. */
@Composable
fun ListeningHome() = Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
    ResumeCard()
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Tile("فهرس السور", Icons.AutoMirrored.Rounded.FormatListBulleted, Screen.Recitations())
            Tile("قائمة القراء", Icons.Rounded.Headphones, Screen.Reciters)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Tile("المفضلة", Icons.Rounded.BookmarkBorder, Screen.FavoriteRecitations)
            Tile("التنزيلات", Icons.Rounded.VerticalAlignBottom, Screen.Recitations(downloaded = true))
        }
    }
    VerseCard()
}

@Composable
private fun ResumeCard() {
    val app = LocalContext.current.waqar
    val listening = app.listening
    val saved = listening.resume
    val live = saved != null && saved.trackID == listening.currentTrack?.id
    val position = if (live) listening.position else saved?.position ?: 0.0
    val duration = if (live) listening.duration else saved?.duration ?: 0.0
    val playing = live && listening.isPlaying
    val chosen = app.library.chosenReciter(app.prefs.reciter.value)
    val first = chosen?.let(app.library::firstSurah) ?: 1
    val title = if (saved == null) "ابدأ الاستماع" else "متابعة الاستماع"
    // «سورة الملك · ياسر الدوسري», or the chosen reciter's first surah before any listening.
    val subtitle = if (saved == null) app.library.surahLabel(first) + " · " + chosen?.arabicName.orEmpty()
        else app.library.surahLabel(saved.surah) + " · " + Reciter.of(saved.reciterKey)?.arabicName.orEmpty()
    val shape = RoundedCornerShape(20.dp)
    Row(
        Modifier.fillMaxWidth().shadow(3.dp, shape, spotColor = hex(0x3C321E).copy(alpha = 0.3f)).background(Horizon.card, shape).border(1.dp, Horizon.track, shape).padding(12.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        RecitationCover(Modifier.size(58.dp))
        Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
            Text(title, style = Type.subheadline.bold(), color = Horizon.ink)
            Text(subtitle, style = Type.caption, color = Horizon.muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
            if (duration > 0) Row(Modifier.padding(top = 4.dp).clearAndSetSemantics {}, Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
                Text(clock(position), style = Type.time(10), color = Horizon.muted)
                Box(Modifier.weight(1f).height(3.dp).background(Horizon.track, CircleShape)) {
                    Box(Modifier.fillMaxWidth((position / duration).toFloat().coerceIn(0.02f, 1f)).fillMaxHeight().background(Horizon.accent, CircleShape))
                }
                Text(clock(duration), style = Type.time(10), color = Horizon.muted)
            }
        }
        IconButton(
            {
                if (live) listening.togglePause()
                else if (saved != null) listening.resumeLast()
                else chosen?.let { app.library.audio.track(it, first) }?.let { listening.play(it) }
            },
            Modifier.size(48.dp).semantics { stateDescription = subtitle },
        ) {
            Box(Modifier.size(42.dp).background(Horizon.soft, CircleShape).padding(6.dp).background(Horizon.accent, CircleShape), Alignment.Center) {
                Icon(playIcon(playing), if (playing) "إيقاف مؤقت" else title, Modifier.size(20.dp), tint = Horizon.onAccent)
            }
        }
    }
}

@Composable
private fun RowScope.Tile(title: String, icon: ImageVector, screen: Screen) {
    val router = LocalRouter.current
    Column(
        Modifier.weight(1f).heightIn(min = 74.dp).clip(RoundedCornerShape(16.dp)).background(Horizon.goldSoft)
            .clickable(role = Role.Button) { router.push(screen) }.padding(vertical = 10.dp, horizontal = 6.dp),
        Arrangement.spacedBy(7.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
    ) {
        Icon(icon, null, Modifier.size(22.dp), tint = Horizon.ink)
        Text(title, style = Type.subheadline.bold(), color = Horizon.ink, textAlign = TextAlign.Center)
    }
}

/** Al-Isra 17:9, about the Quran itself, from the bundled official text. */
@Composable
private fun VerseCard() {
    val library = LocalContext.current.waqar.library
    val verse = library.quran?.verse(VerseKey(17, 9)) ?: return
    val top = Horizon.goldSoft.copy(alpha = 0.7f)
    val soft = Horizon.soft
    val track = Horizon.track
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).drawBehind {
            drawRect(Brush.verticalGradient(listOf(top, soft)))
            drawPath(hills(30.dp.toPx(), 0f), track)
            drawPath(hills(18.dp.toPx(), 0.5f), soft.copy(alpha = 0.9f))
        }.semantics(mergeDescendants = true) {}.padding(start = 16.dp, end = 16.dp, top = 14.dp, bottom = 26.dp),
        Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally,
    ) {
        Text(QuranStore.displayText(verse.uthmani), Modifier.semantics { contentDescription = verse.imlaei }, style = Type.mushaf(19).copy(lineHeight = 38.sp), color = Horizon.ink, textAlign = TextAlign.Center)
        Text("سورة " + library.plainSurahName(17) + " · آية 9", style = Type.caption, color = Horizon.muted)
    }
}

/** Soft hills along the foot of the card, [height] tall. */
private fun DrawScope.hills(height: Float, phase: Float) = Path().apply {
    val w = size.width
    fun y(part: Float) = size.height - height + height * part
    moveTo(0f, y(0.55f - phase * 0.2f))
    cubicTo(w * 0.15f, y(0.1f), w * 0.3f, y(0.7f), w * 0.5f, y(0.4f + phase * 0.2f))
    cubicTo(w * 0.7f, y(0.1f), w * 0.85f, y(0.5f), w, y(0.3f))
    lineTo(w, size.height); lineTo(0f, size.height)
    close()
}

/** The card's cover: deep green with a gold eight-point star, drawn for this app. */
@Composable
private fun RecitationCover(modifier: Modifier) {
    val shape = RoundedCornerShape(12.dp)
    Spacer(
        modifier.shadow(4.dp, shape).clip(shape).drawBehind {
            drawRect(Brush.linearGradient(listOf(hex(0x2F6E58), hex(0x1E4B3E))))
            val side = size.minDimension
            val gold = hex(0xE3C88C)
            fun star(r: Float) = Path().apply {
                for (i in 0 until 16) {
                    val angle = i * PI / 8 - PI / 2
                    val radius = if (i % 2 == 0) r else r * 0.62f
                    val x = center.x + radius * cos(angle).toFloat()
                    val y = center.y + radius * sin(angle).toFloat()
                    if (i == 0) moveTo(x, y) else lineTo(x, y)
                }
                close()
            }
            val inset = side * 0.08f
            drawRoundRect(gold.copy(alpha = 0.6f), Offset(inset, inset), Size(side - inset * 2, side - inset * 2), CornerRadius(side * 0.1f), Stroke(1.dp.toPx()))
            drawPath(star(side * 0.36f), gold, style = Stroke(1.3.dp.toPx()))
            drawPath(star(side * 0.23f), gold.copy(alpha = 0.3f))
            drawPath(star(side * 0.23f), gold, style = Stroke(1.dp.toPx()))
            drawCircle(hex(0xF1DCA8), side * 0.04f)
        },
    )
}
