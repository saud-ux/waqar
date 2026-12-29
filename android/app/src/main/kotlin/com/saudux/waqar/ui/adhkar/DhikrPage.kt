package com.saudux.waqar.ui.adhkar

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.rounded.SportsScore
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.SubcomposeLayout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.AdhkarItem
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.DhikrPresentation
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.QuranPassage
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.inArabic
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/**
 * One dhikr, centred above the counter. Not enlarged, it takes the largest of `fitScales` at which all of
 * it shows; only one too long even at the smallest scrolls. Enlarged, a long one scrolls at that size.
 */
@Composable
internal fun DhikrPage(state: AdhkarState, item: AdhkarItem, index: Int, meaning: ShownMeaning? = null, onMeasured: (long: Boolean) -> Unit) {
    val level = DhikrTextSize.level(LocalContext.current.waqar.prefs.adhkarTextSize.value)
    val chosen = DhikrTextSize.levels[level]
    SubcomposeLayout(Modifier.fillMaxSize()) { constraints ->
        val page = constraints.maxHeight
        fun at(scale: Float) = subcompose(scale) { DhikrContent(state, item, index, scale) }.single().measure(Constraints.fixedWidth(constraints.maxWidth))
        val natural = at(chosen)
        // The dhikr's own height at the chosen size, not the fitted one, decides between circle and bar.
        val long = CounterLayout.usesBar(natural.height.toDp().value, page.toDp().value)
        onMeasured(long)
        val room = (page - (if (long) CounterLayout.BAR_CLEARANCE else CounterLayout.FULL_CLEARANCE).dp.roundToPx()).coerceAtLeast(120.dp.roundToPx())
        val smaller = if (level == 0) DhikrTextSize.fitScales.drop(1) else emptyList()
        var scale = chosen
        val alone = natural.takeIf { it.height <= room }
            ?: smaller.firstNotNullOfOrNull { less -> scale = less; at(less).takeIf { it.height <= room } }
        // D281: the meaning never makes the dhikr smaller; when both do not fit, the page scrolls from the dhikr's start.
        val shown = if (alone != null && meaning == null) alone else {
            val both = if (alone == null) null else subcompose("meaning") { DhikrContent(state, item, index, scale, meaning) }.single().measure(Constraints.fixedWidth(constraints.maxWidth)).takeIf { it.height <= room }
            both ?: subcompose("scrolling") {
                Box(Modifier.verticalScroll(rememberScrollState())) { DhikrContent(state, item, index, scale, meaning) }
            }.single().measure(Constraints.fixed(constraints.maxWidth, room))
        }
        layout(constraints.maxWidth, page) { shown.place(0, (room - shown.height) / 2) }
    }
}

/** A text style at the page's [scale]; [lines] is the line height as a share of the letter size. */
private fun TextStyle.scaled(scale: Float, lines: Float = 1.5f) =
    copy(fontSize = fontSize * scale, lineHeight = fontSize * scale * lines, textAlign = TextAlign.Center)

