package com.saudux.waqar.ui.calendar

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.EaseIn
import androidx.compose.animation.core.EaseOut
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Autorenew
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.shadow.Shadow
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.zIndex
import androidx.core.view.HapticFeedbackConstantsCompat
import androidx.core.view.ViewCompat
import com.saudux.waqar.core.AdhkarCatalog
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import java.time.Instant
import java.time.ZoneId
import kotlin.math.abs
import kotlinx.coroutines.launch

private val paper = hex(0xFFFDF6)
private val paperEdge = hex(0xF1EADA)
private val paperEdge2 = hex(0xE9E0CB)
private val rule = hex(0xE2D6BD)
private val goldInk = hex(0x8A6A2F)
private val deep = hex(0x173B32)
private val warmShade = hex(0x3C280A)
private val buttonShade = hex(0x142A20).copy(alpha = 0.1f)
private val daysBackAndAhead = -90..400

/**
 * The Hijri date on «المزيد» as a calendar leaf (D25): the date and that day's six times on the front,
 * «ذكر اليوم» on the back. The leaf stays in place; only the digits that change roll and the rest
 * fades (D138, which replaced the earlier tear). Compose animations end at once when the phone's
 * animations are off.
 */
@Composable
fun CalendarLeaf() {
    val session = LocalContext.current.waqar.session
    val router = LocalRouter.current
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val dark = LocalLook.current.isDark
    var offset by rememberSaveable { mutableIntStateOf(0) }
    var showBack by rememberSaveable { mutableStateOf(false) }
    var forward by remember { mutableStateOf(true) }
    val angle = remember { Animatable(0f) }

    val today = HijriCalendar.today(maxOf(session.clock, Instant.now()), session.zone)
    val day = remember(today, offset) { HijriDay(today.date.plusDays(offset.toLong())) }
    val left = remember(day) { HijriCalendar.month(day.date).days.size - day.day }

    fun show(target: Int) {
        if (target == offset) return
        // Set before the day, so the digits roll the right way.
        forward = target > offset
        showBack = false
        scope.launch { angle.snapTo(0f) }
        offset = target
        ViewCompat.performHapticFeedback(view, HapticFeedbackConstantsCompat.SEGMENT_TICK)
    }
    fun turn(step: Int) = show((offset + step).coerceIn(daysBackAndAhead))

    /** Turns the leaf over in two halves, so neither face is ever shown mirrored. */
    fun flip() {
        scope.launch {
            angle.animateTo(90f, tween(160, easing = EaseIn))
            showBack = !showBack
            ViewCompat.performHapticFeedback(view, HapticFeedbackConstantsCompat.CONTEXT_CLICK)
            angle.snapTo(-90f)
            angle.animateTo(0f, tween(200, easing = EaseOut))
        }
    }

    Column(Modifier.fillMaxWidth()) {
        Header(day, Modifier.zIndex(2f)) { router.push(Screen.HijriCalendar) }
        Stub(dark, Modifier.zIndex(2f))
        Box(Modifier.zIndex(1f).pullUp(4.dp), Alignment.BottomCenter) {
            Thickness(left)
            Box(
                Modifier.padding(bottom = (edges(left) * 5).dp).fillMaxWidth()
                    // SwiftUI's perspective of 0.45. The unit is 72 pixels, whatever the screen.
                    .graphicsLayer { rotationY = angle.value; cameraDistance = 11 * density }
                    .softShadow(leafShape, warmShade.copy(alpha = 0.10f), 8.dp, 4.dp)
                    // D31: the leaf stays cream paper at night, a little dimmer so it does not glare.
                    .drawWithContent {
                        drawContent()
                        if (dark) drawOutline(leafShape.createOutline(size, layoutDirection, this), Color.Black, alpha = 0.08f)
                    }
                    .background(paper, leafShape)
                    .then(
                        if (showBack) Modifier
                        else Modifier.clickable(remember { MutableInteractionSource() }, null, onClickLabel = "يفتح الشهر كاملًا والمناسبات القادمة") {
                            router.push(Screen.HijriCalendar)
                        },
                    )
                    .pointerInput(Unit) {
                        var start = Offset.Zero
                        var end = Offset.Zero
                        detectHorizontalDragGestures(
                            onDragStart = { start = it; end = it },
                            onDragEnd = {
                                // A drag to the right turns to the next day, like a page of an Arabic book.
                                val (dx, dy) = end - start
                                if (abs(dx) > 40.dp.toPx() && abs(dx) > abs(dy) * 1.5f) turn(if (dx > 0) 1 else -1)
                            },
                        ) { change, _ -> end = change.position }
                    }
                    .padding(start = 18.dp, end = 18.dp, top = 22.dp, bottom = 16.dp),
                Alignment.Center,
            ) {
                CompositionLocalProvider(LocalLook provides Look.LIGHT) {
                    Front(
                        day, tagFor(day, left, offset), forward,
                        if (showBack) Modifier.alpha(0f).clearAndSetSemantics {}
                        else Modifier.clearAndSetSemantics {
                            contentDescription = day.fullText
                            stateDescription = spokenSummary(day, offset)
                            customActions = listOf(
                                CustomAccessibilityAction("اليوم التالي") { turn(1); true },
                                CustomAccessibilityAction("اليوم السابق") { turn(-1); true },
                            )
                        },
                    )
                    Back(day, if (showBack) Modifier else Modifier.alpha(0f).clearAndSetSemantics {})
                }
            }
        }
        Row(Modifier.fillMaxWidth().padding(top = 12.dp), verticalAlignment = Alignment.CenterVertically) {
            RoundButton(Icons.Rounded.ChevronRight, "اليوم السابق") { turn(-1) }
            Row(Modifier.weight(1f).padding(horizontal = 4.dp), Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) {
                PillButton(if (showBack) "التاريخ" else "اقلب", if (showBack) "اعرض التاريخ" else "اقلب الورقة لذكر اليوم", Icons.Rounded.Autorenew) { flip() }
                AnimatedVisibility(offset != 0, enter = fadeIn(roll()), exit = fadeOut(roll())) { PillButton("عودة لليوم") { show(0) } }
            }
            RoundButton(Icons.Rounded.ChevronLeft, "اليوم التالي") { turn(1) }
        }
    }
}

