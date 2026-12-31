package com.saudux.waqar.ui.home

import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Size
import com.saudux.waqar.ui.WholeWords
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.Campaign
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.NorthEast
import androidx.compose.material.icons.rounded.NorthWest
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.res.vectorResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.R
import com.saudux.waqar.core.AdhkarPanel
import com.saudux.waqar.core.AdhkarPeriod
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.Announcement
import com.saudux.waqar.core.AppConfig
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.DailyContent
import com.saudux.waqar.core.DailyPanel
import com.saudux.waqar.core.HomeOwnerCard
import com.saudux.waqar.core.HomePart
import com.saudux.waqar.core.PanelAnnouncement
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.PanelHome
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.PanelOpens
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.PrayerTimeline
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.Ramadan
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.canOpen
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.HadithStore
import com.saudux.waqar.data.NamesStore
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.data.RemoteHomePhotos
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.data.rememberPanelImage
import com.saudux.waqar.ui.FlyingIcon
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.ProgressRing
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.aheadChevron
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hadith.Zad
import com.saudux.waqar.ui.hadith.ZadCard
import com.saudux.waqar.ui.hadith.ZadHadithCard
import com.saudux.waqar.ui.hadith.ZadLabel
import com.saudux.waqar.ui.hadith.ZadNameCard
import com.saudux.waqar.ui.hadith.ZadPill
import com.saudux.waqar.ui.hadith.onPhoto
import com.saudux.waqar.ui.hadith.zadInk
import com.saudux.waqar.ui.hadith.zadSource
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.icon
import com.saudux.waqar.ui.quran.MushafInk
import com.saudux.waqar.ui.quran.MushafLeaf
import com.saudux.waqar.ui.quran.smallPages
import com.saudux.waqar.ui.ramadan.RamadanHomeCard
import com.saudux.waqar.ui.rememberPanelOpener
import com.saudux.waqar.ui.share.FridayHomeCard
import com.saudux.waqar.waqar
import java.time.DayOfWeek
import java.time.Instant
import java.time.ZoneId

@Composable
fun HomeScreen() {
    val context = LocalContext.current
    // D223: the owner's Home photo for each look, from the feedback page.
    LaunchedEffect(Unit) { RemoteHomePhotos.refresh(context) }
    // D240: the control panel's settings (at most once every ten minutes).
    LaunchedEffect(Unit) { RemoteConfig.refresh(context) }
    context.waqar.session.let { Home(it, it.days, Instant::now) }
}

