package com.saudux.waqar.ui.home

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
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
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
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
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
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
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.PrayerMoment
import com.saudux.waqar.core.PrayerTimeline
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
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
/** An entered prayer is named this long before the next one takes its place (D71). */
private val ENTERED_FOR = Duration.ofMinutes(30)

/** City and date in the corner, the logo, the next prayer and its countdown, all on the photo's sky. */
@Composable
internal fun Hero(session: WaqarSession, days: List<PrayerDay>, now: () -> Instant, at: Instant, statusBar: Dp) =
    Box(Modifier.fillMaxWidth().height(HERO_HEIGHT + statusBar)) {
        HeroScene(SkyPhase.of(PrayerTimeline.next(days, at), at), statusBar)
        // The hero has a fixed height, so its text stops growing.
        val density = LocalDensity.current
        CompositionLocalProvider(LocalDensity provides Density(density.density, density.fontScale.coerceAtMost(1.2f))) {
            Column(Modifier.padding(top = statusBar + 14.dp), Arrangement.spacedBy(8.dp)) {
                HeroHeader(session, at)
                NextPrayer(session, days, now)
            }
        }
    }

/**
 * A crop of the photo's clouds fills everything, and the mosque, as wide as the screen, melts into it
 * from below. The tint, the veil and the fade into the page cover the whole scene at once, so there is no seam.
 */