// Parts

private val headerShape = RoundedCornerShape(topStart = 22.dp, topEnd = 22.dp, bottomStart = 6.dp, bottomEnd = 6.dp)
private val leafShape = RoundedCornerShape(topStart = 4.dp, topEnd = 4.dp, bottomStart = 20.dp, bottomEnd = 20.dp)
private val edgeShape = RoundedCornerShape(bottomStart = 18.dp, bottomEnd = 18.dp)

@Composable
private fun Header(day: HijriDay, modifier: Modifier, openCalendar: () -> Unit) = Box(
    modifier.fillMaxWidth().softShadow(headerShape, deep.copy(alpha = 0.25f), 6.dp, 3.dp)
        .background(Brush.verticalGradient(listOf(Horizon.heroTop, Horizon.heroBottom)), headerShape),
) {
    Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 14.dp, bottom = 20.dp), verticalAlignment = Alignment.CenterVertically) {
        Fading("${day.monthName} ${day.year} هـ", Modifier.weight(1f), Alignment.CenterStart) {
            Text(it, style = Type.headline.bold(), color = Horizon.onHero)
        }
        Row(
            Modifier.padding(start = 8.dp).clip(CircleShape).background(Horizon.onHero.copy(alpha = 0.14f))
                .clickable(onClickLabel = "يفتح الشهر كاملًا والمناسبات القادمة", role = Role.Button, onClick = openCalendar)
                .spokenAs("التقويم الهجري").padding(horizontal = 10.dp, vertical = 6.dp),
            Arrangement.spacedBy(5.dp), Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.CalendarMonth, null, Modifier.size(15.dp), tint = Horizon.onHero)
            Text("التقويم", style = Type.caption.semibold(), color = Horizon.onHero)
        }
    }
    // Five binding rings across the lower edge.
    Row(Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(horizontal = 28.dp).offset(y = 10.dp)) {
        repeat(5) {
            Box(Modifier.weight(1f), Alignment.Center) {
                Spacer(
                    Modifier.size(9.dp, 20.dp).softShadow(CircleShape, Color.Black.copy(alpha = 0.3f), 1.dp, 1.dp)
                        .background(Brush.horizontalGradient(listOf(hex(0x9AA39F), hex(0xF2F4F3), hex(0x8C9590))), CircleShape),
                )
            }
        }
    }
}

