package com.saudux.waqar.ui.more

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.NorthEast
import androidx.compose.material.icons.rounded.NorthWest
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.DhikrMessage
import com.saudux.waqar.core.PageBlock
import com.saudux.waqar.core.PanelOpens
import com.saudux.waqar.core.PanelPages
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.data.rememberPanelImage
import com.saudux.waqar.ui.EmptyState
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPage
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.rememberPanelOpener
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/**
 * D243: one of the owner's pages (`pages`), a plain scrolling page in the app's style with the back button. It
 * follows the config while open; hidden or removed meanwhile, it says so instead of closing under the person.
 */
@Composable
fun PanelPageScreen(id: String) {
    val page = PanelPages.find(RemoteConfig.config.raw, id)
    if (page == null) {
        WaqarPage("", background = Horizon.page) {
            EmptyState(Icons.Rounded.Info, tr("هذه الصفحة غير متاحة الآن"), tr("ارجع إلى الصفحة السابقة."))
        }
        return
    }
    WaqarPage(page.title, background = Horizon.page) {
        for (block in page.blocks) Block(block)
    }
}

@Composable
private fun Block(block: PageBlock) {
    when (block) {
        is PageBlock.Heading -> Text(block.text, Modifier.fillMaxWidth().padding(horizontal = 4.dp).semantics { heading() },
            style = Type.title3.bold(), color = Horizon.ink)
        is PageBlock.Paragraph -> Text(block.text, Modifier.fillMaxWidth().padding(horizontal = 4.dp), style = Type.body, color = Horizon.ink)
        is PageBlock.Image -> rememberPanelImage(block.path)?.let { picture ->
            Image(
                picture, null,
                Modifier.fillMaxWidth().aspectRatio(picture.width.toFloat() / picture.height.coerceAtLeast(1)).clip(RoundedCornerShape(18.dp)),
                contentScale = ContentScale.Crop,
            )
        }
        is PageBlock.Button -> PageButton(block.label, block.opens)
        is PageBlock.Verse -> VerseBlock(block)
        is PageBlock.Dhikr -> DhikrBlock(block.id)
    }
}

@Composable
private fun PageButton(label: String, opens: PanelOpens) {
    val open = rememberPanelOpener()
    Row(
        Modifier.fillMaxWidth().heightIn(min = 50.dp).clip(RoundedCornerShape(14.dp)).background(Horizon.accent)
            .clickable(role = Role.Button) { open(opens) }.padding(horizontal = 16.dp, vertical = 10.dp),
        Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
    ) {
        if (opens is PanelOpens.Link) {
            Icon(if (Words.language.isRtl) Icons.Rounded.NorthWest else Icons.Rounded.NorthEast, null, Modifier.size(16.dp), tint = Horizon.onAccent)
        }
        Text(label, style = Type.headline.semibold(), color = Horizon.onAccent, textAlign = TextAlign.Center)
    }
}

/** The words come from the bundled mushaf only; a verse it does not have is left out. */
@Composable
private fun VerseBlock(block: PageBlock.Verse) {
    val quran = LocalContext.current.waqar.library.quran ?: return
    val verse = remember(block.key) { quran.verse(block.key) } ?: return
    Column(Modifier.fillMaxWidth().horizonCard(22.dp).padding(16.dp), Arrangement.spacedBy(8.dp)) {
        Text(QuranStore.displayText(verse.uthmani), Modifier.fillMaxWidth(),
            style = Type.mushaf(22).copy(lineHeight = 46.sp, textAlign = TextAlign.Center), color = Horizon.ink)
        Text(tr("{} • الآية {}", quran.surah(verse.key.surah)?.title, verse.key.ayah), Modifier.fillMaxWidth(),
            style = Type.footnote, color = Horizon.muted, textAlign = TextAlign.Center)
    }
}

/** A dhikr from the adhkar file, as its page shows its words; one that may not be shown is left out. */
@Composable
private fun DhikrBlock(id: String) {
    val library = LocalContext.current.waqar.library
    val quran = library.quran
    val item = remember(id) { library.adhkar.entries.firstOrNull { it.id == id } } ?: return
    val section = AdhkarSection.ofCategory(item.categoryId) ?: return
    val words = remember(item, quran) { DhikrMessage.words(item, section, quran) } ?: return
    Column(Modifier.fillMaxWidth().horizonCard(22.dp).padding(16.dp), Arrangement.spacedBy(8.dp)) {
        for (part in words) {
            if (part.isQuran) Text(part.text, Modifier.fillMaxWidth(), style = Type.mushaf(20).copy(lineHeight = 42.sp, textAlign = TextAlign.Center), color = Horizon.ink)
            else Text(part.text, Modifier.fillMaxWidth(), style = Type.body, color = Horizon.ink)
        }
        DhikrMessage.sourceLine(item)?.let { Text(it, style = Type.footnote, color = Horizon.muted) }
    }
}