@Composable
private fun HeroScene(phase: SkyPhase, statusBar: Dp) {
    val sky = rememberAssetImage("WaqarHomeHeroSunsetSky.imageset/waqar-home-hero-sunset-sky.jpg")
    val mosque = rememberAssetImage("WaqarHomeHeroSunsetMosque.imageset/waqar-home-hero-sunset-mosque.jpg")
    val page = Horizon.page
    val veil = HomeColors.heroVeil
    val stops = if (LocalLook.current.isDark) listOf(0f to 0.8f, 0.42f to 0.66f, 0.7f to 0.4f, 1f to 0.22f)
        else listOf(0f to 0.28f, 0.42f to 0.16f, 0.62f to 0f)
    val shade = Brush.verticalGradient(*stops.map { (place, alpha) -> place to veil.copy(alpha = alpha) }.toTypedArray())
    Box(Modifier.fillMaxSize().clipToBounds()) {
        Box(
            Modifier.fillMaxSize().wrapContentHeight(Alignment.Bottom, unbounded = true).fillMaxWidth()
                .height(HERO_HEIGHT + maxOf(BLEED, statusBar)).background(hex(0xE9D4CC)),
        ) {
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

@Composable
private fun HeroHeader(session: WaqarSession, at: Instant) {
    val router = LocalRouter.current
    val ink = HomeColors.heroInk
    val forest = HomeColors.heroForest
    Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp), Arrangement.spacedBy(8.dp)) {
        Box(Modifier.weight(1f)) {
            Column(
                Modifier.widthIn(max = 132.dp).heightIn(min = 44.dp).clickable(
                    remember { MutableInteractionSource() }, null, onClickLabel = "اختيار المدينة", role = Role.Button,
                ) { router.push(Screen.CityPicker) },
                Arrangement.spacedBy(2.dp),
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.NearMe, null, Modifier.size(13.dp), tint = ink)
                    // Nothing is said about the city until the saved one was read.
                    Text(session.city ?: if (session.cities == null) "" else "حدّد مدينتك", Modifier.weight(1f, fill = false),
                        style = text(14.0, FontWeight.Bold), color = ink, maxLines = 1, overflow = TextOverflow.Ellipsis,
                        autoSize = TextAutoSize.StepBased(10.sp, 14.sp, 0.5.sp))
                    Icon(Icons.Rounded.ExpandMore, null, Modifier.size(14.dp), tint = ink)
                }
                Text(HijriCalendar.today(at, session.zone).fullText, style = text(10.5), color = ink, maxLines = 2)
            }
        }
        Column(Modifier.clearAndSetSemantics { contentDescription = "وقار" }, horizontalAlignment = Alignment.CenterHorizontally) {
            Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("وقار", style = text(24.0, FontWeight.Bold), color = forest)
                LogoArch(forest, Modifier.size(26.dp, 33.dp))
            }
            Text("W A Q A R", color = forest, style = TextStyle(fontFamily = FontFamily.Serif, fontSize = 7.5.sp, fontWeight = FontWeight.Bold, textDirection = TextDirection.Ltr))
        }
        Box(Modifier.weight(1f), Alignment.TopEnd) {
            Box(
                Modifier.size(44.dp).softShadow(CircleShape, Color.Black.copy(alpha = 0.09f), 6.dp, 3.dp).clip(CircleShape)
                    .background(HomeColors.bellCircle.copy(alpha = 0.92f)).clickable(role = Role.Button) { router.push(Screen.NotificationSettings) },
                Alignment.Center,
            ) {
                Icon(Icons.Rounded.NotificationsNone, "إعدادات الإشعارات", Modifier.size(23.dp), tint = HomeColors.bellInk)
                Box(Modifier.align(Alignment.TopEnd).offset((-9).dp, 9.dp).size(10.5.dp).background(HomeColors.bellCircle, CircleShape), Alignment.Center) {
                    Box(Modifier.size(7.5.dp).background(HomeColors.alert, CircleShape))
                }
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
        Modifier.fillMaxWidth().clickable(remember { MutableInteractionSource() }, null, onClickLabel = "عرض مواقيت الصلاة") { router.push(Screen.PrayerTimes) }
            .padding(horizontal = 16.dp),
        Alignment.Center,
    ) {
        if (recent != null) Row(Modifier.padding(top = 6.dp), Arrangement.spacedBy(14.dp), Alignment.Bottom) {
            PrayerName("دخل وقت", recent.prayer.arabicName, Modifier.weight(1f, fill = false))
            Box(Modifier.padding(bottom = 6.dp).size(1.5.dp, 44.dp).background(forest.copy(alpha = 0.25f)))
            Elapsed(Duration.between(recent.time, at).seconds)
        } else Row(Modifier.padding(top = 10.dp), Arrangement.spacedBy(18.dp), Alignment.CenterVertically) {
            PrayerName("الصلاة القادمة", next?.prayer?.arabicName ?: "—", Modifier.weight(1f, fill = false))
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
    Modifier.clearAndSetSemantics { contentDescription = "منذ ${seconds / 60} دقيقة و${seconds % 60} ثانية" },
    horizontalAlignment = Alignment.CenterHorizontally,
) {
    Above("منذ")
    Text("${two(seconds / 60)}:${two(seconds % 60)}", style = Type.time(38).tight(), color = HomeColors.heroForest, maxLines = 1)
}

/** Hours, minutes and seconds, each over its word, and a bar that fills from the previous prayer (D79). */
@Composable
private fun TimeLeft(next: PrayerMoment?, from: PrayerMoment?, at: Instant) {
    val forest = HomeColors.heroForest
    // Rounded up, so the last second shown is 00:00:01.
    val left = next?.let { (Duration.between(at, it.time).toMillis().coerceAtLeast(0) + 999) / 1000 }
    Column(
        Modifier.clearAndSetSemantics { contentDescription = if (left == null) "الوقت غير متاح" else "متبقي للصلاة، ${Arabic.relativeTime(left)}" },
        Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally,
    ) {
        Above("متبقي")
        if (left == null) Text("—", Modifier.bigLine(), style = text(38.0, FontWeight.Bold), color = forest)
        else CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
            Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                TimeUnit(left / 3600, "ساعة", strong = true)
                Colon()
                TimeUnit(left / 60 % 60, "دقيقة", strong = true)
                Colon()
                TimeUnit(left % 60, "ثانية", strong = false)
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
    Text(two(value), style = Type.time(38).tight(), color = HomeColors.heroForest.copy(alpha = if (strong) 1f else 0.6f), maxLines = 1)
    Text(word, style = text(11.0, FontWeight.SemiBold), color = HomeColors.heroInk.copy(alpha = if (strong) 0.75f else 0.55f), maxLines = 1)
}

private fun two(value: Long) = value.toString().padStart(2, '0')
