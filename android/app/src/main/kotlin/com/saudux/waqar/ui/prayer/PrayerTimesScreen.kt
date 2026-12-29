package com.saudux.waqar.ui.prayer

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.HistoryToggleOff
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.MethodResolution
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.PrayerTimeline
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PlaceStatus
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.EmptyState
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.WaqarPage
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.home.corner
import com.saudux.waqar.ui.home.hasLargeText
import com.saudux.waqar.ui.home.softShadow
import com.saudux.waqar.ui.home.text
import com.saudux.waqar.ui.home.ticking
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.ZoneId

@Composable
fun PrayerTimesScreen() = LocalContext.current.waqar.session.let { PrayerTimes(it, it.days, Instant::now) }

/**
 * Today's five prayers and sunrise. The prayer whose time it is now is larger and filled with its own colour.
 * Between the name and the time, one dot per rak'ah of the regular sunnah before and after (D56, D57).
 * [days] and [now] are apart from the session so that pictures can show any hour.
 */
@Composable
internal fun PrayerTimes(session: WaqarSession, days: List<PrayerDay>, now: () -> Instant) = WaqarPage(tr("مواقيت الصلاة")) {
    val at = ticking(now, 60_000, session.clock)
    val day = PrayerTimeline.today(days, at)
    // A prayer tapped to read its counts; the current prayer always shows its own.
    var selected by rememberSaveable { mutableStateOf<Prayer?>(null) }
    if (day == null) NoTimes(session)
    else {
        val current = currentPrayer(days, day, at)
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            for (prayer in Prayer.entries) {
                TimeRow(prayer, prayer.title, day.time(prayer), session.zone, prayer == current, prayer == selected && prayer != current) {
                    selected = if (selected == prayer || prayer == current) null else prayer
                }
                if (prayer == Prayer.FAJR) TimeRow(null, tr("الشروق"), day.sunrise, session.zone, isCurrent = false, isSelected = false) {}
            }
        }
    }
}

/** The prayer whose time has entered and not ended. Fajr ends at sunrise, so nothing is marked from then until Dhuhr. */
internal fun currentPrayer(days: List<PrayerDay>, day: PrayerDay, at: Instant): Prayer? =
    PrayerTimeline.current(days, at)?.prayer?.takeUnless { it == Prayer.FAJR && day.sunrise != null && at >= day.sunrise }

/** Why there are no times, in plain words. Times are never invented. */
fun prayerEmptyMessage(session: WaqarSession): String = when {
    session.place == null -> when (val status = session.placeStatus) {
        is PlaceStatus.Unavailable -> tr(status.explanation)
        PlaceStatus.Locating -> tr("جارٍ تحديد موقعك…")
        else -> tr("حدّد موقعك أو اختر مدينتك لعرض المواقيت الفعلية.")
    }
    session.method is MethodResolution.NeedsUserChoice -> tr("اختر طريقة الحساب المعتمدة في بلدك من إعدادات الصلاة.")
    session.calculationUnavailable -> tr("لا تُحسب مواقيت موثوقة لهذا اليوم في موقعك (الشمس لا تشرق أو لا تغرب).")
    else -> tr("لا توجد مواقيت محسوبة حاليًا.")
}

@Composable
private fun NoTimes(session: WaqarSession) = Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally) {
    val router = LocalRouter.current
    EmptyState(Icons.Rounded.HistoryToggleOff, tr("المواقيت غير متاحة"), prayerEmptyMessage(session))
    when {
        session.place == null -> ForestButton(tr("حدّد موقعك أو مدينتك")) { router.push(Screen.PrayerLocation) }
        session.method is MethodResolution.NeedsUserChoice -> ForestButton(tr("اختر طريقة الحساب")) { router.push(Screen.PrayerAdvanced) }
    }
}

@Composable
private fun ForestButton(title: String, onClick: () -> Unit) =
    Button(onClick, Modifier.heightIn(min = 48.dp), colors = ButtonDefaults.buttonColors(WaqarPalette.forest, Color.White)) {
        Text(title, style = Type.subheadline.bold())
    }

