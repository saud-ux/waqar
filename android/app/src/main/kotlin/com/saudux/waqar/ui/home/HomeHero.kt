package com.saudux.waqar.ui.home

import androidx.compose.runtime.key
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.SizeTransform
import android.graphics.BitmapFactory
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.NearMe
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.PanelNumbers
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.PrayerMoment
import com.saudux.waqar.core.PrayerTimeline
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.FirstLocationMoment
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.PlaceStatus
import com.saudux.waqar.data.RemoteHomePhotos
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.inArabic
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.rememberAssetImage
import java.time.Duration
import java.time.Instant

/** The hero below the status bar. The prayer times card covers its last 38 dp. */
internal val HERO_HEIGHT = 348.dp
/** The photo ends here, just under the top of the prayer times card. */
private val PHOTO_LIFT = 34.dp
/** The scene is at least this much taller than the hero, so it runs behind any status bar. */
private val BLEED = 70.dp
/** An entered prayer is named this long before the next one takes its place (D71); the panel can change it (D267). */
private val ENTERED_FOR get() = Duration.ofMinutes(PanelNumbers.of(PanelNumbers.Number.ENTERED_MINUTES).toLong())

/** City and date in the corner, the logo, the next prayer and its countdown, all on the photo's sky. */
@Composable
internal fun Hero(session: WaqarSession, days: List<PrayerDay>, now: () -> Instant, at: Instant, statusBar: Dp) =
    Box(Modifier.fillMaxWidth().height(HERO_HEIGHT + statusBar)) {
        HeroScene(SkyPhase.of(PrayerTimeline.next(days, at), at), statusBar)
        // D252: the first place ever is found while the logo draws itself on ivory, over the photo. With the
        // animations off, Home itself at once: no logo moment and no fade.
        val reduced = rememberReducedMotion() || !PanelSettings.shows(PanelLook.Part.HOME_FIRST_LOGO)
        val moment = session.firstLocationMoment
        LaunchedEffect(reduced, moment) { if (reduced && moment is FirstLocationMoment.Found) session.finishFirstLocationMoment() }
        val showsLogo = moment != null && !reduced
        if (moment != null && !reduced) FirstLocationLogo(moment, statusBar + 64.dp, HERO_HEIGHT - 38.dp - 64.dp - 6.dp, session::finishFirstLocationMoment)
        val hidden by animateFloatAsState(if (showsLogo) 0f else 1f, tween(600), label = "next-prayer")
        // The sheet is ivory in every look, so the header is written in the day's ink until the sheet is half gone.
        var fading by remember(moment) { mutableStateOf(false) }
        LaunchedEffect(moment) {
            val half = moment?.let { FirstLocationScene.halfFadedMillis(it) } ?: return@LaunchedEffect
            kotlinx.coroutines.delay((half - System.currentTimeMillis()).coerceAtLeast(0))
            fading = true
        }
        val headerLook = if (showsLogo && !fading) Look.LIGHT else LocalLook.current
        // The hero has a fixed height, so its text stops growing.
        val density = LocalDensity.current
        CompositionLocalProvider(LocalDensity provides Density(density.density, density.fontScale.coerceAtMost(1.2f))) {
            Column(Modifier.padding(top = statusBar + 14.dp), Arrangement.spacedBy(8.dp)) {
                CompositionLocalProvider(LocalLook provides headerLook) { HeroHeader(session, at) }
                // The logo takes the photo's place while it searches.
                Box(Modifier.graphicsLayer { alpha = hidden }) { NextPrayer(session, days, now) }
            }
        }
    }

/**
 * A crop of the photo's clouds fills everything, and the mosque, as wide as the screen, melts into it
 * from below. The tint, the veil and the fade into the page cover the whole scene at once, so there is no seam.
 */
