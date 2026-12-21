package com.saudux.waqar.ui.prayer

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import com.saudux.waqar.ui.hex

/** The colours of «الموقع» only (D222): the settings pages' olive night, and warm sand by day. */
internal object LocationSky {
    val sand = Brush.verticalGradient(listOf(hex(0xF1E3C9), hex(0xE2CBA2)))

    fun ink(night: Boolean): Color = if (night) hex(0xF1EBDD) else hex(0x3A2A14)
    fun muted(night: Boolean): Color = if (night) hex(0xB5B3A2) else hex(0x65512F)
    fun gold(night: Boolean): Color = if (night) hex(0xD9B56E) else hex(0xC99A4B)
    fun soft(night: Boolean): Color = if (night) Color.White.copy(alpha = 0.10f) else hex(0xFFFAEE).copy(alpha = 0.72f)
    fun track(night: Boolean): Color = if (night) Color.White.copy(alpha = 0.12f) else hex(0x5A3C0F).copy(alpha = 0.12f)

    // The map
    fun page(night: Boolean): Color = if (night) hex(0x1C2620) else hex(0xF8EEDB)
    fun land(night: Boolean): Color = if (night) Color.White.copy(alpha = 0.09f) else hex(0xF8EEDB)
    fun edge(night: Boolean): Color = if (night) Color.White.copy(alpha = 0.42f) else hex(0xB99560)
    fun dot(night: Boolean): Color = if (night) Color.White.copy(alpha = 0.45f) else hex(0xA08455)
    fun label(night: Boolean): Color = if (night) hex(0xD9D6C6) else hex(0x65512F)
}

@Composable
internal fun Modifier.locationSky(night: Boolean): Modifier {
    val dark by animateFloatAsState(if (night) 1f else 0f, tween(400), label = "sky")
    return drawBehind {
        drawRect(LocationSky.sand)
        drawRect(SettingsSky.nightSky, alpha = dark)
    }
}
