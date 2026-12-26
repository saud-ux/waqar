package com.saudux.waqar.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.more.LanguageSheet
import com.saudux.waqar.ui.more.OtherLanguagesButton
import com.saudux.waqar.ui.prayer.AppIcon
import com.saudux.waqar.waqar

/** The first thing a new user sees (D215): the phone's own language first, then Arabic and English. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun LanguageWelcome() {
    val app = LocalContext.current.waqar
    val first = app.languages.current
    val offered = listOf(first, Language.ARABIC, Language.ENGLISH).distinct()
    var showsAll by remember { mutableStateOf(false) }
    if (showsAll) return LanguageSheet({ showsAll = false }, app::choose)
    // Closed without a choice, it is the phone's language.
    ModalBottomSheet({ app.choose(first) }, containerColor = Horizon.page) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(start = 25.dp, end = 25.dp, bottom = 32.dp),
            Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally,
        ) {
            AppIcon(64.dp)
            Text(tr("أهلًا بك في وقار"), Modifier.padding(bottom = 6.dp).semantics { heading() }, style = Type.title2.bold(), color = Horizon.ink, textAlign = TextAlign.Center)
            for (language in offered) {
                if (language == first) PrimaryButton(language.ownName, Modifier.fillMaxWidth()) { app.choose(language) }
                else SecondaryButton(language.ownName, Modifier.fillMaxWidth()) { app.choose(language) }
            }
            if (Language.entries.size > offered.size) OtherLanguagesButton { showsAll = true }
            Text(tr("يمكنك تغييرها لاحقًا من «المزيد»"), style = Type.footnote, color = Horizon.muted, textAlign = TextAlign.Center)
        }
    }
}
