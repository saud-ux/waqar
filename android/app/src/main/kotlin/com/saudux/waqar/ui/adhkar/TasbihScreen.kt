package com.saudux.waqar.ui.adhkar

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.R
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.DhikrPresentation
import com.saudux.waqar.core.PanelLists
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Appearance
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTheme
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar
import kotlinx.coroutines.launch

/** The quick tasbih the «أذكار وقار» tile opens (D235): its own small window, so «رجوع» goes back to where the phone was. */
class TasbihActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        val app = waqar
        setTheme(Appearance.of(app.prefs.appearance.value).window)
        super.onCreate(savedInstanceState)
        setContent {
            val look = Appearance.of(app.prefs.appearance.value).look(isSystemInDarkTheme())
            LaunchedEffect(look) {
                val clear = android.graphics.Color.TRANSPARENT
                val bars = if (look.isDark) SystemBarStyle.dark(clear) else SystemBarStyle.light(clear, clear)
                enableEdgeToEdge(bars, bars)
            }
            key(app.languages.current) { WaqarTheme(look) { TasbihScreen(onBack = ::finish) } }
        }
    }
}

/** «سبحان الله وبحمده» a hundred times, from the approved morning adhkar (H91); the counter starts at zero each time. */
private const val TASBIH_ID = "MORNING_H91"

/** The words and their count, or none when the entry is not released. */
internal fun tasbihWords(context: android.content.Context): Pair<String, Int>? {
    val adhkar = context.waqar.library.adhkar
    val (item, section) = PanelLists.of(PanelLists.Adhkar.TASBIH, listOf(TASBIH_ID)).firstNotNullOfOrNull { id ->
        AdhkarSection.entries.firstNotNullOfOrNull { section -> adhkar.released(section, verifiedQuran = false).firstOrNull { it.id == id }?.let { it to section } }
    } ?: return null
    val words = item.segments?.mapNotNull { it.text }?.joinToString(" ") ?: item.bodyAr ?: return null
    return DhikrPresentation.recitation(words, item.id, section).ifEmpty { null }?.let { it to item.repeatCount }
}

/** As in the design (58-lock-android, option 3): the title, the words, the counting circle and «رجوع». */
@Composable
fun TasbihScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val tasbih = remember { tasbihWords(context) }
    val target = tasbih?.second ?: 100
    var count by rememberSaveable { mutableIntStateOf(0) }
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val press = remember { Animatable(1f) }
    val burst = remember { Animatable(1f) }
    Column(
        Modifier.fillMaxSize().background(Horizon.page).safeDrawingPadding().padding(horizontal = 24.dp).padding(top = 40.dp, bottom = 30.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Row(Modifier.semantics(mergeDescendants = true) { heading() }, Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Box(Modifier.size(28.dp).background(Brush.linearGradient(listOf(hex(0xE9C25E), hex(0xC6952B))), corners(9.dp)), Alignment.Center) {
                Icon(painterResource(R.drawable.ic_waqar_arch), null, Modifier.size(18.dp), tint = hex(0xFFFFFF))
            }
            Text(tr("التسبيح"), style = Type.headline.bold(), color = Horizon.ink)
        }
        Text(tr("اضغط وعدّ"), Modifier.padding(top = 2.dp), style = Type.footnote.semibold(), color = Horizon.muted)
        Box(Modifier.weight(1f).fillMaxWidth(), Alignment.Center) {
            if (tasbih != null) Text(tasbih.first, style = Type.title2.copy(fontSize = 27.sp, lineHeight = 51.sp), color = Horizon.ink, textAlign = TextAlign.Center)
        }
        Box(
            Modifier.size(170.dp).graphicsLayer { scaleX = press.value; scaleY = press.value }.testTag("tasbih.counter")
                .semantics { contentDescription = tr("عدّاد {}", tr("التسبيح")); stateDescription = tr("{} من {}", count, target) }
                .clickable(null, null, onClickLabel = tr("العدّ"), role = Role.Button) {
                    // Done: the next tap starts a new hundred.
                    count = if (count >= target) 0 else count + 1
                    scope.launch { press.animateTo(0.9f, tween(80)); press.animateTo(1f, spring(0.7f, 400f)) }
                    if (count == target) {
                        haptics.success()
                        scope.launch { burst.snapTo(0f); burst.animateTo(1f, tween(600, easing = LinearEasing)) }
                    } else haptics.performHapticFeedback(HapticFeedbackType.VirtualKey)
                },
            Alignment.Center,
        ) {
            CounterFace(count, target, 170f / CounterLayout.FULL_RING)
            Burst(burst)
        }
        Box(
            Modifier.padding(top = 26.dp).background(Horizon.track, CircleShape).clip(CircleShape).clickable(role = Role.Button, onClick = onBack)
                .heightIn(min = 46.dp).padding(horizontal = 24.dp),
            Alignment.Center,
        ) { Text(tr("رجوع"), style = Type.callout.bold(), color = Horizon.ink) }
    }
}

/** D272: «التسبيح» from the adhkar page too; a string of beads. */
@Composable
internal fun TasbihButton() {
    val context = LocalContext.current
    val ink = Horizon.accent
    Box(
        Modifier.size(44.dp).horizonCard(22.dp).clickable(role = Role.Button) { context.startActivity(android.content.Intent(context, TasbihActivity::class.java)) }
            .semantics { contentDescription = tr("التسبيح") }.testTag("adhkar.tasbih"),
        Alignment.Center,
    ) {
        androidx.compose.foundation.Canvas(Modifier.size(24.dp)) {
            val u = size.width / 24
            fun bead(x: Float, y: Float, r: Float) = drawCircle(ink, r * u, androidx.compose.ui.geometry.Offset(x * u, y * u))
            for (index in 0 until 10) {
                val angle = Math.PI / 2 + (index + 0.5) * 2 * Math.PI / 10
                bead(12 + 8f * kotlin.math.cos(angle).toFloat(), 9.6f + 8f * kotlin.math.sin(angle).toFloat(), 1.9f)
            }
            bead(12f, 19.6f, 1.5f)
            drawLine(ink, androidx.compose.ui.geometry.Offset(12 * u, 20 * u), androidx.compose.ui.geometry.Offset(12 * u, 23.6f * u), 1.6f * u, androidx.compose.ui.graphics.StrokeCap.Round)
        }
    }
}