/** [days] and [now] are apart from the session so that pictures can show any hour. */
@Composable
internal fun Home(session: WaqarSession, days: List<PrayerDay>, now: () -> Instant) {
    val router = LocalRouter.current
    val scroll = rememberScrollState()
    val taps = remember { router.homeReselected }
    LaunchedEffect(router.homeReselected) { if (router.homeReselected != taps) scroll.animateScrollTo(0) }

    // Prayer times fall on whole minutes, so this is also exact when one enters.
    val at = ticking(now, 60_000, session.clock)
    val local = at.atZone(session.zone)
    val next = PrayerTimeline.next(days, at)
    val statusBar = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    Box(Modifier.fillMaxSize().background(Horizon.page)) {
        Box(Modifier.fillMaxSize().verticalScroll(scroll)) {
            Hero(session, days, now, at, statusBar)
            Column(
                Modifier.padding(start = 12.dp, end = 12.dp, top = statusBar + HERO_HEIGHT - 38.dp, bottom = 18.dp),
                Arrangement.spacedBy(12.dp),
            ) {
                // D240: the control panel's order, hidden cards, switches and announcement; its defaults are the app as it was.
                val panel = RemoteConfig.config
                val prefs = LocalContext.current.waqar.prefs
                val closed = prefs.dismissedAnnouncements.value.split(',')
                val notice = panel.announcement?.takeIf { it.id !in closed && it.isOn(local.toLocalDate()) }
                val closeNotice = { shown: Announcement ->
                    prefs.dismissedAnnouncements.value = (closed.filter { it.isNotEmpty() && it != shown.id } + shown.id).takeLast(20).joinToString(",")
                }
                val ramadanCard = panel.allows(AppConfig.RAMADAN_HOME_CARD) && Ramadan.day(at, session.zone) != null
                // D243: with the panel's whole-Home list, Home follows it; without one, Home is as D240 had it.
                val layout = PanelHome.of(panel.raw)
                if (layout == null) {
                    TimesStrip(dayTimes(PrayerTimeline.today(days, at), next?.prayer), session.zone, at)
                    if (ramadanCard) RamadanHomeCard()
                    Shortcuts()
                    if (panel.homeSections.isNotEmpty() || notice != null) DayTitle()
                    notice?.let { shown -> AnnouncementCard(shown) { closeNotice(shown) } }
                    for (section in panel.homeSections) {
                        DaySection(section, session, local.hour, local.dayOfWeek, next?.prayer, at)
                        // The name and the hadith stay when the owner took the verse away.
                        if (section == "progress" && "verse" !in panel.homeSections) ZadSection(session, at, verse = false)
                    }
                } else for (part in layout.parts) when (part) {
                    is HomePart.Own -> key(part.id) {
                        when (part.id) {
                            "prayer_times" -> TimesStrip(dayTimes(PrayerTimeline.today(days, at), next?.prayer), session.zone, at)
                            "ramadan" -> if (ramadanCard) RamadanHomeCard()
                            "shortcuts" -> Shortcuts(layout.shortcuts)
                            "title" -> DayTitle()
                            else -> DaySection(part.id, session, local.hour, local.dayOfWeek, next?.prayer, at)
                        }
                        if (part.id == "progress" && layout.parts.none { it is HomePart.Own && it.id == "verse" }) ZadSection(session, at, verse = false)
                    }
                    HomePart.Announcement -> notice?.let { shown -> key("announcement") { AnnouncementCard(shown) { closeNotice(shown) } } }
                    is HomePart.Card -> key(part.card.id) { OwnerCard(part.card) }
                }
            }
        }
        // Once the hero runs under the status bar, the page colour fades into the photo there.
        val distance = with(LocalDensity.current) { 10.dp.roundToPx() }
        val isUnder by remember(distance) { derivedStateOf { scroll.value > distance } }
        val shown by animateFloatAsState(if (isUnder) 1f else 0f, tween(200), label = "status bar")
        val page = Horizon.page
        val height = statusBar + 44.dp
        Box(Modifier.fillMaxWidth().height(height).graphicsLayer { alpha = shown }
            .background(Brush.verticalGradient(0f to page, statusBar / height to page.copy(alpha = 0.9f), 1f to page.copy(alpha = 0f))))
        CityToast(session, Modifier.align(Alignment.BottomCenter))
    }
}

private val card get() = corners(22.dp)

/** «يومك». */
@Composable
private fun DayTitle() = Text(tr("يومك"), Modifier.fillMaxWidth().padding(start = 6.dp, end = 6.dp, top = 4.dp).semantics { heading() },
    style = text(17.0, FontWeight.Bold), color = HomeColors.ink)

/** One «يومك» card by its D240 id. */
@Composable
private fun DaySection(id: String, session: WaqarSession, hour: Int, day: DayOfWeek, next: Prayer?, at: Instant) {
    val panel = RemoteConfig.config
    when (id) {
        "friday" -> if (day == DayOfWeek.FRIDAY) FridayHomeCard()
        // The saved progress and the mushaf are read once when the app starts.
        "reading" -> if (session.cities != null) ReadingCard(session)
        "progress" -> if (session.cities != null) {
            val evening = when (next) {
                Prayer.MAGHRIB, Prayer.ISHA -> true
                Prayer.FAJR -> hour >= 12
                else -> false
            }
            // D289: «اسم اليوم» left this row for «زاد اليوم».
            if (hasLargeText) {
                AdhkarCard(session, evening, Modifier.fillMaxWidth())
                KhatmaCard(session, Modifier.fillMaxWidth())
            } else Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                AdhkarCard(session, evening, Modifier.weight(1f))
                KhatmaCard(session, Modifier.weight(1f))
            }
        }
        "verse" -> if (session.cities != null) ZadSection(session, at, verse = true)
    }
}

