package com.saudux.waqar.ui.prayer

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.LocalActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.app.ActivityCompat
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.ResolvedPlace
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.BackgroundLocation
import com.saudux.waqar.data.LocationDriver
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.PlaceStatus
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlin.math.min

private enum class Way { AUTOMATIC, CITY }

/**
 * «الموقع» (D74, D222): the two ways as one switch, a drawn map of Saudi Arabia with the place as a gold mark, the
 * city's name and today's times with the next prayer in gold. A chosen city has its quick cities below; the phone's
 * own place has the card that is a sky. On Android WAQAR looks only while it is open, and the card says so.
 */
@Composable
fun PrayerLocationScreen() {
    val context = LocalContext.current
    val session = context.waqar.session
    val router = LocalRouter.current
    var night by context.waqar.prefs.settingsNight
    // The way on show. Null follows the saved mode; the switch only changes what is shown.
    var chosenWay by rememberSaveable { mutableStateOf<Way?>(null) }
    val automatic = session.isAutomatic
    val way = chosenWay ?: if (automatic) Way.AUTOMATIC else Way.CITY
    // The place the map and times describe, only when it belongs to the way on show.
    val place = session.place?.takeIf { (way == Way.AUTOMATIC) == automatic }
    val ink by animateColorAsState(LocationSky.ink(night), tween(400), label = "ink")

    SkyStatusBar(night)
    CompositionLocalProvider(LocalContentColor provides ink) {
        Column(Modifier.fillMaxSize().locationSky(night)) {
            WaqarTopBar(tr("الموقع"), tint = ink) {
                IconButton({ night = !night }) {
                    Icon(if (night) Icons.Rounded.LightMode else Icons.Rounded.DarkMode, if (night) tr("خلفية فاتحة") else tr("خلفية داكنة"), tint = ink)
                }
            }
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 24.dp),
                Arrangement.spacedBy(14.dp),
            ) {
                WaySwitch(way, night, ink) { chosenWay = it }
                SaudiMap(place, way == Way.AUTOMATIC, night)
                PlaceName(way, place, night)
                if (place != null) TimesStrip(night)
                if (way == Way.AUTOMATIC) AutomaticPlace(night) else CityChoice(night) { router.push(Screen.CityPicker) }
            }
        }
    }
}

@Composable
private fun WaySwitch(way: Way, night: Boolean, ink: Color, onChoose: (Way) -> Unit) = Row(
    Modifier.fillMaxWidth().background(LocationSky.track(night), RoundedCornerShape(15.dp)).padding(4.dp),
    Arrangement.spacedBy(4.dp),
) {
    listOf(Way.AUTOMATIC to tr("موقعي تلقائيًا"), Way.CITY to tr("مدينة أختارها")).forEach { (target, title) ->
        val selected = way == target
        val shape = RoundedCornerShape(12.dp)
        val fill by animateColorAsState(hex(0xFFF9EC).copy(alpha = if (selected) 1f else 0f), tween(250), label = "way")
        Box(
            Modifier.weight(1f).shadow(if (selected) 2.dp else 0.dp, shape).background(fill, shape)
                .clip(shape).selectable(selected, role = Role.Tab) { onChoose(target) }.heightIn(min = 44.dp).padding(4.dp),
            Alignment.Center,
        ) {
            Text(title, style = if (selected) Type.subheadline.bold() else Type.subheadline.semibold(), textAlign = TextAlign.Center,
                color = if (selected && night) hex(0x16302A) else ink)
        }
    }
}

// Name and times

@Composable
private fun PlaceName(way: Way, place: ResolvedPlace?, night: Boolean) {
    val session = LocalContext.current.waqar.session
    val city = session.manualCity
    val region = remember(way, place, session.cities, city) {
        if (way == Way.CITY) city?.regionDisplayName
        // The list is Saudi only (D67), so a place far from every city in it has no region to show.
        else place?.point?.let { session.cities?.nearest(it) }?.takeIf { it.distanceKm <= 75 }?.city?.regionDisplayName
    }
    Column(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally) {
        Text(placeCaption(way, place != null, session.isAutomatic, session.placeStatus), style = Type.footnote, color = LocationSky.muted(night), textAlign = TextAlign.Center)
        Text(place?.let { session.city } ?: if (way == Way.CITY) tr("لم تختر مدينة") else tr("موقعي تلقائيًا"), style = Type.largeTitle.bold(),
            textAlign = TextAlign.Center, maxLines = 1, autoSize = TextAutoSize.StepBased(minFontSize = 21.sp, maxFontSize = 38.sp, stepSize = 1.sp))
        if (region != null && place != null) Text(region, style = Type.subheadline, color = LocationSky.muted(night), textAlign = TextAlign.Center)
    }
}

