package com.saudux.waqar.ui.prayer

import androidx.activity.compose.LocalActivity
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.core.view.WindowCompat
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.ui.LocalLook
import com.saudux.waqar.ui.hex

/** `WaqarSettingsSky`: the olive night or cream day of the prayer settings pages (D74, D126), chosen by `prefs.settingsNight`. */
object SettingsSky {
    internal val nightSky = Brush.verticalGradient(listOf(hex(0x1C2620), hex(0x2C2A1F)))
    internal val daySky = Brush.verticalGradient(listOf(hex(0xFFF7E6), hex(0xF1E6CC), hex(0xE6D7B4)))
    /** Text on gold, in both skies. */
    val onGold = hex(0x1A1407)

    fun ink(night: Boolean): Color = if (night) hex(0xF1EBDD) else hex(0x16302A)
    fun gold(night: Boolean): Color = if (night) hex(0xD9B56E) else hex(0xB5873F)
    fun soft(night: Boolean): Color = Color.White.copy(alpha = if (night) 0.10f else 0.65f)

    /** D173: the sky of each prayer behind «صوت الأذان», from top to bottom. */
    fun prayerSky(prayer: Prayer, night: Boolean): List<Color> = when (prayer) {
        Prayer.FAJR -> if (night) listOf(0x0E1734L, 0x2C2F5CL, 0x5A4A6AL) else listOf(0xECE6F2L, 0xDCD4E8L, 0xCFC3DCL)
        Prayer.DHUHR -> if (night) listOf(0x173F62L, 0x2F6690L, 0x5E93B8L) else listOf(0xEAF3FAL, 0xD5E6F2L, 0xC0D8EAL)
        Prayer.ASR -> if (night) listOf(0x1E4766L, 0x3E6C8AL, 0x8C7A4EL) else listOf(0xF6EFDFL, 0xEADCBBL, 0xDCC593L)
        Prayer.MAGHRIB -> if (night) listOf(0x1F1F3CL, 0x5E3446L, 0x9A5A35L) else listOf(0xF8E8DCL, 0xF0CDB2L, 0xE6B58EL)
        Prayer.ISHA -> if (night) listOf(0x111A33L, 0x252A50L, 0x43375AL) else listOf(0xE8E7F3L, 0xD6D4EAL, 0xC5C1DFL)
    }.map(::hex)
}

/** The sky behind a whole page; the two fade into each other. */
@Composable
fun Modifier.settingsSky(night: Boolean): Modifier {
    val dark by animateFloatAsState(if (night) 1f else 0f, tween(400), label = "sky")
    return drawBehind {
        drawRect(SettingsSky.daySky)
        drawRect(SettingsSky.nightSky, alpha = dark)
    }
}

private var skyPages = 0

/** These pages choose their own background, so the phone's clock and battery must follow it and not the app's look. */
@Composable
fun SkyStatusBar(night: Boolean) {
    val window = LocalActivity.current?.window ?: return
    val lookIsDark = LocalLook.current.isDark
    DisposableEffect(night, lookIsDark) {
        val bars = WindowCompat.getInsetsController(window, window.decorView)
        skyPages++
        bars.isAppearanceLightStatusBars = !night
        // The old page leaves after the new one has come, and the new one may have a sky too.
        onDispose { if (--skyPages == 0) bars.isAppearanceLightStatusBars = !lookIsDark }
    }
}
