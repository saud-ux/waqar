package com.saudux.waqar.ui.prayer

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Cancel
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.NearMe
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.City
import com.saudux.waqar.core.CityCatalog
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.readingSide
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.util.Locale
import kotlin.math.abs

/** The bundled cities, searched on the phone (D10). A chosen city stays until the user goes back to automatic. */
@Composable
fun CityPickerScreen() {
    val session = LocalContext.current.waqar.session
    val router = LocalRouter.current
    val focus = LocalFocusManager.current
    val list = rememberLazyListState()
    var query by rememberSaveable { mutableStateOf("") }
    var loaded by remember { mutableStateOf(session.cities != null) }
    val useLocation = rememberUseLocation { router.back() }
    LaunchedEffect(Unit) { session.load(); loaded = true }
    LaunchedEffect(list.isScrollInProgress) { if (list.isScrollInProgress) focus.clearFocus() }

    val catalog = session.cities
    val searching = query.isNotBlank()
    val cities = remember(query, catalog) {
        if (catalog == null) emptyList() else if (searching) catalog.search(query, limit = 60) else largest(catalog)
    }
    val duplicates = remember(cities) { cities.groupingBy(::key).eachCount().filterValues { it > 1 }.keys }
    val current = session.manualCity
    fun choose(city: City) { session.selectCity(city); router.back() }

    Column(Modifier.fillMaxSize().background(WaqarPalette.ivory)) {
        WaqarTopBar(tr("اختيار المدينة"))
        LazyColumn(Modifier.fillMaxSize(), list, PaddingValues(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 28.dp)) {
            item("search") {
                Group { SearchField(query) { query = it } }
                Text(tr("قائمة المدن محفوظة على جهازك وتعمل دون اتصال بالإنترنت."), Modifier.padding(horizontal = 16.dp, vertical = 8.dp),
                    style = Type.footnote, color = WaqarPalette.muted)
            }
            if (!session.isAutomatic) item("location") {
                Group(Modifier.padding(top = 12.dp)) {
                    Row(Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = useLocation).heightIn(min = 48.dp).padding(horizontal = 16.dp, vertical = 12.dp),
                        Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                        Icon(Icons.Rounded.NearMe, null, Modifier.size(20.dp), tint = WaqarPalette.forest)
                        Text(tr("استخدام موقعي الحالي بدلًا من المدينة المختارة"), style = Type.body, color = WaqarPalette.forest)
                    }
                }
            }
            if (!searching && current != null) item("current") {
                Header(tr("المدينة المختارة"))
                Group { CityRow(current, selected = true, showCoordinates = false) { choose(current) } }
            }
            if (catalog == null) item("state") {
                if (loaded) Message(tr("تعذّر تحميل قائمة المدن. استخدم تحديد الموقع بدلًا من ذلك."))
                else Box(Modifier.fillMaxWidth().padding(32.dp), Alignment.Center) { CircularProgressIndicator(color = WaqarPalette.forest) }
            }
            else {
                item("title") { Header(if (searching) tr("النتائج") else tr("مدن مقترحة")) }
                if (cities.isEmpty()) item("state") {
                    Message(tr("لا توجد مدينة بهذا الاسم في القائمة. جرّب كتابة الاسم بطريقة أخرى أو بالإنجليزية، أو استخدم تحديد الموقع."))
                }
                itemsIndexed(cities, { _, city -> city.id }) { index, city ->
                    val top = if (index == 0) 20.dp else 0.dp
                    val bottom = if (index == cities.lastIndex) 20.dp else 0.dp
                    Column(Modifier.clip(RoundedCornerShape(top, top, bottom, bottom)).background(WaqarPalette.cream)) {
                        CityRow(city, city.id == current?.id, key(city) in duplicates) { choose(city) }
                        if (index < cities.lastIndex) HorizontalDivider(Modifier.padding(start = 16.dp), color = WaqarPalette.sand.copy(alpha = 0.35f))
                    }
                }
            }
        }
    }
}

@Composable
private fun Group(modifier: Modifier = Modifier, content: @Composable () -> Unit) =
    Box(modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(WaqarPalette.cream)) { content() }

@Composable
private fun Header(title: String) =
    Text(title, Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 22.dp, bottom = 8.dp).semantics { heading() },
        style = Type.footnote.semibold(), color = WaqarPalette.muted)

@Composable
private fun Message(text: String) = Group { Text(text, Modifier.padding(16.dp), style = Type.subheadline, color = WaqarPalette.muted) }

/** `WaqarRTLTextField`: on the reading side whatever the keyboard's language is, and never rewriting what was typed. */
@Composable
private fun SearchField(text: String, onChange: (String) -> Unit) {
    val focus = LocalFocusManager.current
    val style = Type.body.copy(color = WaqarPalette.ink, textAlign = readingSide)
    val hint = tr("ابحث باسم المدينة بالعربية أو الإنجليزية")
    Row(Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(start = 16.dp, end = 4.dp), verticalAlignment = Alignment.CenterVertically) {
        BasicTextField(
            text, onChange, Modifier.weight(1f).padding(vertical = 10.dp).semantics { contentDescription = hint },
            textStyle = style, singleLine = true, cursorBrush = SolidColor(WaqarPalette.forest),
            keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, imeAction = ImeAction.Search),
            keyboardActions = KeyboardActions(onSearch = { focus.clearFocus() }),
        ) { field ->
            Box(Modifier.fillMaxWidth(), Alignment.CenterStart) {
                if (text.isEmpty()) Text(hint, style = style, color = WaqarPalette.muted)
                field()
            }
        }
        if (text.isNotEmpty()) IconButton({ onChange("") }) { Icon(Icons.Rounded.Cancel, tr("مسح البحث"), Modifier.size(20.dp), tint = WaqarPalette.muted) }
    }
}

@Composable
private fun CityRow(city: City, selected: Boolean, showCoordinates: Boolean, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().selectable(selected, role = Role.Button, onClick = onClick).padding(horizontal = 16.dp, vertical = 11.dp),
    Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
) {
    Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
        Text(city.displayName, style = Type.headline, color = WaqarPalette.ink)
        Text(detailLine(city, showCoordinates), style = Type.caption, color = WaqarPalette.muted)
    }
    if (selected) Icon(Icons.Rounded.CheckCircle, null, tint = WaqarPalette.forest)
}

/** Two places with the same name and region are told apart by their coordinates. */
private fun detailLine(city: City, showCoordinates: Boolean): String = buildList {
    if (city.regionDisplayName.isNotEmpty() && city.regionDisplayName != city.displayName) add(city.regionDisplayName)
    add(city.countryDisplayName)
    if (showCoordinates) add(coordinate(city.latitude, tr("ش|جهة"), tr("ج|جهة")) + " " + coordinate(city.longitude, tr("ق|جهة"), tr("غ|جهة")))
}.joinToString(tr("، "))

private fun coordinate(value: Double, positive: String, negative: String) =
    String.format(Locale.US, "%.2f", abs(value)) + "° " + if (value >= 0) positive else negative

private fun key(city: City) = "${city.displayName}|${city.regionDisplayName}|${city.countryCode}"

/** Before typing: the largest cities. The list has been Saudi only since D67. */
private fun largest(catalog: CityCatalog): List<City> = catalog.cities.sortedByDescending { it.population }.take(12)