private val NO_SUNNAH: String get() = tr("لا سنّة راتبة لها")

private data class Sunnah(val before: Int, val after: Int) {
    val spoken: List<String>
        get() = listOfNotNull(
            tr("السنّة قبلها {}", rakahs(before)).takeIf { before > 0 },
            tr("السنّة بعدها {}", rakahs(after)).takeIf { after > 0 },
        ).ifEmpty { listOf(NO_SUNNAH) }

    private fun rakahs(count: Int) = Arabic.count(count, "ركعة", "ركعتان", "ركعات")
}

/** The twelve regular rak'ahs of a day, as the owner approved them. Shown only; nothing is tracked. */
private val Prayer.sunnah: Sunnah
    get() = when (this) {
        Prayer.FAJR -> Sunnah(2, 0)
        Prayer.DHUHR -> Sunnah(4, 2)
        Prayer.ASR -> Sunnah(0, 0)
        Prayer.MAGHRIB, Prayer.ISHA -> Sunnah(0, 2)
    }

/** Each prayer's own colour, from the time of day it belongs to. */
private val Prayer.colors: Pair<Long, Long>
    get() = when (this) {
        Prayer.FAJR -> 0x7C8FCBL to 0x4A5C9EL
        Prayer.DHUHR -> 0xC99A2EL to 0x9C6F16L
        Prayer.ASR -> 0xDB9647L to 0xAE6A22L
        Prayer.MAGHRIB -> 0xB9605FL to 0x7C2F3CL
        Prayer.ISHA -> 0x5B5FA3L to 0x2D2F66L
    }

/** [prayer] is null for sunrise, which has no sunnah and cannot be tapped. */
@Composable
private fun TimeRow(prayer: Prayer?, name: String, time: Instant?, zone: ZoneId, isCurrent: Boolean, isSelected: Boolean, onTap: () -> Unit) {
    val detailed = isCurrent || isSelected
    val ink by animateColorAsState(if (isCurrent) Color.White else if (prayer == null) WaqarPalette.muted else WaqarPalette.ink, tween(250), label = "ink")
    val height by animateDpAsState(if (isCurrent) 82.dp else if (isSelected) 70.dp else 56.dp, tween(250), label = "height")
    val shape = corners(if (detailed) 22.dp else 18.dp)
    val (light, deep) = prayer?.colors ?: (0L to 0L)
    val spoken = listOfNotNull(time?.let { Arabic.time(it, zone) } ?: tr("الوقت غير متاح"), tr("وقتها الآن").takeIf { isCurrent }) + prayer?.sunnah?.spoken.orEmpty()
    Box(
        Modifier.fillMaxWidth().heightIn(min = height)
            .then(
                if (isCurrent) Modifier.softShadow(shape, hex(deep).copy(alpha = 0.35f), 10.dp, 6.dp).background(corner(light, deep), shape)
                else Modifier.background(WaqarPalette.cream, shape),
            )
            .then(if (isSelected) Modifier.border(2.dp, hex(light), shape) else Modifier)
            .clip(shape)
            .then(if (prayer != null) Modifier.clickable(onClickLabel = tr("يعرض عدد السنن الرواتب لهذه الصلاة"), role = Role.Button, onClick = onTap) else Modifier)
            .semantics(mergeDescendants = true) { contentDescription = name; stateDescription = spoken.joinToString(tr("، ")) }
            .padding(horizontal = 16.dp),
        Alignment.Center,
    ) {
        val weight = if (detailed) FontWeight.Bold else if (prayer == null) FontWeight.Medium else FontWeight.SemiBold
        // At the largest text sizes the marks go under the name and the time.
        if (hasLargeText) Column(Modifier.clearAndSetSemantics {}.padding(vertical = 12.dp), Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) {
            Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
                Name(name, if (isCurrent) 22 else 17, weight, ink, Modifier.weight(1f))
                Clock(time, zone, if (isCurrent) 24 else 19, ink, Modifier.weight(1f))
            }
            if (prayer != null) SunnahMarks(prayer.sunnah, isCurrent, detailed, ink)
        } else Row(Modifier.clearAndSetSemantics {}, Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            // One grid for every row, so the dots stay in their columns.
            Name(name, if (isCurrent) 22 else 17, weight, ink, Modifier.width(70.dp))
            Box(Modifier.weight(1f), Alignment.Center) { if (prayer != null) SunnahMarks(prayer.sunnah, isCurrent, detailed, ink) }
            Clock(time, zone, if (isCurrent) 24 else 19, ink, Modifier.width(86.dp))
        }
    }
}