/** «زاد اليوم» (D289): the name, the hadith and the verse of the day. What is hidden leaves its place to the others. */
@Composable
private fun ZadSection(session: WaqarSession, at: Instant, verse: Boolean) {
    val panel = RemoteConfig.config
    val library = LocalContext.current.waqar.library
    val name = library.names?.takeIf { NamesStore.panel.onHome }?.ofDay(at, session.zone)
    val hadith = library.hadiths?.takeIf { HadithStore.onHome }?.ofDay(at, session.zone)
    if (!verse && name == null && hadith == null) return
    Text(tr("زاد اليوم"), Modifier.fillMaxWidth().padding(start = 6.dp, end = 6.dp, top = 4.dp).semantics { heading() }, style = text(17.0, FontWeight.Bold), color = HomeColors.ink)
    if (name != null) ZadNameCard(name)
    if (hadith != null) ZadHadithCard(hadith, sharing = panel.allows(PanelFeatures.SHARE_CARDS))
    // D243: "share_cards" off also takes the verse's «مشاركة» away.
    if (verse) VerseCard(session, at, sharing = panel.allows(AppConfig.VERSE_SHARE))
}

@Composable
private fun Modifier.homeCard() = softShadow(card, Horizon.shadow.copy(alpha = 0.10f), 10.dp, 4.dp).clip(card).background(Horizon.card)

// The six times

@Composable
private fun TimesStrip(times: List<DayTime>, zone: ZoneId, at: Instant) {
    var selected by rememberSaveable { mutableStateOf<String?>(null) }
    fun tap(id: String) { selected = if (selected == id) null else id }
    Column(
        Modifier.fillMaxWidth().softShadow(card, Horizon.shadow.copy(alpha = 0.12f), 10.dp, 5.dp)
            .background(Horizon.card, card).animateContentSize(tween(200)).padding(8.dp),
    ) {
        if (hasLargeText) {
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                for (pair in times.chunked(2)) Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                    for (entry in pair) TimeCell(entry, zone, at, entry.id == selected, Modifier.weight(1f)) { tap(entry.id) }
                }
            }
            times.firstOrNull { it.id == selected }?.let { entry ->
                entry.time?.let { Box(Modifier.fillMaxWidth().padding(top = 13.dp, bottom = 4.dp), Alignment.Center) { TimeBubble(entry.name, it, at) } }
            }
        } else {
            // D290: the green of the next prayer slides to it when a time comes in.
            val next = times.indexOfFirst { it.isNext }
            val place = animateFloatAsState(next.coerceAtLeast(0).toFloat(), tween(500), label = "next")
            val green = HomeColors.forest
            Row(
                Modifier.drawBehind {
                    if (next < 0) return@drawBehind
                    val gap = 2.dp.toPx()
                    val cell = (size.width - gap * (times.size - 1)) / times.size
                    val from = place.value * (cell + gap)
                    drawRoundRect(green, Offset(if (layoutDirection == LayoutDirection.Rtl) size.width - from - cell else from, 0f), Size(cell, size.height), CornerRadius(14.dp.toPx()))
                },
                horizontalArrangement = Arrangement.spacedBy(2.dp),
            ) {
                for (entry in times) TimeCell(entry, zone, at, entry.id == selected, Modifier.weight(1f), isGreen = false) { tap(entry.id) }
            }
            // Each bubble hangs under its own time and may be wider than it (D131).
            Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                for (entry in times) Box(Modifier.weight(1f).wrapContentWidth(unbounded = true)) {
                    val top = TransformOrigin(0.5f, 0f)
                    // The full name picks the plain version, not the Row's own.
                    androidx.compose.animation.AnimatedVisibility(
                        entry.id == selected && entry.time != null,
                        enter = fadeIn(tween(200)) + scaleIn(tween(200), 0.9f, top), exit = fadeOut(tween(200)) + scaleOut(tween(200), 0.9f, top),
                    ) { entry.time?.let { Box(Modifier.padding(top = 7.dp, bottom = 9.dp)) { TimeBubble(entry.name, it, at) } } }
                }
            }
        }
    }
}