private val toothJitter = floatArrayOf(0.35f, 0.8f, 0.55f, 1f, 0.45f, 0.7f, 0.6f, 0.9f)

/** Ragged remains of the leaves already torn off, under the rings. It takes no room of its own. */
@Composable
private fun Stub(dark: Boolean, modifier: Modifier) {
    fun shade(color: Color) = if (dark) Color(color.red - 0.08f, color.green - 0.08f, color.blue - 0.08f) else color
    Spacer(
        modifier.fillMaxWidth().padding(horizontal = 2.dp).height(0.dp).drawBehind {
            val height = 12.dp.toPx()
            val step = size.width / 26
            val path = Path().apply {
                moveTo(0f, 0f); lineTo(size.width, 0f); lineTo(size.width, height / 2)
                for (i in 25 downTo 0) {
                    lineTo(step * (i + 0.5f), height / 2 + height / 2 * toothJitter[i % 8])
                    lineTo(step * i, height / 2)
                }
                close()
            }
            translate(top = -3.dp.toPx()) { drawPath(path, shade(rule)) }
            translate(top = -4.dp.toPx()) { drawPath(path, shade(paper)) }
        },
    )
}

/** Leaves left in the month, as one or two paper edges under the leaf. */
internal fun edges(left: Int): Int = if (left > 3) 2 else if (left > 0) 1 else 0

@Composable
private fun Thickness(left: Int) = Box(Modifier.fillMaxWidth(), Alignment.BottomCenter) {
    if (edges(left) == 2) Spacer(
        Modifier.padding(horizontal = 12.dp).fillMaxWidth().height(40.dp)
            .softShadow(edgeShape, warmShade.copy(alpha = 0.12f), 8.dp, 6.dp).background(paperEdge2, edgeShape),
    )
    if (edges(left) > 0) Spacer(
        Modifier.padding(horizontal = 6.dp).padding(bottom = if (edges(left) == 2) 5.dp else 0.dp).fillMaxWidth().height(40.dp)
            .background(paperEdge, edgeShape),
    )
}

@Composable
private fun Front(day: HijriDay, tag: Tag, forward: Boolean, modifier: Modifier) = Column(modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
    Row(Modifier.fillMaxWidth()) {
        Fading(day.weekday, Modifier.weight(1f), Alignment.TopStart) { Text(it, style = Type.title3.bold(), color = Horizon.gold) }
        val box = RoundedCornerShape(12.dp)
        Fading(day, Modifier.padding(start = 8.dp).background(hex(0xFFFBF0), box).border(1.5.dp, hex(0xD9CBB0), box).padding(horizontal = 10.dp, vertical = 3.dp)) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text("${it.date.dayOfMonth}", style = brandNumbers(22, FontWeight.Bold), color = hex(0x43574F))
                Text(it.gregorianMonthYear, style = Type.caption2.semibold(), color = hex(0x7D6A4A))
            }
        }
    }
    RollingNumber(day.day, forward, if (day.occasion == null) deep else goldInk, Modifier.pullUp(8.dp))
    Fading("${day.monthName} ${day.year} هـ") { Text(it, style = Type.headline.bold(), color = Horizon.ink) }
    Fading(tag, Modifier.padding(top = 10.dp)) { TagPill(it) }
    Fading(day, Modifier.padding(top = 12.dp).fillMaxWidth()) { Times(it) }
}

/** Moves only the digits that change: up to a later day, down to an earlier one (D138). */
@Composable
private fun RollingNumber(value: Int, forward: Boolean, color: Color, modifier: Modifier) =
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        Row(modifier) {
            for (digit in listOf(if (value > 9) "${value / 10}" else "", "${value % 10}")) AnimatedContent(
                digit, label = "digit",
                transitionSpec = {
                    val way = if (forward) 1 else -1
                    (slideInVertically(roll()) { way * it / 3 } + fadeIn(roll())) togetherWith
                        (slideOutVertically(roll()) { -way * it / 3 } + fadeOut(roll())) using SizeTransform(clip = false)
                },
            ) { Text(it, style = brandNumbers(96, FontWeight.Bold), color = color, maxLines = 1) }
        }
    }

