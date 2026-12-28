package com.saudux.waqar.ui.names

import android.Manifest
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.outlined.CalendarToday
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.LineBreak
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.NameOfAllah
import com.saudux.waqar.core.NameReminder
import com.saudux.waqar.core.NamesOfAllah
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.home.softShadow
import com.saudux.waqar.ui.home.text
import com.saudux.waqar.ui.listening.plainName
import com.saudux.waqar.ui.ramadan.LightStatusBar
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.LocalDate

// «أسماء الله الحسنى» (D266): always dark, over the name's own photo, whatever the app's look.

private val cream = hex(0xFFF9EC)
private val soft = hex(0xDFE0D6)
private val sand = hex(0xE4D4BD)
private val forest = hex(0x183F29)
private val glass = cream.copy(alpha = 0.09f)
private val edge = cream.copy(alpha = 0.16f)
private val card = RoundedCornerShape(22.dp)
private val chip = RoundedCornerShape(16.dp)

private val ruqaa by lazy { WaqarFonts.family("ShareFonts/ArefRuqaa-Bold.ttf" to FontWeight.Bold) }

/** A name in Aref Ruqaa, tall enough for its long strokes. */
internal fun nameStyle(size: Int) = TextStyle(
    fontFamily = ruqaa, fontWeight = FontWeight.Bold, fontSize = size.sp, lineHeight = 1.55.em, textAlign = TextAlign.Center, textDirection = TextDirection.Rtl,
    lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.None),
)

/** Arabic words whatever the app's language is. */
private fun TextStyle.arabic(align: TextAlign = TextAlign.Right) = copy(textDirection = TextDirection.Rtl, textAlign = align)

internal fun placeText(key: VerseKey, quran: QuranStore?): String = tr("سورة {}، الآية {}", quran?.surah(key.surah)?.plainName, key.ayah)

/** «اسم اليوم» on Home: a square beside the adhkar and the khatma. */
@Composable
internal fun NameTile(name: NameOfAllah, modifier: Modifier) {
    val router = LocalRouter.current
    val photo = rememberNamePhoto(name, small = true)
    Box(
        modifier.heightIn(min = 192.dp).softShadow(card, hex(0x4B3620).copy(alpha = 0.10f), 10.dp, 4.dp).clip(card).background(hex(name.tintRgb))
            .clickable(role = Role.Button) { router.push(Screen.NameDay()) }.testTag("home.name"),
    ) {
        if (photo != null) Image(photo.asImageBitmap(), null, Modifier.matchParentSize(), contentScale = ContentScale.Crop)
        Box(Modifier.matchParentSize().background(Brush.verticalGradient(listOf(hex(0x081410).copy(alpha = 0.22f), hex(0x081410).copy(alpha = 0.64f)))))
        Text(tr("اسم اليوم"), Modifier.align(Alignment.TopStart).padding(14.dp), style = text(13.0, FontWeight.SemiBold), color = cream)
        Column(Modifier.align(Alignment.Center).padding(horizontal = 12.dp).padding(top = if (name.meaning == null) 0.dp else 14.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(name.name, style = nameStyle(44), color = cream, maxLines = 1, autoSize = TextAutoSize.StepBased(26.sp, 44.sp, 1.sp))
            name.meaning?.let { Text(it, style = text(12.0, FontWeight.SemiBold).copy(lineHeight = 1.5.em, lineBreak = LineBreak.Heading).arabic(TextAlign.Center), color = cream) }
        }
    }
}

/**
 * One name's page: its photo, the name, when it is the name of the day, its verse and its tafsir. With [only] it was
 * opened from the list; without it, it starts at today's name with the strip of all of them on top.
 */
@Composable
fun NameScreen(only: Int?) {
    val app = LocalContext.current.waqar
    val names = app.library.names ?: return
    val today = remember { Instant.now().atZone(app.session.zone).toLocalDate() }
    NamePage(names, today, only)
}

@Composable
internal fun NamePage(names: NamesOfAllah, today: LocalDate, only: Int?) {
    LightStatusBar()
    val router = LocalRouter.current
    var chosen by rememberSaveable { mutableIntStateOf(only ?: names.ofDay(today).id) }
    var verse by rememberSaveable { mutableIntStateOf(0) }
    val name = names.names.firstOrNull { it.id == chosen } ?: names.ofDay(today)
    val scroll = rememberScrollState()
    val top = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    BoxWithConstraints(Modifier.fillMaxSize().background(hex(name.tintRgb))) {
        // The verse starts where the photo ends.
        val hero = (maxWidth / NamePhotos.SHAPE - 33.dp - top - (if (only == null) 164.dp else 104.dp)).coerceAtLeast(190.dp)
        Box(Modifier.fillMaxSize().verticalScroll(scroll)) {
            Crossfade(name, animationSpec = tween(300), label = "name photo") { NamePhoto(it) }
            Column(Modifier.fillMaxWidth().padding(top = top)) {
                Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 12.dp), Arrangement.SpaceBetween) {
                    RoundIcon(Icons.AutoMirrored.Rounded.ArrowBack, tr("رجوع")) { router.back() }
                    RoundIcon(Icons.Rounded.Share, tr("مشاركة")) { router.push(Screen.NameShare(name.id, verse)) }
                }
                if (only == null) NameStrip(names.fromToday(today), name) { chosen = it.id; verse = 0 }
                Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 14.dp), Arrangement.spacedBy(7.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) {
                    Icon(Icons.Outlined.CalendarToday, null, Modifier.size(15.dp), tint = cream)
                    Text(names.dayText(name, today), style = text(13.0, FontWeight.SemiBold), color = cream, textAlign = TextAlign.Center)
                }
                Column(Modifier.fillMaxWidth().heightIn(min = hero).padding(horizontal = 24.dp), Arrangement.Center, Alignment.CenterHorizontally) {
                    Text(name.name, Modifier.padding(top = 20.dp).semantics { heading() }, style = nameStyle(72), color = cream, maxLines = 1,
                        autoSize = TextAutoSize.StepBased(40.sp, 72.sp, 1.sp))
                    name.meaning?.let {
                        Text(it, Modifier.padding(top = 4.dp), style = Type.headline.copy(lineHeight = 27.sp).arabic(TextAlign.Center), color = cream)
                        Text(meaningSource(names, name), Modifier.padding(top = 6.dp), style = Type.footnote, color = cream, textAlign = TextAlign.Center)
                    }
                }
                NameTexts(names, name, verse, { verse = it }, showsReminder = only == null)
            }
        }
    }
}

