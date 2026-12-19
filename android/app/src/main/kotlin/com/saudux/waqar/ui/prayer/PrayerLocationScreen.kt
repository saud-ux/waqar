package com.saudux.waqar.ui.prayer

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.activity.compose.LocalActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.EaseOut
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.Flight
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.NearMe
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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.vector.rememberVectorPainter
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.app.ActivityCompat
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.ResolvedPlace
import com.saudux.waqar.data.LocationDriver
import com.saudux.waqar.data.PlaceStatus
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlin.math.min

private enum class Way { AUTOMATIC, CITY }

/**
 * «الموقع» (D74): the two ways as one switch, a drawn map of Saudi Arabia with the place as a gold dot, the
 * city's name and today's times. There is no "always" choice: on Android WAQAR looks only while it is open.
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
    val ink by animateColorAsState(SettingsSky.ink(night), tween(400), label = "ink")

    SkyStatusBar(night)
    CompositionLocalProvider(LocalContentColor provides ink) {
        Column(Modifier.fillMaxSize().settingsSky(night)) {
            WaqarTopBar("الموقع", tint = ink) {
                IconButton({ night = !night }) {
                    Icon(if (night) Icons.Rounded.LightMode else Icons.Rounded.DarkMode, if (night) "خلفية فاتحة" else "خلفية داكنة", tint = ink)
                }
            }
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 24.dp),
                Arrangement.spacedBy(14.dp),
            ) {
                WaySwitch(way, night, ink) { chosenWay = it }
                SaudiMap(place, way == Way.AUTOMATIC, night)
                PlaceName(way, place, ink)
                if (place != null) TimesStrip(night, ink)
                if (way == Way.AUTOMATIC) PermissionBox(night, ink)
                else CityFooter(night, ink) { router.push(Screen.CityPicker) }
            }
        }
    }
}

@Composable
private fun WaySwitch(way: Way, night: Boolean, ink: Color, onChoose: (Way) -> Unit) = Row(
    Modifier.fillMaxWidth().background(if (night) Color.White.copy(alpha = 0.12f) else hex(0x16302A).copy(alpha = 0.08f), RoundedCornerShape(14.dp)).padding(4.dp),
    Arrangement.spacedBy(4.dp),
) {
    listOf(Way.AUTOMATIC to "موقعي تلقائيًا", Way.CITY to "مدينة أختارها").forEach { (target, title) ->
        val selected = way == target
        val shape = RoundedCornerShape(11.dp)
        val fill by animateColorAsState(hex(0xFFF9EC).copy(alpha = if (selected) 1f else 0f), tween(250), label = "way")
        Box(
            Modifier.weight(1f).shadow(if (selected) 2.dp else 0.dp, shape).background(fill, shape)
                .clip(shape).selectable(selected, role = Role.Tab) { onChoose(target) }.heightIn(min = 44.dp).padding(4.dp),
            Alignment.Center,
        ) {
            Text(title, style = if (selected) Type.subheadline.bold() else Type.subheadline.semibold(), textAlign = TextAlign.Center,
                color = if (selected) hex(0x16302A) else ink.copy(alpha = 0.8f))
        }
    }
}

// Name and times

@Composable
private fun PlaceName(way: Way, place: ResolvedPlace?, ink: Color) {
    val session = LocalContext.current.waqar.session
    val city = session.manualCity
    val region = remember(way, place, session.cities, city) {
        if (way == Way.CITY) city?.regionDisplayName
        // The list is Saudi only (D67), so a place far from every city in it has no region to show.
        else place?.point?.let { session.cities?.nearest(it) }?.takeIf { it.distanceKm <= 75 }?.city?.regionDisplayName
    }
    Column(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally) {
        Text(placeCaption(way, place != null, session.isAutomatic, session.placeStatus), style = Type.caption, color = ink.copy(alpha = 0.7f), textAlign = TextAlign.Center)
        Text(place?.let { session.city } ?: if (way == Way.CITY) "لم تختر مدينة" else "موقعي تلقائيًا", style = Type.largeTitle.bold(),
            textAlign = TextAlign.Center, maxLines = 1, autoSize = TextAutoSize.StepBased(minFontSize = 21.sp, maxFontSize = 36.sp, stepSize = 1.sp))
        if (region != null && place != null) Text(region, style = Type.subheadline, color = ink.copy(alpha = 0.7f), textAlign = TextAlign.Center)
    }
}

private fun placeCaption(way: Way, hasPlace: Boolean, automatic: Boolean, status: PlaceStatus): String = when {
    way == Way.CITY -> if (hasPlace) "مواقيتك محسوبة لـ" else "اختر مدينة لتبقى مواقيتك لها حتى أثناء السفر"
    !automatic -> "غير مستخدم الآن. اختر طريقة الإذن تحت."
    else -> when (status) {
        PlaceStatus.NotSet -> "اسمح بتحديد موقعك لعرض المواقيت"
        PlaceStatus.Locating -> "جاري تحديد المدينة…"
        PlaceStatus.LastKnown -> "آخر موقع موثوق محفوظ"
        is PlaceStatus.Unavailable -> status.explanation
        PlaceStatus.Resolved -> "يُحدَّد من موقعك الآن"
    }
}

@Composable
private fun TimesStrip(night: Boolean, ink: Color) {
    val session = LocalContext.current.waqar.session
    Row(
        Modifier.fillMaxWidth().background(SettingsSky.soft(night), RoundedCornerShape(18.dp)).padding(horizontal = 6.dp, vertical = 12.dp)
            .semantics(mergeDescendants = true) {},
    ) {
        Prayer.entries.forEach { prayer ->
            Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally) {
                Text(prayer.arabicName, style = Type.caption2, color = ink.copy(alpha = 0.7f), maxLines = 1)
                Text(session.today?.let { Arabic.clock(it.time(prayer), session.zone) } ?: "—", style = Type.time(16), maxLines = 1)
            }
        }
    }
}

// A fixed city

@Composable
private fun CityFooter(night: Boolean, ink: Color, onChoose: () -> Unit) {
    val session = LocalContext.current.waqar.session
    val city = session.city.takeIf { !session.isAutomatic }
    Column(Modifier.fillMaxWidth().padding(top = 6.dp), Arrangement.spacedBy(10.dp), Alignment.CenterHorizontally) {
        if (city != null) Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Rounded.Flight, null, Modifier.size(16.dp), tint = ink.copy(alpha = 0.75f))
            Text("لو سافرت، تبقى المواقيت " + if (city.startsWith("ال")) "لل" + city.drop(2) else "لـ$city", Modifier.weight(1f, fill = false), style = Type.caption, color = ink.copy(alpha = 0.75f), textAlign = TextAlign.Center)
        }
        val shape = RoundedCornerShape(16.dp)
        Box(
            Modifier.fillMaxWidth().shadow(8.dp, shape).background(SettingsSky.gold(night), shape).clip(shape)
                .clickable(role = Role.Button, onClick = onChoose).heightIn(min = 52.dp).padding(8.dp),
            Alignment.Center,
        ) { Text(if (city != null) "غيّر المدينة" else "اختر مدينة", style = Type.body.bold(), color = SettingsSky.onGold) }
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
private fun PermissionBox(night: Boolean, ink: Color) {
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
    val soft = SettingsSky.soft(night)
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        val shape = RoundedCornerShape(18.dp)
        Row(
            Modifier.fillMaxWidth().background(soft, shape).clip(shape).selectable(inUse, role = Role.RadioButton, onClick = useLocation)
                .heightIn(min = 56.dp).padding(14.dp),
            Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
        ) {
            val ring = if (night) Color.White.copy(alpha = 0.35f) else WaqarPalette.sand
            val circle = if (inUse) Modifier.background(SettingsSky.gold(night), CircleShape) else Modifier.border(2.dp, ring, CircleShape)
            Box(Modifier.size(24.dp).then(circle), Alignment.Center) {
                if (inUse) Icon(Icons.Rounded.Check, null, Modifier.size(16.dp), tint = SettingsSky.onGold)
            }
            Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                Text("أثناء استخدام التطبيق", style = Type.subheadline.bold())
                Text("يتحدّث موقعك لما تفتح وقار", style = Type.caption, color = ink.copy(alpha = 0.7f))
            }
        }
        if (refusedForGood) {
            val button = RoundedCornerShape(16.dp)
            Row(
                Modifier.fillMaxWidth().background(soft, button).clip(button).clickable(role = Role.Button) {
                    context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)))
                }.heightIn(min = 48.dp).padding(8.dp),
                Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.Settings, null, Modifier.size(20.dp))
                Text("فتح إعدادات التطبيق في الجوال", style = Type.subheadline.semibold())
            }
        }
    }
}

// The map

/** (longitude, latitude) points of the border, simplified. */
private val outline = listOf(
    34.6 to 28.1, 36.5 to 29.4, 37.9 to 30.0, 39.0 to 32.0, 42.0 to 31.1, 44.7 to 29.2, 46.5 to 29.1,
    47.7 to 28.5, 48.4 to 28.5, 49.6 to 27.0, 50.2 to 26.2, 50.8 to 24.7, 51.6 to 24.2, 55.6 to 22.7,
    55.2 to 20.0, 52.0 to 19.0, 49.0 to 18.6, 47.0 to 17.0, 46.0 to 17.3, 44.0 to 17.4, 43.2 to 17.0,
    42.8 to 16.4, 42.0 to 18.5, 40.8 to 19.8, 39.2 to 21.5, 38.5 to 23.7, 37.0 to 25.0, 35.6 to 27.3,
)

