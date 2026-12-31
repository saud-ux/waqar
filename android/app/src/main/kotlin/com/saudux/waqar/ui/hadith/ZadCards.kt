package com.saudux.waqar.ui.hadith

import android.graphics.BitmapFactory
import android.view.HapticFeedbackConstants
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Notes
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.Hadith
import com.saudux.waqar.core.NameOfAllah
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.home.hasLargeText
import com.saudux.waqar.ui.home.rememberReducedMotion
import com.saudux.waqar.ui.home.softShadow
import com.saudux.waqar.ui.home.text
import com.saudux.waqar.ui.names.nameStyle
import com.saudux.waqar.ui.names.rememberNamePhoto

// «زاد اليوم» on Home (D289): the name, the hadith and the verse of the day, one over the other, each on a photo that follows
// the app's look. The words are always light, and no word is ever cut.

internal enum class Zad(val id: String) { NAME("name"), HADITH("hadith"), VERSE("verse") }

/** The words: white in the light look, whose photos are day ones, ivory in the others. */
internal val zadInk: Color @Composable get() = if (LocalLook.current == Look.LIGHT) Color.White else hex(0xFFF9EC)
internal val zadSource: Color @Composable get() = if (LocalLook.current == Look.LIGHT) Color.White else hex(0xEFD9A6)

/** Keeps light words clear on a day photo. */
internal val TextStyle.onPhoto: TextStyle
    @Composable get() = copy(shadow = Shadow(hex(0x0B1C2E).copy(alpha = if (LocalLook.current == Look.LIGHT) 0.85f else 0.6f), Offset(0f, 2f), if (LocalLook.current == Look.LIGHT) 9f else 8f))

/** Amiri, the hadiths' face, so that a hadith is never taken for the Quran. */
internal val amiri by lazy { WaqarFonts.family("ShareFonts/Amiri-Regular.ttf" to FontWeight.Normal) }
internal fun hadithStyle(size: Float, align: TextAlign = TextAlign.Center) =
    TextStyle(fontFamily = amiri, fontSize = size.sp, lineHeight = 1.75.em, textAlign = align, textDirection = TextDirection.Rtl)

private class Veil(val color: Long, val top: Float, val foot: Float)

private fun veil(kind: Zad, look: Look) = when (look) {
    Look.LIGHT -> when (kind) { Zad.NAME -> Veil(0x22384E, 0.15f, 0.25f); Zad.HADITH -> Veil(0x22384E, 0.12f, 0.22f); Zad.VERSE -> Veil(0x2A3450, 0.04f, 0.14f) }
    Look.CHARCOAL -> if (kind == Zad.NAME) Veil(0x0D1014, 0.40f, 0.55f) else Veil(0x0D1014, 0.35f, 0.50f)
    // The trees are busy, and the verse must be the clearest thing here.
    Look.OLIVE -> when (kind) { Zad.NAME -> Veil(0x18221C, 0.40f, 0.60f); Zad.HADITH -> Veil(0x18221C, 0.45f, 0.60f); Zad.VERSE -> Veil(0x18221C, 0.66f, 0.76f) }
}

/**
 * A card on its photo. [name]: in the dark look the name has its own photo, which changes with it. The card comes in quietly
 * from the foot of the page, and gives a little under the finger.
 */
@Composable
internal fun ZadCard(kind: Zad, modifier: Modifier = Modifier, name: NameOfAllah? = null, pressed: Boolean = false, content: @Composable BoxScope.() -> Unit) {
    val look = LocalLook.current
    val assets = LocalContext.current.assets
    val bundled = remember(kind, look) {
        runCatching { assets.open("Zad/zad_${if (look == Look.LIGHT) "light" else if (look == Look.OLIVE) "olive" else "dark"}_${kind.id}.webp").use(BitmapFactory::decodeStream) }.getOrNull()
    }
    val photo = bundled ?: name?.let { rememberNamePhoto(it, small = true) }
    val veil = veil(kind, look)
    val color = hex(veil.color)
    val shape = corners(22.dp)
    val scale by animateFloatAsState(if (pressed) 0.975f else 1f, tween(180), label = "press")
    // In view once a fifth of it is above the foot of the window; it does not fade again after that.
    val still = rememberReducedMotion()
    var seen by remember { mutableStateOf(still) }
    val shown by animateFloatAsState(if (seen) 1f else 0.25f, tween(350), label = "zad")
    val window = LocalView.current
    Box(
        modifier.fillMaxWidth().onGloballyPositioned { if (!seen && it.boundsInWindow().height > it.size.height * 0.2f && window.height > 0) seen = true }
            .graphicsLayer { scaleX = scale; scaleY = scale; alpha = shown }
            .softShadow(shape, hex(0x4B3620).copy(alpha = 0.12f), 9.dp, 5.dp).clip(shape).background(color),
    ) {
        if (photo != null) Image(photo.asImageBitmap(), null, Modifier.matchParentSize(), contentScale = ContentScale.Crop)
        Box(Modifier.matchParentSize().background(Brush.verticalGradient(listOf(color.copy(alpha = veil.top), color.copy(alpha = veil.foot)))))
        content()
    }
}