@Composable
private fun TimeCell(entry: DayTime, zone: ZoneId, at: Instant, isSelected: Boolean, modifier: Modifier, isGreen: Boolean = true, onTap: () -> Unit) {
    val shape = corners(14.dp)
    val color = when {
        entry.isNext -> HomeColors.ivory
        entry.time != null && entry.time < at -> HomeColors.muted
        else -> HomeColors.ink
    }
    val spoken = listOfNotNull(entry.time?.let { Arabic.time(it, zone) } ?: tr("الوقت غير متاح"), tr("الصلاة القادمة").takeIf { entry.isNext }).joinToString(tr("، "))
    Column(
        modifier.heightIn(min = 60.dp)
            .then(if (entry.isNext && isGreen) Modifier.background(HomeColors.forest, shape) else Modifier)
            .then(if (isSelected) Modifier.border(if (entry.isNext) 2.dp else 1.5.dp, HomeColors.gold, shape) else Modifier)
            .clip(shape).clickable(entry.time != null, role = Role.Button, onClick = onTap)
            .semantics { contentDescription = entry.name; stateDescription = spoken }
            .padding(vertical = 8.dp),
        Arrangement.spacedBy(2.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
    ) {
        Text(entry.name, Modifier.clearAndSetSemantics {}, style = text(11.0, if (entry.isNext) FontWeight.Bold else FontWeight.Medium), color = color, maxLines = 1)
        Text(entry.time?.let { Arabic.clock(it, zone) } ?: "—", Modifier.clearAndSetSemantics {}, style = Type.time(13).copy(fontSize = 13.5.sp).tight(),
            color = color, maxLines = 1, autoSize = TextAutoSize.StepBased(9.sp, 13.5.sp, 0.5.sp))
    }
}

/** Gold for a time to come, dark for one that has passed. */
@Composable
private fun TimeBubble(name: String, time: Instant, at: Instant) {
    val upcoming = time >= at
    val fill = if (upcoming) HomeColors.gold else HomeColors.ink
    val words = shortRelative(at, time)
    Box(
        Modifier.semantics { contentDescription = tr("{}، {}", name, words) }.heightIn(min = 24.dp).drawBehind {
            val x = size.width / 2
            val tip = 5.dp.toPx()
            drawPath(Path().apply { moveTo(x, -tip); lineTo(x + tip, 0.5f); lineTo(x - tip, 0.5f); close() }, fill)
        }.background(fill, corners(9.dp)).padding(horizontal = 9.dp),
        Alignment.Center,
    ) {
        Text(words, Modifier.clearAndSetSemantics {}, style = text(11.0, FontWeight.SemiBold), color = if (upcoming) Color.White else Horizon.card,
            maxLines = 1, softWrap = false)
    }
}

// Shortcuts

/** D243: [items] are the panel's tiles in its order; the app's own three by default. */
@Composable
private fun Shortcuts(items: List<String> = PanelHome.SHORTCUTS) {
    val glyph = Modifier.size(38.dp)
    @Composable fun tiles(tile: Modifier) {
        for (item in items) when (item) {
            "quran" -> Shortcut(WaqarTab.QURAN, tr("القرآن"), 0x3F8A63, 0x1F4A35, tile) {
                Icon(ImageVector.vectorResource(R.drawable.ic_mushaf), null, glyph, tint = Color.White)
            }
            "adhkar" -> Shortcut(WaqarTab.ADHKAR, tr("الأذكار"), 0xD6A954, 0xA5742C, tile) { BeadsGlyph(glyph) }
            "qibla" -> Shortcut(WaqarTab.QIBLA, tr("القبلة"), 0x8EA372, 0x587446, tile) { KaabaGlyph(glyph) }
        }
    }
    if (hasLargeText) Column(Modifier.padding(top = 1.dp), Arrangement.spacedBy(9.dp)) { tiles(Modifier.fillMaxWidth()) }
    else Row(Modifier.padding(top = 1.dp), Arrangement.spacedBy(9.dp)) { tiles(Modifier.weight(1f)) }
}

/** Its own gradient, two soft highlights, a white glyph and the name. The tab's icon flies from the glyph (D20). */
@Composable
private fun Shortcut(tab: WaqarTab, name: String, top: Long, bottom: Long, modifier: Modifier, glyph: @Composable () -> Unit) {
    val router = LocalRouter.current
    val flying = tab.icon
    var frame by remember { mutableStateOf(Rect.Zero) }
    Box(
        modifier.softShadow(card, hex(bottom).copy(alpha = 0.32f), 8.dp, 5.dp).clip(card).background(corner(top, bottom))
            .clickable(onClickLabel = tr("يفتح قسم {}", name), role = Role.Button) { router.select(tab, FlyingIcon(frame, flying)) },
        Alignment.Center,
    ) {
        Box(Modifier.align(Alignment.TopStart).offset((-24).dp, (-28).dp).size(74.dp).background(Color.White.copy(alpha = 0.16f), CircleShape))
        Box(Modifier.align(Alignment.BottomEnd).offset(12.dp, 18.dp).size(46.dp).background(Color.White.copy(alpha = 0.10f), CircleShape))
        Column(Modifier.heightIn(min = 98.dp).padding(vertical = 8.dp), Arrangement.spacedBy(7.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
            Box(Modifier.onGloballyPositioned { frame = it.boundsInWindow() }) { glyph() }
            Text(name, color = Color.White, maxLines = 1,
                style = text(13.0, FontWeight.Bold).copy(shadow = Shadow(Color.Black.copy(alpha = 0.18f), Offset(0f, 2f), 3f)))
        }
    }
}

// «يومك»

/** The page reading stopped at, drawn small as in the mushaf, the surah, and the play button opposite it (D220). */
@Composable
private fun ReadingCard(session: WaqarSession) {
    val quran = LocalContext.current.waqar.library.quran
    val router = LocalRouter.current
    val position = session.readingPosition
    Row(
        Modifier.fillMaxWidth().homeCard()
            .clickable(onClickLabel = tr("يتابع القرآن من آخر موضع قراءة محفوظ"), role = Role.Button) { router.select(WaqarTab.QURAN) }
            .padding(start = 16.dp, top = 18.dp, end = 30.dp, bottom = 18.dp),
        Arrangement.spacedBy(if (hasLargeText) 12.dp else 18.dp), Alignment.CenterVertically,
    ) {
        if (quran != null && PanelSettings.shows(PanelLook.Part.HOME_LEAF)) {
            val ink = remember { MushafInk(WaqarFonts.mushafFace()) }
            val pages = remember(quran) { smallPages(quran, ink) }
            val paper = corners(5.dp)
            MushafLeaf(pages, position?.page ?: 1, if (hasLargeText) 84.dp else 108.dp,
                Modifier.rotate(-3f).softShadow(paper, Horizon.shadow.copy(alpha = 0.22f), 7.dp, 5.dp), shape = paper)
        }
        Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
            val size = if (position != null) 21 else 17
            if (position != null) Text(tr("وقفت هنا"), style = text(12.0), color = HomeColors.muted)
            Text(position?.let { quran?.surah(it.surah)?.title } ?: tr("ابدأ قراءة القرآن"), style = text(size.toDouble(), FontWeight.Bold),
                color = HomeColors.ink, maxLines = 1, autoSize = TextAutoSize.StepBased(12.sp, size.sp, 0.5.sp))
            Text(when {
                position != null -> tr("الصفحة {} من 604", position.page)
                quran != null -> tr("من سورة الفاتحة")
                else -> tr("بانتظار استيراد المصحف")
            }, style = text(12.0), color = HomeColors.muted, maxLines = 1, autoSize = TextAutoSize.StepBased(9.sp, 12.sp, 0.5.sp))
        }
        Box(Modifier.size(56.dp).softShadow(CircleShape, hex(0x1F4A35).copy(alpha = 0.3f), 6.dp, 4.dp).background(HomeColors.green, CircleShape), Alignment.Center) {
            Icon(Icons.Rounded.PlayArrow, null, Modifier.size(32.dp), tint = Color.White)
        }
    }
}

@Composable
private fun AdhkarCard(session: WaqarSession, evening: Boolean, modifier: Modifier) {
    val library = LocalContext.current.waqar.library
    val router = LocalRouter.current
    val section = if (evening) AdhkarSection.EVENING else AdhkarSection.MORNING
    val period = if (evening) AdhkarPeriod.EVENING else AdhkarPeriod.MORNING
    val items = remember(section, AdhkarPanel.now()) { library.adhkar.released(section, verifiedQuran = library.quran != null) }
    val done = items.count { session.adhkarCount(it.id, period) >= it.repeatCount }
    ProgressCard(section.title, if (items.isEmpty()) tr("بانتظار اعتماد الأذكار") else tr("{} من {}", done, items.size), modifier, { router.select(WaqarTab.ADHKAR) }) {
        Box(Modifier.size(44.dp).background(HomeColors.amber, corners(14.dp)), Alignment.Center) {
            Icon(if (evening) Icons.Rounded.Bedtime else Icons.Rounded.LightMode, null, Modifier.size(24.dp), tint = Color.White)
        }
    }
}

@Composable
private fun KhatmaCard(session: WaqarSession, modifier: Modifier) {
    val router = LocalRouter.current
    val fraction = session.saved.khatmaFraction
    val percent = Arabic.progressPercent(fraction)
    // D290: the ring fills from what was last seen to the new pages.
    var seen by rememberSaveable { mutableFloatStateOf(0f) }
    LaunchedEffect(fraction) { seen = fraction.toFloat() }
    val drawn by animateFloatAsState(seen, tween(900), label = "khatma")
    ProgressCard(tr("الختمة"), tr("{} من 604", session.confirmedPages),
        modifier.semantics { contentDescription = tr("ختمة القرآن"); stateDescription = percent }, { router.select(WaqarTab.QURAN) }) {
        ProgressRing(drawn.toDouble(), Modifier.size(44.dp)) {
            Text(percent, Modifier.padding(6.dp).clearAndSetSemantics {}, style = text(11.0, FontWeight.Bold), color = HomeColors.forest, maxLines = 1,
                autoSize = TextAutoSize.StepBased(5.sp, 11.sp, 0.5.sp))
        }
    }
}

@Composable
private fun ProgressCard(title: String, detail: String, modifier: Modifier, onTap: () -> Unit, picture: @Composable () -> Unit) = Row(
    modifier.homeCard().clickable(role = Role.Button, onClick = onTap).heightIn(min = 72.dp).padding(12.dp),
    Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
) {
    picture()
    Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
        Text(title, style = text(14.0, FontWeight.Bold), color = HomeColors.ink, maxLines = 2, autoSize = WholeWords(10.sp, 14.sp))
        Text(detail, style = text(11.0), color = HomeColors.muted, maxLines = 2)
    }
}