@Composable
private fun Name(name: String, size: Int, weight: FontWeight, ink: Color, modifier: Modifier) =
    Text(name, modifier, ink, maxLines = 1, softWrap = false, style = text(size.toDouble(), weight), autoSize = shrinking(size))

/** «2:50 م», the letter smaller and quieter. */
@Composable
private fun Clock(time: Instant?, zone: ZoneId, size: Int, ink: Color, modifier: Modifier) = Text(
    buildAnnotatedString {
        if (time == null) append("—") else {
            withStyle(SpanStyle(fontFamily = WaqarFonts.rubik, fontFeatureSettings = "tnum")) { append(Arabic.clock(time, zone)) }
            withStyle(SpanStyle(ink.copy(alpha = 0.8f), fontSize = (12f / size).em)) { append(" " + Arabic.half(time.atZone(zone).hour)) }
        }
    },
    modifier, ink, maxLines = 1, softWrap = false, style = text(size.toDouble()).copy(textAlign = TextAlign.End), autoSize = shrinking(size),
)

private fun shrinking(size: Int) = TextAutoSize.StepBased((size * 0.7).sp, size.sp, 0.5.sp)

/** The obligatory prayer's mark with its sunnah on either side, and the counts under them when [detailed]. */
@Composable
private fun SunnahMarks(sunnah: Sunnah, isCurrent: Boolean, detailed: Boolean, ink: Color) =
    Column(verticalArrangement = Arrangement.spacedBy(4.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Sides({ Dots(sunnah.before, isCurrent) }, {
            Spacer(Modifier.size(11.dp).rotate(45f).background(if (isCurrent) Color.White else WaqarPalette.forest, corners(3.dp)))
        }, { Dots(sunnah.after, isCurrent) })
        if (detailed) {
            if (sunnah.before == 0 && sunnah.after == 0) Count(NO_SUNNAH, ink)
            else Sides({ if (sunnah.before > 0) Count(tr("{} قبلها", sunnah.before), ink) }, {}, { if (sunnah.after > 0) Count(tr("{} بعدها", sunnah.after), ink) })
        }
    }

/** Always its full width, so a narrow phone never squeezes the last column. */
@Composable
private fun Sides(before: @Composable () -> Unit, middle: @Composable () -> Unit, after: @Composable () -> Unit) = Row(Modifier.requiredWidth(136.dp), verticalAlignment = Alignment.CenterVertically) {
    Box(Modifier.width(48.dp), Alignment.CenterEnd) { before() }
    Box(Modifier.width(40.dp), Alignment.Center) { middle() }
    Box(Modifier.width(48.dp), Alignment.CenterStart) { after() }
}

@Composable
private fun Count(words: String, ink: Color) = Text(words, style = text(10.5, FontWeight.SemiBold), color = ink, maxLines = 1, softWrap = false,
    autoSize = TextAutoSize.StepBased(7.sp, 10.5.sp, 0.25.sp))

@Composable
private fun Dots(count: Int, isCurrent: Boolean) = Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
    repeat(count) { Box(Modifier.size(7.dp).background(if (isCurrent) Color.White else hex(0xC99A2E), CircleShape)) }
}
