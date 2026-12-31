package com.saudux.waqar.ui.hadith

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
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.LocalLook
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.GraphicsLayerScope
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.max
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.DailyHadith
import com.saudux.waqar.core.Hadith
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.home.text
import com.saudux.waqar.ui.ramadan.LightStatusBar
import com.saudux.waqar.ui.rememberAssetImage
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.LocalDate

// The hadiths' pages (D289): always dark, over one calm photo, whatever the app's look. The published texts are Arabic in
// every language of the app.

private val cream = hex(0xFFF9EC)
private val soft = hex(0xDFE0D6)
private val sand = hex(0xE4D4BD)
private val gold = hex(0xEFD9A6)
private val forest = hex(0x183F29)
private val page = hex(0x151614)
private val night = hex(0x0D1216)
private val glass = cream.copy(alpha = 0.09f)
private val edge = cream.copy(alpha = 0.16f)
private val card get() = corners(22.dp)
private val chip get() = corners(16.dp)
/** The share card's photo. */
internal const val HADITH_PHOTO = "Zad/zad_page.webp"

private fun TextStyle.arabic(align: TextAlign = TextAlign.Right) = copy(fontFamily = WaqarFonts.plex, textDirection = TextDirection.Rtl, textAlign = align)

/** The photo of the card on Home, whole and at the page's width, so that it stays when the card opens (D291); its end melts into the page. */
@Composable
private fun HadithPhoto(modifier: Modifier = Modifier) = Box(modifier.fillMaxWidth().aspectRatio(7f / 11f)) {
    val photo = when (LocalLook.current) {
        Look.LIGHT -> "Names/waqar_name_17.webp"
        Look.CHARCOAL -> "ShareBackground-18-dunes-stars.imageset/18-dunes-stars.jpg"
        Look.OLIVE -> "Names/waqar_name_87.webp"
    }
    Image(rememberAssetImage(photo), null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(0f to night.copy(alpha = 0.65f), 0.3f to night.copy(alpha = 0.5f), 0.52f to night.copy(alpha = 0.6f), 0.98f to page)))
}

@Composable
private fun RoundIcon(icon: ImageVector, label: String, onTap: () -> Unit) = Box(
    Modifier.size(44.dp).clip(CircleShape).background(hex(0x081410).copy(alpha = 0.45f)).clickable(role = Role.Button, onClick = onTap), Alignment.Center,
) { Icon(icon, label, Modifier.size(20.dp), tint = cream) }

@Composable
private fun Glass(modifier: Modifier = Modifier, content: @Composable () -> Unit) =
    Column(modifier.fillMaxWidth().clip(card).background(glass).border(1.dp, edge, card).padding(16.dp), Arrangement.spacedBy(8.dp)) { content() }

@Composable
private fun Heading(title: String) = Text(title, Modifier.fillMaxWidth().semantics { heading() }, style = Type.footnote.semibold().copy(textDirection = TextDirection.Rtl, textAlign = TextAlign.Right), color = sand)

/** One hadith's page. With [only] it was opened from the list; without it, it is today's, with the topics on top. */
@Composable
fun HadithScreen(only: Int?) {
    val app = LocalContext.current.waqar
    val list = app.library.hadiths ?: return
    HadithPage(list, remember { Instant.now().atZone(app.session.zone).toLocalDate() }, only)
}

@Composable
internal fun HadithPage(list: DailyHadith, today: LocalDate, only: Int?) {
    LightStatusBar()
    val router = LocalRouter.current
    val density = LocalDensity.current
    val hadith = only?.let(list::hadith) ?: list.ofDay(today)
    val top = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val opening = LocalZadOpening.current
    var wordsAt by remember { mutableFloatStateOf(0f) }
    // The words, and the photo with them, start where the card had them.
    fun GraphicsLayerScope.fromCard() { opening.card?.let { translationY = (it.top - wordsAt) * (1 - opening.at) } }
    val after = Modifier.graphicsLayer { alpha = opening.rest }
    BoxWithConstraints(Modifier.fillMaxSize().background(page)) {
        val hero = max(260.dp, maxHeight * 0.46f)
        Box(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
            HadithPhoto(Modifier.graphicsLayer { fromCard() })
            Column(Modifier.fillMaxWidth().padding(top = top)) {
                Row(after.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 12.dp), Arrangement.SpaceBetween) {
                    RoundIcon(Icons.AutoMirrored.Rounded.ArrowBack, tr("رجوع")) { router.back() }
                    if (RemoteConfig.config.allows(PanelFeatures.SHARE_CARDS)) RoundIcon(Icons.Rounded.Share, tr("مشاركة")) { router.push(Screen.HadithShare(hadith.id)) }
                }
                if (only == null) {
                    Box(after) { Topics(list) }
                    val day = HijriDay(today).let { "${it.weekday} ${it.day} ${it.monthName}" }
                    Text(tr("حديث اليوم · {}", day), after.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 14.dp), style = text(13.0, FontWeight.SemiBold), color = cream, textAlign = TextAlign.Center)
                }
                SelectionContainer {
                    Column(Modifier.onPlaced { if (wordsAt == 0f) wordsAt = it.positionInRoot().y + with(density) { 40.dp.toPx() } }.graphicsLayer { fromCard() }.fillMaxWidth().heightIn(min = hero).padding(horizontal = 20.dp, vertical = 24.dp), Arrangement.spacedBy(8.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
                        if (hadith.intro.isNotBlank()) Text(hadith.intro.trim(), style = hadithStyle(18f).onPhoto, color = cream.copy(alpha = 0.85f))
                        Text(hadith.quote + hadith.after.trim(), style = hadithStyle(if (hadith.quote.length > 330) 21f else 29f).onPhoto, color = cream)
                        Text("${hadith.attribution} · ${hadith.grade}", style = Type.footnote.semibold().arabic(TextAlign.Center).onPhoto, color = gold)
                    }
                }
                Column(after.fillMaxWidth().navigationBarsPadding().padding(start = 16.dp, end = 16.dp, bottom = 28.dp), Arrangement.spacedBy(12.dp)) {
                    Glass {
                        Heading(tr("الشرح"))
                        Text(hadith.explanation, Modifier.fillMaxWidth(), style = Type.body.copy(lineHeight = 30.sp).arabic(), color = cream)
                    }
                    if (hadith.hints.isNotEmpty()) Glass {
                        Heading(tr("من فوائد الحديث"))
                        hadith.hints.forEachIndexed { index, hint -> Text("${index + 1}. $hint", Modifier.fillMaxWidth(), style = Type.body.copy(lineHeight = 29.sp).arabic(), color = cream) }
                    }
                    Glass {
                        val browser = LocalUriHandler.current
                        Heading(tr("المصدر"))
                        Text("HadeethEnc.com", Modifier.fillMaxWidth().clickable(role = Role.Button) { runCatching { browser.openUri(hadith.link) } }.padding(vertical = 6.dp).testTag("hadith.source"),
                            style = Type.body.semibold().arabic().copy(textDecoration = TextDecoration.Underline), color = cream)
                        Text(hadith.reference, Modifier.fillMaxWidth(), style = Type.footnote.copy(lineHeight = 22.sp).arabic(), color = soft)
                    }
                }
            }
        }
    }
}