@Composable
private fun HeroScene(phase: SkyPhase, statusBar: Dp) {
    // D229: المسجد الحرام, the Kaaba by day in the light look and at night in the dark ones (Pexels
    // 36573970 and 34956761, free licence).
    val art = if (LocalLook.current.isDark) "WaqarHomeHeroHaramNight" to "waqar-home-hero-haram-night" else "WaqarHomeHeroHaramDay" to "waqar-home-hero-haram-day"
    val sky = rememberAssetImage("${art.first}Sky.imageset/${art.second}-sky.jpg")
    val mosque = rememberAssetImage("${art.first}.imageset/${art.second}.jpg")
    val page = Horizon.page
    val veil = HomeColors.heroVeil
    val stops = if (LocalLook.current.isDark) listOf(0f to 0.8f, 0.42f to 0.66f, 0.7f to 0.4f, 1f to 0.22f)
        else listOf(0f to 0.28f, 0.42f to 0.16f, 0.62f to 0f)
    val shade = Brush.verticalGradient(*stops.map { (place, alpha) -> place to veil.copy(alpha = alpha) }.toTypedArray())
    val owners = ownersPhoto(LocalLook.current.isDark)
    Box(Modifier.fillMaxSize().clipToBounds()) {
        Box(
            Modifier.fillMaxSize().wrapContentHeight(Alignment.Bottom, unbounded = true).fillMaxWidth()
                .height(HERO_HEIGHT + maxOf(BLEED, statusBar)).background(owners?.first ?: if (LocalLook.current.isDark) hex(0x39393A) else hex(0xA3B5D1)),
        ) {
            if (owners != null) {
                // D223: the owner's photo, placed on the feedback page, already carries its sky above it.
                Image(owners.second, null, Modifier.align(Alignment.BottomCenter).padding(bottom = PHOTO_LIFT).fillMaxWidth(), Alignment.BottomCenter, ContentScale.FillWidth)
            } else {
                Image(sky, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
                Image(
                    mosque, null,
                    Modifier.align(Alignment.BottomCenter).padding(bottom = PHOTO_LIFT).fillMaxWidth()
                        .graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }
                        .drawWithContent {
                            drawContent()
                            // The photo's own sky melts into the clouds above it: no top edge.
                            drawRect(Brush.verticalGradient(0f to Color.Transparent, 0.24f to Color.Black), blendMode = BlendMode.DstIn)
                        },
                    Alignment.BottomCenter, ContentScale.FillWidth,
                )
            }
            Box(Modifier.fillMaxSize().drawBehind {
                drawRect(phase.tint)
                drawRect(shade)
                val edge = size.height - PHOTO_LIFT.toPx()
                val fade = 34.dp.toPx()
                drawRect(Brush.verticalGradient(listOf(page.copy(alpha = 0f), page), edge - fade, edge), Offset(0f, edge - fade), Size(size.width, fade))
                drawRect(page, Offset(0f, edge))
            })
        }
    }
}

/** Decoded once per photo, so going back to Home does not read the file again. */
private val ownersPhotos = mutableMapOf<String, ImageBitmap>()

/** The owner's photo for this look (D223) and the colour of its sky, or null for the app's own. */
@Composable
private fun ownersPhoto(dark: Boolean): Pair<Color, ImageBitmap>? {
    val context = LocalContext.current
    return remember(RemoteHomePhotos.revision, dark) {
        val (photo, file) = RemoteHomePhotos.current(context, dark) ?: return@remember null
        val bitmap = ownersPhotos[file.path] ?: runCatching { BitmapFactory.decodeFile(file.path)?.asImageBitmap() }.getOrNull()
            ?.also { if (ownersPhotos.size > 2) ownersPhotos.clear(); ownersPhotos[file.path] = it } ?: return@remember null
        Color(photo.skyColor ?: 0xFFE9D4CC) to bitmap
    }
}