/** SwiftUI's `.spring(duration: 0.38)`. */
private fun <T> roll(): FiniteAnimationSpec<T> = spring(stiffness = 273f)

@Composable
private fun <T> Fading(value: T, modifier: Modifier = Modifier, alignment: Alignment = Alignment.Center, content: @Composable (T) -> Unit) =
    AnimatedContent(value, modifier, { fadeIn(roll()) togetherWith fadeOut(roll()) using SizeTransform(clip = false) }, alignment, "leaf") { content(it) }

private data class Tag(val text: String, val icon: ImageVector?, val fill: Color, val ink: Color?)

private fun tagFor(day: HijriDay, left: Int, offset: Int): Tag {
    val plain = hex(0xEEF3F0)
    day.occasion?.let { return Tag(it, Icons.Rounded.AutoAwesome, hex(0xF3E6C8), hex(0x6E5126)) }
    return when {
        day.isWhiteDay -> Tag("من الأيام البيض", Icons.Rounded.Bedtime, hex(0xF1ECDD), hex(0x6E5E3A))
        offset == 0 -> Tag(leavesLeft(left, day.monthName), null, plain, null)
        else -> Tag(relativeDay(offset), null, plain, null)
    }
}

@Composable
private fun TagPill(tag: Tag) = Row(
    Modifier.background(tag.fill, CircleShape).padding(horizontal = 12.dp, vertical = 5.dp), Arrangement.spacedBy(5.dp), Alignment.CenterVertically,
) {
    val ink = tag.ink ?: Horizon.muted
    tag.icon?.let { Icon(it, null, Modifier.size(13.dp), tint = ink) }
    Text(tag.text, style = Type.footnote.bold(), color = ink)
}