/** Remembers where the card is, so its page opens out of it. */
@Composable
internal fun rememberZadOpener(screen: Screen): Pair<Modifier, () -> Unit> {
    val router = LocalRouter.current
    val view = LocalView.current
    var origin by remember { mutableStateOf(TransformOrigin.Center) }
    val place = Modifier.onGloballyPositioned {
        val box = it.boundsInWindow()
        if (view.width > 0 && view.height > 0) origin = TransformOrigin(box.center.x / view.width, box.center.y / view.height)
    }
    return place to {
        view.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
        router.zoom = origin
        router.push(screen)
    }
}

@Composable
internal fun ZadPill(title: String, icon: ImageVector, modifier: Modifier = Modifier, onTap: () -> Unit) = Row(
    modifier.clip(CircleShape).background(hex(0x16324A).copy(alpha = 0.35f)).border(1.dp, Color.White.copy(alpha = 0.5f), CircleShape)
        .clickable(role = Role.Button, onClick = onTap).heightIn(min = 34.dp).padding(horizontal = 12.dp),
    Arrangement.spacedBy(5.dp), Alignment.CenterVertically,
) {
    Icon(icon, null, Modifier.size(14.dp), tint = zadInk)
    Text(title, style = text(11.0, FontWeight.SemiBold), color = zadInk, maxLines = 1)
}

@Composable
internal fun ZadLabel(title: String, modifier: Modifier = Modifier) = Text(title, modifier, style = text(12.0, FontWeight.SemiBold).onPhoto, color = zadInk)

@Composable
internal fun ZadNameCard(name: NameOfAllah) {
    val (place, open) = rememberZadOpener(Screen.NameDay())
    val touch = remember { MutableInteractionSource() }
    val pressed by touch.collectIsPressedAsState()
    ZadCard(Zad.NAME, place, name, pressed) {
        Box(Modifier.fillMaxWidth().heightIn(min = 126.dp).clickable(touch, null, role = Role.Button, onClick = open).testTag("home.name")) {
            ZadLabel(tr("اسم اليوم"), Modifier.align(Alignment.TopStart).padding(horizontal = 17.dp, vertical = 14.dp))
            val style = nameStyle(56).onPhoto
            Text(name.name, Modifier.align(Alignment.Center).padding(start = 17.dp, end = 17.dp, top = 14.dp), style = style, color = zadInk, maxLines = 1,
                autoSize = TextAutoSize.StepBased(style.fontSize * 0.5f, style.fontSize, 1.sp))
        }
    }
}

@Composable
internal fun ZadHadithCard(hadith: Hadith, sharing: Boolean) {
    val router = LocalRouter.current
    val (place, open) = rememberZadOpener(Screen.HadithDay())
    val touch = remember { MutableInteractionSource() }
    val pressed by touch.collectIsPressedAsState()
    ZadCard(Zad.HADITH, place, pressed = pressed) {
        Column(Modifier.fillMaxWidth().heightIn(min = 172.dp).padding(17.dp), Arrangement.spacedBy(9.dp)) {
            Column(Modifier.fillMaxWidth().clickable(touch, null, onClickLabel = tr("يفتح شرح الحديث وفوائده"), role = Role.Button, onClick = open).testTag("home.hadith"), Arrangement.spacedBy(9.dp)) {
                ZadLabel(tr("حديث اليوم"))
                Box(Modifier.fillMaxWidth().heightIn(min = 74.dp), Alignment.Center) {
                    if (hadith.fitsCard) Text(hadith.quote, style = hadithStyle(hadith.cardSize).onPhoto, color = zadInk)
                    else Text(tr("حديث طويل، اضغط لقراءته كاملًا مع شرحه"), style = text(16.0, FontWeight.SemiBold).onPhoto, color = zadInk, textAlign = TextAlign.Center)
                }
            }
            @Composable fun pills() {
                if (sharing) ZadPill(tr("مشاركة"), Icons.Rounded.Share, Modifier.testTag("home.hadith.share")) { router.push(Screen.HadithShare(hadith.id)) }
                ZadPill(tr("اقرأ الشرح"), Icons.AutoMirrored.Rounded.Notes, onTap = open)
            }
            if (hasLargeText) {
                Text(hadith.attribution, style = text(11.0, FontWeight.SemiBold).onPhoto, color = zadSource)
                pills()
            } else Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(hadith.attribution, Modifier.weight(1f), style = text(11.0, FontWeight.SemiBold).onPhoto, color = zadSource)
                pills()
            }
        }
    }
}
