package com.saudux.waqar.ui.qibla

import android.hardware.GeomagneticField
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.NearMe
import androidx.compose.material.icons.rounded.Smartphone
import androidx.compose.material.icons.rounded.TurnLeft
import androidx.compose.material.icons.rounded.TurnRight
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleStartEffect
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.adhkar.success
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * The Qibla compass (D47). A direction is never invented: the bearing needs a place, and live guidance
 * needs a good enough reading from the phone's own compass.
 */
@Composable
fun QiblaScreen() {
    val context = LocalContext.current
    val session = context.waqar.session
    val router = LocalRouter.current
    val haptics = LocalHapticFeedback.current
    val view = LocalView.current
    val compass = remember { QiblaCompass(context) { view.display?.rotation ?: 0 } }
    LifecycleStartEffect(compass) { compass.start(); onStopOrDispose { compass.stop() } }

    val point = session.place?.point
    val bearing = point?.let(QiblaMath::bearing)
    // Magnetic north to true north at the chosen place.
    val declination = remember(point) {
        point?.let { GeomagneticField(it.latitude.toFloat(), it.longitude.toFloat(), 0f, System.currentTimeMillis()).declination } ?: 0f
    }
    val heading = compass.heading?.let { QiblaMath.normalize(it + declination) }
    /** Positive: the Kaaba is to the right of where the top of the phone points. */
    val deviation = if (bearing != null && heading != null) QiblaMath.turn(bearing, heading) else null
    val aligned = deviation != null && abs(deviation) <= QiblaMath.TOLERANCE
    LaunchedEffect(aligned) { if (aligned) haptics.success() }

    val title = when {
        bearing == null -> tr("حدّد موقعك لتحديد القبلة")
        aligned -> tr("أنت الآن باتجاه القبلة")
        deviation == null -> tr("تم حساب اتجاه القبلة")
        deviation > 0 -> tr("الكعبة إلى يمينك")
        else -> tr("الكعبة إلى يسارك")
    }
    // Nothing is shown while the live guidance works (D81, D84).
    val guidance = when {
        bearing == null -> tr("اختر مدينتك أو فعّل الموقع من إعدادات الصلاة.")
        !compass.isAvailable -> tr("حساس الاتجاه غير متاح. الزاوية محسوبة من المدينة، وليست توجيهًا حيًا.")
        heading == null -> tr("للمحاذاة الحية أبعد الهاتف عن المعادن وحرّكه بهدوء للمعايرة.")
        else -> null
    }

    Column(
        Modifier.fillMaxSize().background(Horizon.page).statusBarsPadding().verticalScroll(rememberScrollState())
            .padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 28.dp),
        Arrangement.spacedBy(14.dp), Alignment.CenterHorizontally,
    ) {
        Header(session.city, deviation.takeIf { !aligned })
        QiblaDial(deviation, heading, bearing, aligned, Modifier.padding(top = 4.dp).widthIn(max = 310.dp).fillMaxWidth())
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            if (aligned) Icon(Icons.Rounded.CheckCircle, null, Modifier.size(22.dp), tint = Horizon.accent)
            Text(title, style = Type.title3.bold(), color = Horizon.ink, textAlign = TextAlign.Center)
        }
        if (PanelSettings.shows(PanelLook.Part.QIBLA_FACTS)) Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), Arrangement.spacedBy(10.dp)) {
            val degrees = bearing?.roundToInt()
            Fact(tr("اتجاه القبلة"), if (degrees == null) "—°" else "\u2066$degrees°\u2069", hex(0x3F8A63), hex(0x1F4A35), Modifier.weight(1f),
                spoken = degrees?.let { tr("زاوية اتجاه القبلة، {} درجة من الشمال الحقيقي", it) })
            Fact(tr("المسافة إلى مكة"), point?.let { distance(it.distanceMeters(QiblaMath.kaaba) / 1000) } ?: "—", hex(0xD6A954), hex(0xA5742C), Modifier.weight(1f))
        }
        if (guidance != null) Guidance(guidance)
        if (point == null) Row(
            Modifier.clip(CircleShape).background(Horizon.accent).clickable(role = Role.Button) { router.push(Screen.CityPicker) }
                .heightIn(min = 44.dp).padding(horizontal = 20.dp),
            Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.NearMe, null, Modifier.size(18.dp), tint = Horizon.onAccent)
            Text(tr("اختيار المدينة"), style = Type.subheadline.semibold(), color = Horizon.onAccent)
        }
    }
}