@Composable
private fun meaningSource(names: NamesOfAllah, name: NameOfAllah): String {
    val quran = LocalContext.current.waqar.library.quran
    val surah = name.meaningSurah ?: return names.tafsirName
    return names.tafsirName + tr("، ") + placeText(VerseKey(surah, name.meaningAyah ?: 1), quran)
}

@Composable
private fun RoundIcon(icon: ImageVector, label: String, onTap: () -> Unit) = Box(
    Modifier.size(44.dp).clip(CircleShape).background(hex(0x081410).copy(alpha = 0.45f)).clickable(role = Role.Button, onClick = onTap), Alignment.Center,
) { Icon(icon, label, Modifier.size(20.dp), tint = cream) }

/** «الكل», then every name from today's on; the chosen one comes to the middle. */
@Composable
private fun NameStrip(list: List<NameOfAllah>, chosen: NameOfAllah, onPick: (NameOfAllah) -> Unit) {
    val router = LocalRouter.current
    val at = list.indexOf(chosen) + 1
    val state = rememberLazyListState()
    LaunchedEffect(at) {
        if (at == 1) { state.animateScrollToItem(0); return@LaunchedEffect }
        fun place() = state.layoutInfo.visibleItemsInfo.firstOrNull { it.index == at }
        if (place() == null) state.scrollToItem(at)
        val item = place() ?: return@LaunchedEffect
        val room = with(state.layoutInfo) { viewportSize.width - beforeContentPadding - afterContentPadding }
        state.animateScrollToItem(at, -((room - item.size) / 2).coerceAtLeast(0))
    }
    LazyRow(Modifier.fillMaxWidth().padding(top = 14.dp).selectableGroup().testTag("names.strip"), state, PaddingValues(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        item {
            Row(
                Modifier.heightIn(min = 44.dp).clip(chip).background(cream).clickable(role = Role.Button) { router.push(Screen.AllNames) }.padding(horizontal = 14.dp),
                Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.GridView, null, Modifier.size(18.dp), tint = forest)
                Text(tr("الكل"), style = text(14.0, FontWeight.SemiBold), color = forest, maxLines = 1)
            }
        }
        items(list, key = { it.id }) { name ->
            val on = name == chosen
            Box(
                Modifier.height(44.dp).clip(chip).background(cream.copy(alpha = if (on) 0.22f else 0.10f)).border(1.dp, if (on) cream else cream.copy(alpha = 0.2f), chip)
                    .selectable(on, role = Role.Tab) { onPick(name) }.padding(horizontal = 13.dp),
                Alignment.Center,
            ) { Text(name.name, style = nameStyle(19), color = cream, maxLines = 1) }
        }
    }
}