@Composable
private fun HeroHeader(session: WaqarSession, at: Instant) {
    val router = LocalRouter.current
    val ink = HomeColors.heroInk
    val forest = HomeColors.heroForest
    Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp), Arrangement.spacedBy(8.dp)) {
        Box(Modifier.weight(1f)) {
            Column(
                Modifier.widthIn(max = 132.dp).heightIn(min = 44.dp).clickable(
                    remember { MutableInteractionSource() }, null, onClickLabel = tr("اختيار المدينة"), role = Role.Button,
                ) { router.push(Screen.CityPicker) },
                Arrangement.spacedBy(2.dp),
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    // D237: a small radar while the place is being found; the usual arrow after, half a second
                    // after the logo has gone.
                    val radar = session.firstLocationMoment != null || (session.placeStatus == PlaceStatus.Locating && session.place == null)
                    AnimatedContent(radar, label = "city-icon", transitionSpec = {
                        if (targetState) (scaleIn(tween(300), 0.5f) + fadeIn(tween(300))) togetherWith fadeOut(tween(200))
                        else (scaleIn(spring(0.55f, Spring.StiffnessLow), 0.4f) + fadeIn(tween(300, 500))) togetherWith
                            (scaleOut(tween(300), 0.5f) + fadeOut(tween(300)))
                    }) { searching ->
                        if (searching) RadarGlyph(Modifier.size(14.dp)) else Icon(Icons.Rounded.NearMe, null, Modifier.size(13.dp), tint = ink)
                    }
                    // Nothing is said about the city until the saved one was read.
                    Text(session.city ?: if (session.cities == null) "" else tr("حدّد مدينتك"), Modifier.weight(1f, fill = false),
                        style = text(14.0, FontWeight.Bold), color = ink, maxLines = 1, overflow = TextOverflow.Ellipsis,
                        autoSize = TextAutoSize.StepBased(10.sp, 14.sp, 0.5.sp))
                    Icon(Icons.Rounded.ExpandMore, null, Modifier.size(14.dp), tint = ink)
                }
                val today = HijriCalendar.today(at, session.zone)
                // Month names are long in Latin letters, so the weekday gives way.
                val dated = PanelSettings.shows(PanelLook.Part.HOME_HIJRI)
                if (dated && Words.isArabic) Text(today.fullText, style = text(10.5), color = ink, maxLines = 2)
                else if (dated) Text("${today.day} ${today.monthYear}", style = text(10.5), color = ink, maxLines = 1, autoSize = TextAutoSize.StepBased(8.sp, 10.5.sp, 0.25.sp))
            }
        }
        if (PanelSettings.shows(PanelLook.Part.HOME_BRAND)) Column(Modifier.clearAndSetSemantics { contentDescription = "وقار" }, horizontalAlignment = Alignment.CenterHorizontally) {
            Text("وقار", style = text(24.0, FontWeight.Bold).inArabic(), color = forest)
            Text("W A Q A R", color = forest, style = TextStyle(fontFamily = FontFamily.Serif, fontSize = 7.5.sp, fontWeight = FontWeight.Bold, textDirection = TextDirection.Ltr))
        }
        Box(Modifier.weight(1f), Alignment.TopEnd) {
            if (PanelSettings.shows(PanelLook.Part.HOME_BELL)) Box(
                Modifier.size(44.dp).clip(CircleShape).background(HomeColors.bellGlass).border(1.dp, HomeColors.bellEdge, CircleShape)
                    .clickable(role = Role.Button) { router.push(Screen.NotificationSettings) }
                    .semantics { contentDescription = tr("إعدادات الإشعارات") },
                Alignment.Center,
            ) {
                BellGlyph(Modifier.size(25.dp))
                // Only while the phone does not let the app notify, which is worth a tap.
                if (!session.notificationsAllowed) Box(Modifier.align(Alignment.TopEnd).offset((-9).dp, 9.dp).size(8.dp).background(HomeColors.alert, CircleShape))
            }
        }
    }
}

/** The next prayer and the time left, or, for half an hour, the prayer whose time has just entered. */
@Composable
private fun NextPrayer(session: WaqarSession, days: List<PrayerDay>, now: () -> Instant) {
    val router = LocalRouter.current
    val at = ticking(now, 1_000, session.clock)
    val entered = PrayerTimeline.current(days, at)
    val recent = entered?.takeIf { Duration.between(it.time, at) < ENTERED_FOR }
    val next = PrayerTimeline.next(days, at)
    val forest = HomeColors.heroForest
    Box(
        Modifier.fillMaxWidth().clickable(remember { MutableInteractionSource() }, null, onClickLabel = tr("عرض مواقيت الصلاة")) { router.push(Screen.PrayerTimes) }
            .padding(horizontal = 16.dp),
        Alignment.Center,
    ) {
        if (recent != null) Row(Modifier.padding(top = 6.dp), Arrangement.spacedBy(14.dp), Alignment.Bottom) {
            PrayerName(tr("دخل وقت"), recent.prayer.title, Modifier.weight(1f, fill = false))
            Box(Modifier.padding(bottom = 6.dp).size(1.5.dp, 44.dp).background(forest.copy(alpha = 0.25f)))
            Elapsed(Duration.between(recent.time, at).seconds)
        } else Row(Modifier.padding(top = 10.dp), Arrangement.spacedBy(18.dp), Alignment.CenterVertically) {
            PrayerName(tr("الصلاة القادمة"), next?.prayer?.title ?: "—", Modifier.weight(1f, fill = false))
            Box(Modifier.size(1.5.dp, 70.dp).background(Brush.verticalGradient(listOf(forest.copy(alpha = 0f), forest.copy(alpha = 0.35f), forest.copy(alpha = 0f)))))
            TimeLeft(next, entered, at)
        }
    }
}