/** Major cities, as faint reference dots. */
private val landmarks = listOf(
    46.67 to 24.71, 39.83 to 21.42, 39.17 to 21.54, 39.61 to 24.47, 50.10 to 26.43, 43.97 to 26.33,
    41.69 to 27.52, 42.50 to 18.22, 36.57 to 28.38, 42.55 to 16.89, 44.13 to 17.49, 49.59 to 25.38,
)

/** Keeps the country's proportions and centres it. */
private fun DrawScope.mapPoint(longitude: Double, latitude: Double): Offset {
    val scale = min((size.width - 24.dp.toPx()) / 22, (size.height - 20.dp.toPx()) / 16.5f)
    val left = (size.width - 22 * scale) / 2
    val top = (size.height - 16.5f * scale) / 2
    return Offset(left + (longitude - 34).toFloat() * scale, top + (32.5 - latitude).toFloat() * scale)
}

/** A simplified outline of Saudi Arabia: a drawing, not a map service. It says nothing to TalkBack. */
@Composable
private fun SaudiMap(place: ResolvedPlace?, automatic: Boolean, night: Boolean) = Box(Modifier.fillMaxWidth().height(230.dp)) {
    Canvas(Modifier.fillMaxSize()) {
        val border = Path().apply {
            outline.forEachIndexed { i, (lon, lat) -> mapPoint(lon, lat).let { if (i == 0) moveTo(it.x, it.y) else lineTo(it.x, it.y) } }
            close()
        }
        drawPath(border, Color.White.copy(alpha = if (night) 0.07f else 0.55f))
        drawPath(border, if (night) Color.White.copy(alpha = 0.38f) else hex(0x16302A).copy(alpha = 0.25f), style = Stroke(1.5.dp.toPx()))
        val faint = if (night) Color.White.copy(alpha = 0.35f) else hex(0x16302A).copy(alpha = 0.25f)
        landmarks.forEach { (lon, lat) -> drawCircle(faint, 2.5.dp.toPx(), mapPoint(lon, lat)) }
    }
    if (place != null && place.latitude in 16.0..33.0 && place.longitude in 34.0..56.0) PlaceDot(place, automatic, night)
}