/** The day's six times for the user's place. Without a place or a method nothing is made up. */
@Composable
private fun Times(day: HijriDay) {
    val session = LocalContext.current.waqar.session
    val times = remember(day, session.days) { session.prayerDay(day.date) }
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) {
        Spacer(Modifier.fillMaxWidth().height(1.dp).drawBehind {
            val dash = 4.dp.toPx()
            drawLine(rule, Offset(0f, center.y), Offset(size.width, center.y), 1.5.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(dash, dash)))
        })
        if (times == null) Box(Modifier.heightIn(min = 40.dp), Alignment.Center) {
            Text("حدّد موقعك أو مدينتك لتظهر مواقيت اليوم هنا.", style = Type.caption, color = Horizon.muted, textAlign = TextAlign.Center)
        } else {
            val next = session.upcoming?.takeIf { it.time == times.time(it.prayer) }?.prayer
            Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(2.dp)) {
                TimeCell(Prayer.FAJR.arabicName, times.time(Prayer.FAJR), times.zone, next == Prayer.FAJR, Modifier.weight(1f))
                TimeCell("الشروق", times.sunrise, times.zone, false, Modifier.weight(1f))
                for (prayer in Prayer.entries.drop(1)) TimeCell(prayer.arabicName, times.time(prayer), times.zone, next == prayer, Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun TimeCell(name: String, time: Instant?, zone: ZoneId, isNext: Boolean, modifier: Modifier) = Column(
    modifier.heightIn(min = 40.dp).background(if (isNext) Horizon.accent else Color.Transparent, RoundedCornerShape(10.dp)),
    Arrangement.spacedBy(1.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
) {
    val color = if (isNext) Horizon.onAccent else hex(0x2A3B34)
    Text(name, style = Type.caption2, color = color, maxLines = 1)
    Text(time?.let { Arabic.clock(it, zone) } ?: "—", style = brandNumbers(13, FontWeight.Medium), color = color, maxLines = 1)
}

@Composable
private fun Back(day: HijriDay, modifier: Modifier) {
    val app = LocalContext.current.waqar
    val dhikr = remember(day) { dailyDhikr(day, app.session.zone, app.library.adhkar) }
    Column(modifier.fillMaxWidth().padding(horizontal = 6.dp), Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally) {
        Text("ذكر اليوم", style = Type.caption.bold(), color = Horizon.gold)
        Text(dhikr ?: "أذكار اليوم في تبويب الأذكار.", style = Type.title3.semibold().copy(lineHeight = 36.sp), color = deep, textAlign = TextAlign.Center)
    }
}

@Composable
private fun RoundButton(icon: ImageVector, label: String, onClick: () -> Unit) = Box(
    Modifier.size(44.dp).softShadow(CircleShape, buttonShade, 4.dp, 2.dp).clip(CircleShape).background(Horizon.card).clickable(role = Role.Button, onClick = onClick),
    Alignment.Center,
) { Icon(icon, label, tint = Horizon.accent) }

@Composable
private fun PillButton(text: String, spoken: String = text, icon: ImageVector? = null, onClick: () -> Unit) = Row(
    Modifier.softShadow(CircleShape, buttonShade, 4.dp, 2.dp).clip(CircleShape).background(Horizon.card)
        .clickable(role = Role.Button, onClick = onClick).spokenAs(spoken).heightIn(min = 40.dp).padding(horizontal = 14.dp),
    Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
) {
    if (icon != null) Icon(icon, null, Modifier.size(16.dp), tint = Horizon.accent)
    Text(text, style = Type.footnote.bold(), color = Horizon.accent)
}

// Drawing helpers

/** Says [label] instead of the words inside; the click before it in the chain stays. */
private fun Modifier.spokenAs(label: String) = clearAndSetSemantics { contentDescription = label }

/** SwiftUI's `shadow(color:radius:y:)`, whose blur is about 1.7 times as wide for the same radius. */
internal fun Modifier.softShadow(shape: Shape, color: Color, radius: Dp, y: Dp) =
    dropShadow(shape, Shadow(radius * 1.7f, color, offset = DpOffset(0.dp, y)))

/** A negative top padding: the content moves up and takes that much less room. */
private fun Modifier.pullUp(by: Dp) = layout { measurable, constraints ->
    val placeable = measurable.measure(constraints)
    layout(placeable.width, placeable.height - by.roundToPx()) { placeable.place(0, -by.roundToPx()) }
}

/** The iPhone's `WaqarBrandFont.numbers`: Noto Kufi Arabic, all digits one width. */
internal fun brandNumbers(size: Int, weight: FontWeight) =
    TextStyle(fontFamily = WaqarFonts.kufi, fontSize = size.sp, fontWeight = weight, fontFeatureSettings = "tnum", textDirection = TextDirection.Ltr)

// Words

private fun spokenSummary(day: HijriDay, offset: Int) = listOfNotNull(
    day.gregorianText, day.occasion, "من الأيام البيض".takeIf { day.isWhiteDay }, if (offset != 0) relativeDay(offset) else null,
).joinToString("، ")

internal fun leavesLeft(left: Int, month: String): String = when (left) {
    0 -> "آخر ورقة في $month"
    1 -> "باقي ورقة واحدة في $month"
    2 -> "باقي ورقتان في $month"
    in 3..10 -> "باقي $left أوراق في $month"
    else -> "باقي $left ورقة في $month"
}

internal fun relativeDay(offset: Int): String = if (offset >= 0) HijriCalendar.distance(offset) else when (-offset) {
    1 -> "أمس"
    2 -> "قبل يومين"
    in 3..10 -> "قبل ${-offset} أيام"
    else -> "قبل ${-offset} يومًا"
}

/** General adhkar of the approved source (D16), none tied to a moment such as waking or rain. */
private val dhikrIds = listOf("MORNING_H91", "MORNING_H96", "MORNING_H98", "MORNING_H88", "MORNING_H87", "MORNING_H83", "DISTRESS_H124", "DISTRESS_H125")
private const val APPLE_REFERENCE_DATE = 978_307_200L

/** «ذكر اليوم»: one a day in turn, exactly as published, and the same one the iPhone shows that day. */
internal fun dailyDhikr(day: HijriDay, zone: ZoneId, adhkar: AdhkarCatalog): String? {
    val items = dhikrIds.mapNotNull { id -> adhkar.entries.firstOrNull { it.id == id && it.mayPublish(verifiedQuran = false) } }
    if (items.isEmpty()) return null
    val dayNumber = Math.floorDiv(day.date.atStartOfDay(zone).toEpochSecond() - APPLE_REFERENCE_DATE, 86_400L)
    val item = items[dayNumber.mod(items.size)]
    return (item.segments?.mapNotNull { it.text }?.joinToString("") ?: item.bodyAr.orEmpty()).trim().ifEmpty { null }
}