/** Whole kilometres, and whole tens from 100 km on. */
internal fun distance(km: Double): String = tr("{} كم", if (km >= 100) (km / 10).roundToInt() * 10 else km.roundToInt())

/** Title and city; on the other side, how far to turn while not aligned. */
@Composable
private fun Header(city: String?, turn: Double?) = Row(Modifier.fillMaxWidth().padding(horizontal = 4.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
    Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
        Text(tr("القبلة"), Modifier.semantics { heading() }, style = Type.largeTitle.bold(), color = Horizon.ink)
        // Without a place the line stays: it says why there is no direction.
        if (city == null || PanelSettings.shows(PanelLook.Part.QIBLA_CITY)) Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Rounded.NearMe, null, Modifier.size(16.dp), tint = Horizon.muted)
            Text(city ?: tr("الموقع غير محدد"), style = Type.subheadline, color = Horizon.muted)
        }
    }
    // The arrow is a real direction: never mirrored.
    if (turn != null) CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        Row(Modifier.background(Horizon.goldSoft, CircleShape).heightIn(min = 36.dp).padding(horizontal = 12.dp), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
            Icon(if (turn > 0) Icons.Rounded.TurnRight else Icons.Rounded.TurnLeft, null, Modifier.size(18.dp), tint = Horizon.goldInk)
            Text("\u2066${abs(turn).roundToInt()}°\u2069".let { if (turn > 0) tr("استدر يمينًا {}", it) else tr("استدر يسارًا {}", it) }, style = Type.footnote.bold(), color = Horizon.goldInk)
        }
    }
}

/** A coloured fact tile, in the gradients of Home's shortcut tiles (D45). */
@Composable
private fun Fact(title: String, value: String, top: Color, bottom: Color, modifier: Modifier, spoken: String? = null) {
    val shape = corners(20.dp)
    Box(
        modifier.fillMaxHeight().shadow(6.dp, shape, ambientColor = bottom, spotColor = bottom).background(Brush.linearGradient(listOf(top, bottom)), shape).clip(shape)
            .then(if (spoken == null) Modifier.semantics(mergeDescendants = true) {} else Modifier.clearAndSetSemantics { contentDescription = spoken }),
    ) {
        Box(Modifier.offset((-22).dp, (-28).dp).size(70.dp).background(Color.White.copy(alpha = 0.14f), CircleShape))
        Column(Modifier.heightIn(min = 88.dp).padding(horizontal = 14.dp, vertical = 10.dp).align(Alignment.CenterStart), Arrangement.spacedBy(2.dp, Alignment.CenterVertically)) {
            Text(value, style = Type.time(26).copy(textDirection = if (Words.language.isRtl) TextDirection.Rtl else TextDirection.Ltr), color = Color.White)
            Text(title, style = Type.caption, color = Color.White.copy(alpha = 0.9f))
        }
    }
}

@Composable
private fun Guidance(text: String) = Row(Modifier.fillMaxWidth().horizonCard(20.dp).padding(12.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
    Box(Modifier.size(38.dp).background(Horizon.soft, corners(12.dp)), Alignment.Center) {
        Icon(Icons.Rounded.Smartphone, null, Modifier.size(20.dp), tint = Horizon.accent)
    }
    Text(text, Modifier.weight(1f), style = Type.footnote, color = Horizon.muted)
}