/** «آية اليوم» from the official mushaf. A tap opens the same ayah; «مشاركة» opens its share page (D112). */
@Composable
private fun VerseCard(session: WaqarSession, at: Instant, sharing: Boolean = true) {
    val quran = LocalContext.current.waqar.library.quran
    val router = LocalRouter.current
    val day = DailyContent.dayIndex(at, session.zone)
    val verse = remember(day, DailyPanel.now()) { quran?.let { DailyContent.verseOfDay(at, session.zone, it) } }
    fun open() { verse?.let { router.openQuran(it.page, it.key) } }
    ZadCard(Zad.VERSE) {
        Column(Modifier.heightIn(min = 172.dp).fillMaxWidth().padding(17.dp), Arrangement.spacedBy(9.dp)) {
            Column(
                Modifier.fillMaxWidth().clickable(remember { MutableInteractionSource() }, null, verse != null, tr("يفتح الآية المعروضة نفسها في المصحف"), Role.Button) { open() },
                Arrangement.spacedBy(9.dp),
            ) {
                ZadLabel(tr("آية اليوم"))
                if (verse != null) Text(QuranStore.displayText(verse.uthmani), Modifier.fillMaxWidth(),
                    style = Type.mushaf(22).copy(lineHeight = 48.sp, textAlign = TextAlign.Center).onPhoto, color = zadInk)
                else Text(tr("ستظهر آية اليوم بعد استيراد النص الرسمي والتحقق منه."), style = Type.subheadline.onPhoto, color = zadInk)
            }
            if (verse != null) {
                val place = tr("{} • الآية {}", quran?.surah(verse.key.surah)?.title, verse.key.ayah)
                @Composable fun pills() {
                    if (sharing) ZadPill(tr("مشاركة"), Icons.Rounded.Share) { router.openShare(ShareKind.AYAH) }
                    ZadPill(tr("اقرأ في المصحف"), Icons.AutoMirrored.Rounded.MenuBook, onTap = ::open)
                }
                if (hasLargeText) {
                    Text(place, style = text(11.0, FontWeight.SemiBold).onPhoto, color = zadSource)
                    pills()
                } else Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(place, Modifier.weight(1f), style = text(11.0, FontWeight.SemiBold).onPhoto, color = zadSource)
                    pills()
                }
            }
        }
    }
}