@Composable
private fun NameTexts(names: NamesOfAllah, name: NameOfAllah, at: Int, onPick: (Int) -> Unit, showsReminder: Boolean) {
    val quran = LocalContext.current.waqar.library.quran
    val router = LocalRouter.current
    val verse = name.verses.getOrNull(at) ?: name.verses.firstOrNull()
    Column(Modifier.fillMaxWidth().navigationBarsPadding().padding(start = 16.dp, end = 16.dp, bottom = 28.dp), Arrangement.spacedBy(12.dp)) {
        if (name.verses.size > 1) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 4.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                Text(tr("في القرآن"), Modifier.semantics { heading() }, style = Type.headline.bold(), color = cream)
                Text(tr("ورد في {}", if (name.verses.size == 2) tr("آيتين") else Arabic.ayahs(name.verses.size)), style = Type.footnote, color = cream)
            }
            Row(Modifier.horizontalScroll(rememberScrollState()).selectableGroup(), Arrangement.spacedBy(8.dp)) {
                name.verses.forEachIndexed { index, item ->
                    val on = item == verse
                    Box(
                        Modifier.heightIn(min = 44.dp).clip(CircleShape).background(if (on) cream else glass).border(1.dp, if (on) cream else edge, CircleShape)
                            .selectable(on, role = Role.Tab) { onPick(index) }.padding(horizontal = 16.dp),
                        Alignment.Center,
                    ) { Text(quran?.surah(item.surah)?.plainName.orEmpty(), style = text(13.0, FontWeight.SemiBold), color = if (on) forest else cream, maxLines = 1) }
                }
            }
        }
        if (verse != null) Glass {
            val words = remember(verse) { quran?.verse(verse.key) }
            words?.let {
                Text(QuranStore.displayText(it.uthmani), Modifier.fillMaxWidth(), style = Type.mushaf(22).copy(lineHeight = 1.95.em, textAlign = TextAlign.Center), color = cream)
                Text(placeText(verse.key, quran), Modifier.fillMaxWidth().padding(top = 4.dp), style = Type.footnote, color = soft, textAlign = TextAlign.Center)
                Box(Modifier.padding(vertical = 14.dp).fillMaxWidth().height(1.dp).background(cream.copy(alpha = 0.18f)))
            }
            Text(tr("الشرح"), Modifier.semantics { heading() }, style = Type.footnote.semibold(), color = sand)
            Text(verse.tafsir, Modifier.fillMaxWidth().padding(top = 6.dp), style = Type.subheadline.copy(lineHeight = 27.sp).arabic(), color = cream)
            Row(Modifier.fillMaxWidth().padding(top = 14.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                Text(names.tafsirName, style = Type.footnote, color = soft)
                if (words != null) Row(
                    Modifier.heightIn(min = 44.dp).clip(CircleShape).background(cream).clickable(role = Role.Button) { router.openQuran(words.page, verse.key) }.padding(horizontal = 14.dp),
                    Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
                ) {
                    Icon(Icons.AutoMirrored.Rounded.MenuBook, null, Modifier.size(18.dp), tint = forest)
                    Text(tr("اقرأ في المصحف"), style = text(13.0, FontWeight.SemiBold), color = forest, maxLines = 1)
                }
            }
        } else Glass {
            Text(tr("الدليل من السنة"), Modifier.semantics { heading() }, style = Type.footnote.semibold(), color = sand)
            Text(tr("يُضاف نص الحديث ومصدره بعد مراجعة الشيخ."), Modifier.padding(top = 6.dp), style = Type.subheadline.copy(lineHeight = 27.sp), color = cream)
        }
        if (showsReminder) ReminderCard()
    }
}

@Composable
private fun Glass(modifier: Modifier = Modifier, content: @Composable () -> Unit) =
    Column(modifier.fillMaxWidth().clip(card).background(glass).border(1.dp, edge, card).padding(16.dp)) { content() }