/** «الكل», then the topics in HadeethEnc's own words. */
@Composable
private fun Topics(list: DailyHadith) {
    val router = LocalRouter.current
    Row(Modifier.fillMaxWidth().padding(top = 14.dp).horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp), Arrangement.spacedBy(8.dp)) {
        Row(
            Modifier.heightIn(min = 44.dp).clip(chip).background(cream).clickable(role = Role.Button) { router.push(Screen.AllHadiths()) }.testTag("hadith.all").padding(horizontal = 14.dp),
            Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.GridView, null, Modifier.size(18.dp), tint = forest)
            Text(tr("الكل"), style = text(14.0, FontWeight.SemiBold), color = forest, maxLines = 1)
        }
        list.topics.forEachIndexed { index, topic ->
            Box(
                Modifier.heightIn(min = 44.dp).clip(chip).background(cream.copy(alpha = 0.10f)).border(1.dp, cream.copy(alpha = 0.2f), chip)
                    .clickable(role = Role.Button) { router.push(Screen.AllHadiths(index)) }.padding(horizontal = 14.dp),
                Alignment.Center,
            ) { Text(topic, style = text(14.0, FontWeight.SemiBold).copy(fontFamily = WaqarFonts.plex), color = cream, maxLines = 1) }
        }
    }
}

/** The hadiths of a [topic], or all of them, with a search. A long one is known by its published title, as the site lists it. */
@Composable
fun AllHadithsScreen(topic: Int?) {
    LightStatusBar()
    val list = LocalContext.current.waqar.library.hadiths ?: return
    val router = LocalRouter.current
    var query by rememberSaveable { mutableStateOf("") }
    val found = remember(query, topic) { list.search(query, topic) }
    val top = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val foot = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    Box(Modifier.fillMaxSize().background(page).imePadding()) {
        HadithPhoto()
        LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = top + 12.dp, bottom = foot + 28.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            item { RoundIcon(Icons.AutoMirrored.Rounded.ArrowBack, tr("رجوع")) { router.back() } }
            item { Text(topic?.let(list.topics::getOrNull) ?: tr("كل الأحاديث"), Modifier.fillMaxWidth().padding(bottom = 6.dp).semantics { heading() }, style = Type.title2.bold(), color = cream, textAlign = TextAlign.Center) }
            item { SearchField(query) { query = it } }
            if (found.isEmpty()) item { Text(tr("لا يوجد حديث بهذا البحث"), Modifier.fillMaxWidth().padding(vertical = 40.dp), style = Type.body, color = cream, textAlign = TextAlign.Center) }
            items(found, key = { it.id }) { HadithRow(it) { router.push(Screen.HadithDay(it.id)) } }
        }
    }
}

@Composable
private fun HadithRow(hadith: Hadith, onTap: () -> Unit) = Glass(Modifier.clip(card).clickable(role = Role.Button, onClick = onTap)) {
    Text(if (hadith.fitsCard) hadith.quote else hadith.title, Modifier.fillMaxWidth(), style = hadithStyle(19f, TextAlign.Right), color = cream)
    Text(hadith.attribution, Modifier.fillMaxWidth(), style = Type.caption.arabic(), color = gold)
}

@Composable
private fun SearchField(query: String, onChange: (String) -> Unit) {
    val style = Type.callout.copy(color = cream)
    val hint = tr("ابحث عن حديث")
    BasicTextField(query, onChange, Modifier.fillMaxWidth().semantics { contentDescription = hint }.testTag("hadith.search"), textStyle = style, singleLine = true, cursorBrush = SolidColor(cream)) { field ->
        Row(Modifier.heightIn(min = 48.dp).clip(chip).background(glass).border(1.dp, edge, chip).padding(horizontal = 14.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Icon(Icons.Rounded.Search, null, Modifier.size(20.dp), tint = soft)
            Box(Modifier.weight(1f), Alignment.CenterStart) {
                if (query.isEmpty()) Text(hint, style = style, color = soft)
                field()
            }
        }
    }
}
