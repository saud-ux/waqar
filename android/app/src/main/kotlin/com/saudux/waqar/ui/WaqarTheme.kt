package com.saudux.waqar.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.LayoutDirection

/** The iPhone palette (`WaqarPalette`): ivory and forest by day, warm charcoal by night (D31, D48). */
@Immutable
data class WaqarColors(
    val forest: Color, val forestDeep: Color, val sage: Color, val sageSoft: Color,
    val ivory: Color, val cream: Color, val sand: Color, val ink: Color, val muted: Color,
)

private val Light = WaqarColors(
    forest = Color(0xFF254D32), forestDeep = Color(0xFF183F29), sage = Color(0xFF7B8C76), sageSoft = Color(0xFFE1E5D5),
    ivory = Color(0xFFF5F0E8), cream = Color(0xFFFFFAF3), sand = Color(0xFFD9C9AA), ink = Color(0xFF25372B), muted = Color(0xFF6B6459),
)
private val Dark = WaqarColors(
    forest = Color(0xFF3F7D64), forestDeep = Color(0xFF2F5E4D), sage = Color(0xFF8C8476), sageSoft = Color(0xFF2A2620),
    ivory = Color(0xFF121110), cream = Color(0xFF1C1A17), sand = Color(0xFF8A7A5E), ink = Color(0xFFEEE8DF), muted = Color(0xFFABA294),
)

val LocalWaqarColors = staticCompositionLocalOf { Light }

/** Arabic, right to left, whatever the phone's language is. Interface face: IBM Plex Sans Arabic. */
@Composable
fun WaqarTheme(dark: Boolean = isSystemInDarkTheme(), content: @Composable () -> Unit) {
    val assets = LocalContext.current.assets
    val plex = remember(assets) { FontFamily(Font("ShareFonts/IBMPlexSansArabic-Medium.ttf", assets, FontWeight.Medium)) }
    val colors = if (dark) Dark else Light
    val scheme = (if (dark) darkColorScheme() else lightColorScheme()).copy(
        primary = colors.forest, onPrimary = Color.White, background = colors.ivory, onBackground = colors.ink,
        surface = colors.cream, onSurface = colors.ink, onSurfaceVariant = colors.muted,
        surfaceContainer = colors.cream, secondaryContainer = colors.sageSoft, onSecondaryContainer = colors.ink,
    )
    val base = Typography()
    val type = remember(plex) {
        Typography(
            base.displayLarge.copy(fontFamily = plex), base.displayMedium.copy(fontFamily = plex), base.displaySmall.copy(fontFamily = plex),
            base.headlineLarge.copy(fontFamily = plex), base.headlineMedium.copy(fontFamily = plex), base.headlineSmall.copy(fontFamily = plex),
            base.titleLarge.copy(fontFamily = plex), base.titleMedium.copy(fontFamily = plex), base.titleSmall.copy(fontFamily = plex),
            base.bodyLarge.copy(fontFamily = plex), base.bodyMedium.copy(fontFamily = plex), base.bodySmall.copy(fontFamily = plex),
            base.labelLarge.copy(fontFamily = plex), base.labelMedium.copy(fontFamily = plex), base.labelSmall.copy(fontFamily = plex),
        )
    }
    CompositionLocalProvider(LocalWaqarColors provides colors, LocalLayoutDirection provides LayoutDirection.Rtl) {
        MaterialTheme(colorScheme = scheme, typography = type, content = content)
    }
}