@Composable
private fun DhikrContent(state: AdhkarState, item: AdhkarItem, index: Int, scale: Float, meaning: ShownMeaning? = null) = Column(
    Modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 12.dp),
    Arrangement.spacedBy(16.dp * scale), Alignment.CenterHorizontally,
) {
    val section = state.section
    val prayer = state.prayer
    @Composable fun Note(text: String, style: TextStyle = Type.footnote, color: Color = Horizon.muted) = Text(text, style = style.scaled(scale), color = color)

    // Only a Quran passage has a caption: other titles are the dhikr's first words.
    if (item.quranRef != null || item.segments.orEmpty().any { it.quran != null }) Note(tr(DhikrPresentation.title(item, section)))
    if (index == 0 && (section == AdhkarSection.MORNING || section == AdhkarSection.EVENING)) {
        Note("الحمد لله وحده، والصلاة والسلام على من لا نبي بعده", Type.subheadline)
    }
    if (item.id == AdhkarState.ISTIGHFAR) {
        val step = DhikrPresentation.istighfarStep(state.count(item))
        Column(verticalArrangement = Arrangement.spacedBy(10.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(step.text, style = Type.title2.inArabic().scaled(scale, 1.7f), color = Horizon.ink)
            Note("${step.label}: ${step.step}/${step.target}", Type.subheadline.semibold(), Horizon.accent)
        }
    } else DhikrWords(item, section, scale)
    meaning?.let { MeaningOfDhikr(it, scale) }
    if (DhikrPresentation.permitsOneWhenTired(item.id)) Column(verticalArrangement = Arrangement.spacedBy(7.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Note(tr("الأصل عشر مرات، وأجاز المصدر مرة واحدة عند الكسل."))
        if (state.usesOneWhenTired(item)) Note(tr("اخترت مرة واحدة لهذا اليوم"), Type.caption, Horizon.accent)
        else if (state.count(item) <= 1) Box(
            Modifier.clip(CircleShape).background(Horizon.accent.copy(alpha = 0.15f)).clickable(role = Role.Button) { state.chooseOneWhenTired(item) }
                .heightIn(min = 36.dp).padding(horizontal = 14.dp, vertical = 6.dp),
            Alignment.Center,
        ) { Text(tr("الاكتفاء بمرة عند الكسل"), style = Type.body, color = Horizon.accent, textAlign = TextAlign.Center) }
    }
    if (item.id == "AFTER_PRAYER_H70" && prayer != null) Note(
        if (prayer == Prayer.FAJR || prayer == Prayer.MAGHRIB) tr("سورة الإخلاص والفلق والناس: كل مجموعة ثلاث مرات بعد {}.", prayer.title)
        else tr("سورة الإخلاص والفلق والناس: كل مجموعة مرة واحدة بعد {}.", prayer.title),
    )
    DhikrPresentation.usageNote(item.id)?.let { Note(it) }
}

/** The approved words: the source's own text, and Quran passages from the official text. */
@Composable
private fun DhikrWords(item: AdhkarItem, section: AdhkarSection, scale: Float) =
    Column(verticalArrangement = Arrangement.spacedBy(14.dp * scale), horizontalAlignment = Alignment.CenterHorizontally) {
        val quran = LocalContext.current.waqar.library.quran
        @Composable fun Words(raw: String) {
            val text = DhikrPresentation.recitation(raw, item.id, section)
            if (text.isNotEmpty()) Text(text, style = Type.title2.inArabic().scaled(scale, 1.75f), color = Horizon.ink)
        }
        @Composable fun Passage(ref: QuranPassage) {
            if (quran != null) Text(passageText(ref, quran), style = Type.mushaf(26).scaled(scale, 2.22f), color = Horizon.ink)
        }
        if (item.id == "SLEEP_H99") {
            // The source's own words here describe the method; they are not said aloud.
            Text(tr("كيفية الأداء: اجمع كفيك، وانفث فيهما، واقرأ السور الثلاث، ثم امسح بهما ما استطعت من جسدك، بدءًا بالرأس والوجه. كرّر ذلك ثلاث مرات."),
                style = Type.footnote.scaled(scale), color = Horizon.muted)
            item.segments.orEmpty().mapNotNull { it.quran }.forEach {
                Text("بسم الله الرحمن الرحيم", style = Type.subheadline.inArabic().scaled(scale), color = Horizon.ink)
                Passage(it)
            }
        } else {
            item.segments.orEmpty().forEach { segment ->
                segment.text?.let { Words(it) }
                segment.quran?.let { Passage(it) }
            }
            item.bodyAr?.let { Words(it) }
            item.quranRef?.let { Passage(it) }
        }
    }

/**
 * The passage in one paragraph. One that starts inside a verse drops the verse's earlier words, counted
 * without a leading rub' al-hizb mark (D193).
 */
internal fun passageText(ref: QuranPassage, quran: QuranStore): String =
    (ref.fromAyah..ref.toAyah).mapNotNull { quran.verse(VerseKey(ref.surah, it)) }.mapIndexed { index, verse ->
        val shown = QuranStore.displayText(verse.uthmani)
        val from = ref.fromWord
        if (index > 0 || from == null || from <= 1) shown
        else shown.split(" ").let { if (it.first() == "\u06DE") it.drop(1) else it }.drop(from - 1).joinToString(" ")
    }.joinToString(" ")

/** The section's result, «أذكارك اليوم» and a button to the next unfinished list. */
@Composable
internal fun ClosingPage(state: AdhkarState, items: List<AdhkarItem>) = Column(
    Modifier.fillMaxSize().padding(horizontal = 22.dp),
    horizontalAlignment = Alignment.CenterHorizontally,
) {
    val done = items.all { state.isDone(it) }
    Icon(if (done) Icons.Rounded.Verified else Icons.Rounded.SportsScore, null, Modifier.padding(top = 24.dp, bottom = 16.dp).size(44.dp), tint = Horizon.accent)
    Text(if (done) tr("أتممت {}، تقبّل الله منك.", state.section.title) else tr("وصلت إلى آخر {}.", state.section.title),
        style = Type.title3.bold(), color = Horizon.ink, textAlign = TextAlign.Center)
    Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(vertical = 16.dp), Arrangement.spacedBy(16.dp), Alignment.CenterHorizontally) {
        DailyBoard(state)
        state.nextIncomplete?.let { next ->
            Row(
                Modifier.clip(CircleShape).background(Horizon.accent).clickable(role = Role.Button) { state.select(next) }
                    .heightIn(min = 46.dp).padding(horizontal = 18.dp),
                Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
            ) {
                Text(tr("تابع: {}", next.title), style = Type.subheadline.bold(), color = Horizon.onAccent)
                Icon(Icons.AutoMirrored.Rounded.ArrowForward, null, Modifier.size(18.dp), tint = Horizon.onAccent)
            }
        }
    }
}

@Composable
private fun DailyBoard(state: AdhkarState) = Column(Modifier.fillMaxWidth().horizonCard(20.dp).padding(16.dp)) {
    Text(tr("أذكارك اليوم"), Modifier.padding(bottom = 10.dp), style = Type.subheadline.bold(), color = Horizon.ink)
    state.board.forEachIndexed { index, section ->
        if (index > 0) HorizontalDivider(Modifier.padding(vertical = 9.dp), color = Horizon.track)
        val (done, total) = state.progress(section)
        Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
            Box(Modifier.size(8.dp).background(if (done >= total) Horizon.accent else if (done > 0) Horizon.gold else Horizon.track, CircleShape))
            Text(section.title, Modifier.weight(1f), style = Type.subheadline, color = if (done == 0) Horizon.muted else Horizon.ink)
            Text(if (done >= total) tr("اكتملت ✓") else if (done == 0) tr("لم تبدأ") else tr("{} من {}", done, total), style = Type.caption, color = Horizon.muted)
        }
    }
}