/** The gold dot: it pulses, and glides to its new point when the place changes. */
@Composable
private fun PlaceDot(place: ResolvedPlace, automatic: Boolean, night: Boolean) {
    // A stiffness of 80 is the iPhone spring's 0.7 second response.
    val longitude by animateFloatAsState(place.longitude.toFloat(), spring(0.8f, 80f), label = "longitude")
    val latitude by animateFloatAsState(place.latitude.toFloat(), spring(0.8f, 80f), label = "latitude")
    val pulse by rememberInfiniteTransition(label = "place").animateFloat(0f, 1f, infiniteRepeatable(tween(2400, easing = EaseOut)), label = "pulse")
    val arrow = rememberVectorPainter(Icons.Rounded.NearMe)
    val gold = SettingsSky.gold(night)
    Canvas(Modifier.fillMaxSize()) {
        val at = mapPoint(longitude.toDouble(), latitude.toDouble())
        val radius = (if (automatic) 14 else 8).dp.toPx()
        drawCircle(gold.copy(alpha = 0.35f * 0.8f * (1 - pulse)), 15.dp.toPx() * (0.4f + 2.4f * pulse), at)
        val below = at + Offset(0f, 4.dp.toPx())
        val blur = radius + 6.dp.toPx()
        drawCircle(Brush.radialGradient(0.5f to Color.Black.copy(alpha = 0.2f), 1f to Color.Transparent, center = below, radius = blur), blur, below)
        drawCircle(gold, radius, at)
        if (automatic) {
            val side = 14.dp.toPx()
            translate(at.x - side / 2, at.y - side / 2) { with(arrow) { draw(Size(side, side), colorFilter = ColorFilter.tint(SettingsSky.onGold)) } }
        }
        drawCircle(if (night) hex(0xFFF9EC) else Color.White, radius - 1.5.dp.toPx(), at, style = Stroke(3.dp.toPx()))
    }
}