private fun placeCaption(way: Way, hasPlace: Boolean, automatic: Boolean, status: PlaceStatus): String = when {
    way == Way.CITY -> if (hasPlace) tr("مواقيتك محسوبة لـ") else tr("اختر مدينة لتبقى مواقيتك لها حتى أثناء السفر")
    !automatic -> tr("غير مستخدم الآن. فعّله من الأسفل.")
    else -> when (status) {
        PlaceStatus.NotSet -> tr("اسمح بتحديد موقعك لعرض المواقيت")
        PlaceStatus.Locating -> tr("جاري تحديد المدينة…")
        PlaceStatus.LastKnown -> tr("آخر موقع موثوق محفوظ")
        is PlaceStatus.Unavailable -> tr(status.explanation)
        PlaceStatus.Resolved -> tr("يُحدَّد من موقعك الآن")
    }
}

/** Today's five times. The gold box is on the next prayer, and moves on by itself when its time comes. */
@Composable
private fun TimesStrip(night: Boolean) {
    val session = LocalContext.current.waqar.session
    val next = session.upcoming?.prayer
    BoxWithConstraints {
        // Five times side by side: the phone's large text grows them only as far as a whole time still fits.
        val room = ((maxWidth - 20.dp) / 5 / 52.dp).coerceAtLeast(0.7f)
        CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, min(LocalDensity.current.fontScale, room))) {
            Row(
                Modifier.fillMaxWidth().background(LocationSky.soft(night), RoundedCornerShape(20.dp)).padding(6.dp).height(IntrinsicSize.Min)
                    .semantics(mergeDescendants = true) {},
                Arrangement.spacedBy(2.dp),
            ) {
                Prayer.entries.forEach { prayer ->
                    val gold by animateColorAsState(LocationSky.gold(night).copy(alpha = if (prayer == next) 1f else 0f), tween(400), label = "next")
                    Column(
                        Modifier.weight(1f).fillMaxHeight().background(gold, RoundedCornerShape(14.dp)).heightIn(min = 58.dp).padding(vertical = 7.dp),
                        Arrangement.Center, Alignment.CenterHorizontally,
                    ) {
                        Text(prayer.title, style = Type.caption, color = if (prayer == next) SettingsSky.onGold else LocationSky.muted(night), maxLines = 1)
                        Text(session.today?.let { Arabic.clock(it.time(prayer), session.zone) } ?: "—", style = Type.time(17), maxLines = 1,
                            color = if (prayer == next) SettingsSky.onGold else LocalContentColor.current)
                    }
                }
            }
        }
    }
}

// A fixed city

/** Riyadh, Makkah, Madinah, Jeddah, Dammam, Abha, Tabuk and Hail, by their numbers in the city list. */
private val quickCities = listOf(108410, 104515, 109223, 105343, 110336, 110690, 101628, 106281)

@Composable
private fun CityChoice(night: Boolean, onAll: () -> Unit) {
    val session = LocalContext.current.waqar.session
    val chosen = session.manualCity
    // A city that is not one of the quick ones comes first while it is the chosen one.
    // D243: the panel's quick cities when it has a good list; read here, so a change shows at once.
    val panel = PanelSettings.quickCities(session.cities)
    val cities = remember(session.cities, chosen, panel) {
        val quick = (panel ?: quickCities).mapNotNull { session.cities?.city(it) }
        listOfNotNull(chosen?.takeIf { it !in quick }) + quick
    }
    Row(
        // The row runs to the edges of the screen, past the page's own margin.
        Modifier.layout { measurable, constraints ->
            val margin = 16.dp.roundToPx()
            val width = constraints.maxWidth + 2 * margin
            val row = measurable.measure(constraints.copy(minWidth = width, maxWidth = width))
            layout(constraints.maxWidth, row.height) { row.place(-margin, 0) }
        }.horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp).selectableGroup(),
        Arrangement.spacedBy(8.dp),
    ) {
        cities.forEach { city ->
            val selected = city == chosen
            val fill by animateColorAsState(if (selected) LocationSky.gold(night) else LocationSky.soft(night), tween(250), label = "city")
            Box(
                Modifier.background(fill, CircleShape).clip(CircleShape).selectable(selected, role = Role.RadioButton) { session.selectCity(city) }
                    .heightIn(min = 44.dp).padding(horizontal = 17.dp, vertical = 6.dp),
                Alignment.Center,
            ) { Text(city.displayName, style = Type.subheadline.bold(), color = if (selected) SettingsSky.onGold else LocalContentColor.current, maxLines = 1) }
        }
    }
    val shape = RoundedCornerShape(16.dp)
    Row(
        Modifier.fillMaxWidth().background(LocationSky.gold(night), shape).clip(shape).clickable(role = Role.Button, onClick = onAll).heightIn(min = 52.dp).padding(8.dp),
        Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
    ) {
        Icon(Icons.Rounded.Search, null, Modifier.size(22.dp), tint = SettingsSky.onGold)
        Text(tr("كل المدن"), style = Type.callout.bold(), color = SettingsSky.onGold)
    }
}

