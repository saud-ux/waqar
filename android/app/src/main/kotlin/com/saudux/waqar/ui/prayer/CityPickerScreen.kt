package com.saudux.waqar.ui.prayer

import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Cancel
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.City
import com.saudux.waqar.core.CityCatalog
import com.saudux.waqar.core.PanelNumbers
import com.saudux.waqar.core.SearchNormalizer
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.home.RadarGlyph
import com.saudux.waqar.ui.home.rememberReducedMotion
import com.saudux.waqar.ui.readingSide
import com.saudux.waqar.waqar
import java.util.Locale
import kotlin.math.abs
import kotlin.math.min
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * The bundled cities, searched on the phone (D10). A chosen city stays until the user goes back to automatic.
 * D237: the owner's «تنزلق بنعومة» sheet (design 93 «١»), shown by the root over the page it was opened from:
 * the rows come in one after another, rows that stop matching fold away while typing and the typed letters
 * turn gold, the chosen row's check pops in, the sheet goes down, and the city and its times change.
 */
@Composable
fun CityPickerScreen() {
    val session = LocalContext.current.waqar.session
    val router = LocalRouter.current
    val focus = LocalFocusManager.current
    val scope = rememberCoroutineScope()
    val reduced = rememberReducedMotion()
    val list = rememberLazyListState()
    var query by rememberSaveable { mutableStateOf("") }
    var loaded by remember { mutableStateOf(session.cities != null) }
    var appeared by remember { mutableStateOf(false) }
    /** The row just tapped: its check pops in before the sheet goes down. */
    var chosen by remember { mutableStateOf<Int?>(null) }
    var toLocation by remember { mutableStateOf(false) }
    val useLocation = rememberUseLocation { if (router.stack(router.tab).lastOrNull() == Screen.CityPicker) router.back() }
    LaunchedEffect(Unit) { appeared = true; session.load(); loaded = true }
    LaunchedEffect(list.isScrollInProgress) { if (list.isScrollInProgress) focus.clearFocus() }

    val catalog = session.cities
    val searching = query.isNotBlank()
    val cities = remember(query, catalog) {
        if (catalog == null) emptyList() else if (searching) catalog.search(query, limit = 60) else suggestions(catalog, session.manualCity)
    }
    val duplicates = remember(cities) { cities.groupingBy(::key).eachCount().filterValues { it > 1 }.keys }
    val leaving = chosen != null || toLocation
    val marked = if (toLocation) null else chosen ?: session.manualCity?.id
    fun choose(city: City) {
        if (leaving) return
        chosen = city.id
        focus.clearFocus()
        // The check pops in, then the sheet goes down as the city and its times change.
        scope.launch {
            delay(if (reduced) 150 else 420)
            session.selectCity(city)
            if (router.stack(router.tab).lastOrNull() == Screen.CityPicker) router.back()
        }
    }
    fun myLocation() {
        if (leaving) return
        toLocation = true
        focus.clearFocus()
        useLocation()
    }

    Column(Modifier.fillMaxSize().background(Horizon.page)) {
        Box(Modifier.fillMaxWidth().padding(top = 8.dp), Alignment.Center) {
            Box(Modifier.size(36.dp, 5.dp).clip(CircleShape).background(Horizon.track))
        }
        Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 8.dp, top = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(tr("اختر مدينتك"), Modifier.weight(1f).semantics { heading() }, style = Type.title3.bold(), color = Horizon.ink)
            IconButton({ if (router.stack(router.tab).lastOrNull() == Screen.CityPicker) router.back() }) {
                Box(Modifier.size(28.dp).clip(CircleShape).background(Horizon.chip), Alignment.Center) {
                    Icon(Icons.Rounded.Close, tr("إغلاق"), Modifier.size(16.dp), tint = Horizon.muted)
                }
            }
        }
        LazyColumn(Modifier.fillMaxSize(), list, PaddingValues(start = 16.dp, end = 16.dp, top = 4.dp, bottom = 28.dp)) {
            item("search") { SearchField(query) { query = it } }
            item("location") {
                MyLocationRow(toLocation || (chosen == null && session.isAutomatic), ::myLocation)
            }
            if (catalog == null) item("state") {
                if (loaded) Message(tr("تعذّر تحميل قائمة المدن. استخدم تحديد الموقع بدلًا من ذلك."))
                else Box(Modifier.fillMaxWidth().padding(32.dp), Alignment.Center) { CircularProgressIndicator(color = WaqarPalette.forest) }
            }
            else {
                item("title") {
                    Text(tr("المدن"), Modifier.fillMaxWidth().padding(start = 4.dp, end = 4.dp, bottom = 6.dp).semantics { heading() },
                        style = Type.caption.bold(), color = Horizon.goldInk)
                }
                if (cities.isEmpty()) item("none") {
                    Message(tr("لا توجد مدينة بهذا الاسم في القائمة. جرّب كتابة الاسم بطريقة أخرى أو بالإنجليزية، أو استخدم تحديد الموقع."),
                        Modifier.animateItem())
                }
                itemsIndexed(cities, { _, city -> city.id }) { index, city ->
                    // Rows that stop matching fold away; the others close up smoothly.
                    val fold = if (reduced) null else tween<Float>(350, easing = CubicBezierEasing(0.3f, 0.8f, 0.3f, 1f))
                    Box(Modifier.animateItem(fadeInSpec = fold, fadeOutSpec = fold, placementSpec = if (reduced) null else tween(350, easing = CubicBezierEasing(0.3f, 0.8f, 0.3f, 1f)))) {
                        CityRow(city, city.id == marked, key(city) in duplicates, if (searching) query else null, index, appeared, reduced) { choose(city) }
                    }
                }
            }
        }
    }
}

