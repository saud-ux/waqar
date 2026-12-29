package com.saudux.waqar.ui.adhkar

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.AdhkarMeanings
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.DhikrMeaning
import com.saudux.waqar.core.EncCredit
import com.saudux.waqar.core.QuranMeanings
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.quran.rememberMeanings
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** What stands under a dhikr: the published words, who published them, and how they are read. */
internal data class ShownMeaning(val text: String, val credit: EncCredit, val language: String, val isRtl: Boolean)

/** D281: the meanings of the adhkar in the language on screen, once they are on the phone. Null in Arabic. */
internal class DhikrMeanings(private val adhkar: AdhkarMeanings, private val quran: QuranMeanings?) {
    /** Null when nobody published one: then nothing is shown. A passage of the Quran has the chosen translation of it. */
    fun of(id: String, section: AdhkarSection): ShownMeaning? = when (val found = adhkar.meaning(id)) {
        null -> null
        is DhikrMeaning.Published -> ShownMeaning((listOf(found.text) + if (section == AdhkarSection.EVENING) found.evening else emptyList()).joinToString("\n"), found.credit, adhkar.language, adhkar.isRtl)
        is DhikrMeaning.Quran -> quran?.let { all ->
            val verses = found.verses.map { all.meaning(it)?.text ?: return null }
            ShownMeaning(verses.joinToString(" "), EncCredit(all.credit, all.url), all.language, all.isRtl)
        }
    }
}

@Composable
internal fun rememberDhikrMeanings(): DhikrMeanings? {
    val texts = LocalContext.current.waqar.texts
    val item = texts.adhkarItem()
    val read by produceState<AdhkarMeanings?>(null, item) { value = null; if (item != null) value = withContext(Dispatchers.IO) { texts.adhkar(item.id) } }
    val quran = rememberMeanings()
    return read?.takeIf { it.language == item?.language }?.let { DhikrMeanings(it, quran) }
}

/** «إظهار المعنى», only where there are meanings to show. */
@Composable
internal fun MeaningSwitch() {
    val shows = LocalContext.current.waqar.prefs.adhkarMeaning
    Row(
        Modifier.fillMaxWidth().toggleable(shows.value, role = Role.Switch) { shows.value = it }.heightIn(min = 40.dp).testTag("adhkar.meaning"),
        Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
    ) {
        Text(tr("إظهار المعنى"), Modifier.weight(1f), style = Type.footnote.semibold(), color = Horizon.muted)
        Switch(shows.value, null, Modifier.scale(0.8f))
    }
}

/** Small, under the Arabic, in the translation's own letters, with its book under it. */
@Composable
internal fun MeaningOfDhikr(meaning: ShownMeaning, scale: Float) = Column(Modifier.fillMaxWidth().padding(top = 2.dp).testTag("dhikr.meaning"), Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally) {
    val browser = LocalUriHandler.current
    fun TextStyle.own(size: Float, text: String) = copy(
        fontFamily = WaqarFonts.wordsOf(meaning.language, text), textDirection = if (meaning.isRtl) TextDirection.Rtl else TextDirection.Ltr, textAlign = TextAlign.Center,
        fontSize = fontSize * size, lineHeight = fontSize * size * 1.5f,
    )
    val url = meaning.credit.url
    // It grows with the enlarged dhikr, and never goes under its own small size.
    val size = scale.coerceIn(1f, 1.6f)
    Text(meaning.text, style = Type.subheadline.own(size, meaning.text), color = Horizon.muted)
    Text(meaning.credit.text, if (url == null) Modifier else Modifier.clickable(role = Role.Button) { runCatching { browser.openUri(url) } }.padding(vertical = 4.dp),
        style = Type.caption2.own(1f, meaning.credit.text), color = Horizon.muted)
}