@Composable
private fun PrayerName(above: String, name: String, modifier: Modifier) = Column(modifier, horizontalAlignment = Alignment.CenterHorizontally) {
    Above(above)
    Text(name, Modifier.bigLine(), style = text(38.0, FontWeight.Bold), color = HomeColors.heroForest, maxLines = 1, softWrap = false,
        autoSize = TextAutoSize.StepBased(22.sp, 38.sp, 1.sp))
}

/** Compose pads a single line back to the font's own height (60 dp here); this keeps it as tall as the numbers beside it. */
@Composable
private fun Modifier.bigLine() = height(with(LocalDensity.current) { (38 * 1.22f).sp.toDp() }).wrapContentHeight(unbounded = true)

@Composable
private fun Above(word: String) = Text(word, style = text(13.0), color = HomeColors.heroInk.copy(alpha = 0.82f), maxLines = 1)

/** «MM:SS» since the prayer entered. */
@Composable
private fun Elapsed(seconds: Long) = Column(
    Modifier.clearAndSetSemantics { contentDescription = tr("منذ {} دقيقة و{} ثانية", seconds / 60, seconds % 60) },
    horizontalAlignment = Alignment.CenterHorizontally,
) {
    Above(tr("منذ"))
    Text("${two(seconds / 60)}:${two(seconds % 60)}", style = Type.time(38).tight(), color = HomeColors.heroForest, maxLines = 1)
}

/** Hours, minutes and seconds, each over its word, and a bar that fills from the previous prayer (D79). */
@Composable
private fun TimeLeft(next: PrayerMoment?, from: PrayerMoment?, at: Instant) {
    val forest = HomeColors.heroForest
    // Rounded up, so the last second shown is 00:00:01.
    val left = next?.let { (Duration.between(at, it.time).toMillis().coerceAtLeast(0) + 999) / 1000 }
    Column(
        Modifier.clearAndSetSemantics { contentDescription = if (left == null) tr("الوقت غير متاح") else tr("متبقٍّ للصلاة، {}", Arabic.relativeTime(left)) },
        Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally,
    ) {
        Above(tr("متبقٍّ"))
        if (left == null) Text("—", Modifier.bigLine(), style = text(38.0, FontWeight.Bold), color = forest)
        else CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
            Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                TimeUnit(left / 3600, tr("ساعة|عدّاد"), strong = true)
                Colon()
                TimeUnit(left / 60 % 60, tr("دقيقة|عدّاد"), strong = true)
                Colon()
                TimeUnit(left % 60, tr("ثانية|عدّاد"), strong = false)
            }
        }
        if (next != null && from != null) {
            val done = Duration.between(from.time, at).toMillis().toDouble() / Duration.between(from.time, next.time).toMillis()
            ThinBar(done, forest.copy(alpha = 0.12f), Brush.horizontalGradient(listOf(HomeColors.gold, forest)), Modifier.padding(top = 4.dp).width(128.dp))
        }
    }
}

@Composable
private fun Colon() = Text(":", style = Type.time(34).tight(), color = HomeColors.heroForest.copy(alpha = 0.45f))

@Composable
private fun TimeUnit(value: Long, word: String, strong: Boolean) = Column(Modifier.widthIn(min = 46.dp), horizontalAlignment = Alignment.CenterHorizontally) {
    // D290: each digit rolls to the next one; with the phone's animations off it only changes.
    Row {
        two(value).forEachIndexed { place, digit ->
            key(place) {
                AnimatedContent(digit, transitionSpec = {
                    (slideInVertically(tween(320)) { it / 2 } + fadeIn(tween(220))) togetherWith (slideOutVertically(tween(320)) { -it / 2 } + fadeOut(tween(180))) using SizeTransform(clip = false)
                }, label = "digit") {
                    Text(it.toString(), style = Type.time(38).tight(), color = HomeColors.heroForest.copy(alpha = if (strong) 1f else 0.6f), maxLines = 1)
                }
            }
        }
    }
    Text(word, style = text(11.0, FontWeight.SemiBold), color = HomeColors.heroInk.copy(alpha = if (strong) 0.75f else 0.55f), maxLines = 1)
}

private fun two(value: Long) = value.toString().padStart(2, '0')