/** `WaqarRTLTextField`: on the reading side whatever the keyboard's language is, and never rewriting what was typed. */
@Composable
private fun SearchField(text: String, onChange: (String) -> Unit) {
    val focus = LocalFocusManager.current
    val style = Type.body.copy(color = Horizon.ink, textAlign = readingSide)
    val hint = tr("ابحث عن مدينة")
    Row(
        Modifier.fillMaxWidth().padding(bottom = 10.dp).clip(corners(14.dp)).background(Horizon.card)
            .border(1.dp, Horizon.track, corners(14.dp)).heightIn(min = 48.dp).padding(start = 12.dp, end = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Rounded.Search, null, Modifier.size(19.dp), tint = Horizon.muted)
        BasicTextField(
            text, onChange, Modifier.weight(1f).padding(start = 8.dp, top = 10.dp, bottom = 10.dp).semantics { contentDescription = hint },
            textStyle = style, singleLine = true, cursorBrush = SolidColor(WaqarPalette.forest),
            keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, imeAction = ImeAction.Search),
            keyboardActions = KeyboardActions(onSearch = { focus.clearFocus() }),
        ) { field ->
            Box(Modifier.fillMaxWidth(), Alignment.CenterStart) {
                if (text.isEmpty()) Text(hint, style = style, color = Horizon.muted)
                field()
            }
        }
        if (text.isNotEmpty()) IconButton({ onChange("") }) { Icon(Icons.Rounded.Cancel, tr("مسح البحث"), Modifier.size(20.dp), tint = Horizon.muted) }
        else Box(Modifier.width(8.dp))
    }
}

/** Back to automatic location: what «استخدام موقعي الحالي» did before D237. */
@Composable
private fun MyLocationRow(marked: Boolean, onClick: () -> Unit) = Column {
    val touches = remember { MutableInteractionSource() }
    Row(
        Modifier.fillMaxWidth().pressable(touches).selectable(marked, touches, null, role = Role.Button, onClick = onClick)
            .padding(horizontal = 6.dp, vertical = 8.dp),
        Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
    ) {
        Box(Modifier.size(32.dp), Alignment.Center) { RadarGlyph(Modifier.size(22.dp)) }
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            Text(tr("موقعي الحالي"), style = Type.subheadline.bold(), color = WaqarPalette.forest)
            Text(tr("تلقائي · يتغيّر عندما تسافر"), style = Type.caption2, color = Horizon.muted)
        }
        Check(marked)
    }
    Box(Modifier.fillMaxWidth().padding(top = 4.dp, bottom = 10.dp).height(1.dp).background(Horizon.track))
}