/**
 * D240: the owner's announcement from the control panel, at the top of «يومك», in the card style of Home. Its words
 * show as the owner wrote them; × closes it on this phone for good, and a new id shows again.
 */
@Composable
private fun AnnouncementCard(notice: Announcement, onClose: () -> Unit) {
    val browser = LocalUriHandler.current
    // D243: `opens` wins over `link` when both are there; one that opens nothing now shows no button.
    val opens = PanelAnnouncement.opens(RemoteConfig.config.raw)
    val open = rememberPanelOpener()
    Row(
        Modifier.fillMaxWidth().homeCard().padding(start = 14.dp, top = 14.dp, end = 4.dp, bottom = 14.dp),
        Arrangement.spacedBy(12.dp), Alignment.Top,
    ) {
        Box(Modifier.size(40.dp).background(HomeColors.amber, corners(13.dp)), Alignment.Center) {
            Icon(Icons.Rounded.Campaign, null, Modifier.size(22.dp), tint = Color.White)
        }
        Column(Modifier.weight(1f).padding(top = 1.dp), Arrangement.spacedBy(4.dp)) {
            rememberPanelImage(notice.image)?.let {
                Image(it, null, Modifier.fillMaxWidth().padding(bottom = 4.dp).aspectRatio((it.width.toFloat() / it.height.coerceAtLeast(1)).coerceAtLeast(1f)).clip(corners(12.dp)),
                    contentScale = ContentScale.Crop)
            }
            if (notice.title.isNotEmpty()) Text(tr(notice.title), style = text(15.0, FontWeight.Bold), color = HomeColors.ink)
            if (notice.body.isNotEmpty()) Text(tr(notice.body), style = text(12.5), color = HomeColors.muted)
            if (opens != null) {
                if (RemoteConfig.config.canOpen(opens)) OpenPill(opens is PanelOpens.Link) { open(opens) }
            } else notice.link?.let { link ->
                Row(
                    Modifier.padding(top = 4.dp).clip(CircleShape).background(HomeColors.forest.copy(alpha = 0.1f))
                        // A phone without a browser must not crash here.
                        .clickable(role = Role.Button) { try { browser.openUri(link) } catch (_: IllegalArgumentException) {} }
                        .heightIn(min = 32.dp).padding(horizontal = 12.dp),
                    Arrangement.spacedBy(5.dp), Alignment.CenterVertically,
                ) {
                    Icon(if (Words.language.isRtl) Icons.Rounded.NorthWest else Icons.Rounded.NorthEast, null, Modifier.size(14.dp), tint = HomeColors.forest)
                    Text(tr("افتح الرابط"), style = text(12.0, FontWeight.SemiBold), color = HomeColors.forest, maxLines = 1)
                }
            }
        }
        Box(
            Modifier.size(40.dp).clip(CircleShape).clickable(onClickLabel = tr("إغلاق"), role = Role.Button, onClick = onClose)
                .semantics { contentDescription = tr("إغلاق") },
            Alignment.Center,
        ) {
            Icon(Icons.Rounded.Close, null, Modifier.size(18.dp), tint = HomeColors.muted)
        }
    }
}