/** «ذكّرني باسم اليوم»: asks for Android's permission when it is turned on without it. */
@Composable
private fun ReminderCard() {
    val app = LocalContext.current.waqar
    val on = app.prefs.nameReminder.value && app.session.notificationsAllowed
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        app.prefs.askedForNotifications.value = true
        app.session.refreshWhenOpened()
        app.session.setNameReminder(granted)
    }
    fun turn(new: Boolean) {
        if (new && !app.session.notificationsAllowed && Build.VERSION.SDK_INT >= 33) ask.launch(Manifest.permission.POST_NOTIFICATIONS)
        else app.session.setNameReminder(new)
    }
    Row(
        Modifier.fillMaxWidth().clip(card).background(glass).border(1.dp, edge, card).toggleable(on, role = Role.Switch, onValueChange = ::turn)
            .testTag("names.reminder").padding(16.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(tr("ذكّرني باسم اليوم"), style = Type.subheadline.semibold(), color = cream)
            val hour = NameReminder.time.hour
            Text(if (on) tr("كل يوم {}", "$hour:00 ${Arabic.half(hour)}") else tr("التذكير متوقف"), Modifier.padding(top = 3.dp), style = Type.footnote, color = soft)
        }
        Switch(on, null, colors = SwitchDefaults.colors(
            checkedThumbColor = hex(0xFFFAF3), checkedTrackColor = hex(0x3F7D64), checkedBorderColor = Color.Transparent,
            uncheckedThumbColor = hex(0xFFFAF3), uncheckedTrackColor = cream.copy(alpha = 0.28f), uncheckedBorderColor = Color.Transparent,
        ))
    }
}

/** Every name, three in a row, over today's photo. */
@Composable
fun AllNamesScreen() {
    val app = LocalContext.current.waqar
    val names = app.library.names ?: return
    AllNames(names, remember { Instant.now().atZone(app.session.zone).toLocalDate() })
}

@Composable
internal fun AllNames(names: NamesOfAllah, day: LocalDate) {
    LightStatusBar()
    val router = LocalRouter.current
    val today = names.ofDay(day)
    var query by rememberSaveable { mutableStateOf("") }
    val found = remember(query) { names.search(query) }
    val top = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    Box(Modifier.fillMaxSize().background(hex(today.tintRgb)).imePadding().verticalScroll(rememberScrollState())) {
        NamePhoto(today)
        Column(Modifier.fillMaxWidth().navigationBarsPadding().padding(start = 16.dp, end = 16.dp, top = top + 12.dp, bottom = 28.dp), Arrangement.spacedBy(10.dp)) {
            RoundIcon(Icons.AutoMirrored.Rounded.ArrowBack, tr("رجوع")) { router.back() }
            Column(Modifier.fillMaxWidth().padding(bottom = 6.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Text("أسماء الله الحسنى", Modifier.semantics { heading() }, style = nameStyle(38), color = cream, maxLines = 1, autoSize = TextAutoSize.StepBased(24.sp, 38.sp, 1.sp))
                Text(tr("اضغط على الاسم لقراءة آيته وشرحها"), style = Type.footnote.semibold(), color = cream, textAlign = TextAlign.Center)
            }
            SearchField(query) { query = it }
            if (found.isEmpty()) Text(tr("لا يوجد اسم بهذا البحث"), Modifier.fillMaxWidth().padding(vertical = 40.dp), style = Type.body, color = cream, textAlign = TextAlign.Center)
            for (row in found.chunked(3)) Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                for (name in row) NameCell(name, name == today, Modifier.weight(1f)) { router.push(Screen.NameDay(name.id)) }
                repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
private fun NameCell(name: NameOfAllah, isToday: Boolean, modifier: Modifier, onTap: () -> Unit) = Box(
    modifier.height(74.dp).clip(card).background(if (isToday) cream else glass).border(1.dp, edge, card).clickable(role = Role.Button, onClick = onTap).padding(horizontal = 6.dp),
    Alignment.Center,
) { Text(name.name, style = nameStyle(24), color = if (isToday) forest else cream, maxLines = 1, autoSize = TextAutoSize.StepBased(15.sp, 24.sp, 1.sp)) }

@Composable
private fun SearchField(query: String, onChange: (String) -> Unit) {
    val style = Type.callout.copy(color = cream)
    val hint = tr("ابحث عن اسم")
    BasicTextField(query, onChange, Modifier.fillMaxWidth().semantics { contentDescription = hint }.testTag("names.search"), textStyle = style, singleLine = true, cursorBrush = SolidColor(cream)) { field ->
        Row(Modifier.heightIn(min = 48.dp).clip(chip).background(glass).border(1.dp, edge, chip).padding(horizontal = 14.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Icon(Icons.Rounded.Search, null, Modifier.size(20.dp), tint = soft)
            Box(Modifier.weight(1f), Alignment.CenterStart) {
                if (query.isEmpty()) Text(hint, style = style, color = soft)
                field()
            }
        }
    }
}