// The automatic location

/** Android's own question, then the phone's location. [after] runs whatever the answer was. */
@Composable
internal fun rememberUseLocation(after: () -> Unit): () -> Unit {
    val session = LocalContext.current.waqar.session
    val done by rememberUpdatedState(after)
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { session.useCurrentLocation(); done() }
    return { ask.launch(LocationDriver.PERMISSION) }
}

@Composable
private fun AutomaticPlace(night: Boolean) {
    val context = LocalContext.current
    val session = context.waqar.session
    val activity = LocalActivity.current
    var answers by rememberSaveable { mutableIntStateOf(0) }
    val useLocation = rememberUseLocation { answers++ }
    val inUse = session.isAutomatic && session.locationAllowed
    // After a second refusal Android shows no question and does not say so: it only stops offering to explain.
    val asked = answers > 0 || session.placeStatus is PlaceStatus.Unavailable
    val refusedForGood = session.isAutomatic && !session.locationAllowed && asked &&
        activity != null && !ActivityCompat.shouldShowRequestPermissionRationale(activity, LocationDriver.PERMISSION)
    // D233: «السماح طوال الوقت» is the second step, asked for only here, once the location itself is allowed.
    val declined = context.waqar.prefs.backgroundLocationDeclined
    val step = BackgroundLocation.step(Build.VERSION.SDK_INT, inUse, session.backgroundLocationAllowed, declined.value)
    val following = session.backgroundLocationAllowed
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        TravelCard(inUse, night, tr("حدّث موقعي وأنا مسافر"), { on ->
            when {
                on && step == BackgroundLocation.Step.READY -> tr("يُحدَّث موقعك وأنت مسافر، حتى لو كان وقار مغلقًا")
                on -> tr("يُحدَّث موقعك عندما تفتح وقار")
                following -> tr("اضغط هنا ليُحدَّث موقعك وأنت مسافر")
                else -> tr("اضغط هنا ليُحدَّث عندما تفتح وقار")
            }
        }) {
            // Another tap offers the background again after «ليس الآن».
            declined.value = false
            useLocation()
        }
        if (step == BackgroundLocation.Step.EXPLAIN) BackgroundAsk(night) { declined.value = true }
        if (refusedForGood) {
            val button = RoundedCornerShape(16.dp)
            Row(
                Modifier.fillMaxWidth().background(LocationSky.soft(night), button).clip(button).clickable(role = Role.Button) {
                    context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)))
                }.heightIn(min = 48.dp).padding(8.dp),
                Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.Settings, null, Modifier.size(20.dp))
                Text(tr("فتح إعدادات التطبيق في الجوال"), style = Type.subheadline.semibold())
            }
        }
    }
}

/** The short line before Android's second question (D233), with its button and «ليس الآن». */
@Composable
private fun BackgroundAsk(night: Boolean, notNow: () -> Unit) {
    val context = LocalContext.current
    val session = context.waqar.session
    var refused by rememberSaveable { mutableStateOf(false) }
    val askAndroid = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        session.readPermissions()
        if (!granted) refused = true
    }
    val ask = BackgroundLocation.ask(Build.VERSION.SDK_INT, refused)
    val card = RoundedCornerShape(16.dp)
    Column(Modifier.fillMaxWidth().background(LocationSky.soft(night), card).padding(14.dp).testTag("location.background"), Arrangement.spacedBy(10.dp)) {
        Text(BackgroundLocation.line(ask), style = Type.subheadline, color = LocationSky.ink(night))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            val pill = RoundedCornerShape(14.dp)
            Box(
                Modifier.weight(1f).background(LocationSky.gold(night), pill).clip(pill).clickable(role = Role.Button) {
                    if (ask == BackgroundLocation.Ask.APP_SETTINGS) context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)))
                    else askAndroid.launch(BackgroundLocation.PERMISSION)
                }.heightIn(min = 46.dp).padding(horizontal = 10.dp, vertical = 6.dp),
                Alignment.Center,
            ) { Text(BackgroundLocation.button(ask), style = Type.subheadline.bold(), color = SettingsSky.onGold, textAlign = TextAlign.Center) }
            Box(
                Modifier.clip(pill).clickable(role = Role.Button, onClick = notNow).heightIn(min = 46.dp).padding(horizontal = 14.dp),
                Alignment.Center,
            ) { Text(tr("ليس الآن"), style = Type.subheadline.semibold(), color = LocationSky.ink(night)) }
        }
    }
}