@Composable
private fun Message(text: String, modifier: Modifier = Modifier) =
    Text(text, modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 8.dp), style = Type.subheadline, color = Horizon.muted)

@Composable
private fun CityRow(
    city: City, selected: Boolean, showCoordinates: Boolean, typed: String?, index: Int, appeared: Boolean, reduced: Boolean, onClick: () -> Unit,
) {
    // One after another as the sheet comes up (40 ms apart).
    val shown by animateFloatAsState(
        if (appeared || reduced) 1f else 0f,
        if (reduced) tween(0) else tween(450, 160 + 40 * min(index, 14), CubicBezierEasing(0.2f, 0.8f, 0.3f, 1f)), label = "row",
    )
    val touches = remember { MutableInteractionSource() }
    val gold = Horizon.gold
    Row(
        Modifier.fillMaxWidth().graphicsLayer { alpha = shown; translationY = (1 - shown) * 12.dp.toPx() }
            .clip(corners(12.dp)).background(if (selected) Horizon.goldSoft else Color.Transparent)
            .pressable(touches).selectable(selected, touches, null, role = Role.Button, onClick = onClick)
            .heightIn(min = 48.dp).padding(horizontal = 10.dp, vertical = 9.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            Text(highlighted(city.displayName, typed, gold), style = Type.subheadline.bold(), color = Horizon.ink)
            Text(detailLine(city, showCoordinates), style = Type.caption2, color = Horizon.muted)
        }
        Check(selected)
    }
}

/** A row gives a little under the finger (design 93). */
@Composable
private fun Modifier.pressable(touches: MutableInteractionSource): Modifier {
    val pressed by touches.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) 0.97f else 1f, tween(170), label = "press")
    val tint = Horizon.chip
    return graphicsLayer { scaleX = scale; scaleY = scale }.clip(corners(12.dp)).background(if (pressed) tint else Color.Transparent)
}

/** The green check, which pops in on the chosen row. */
@Composable
private fun Check(shown: Boolean) {
    val size by animateFloatAsState(if (shown) 1f else 0f, spring(0.5f, Spring.StiffnessMediumLow), label = "check")
    Box(
        Modifier.size(22.dp).graphicsLayer { scaleX = size.coerceAtLeast(0f); scaleY = scaleX; alpha = size.coerceIn(0f, 1f) }
            .clip(CircleShape).background(WaqarPalette.forest),
        Alignment.Center,
    ) { Icon(Icons.Rounded.Check, null, Modifier.size(14.dp), tint = Color.White) }
}

/** The typed letters in gold, found with the search's own folding (ة/ه, hamzas, harakat). */
private fun highlighted(name: String, typed: String?, gold: Color): AnnotatedString {
    val range = typed?.let { matchRange(it, name) } ?: return AnnotatedString(name)
    return buildAnnotatedString {
        append(name.substring(0, range.first))
        withStyle(SpanStyle(color = gold, fontWeight = FontWeight.Bold)) { append(name.substring(range.first, range.last + 1)) }
        append(name.substring(range.last + 1))
    }
}

/** Where the typed words fall in the name, letter for letter after folding both alike; null if they do not. */
internal fun matchRange(typed: String, name: String): IntRange? {
    val wanted = SearchNormalizer.key(typed)
    if (wanted.isEmpty()) return null
    val folded = StringBuilder()
    val owners = ArrayList<Int>()
    name.forEachIndexed { index, char ->
        val piece = if (char.isWhitespace()) " " else SearchNormalizer.key(char.toString())
        piece.forEach { folded.append(it); owners.add(index) }
    }
    val start = folded.indexOf(wanted)
    if (start < 0) return null
    return owners[start]..owners[start + wanted.length - 1]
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

/** Before typing: the chosen city, then the largest cities. The list has been Saudi only since D67. */
private fun suggestions(catalog: CityCatalog, current: City?): List<City> {
    val largest = catalog.cities.sortedByDescending { it.population }.take(PanelNumbers.of(PanelNumbers.Number.CITY_SUGGESTIONS).toInt())
    return if (current == null || largest.any { it.id == current.id }) largest else listOf(current) + largest
}