/** D243: the announcement's button for its `opens`: «افتح الرابط» for an address, «افتح» for a place in the app. */
@Composable
private fun OpenPill(isLink: Boolean, onTap: () -> Unit) = Row(
    Modifier.padding(top = 4.dp).clip(CircleShape).background(HomeColors.forest.copy(alpha = 0.1f))
        .clickable(role = Role.Button, onClick = onTap).heightIn(min = 32.dp).padding(horizontal = 12.dp),
    Arrangement.spacedBy(5.dp), Alignment.CenterVertically,
) {
    val icon = when {
        !isLink -> aheadChevron
        Words.language.isRtl -> Icons.Rounded.NorthWest
        else -> Icons.Rounded.NorthEast
    }
    Icon(icon, null, Modifier.size(14.dp), tint = HomeColors.forest)
    Text(if (isLink) tr("افتح الرابط") else tr("افتح"), style = text(12.0, FontWeight.SemiBold), color = HomeColors.forest, maxLines = 1)
}

/** D243: an owner card from the panel, in the «يومك» card style: its picture once it is on the phone, its words as written. */
@Composable
private fun OwnerCard(owner: HomeOwnerCard) {
    val open = rememberPanelOpener()
    val opens = RemoteConfig.config.canOpen(owner.opens)
    val picture = rememberPanelImage(owner.image)
    Column(
        Modifier.fillMaxWidth().homeCard()
            .then(if (opens) Modifier.clickable(role = Role.Button) { open(owner.opens) } else Modifier),
    ) {
        picture?.let {
            Image(it, null, Modifier.fillMaxWidth().aspectRatio((it.width.toFloat() / it.height.coerceAtLeast(1)).coerceAtLeast(1.6f)),
                contentScale = ContentScale.Crop)
        }
        Row(Modifier.fillMaxWidth().heightIn(min = 72.dp).padding(16.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            Column(Modifier.weight(1f), Arrangement.spacedBy(4.dp)) {
                if (owner.title.isNotEmpty()) Text(tr(owner.title), style = text(15.0, FontWeight.Bold), color = HomeColors.ink)
                if (owner.body.isNotEmpty()) Text(tr(owner.body), style = text(12.5), color = HomeColors.muted)
            }
            if (opens) Icon(aheadChevron, null, Modifier.size(20.dp), tint = HomeColors.muted)
        }
    }
}
