package com.saudux.waqar.ui.more

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/** D215: the current language and the last one used before it, then the list of them all. */
@Composable
internal fun LanguageCard(ownersTitle: String? = null) {
    val app = LocalContext.current.waqar
    val current = app.languages.current
    var showsAll by remember { mutableStateOf(false) }
    // In two languages, so whoever cannot read the first finds the way back.
    val title = tr("اللغة") + " · " + if (current == Language.ENGLISH) "اللغة" else "Language"
    ChoiceCard(ownersTitle ?: title, null, Icons.Rounded.Language, 0x7C8FB5, 0x4A5C86) {
        SegmentedChoice(tr("اللغة"), app.languages.pair.map { it to it.ownName }, current, app::choose)
        OtherLanguagesButton(Modifier.fillMaxWidth()) { showsAll = true }
        HorizontalDivider(color = Horizon.track)
        MeaningLanguageRow()
    }
    if (showsAll) LanguageSheet({ showsAll = false }) { showsAll = false; app.choose(it) }
}

@Composable
internal fun OtherLanguagesButton(modifier: Modifier = Modifier, onClick: () -> Unit) = TextButton(onClick, modifier) {
    Icon(Icons.Rounded.Language, null, Modifier.size(18.dp), tint = Horizon.accent)
    Text(tr("لغات أخرى"), Modifier.padding(start = 8.dp), style = Type.subheadline.semibold(), color = Horizon.accent)
}

/** Every language by its own name, with its name in the language on screen under it. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun LanguageSheet(onDismiss: () -> Unit, onChoose: (Language) -> Unit) {
    val current = LocalContext.current.waqar.languages.current
    ModalBottomSheet(onDismiss, containerColor = Horizon.page) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(start = 20.dp, end = 20.dp, bottom = 32.dp), Arrangement.spacedBy(12.dp)) {
            Text(tr("اللغة"), Modifier.padding(horizontal = 4.dp).semantics { heading() }, style = Type.title2.bold(), color = Horizon.ink)
            Surface(shape = corners(18.dp), color = Horizon.card) {
                Column(Modifier.selectableGroup()) {
                    Language.entries.forEachIndexed { index, language ->
                        if (index > 0) HorizontalDivider(Modifier.padding(horizontal = 16.dp), color = Horizon.track)
                        LanguageRow(language, language == current) { onChoose(language) }
                    }
                }
            }
        }
    }
}

@Composable
private fun LanguageRow(language: Language, isCurrent: Boolean, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().selectable(isCurrent, role = Role.RadioButton, onClick = onClick).heightIn(min = 60.dp).padding(horizontal = 16.dp, vertical = 10.dp),
    Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
) {
    Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
        Text(language.ownName, style = Type.body.semibold(), color = Horizon.ink)
        Text(language.title, style = Type.caption, color = Horizon.muted)
    }
    if (isCurrent) Icon(Icons.Rounded.Check, null, Modifier.size(22.dp), tint = Horizon.accent)
}
