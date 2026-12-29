package com.saudux.waqar.ui

import android.content.res.AssetManager
import android.graphics.Typeface
import androidx.annotation.StyleRes
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.R
import com.saudux.waqar.core.PanelColors
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.Words
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.core.tr
import kotlin.math.roundToInt

/** The user's choice in «المظهر» (D31, D129). [window] has the page colour behind the app while it opens. */
enum class Appearance(val id: String, private val arabic: String, @StyleRes val window: Int) {
    /** The first one is what the app starts with (D276). */
    LIGHT("light", "فاتح", R.style.Theme_Waqar), DARK("dark", "داكن", R.style.Theme_Waqar_Dark),
    OLIVE("olive", "زيتوني", R.style.Theme_Waqar_Olive), SYSTEM("system", "تلقائي", R.style.Theme_Waqar_System);

    val title get() = tr(arabic)

    fun look(deviceIsDark: Boolean): Look = when (this) {
        SYSTEM -> if (deviceIsDark) Look.CHARCOAL else Look.LIGHT
        LIGHT -> Look.LIGHT
        DARK -> Look.CHARCOAL
        OLIVE -> Look.OLIVE
    }

    companion object { fun of(id: String): Appearance = entries.firstOrNull { it.id == id } ?: LIGHT }
}

/** What is on screen now: ivory by day, warm charcoal, or the olive night. */
enum class Look(val isDark: Boolean) { LIGHT(false), CHARCOAL(true), OLIVE(true) }

val LocalLook = staticCompositionLocalOf { Look.LIGHT }

/** One of the app's own colours, or the owner's in its place in every look (D267). */
fun hex(rgb: Long): Color = ownHex(PanelSettings.look.color(rgb, null))

/** A colour the panel never changes: the mushaf being read. */
fun ownHex(rgb: Long): Color = Color(0xFF000000 or rgb)

/** D267: a rounded corner, a little more or less when the owner says so. */
fun corners(all: Dp): RoundedCornerShape = RoundedCornerShape(all * PanelSettings.look.corners)
fun corners(topStart: Dp = 0.dp, topEnd: Dp = 0.dp, bottomEnd: Dp = 0.dp, bottomStart: Dp = 0.dp): RoundedCornerShape =
    PanelSettings.look.corners.let { RoundedCornerShape(topStart * it, topEnd * it, bottomEnd * it, bottomStart * it) }

/** D267: [page] at the owner's sizes, everything on it together and its text alone. */
@Composable
fun PanelSized(page: String?, content: @Composable () -> Unit) {
    val look = PanelSettings.look
    val size = page?.let(look::size) ?: 1f
    val text = page?.let(look::text) ?: 1f
    val own = LocalDensity.current
    CompositionLocalProvider(LocalDensity provides if (size == 1f && text == 1f) own else Density(own.density * size, own.fontScale * text), content = content)
}

/** The iPhone's `Color(light:dark:)`: each charcoal tone has its olive counterpart (D129). */
@Composable
@ReadOnlyComposable
fun adaptive(light: Long, dark: Long): Color {
    val look = PanelSettings.look
    return ownHex(when (LocalLook.current) {
        Look.LIGHT -> look.color(light, PanelLook.LIGHT)
        Look.CHARCOAL -> look.color(dark, PanelLook.DARK)
        Look.OLIVE -> look.color(oliveNight(dark), PanelLook.OLIVE)
    })
}

/**
 * D243: a central token, the panel's colour in the light or charcoal look when it has one; the olive look is
 * never changed. [lightOnly] is for a screen's own copy that matches the token by day only.
 */
@Composable
@ReadOnlyComposable
fun panelToken(token: String, light: Long, dark: Long, lightOnly: Boolean = false): Color {
    val look = LocalLook.current
    if (look != Look.OLIVE && !(lightOnly && look.isDark)) PanelSettings.colors.of(look.isDark)[token]?.let { return ownHex(it) }
    return adaptive(light, dark)
}

/** Called for every colour drawn, so it looks nothing up and makes nothing. */
private fun oliveNight(dark: Long): Long = when (dark) {
    0x121110L -> 0x1C2620L
    0x1C1A17L -> 0x252F28L
    0x1E1B17L -> 0x18221CL
    0x24211DL -> 0x29332BL
    0x2A2620L -> 0x2F3A31L
    0x2B2722L -> 0x2E382FL
    0x3A3226L -> 0x33402FL
    0x494237L -> 0x3F4A3AL
    0x4D3D34L -> 0x46473AL
    0x1A1407L -> 0x1C2620L
    0xEEE8DFL -> 0xF1EBDDL
    0xF2EBDFL -> 0xF1EBDDL
    0xABA294L -> 0xB3AE9CL
    0xC2B8A8L -> 0xC5C0AEL
    0x8A7A5EL -> 0x8C8A62L
    0x8C8476L -> 0x8E9078L
    0x0E1526L -> 0x121B15L
    else -> dark
}

/** `WaqarPalette`: settings-style screens. */
object WaqarPalette {
    val forest @Composable @ReadOnlyComposable get() = panelToken(PanelColors.ACCENT, 0x254D32, 0x3F7D64, lightOnly = true)
    val forestDeep @Composable @ReadOnlyComposable get() = adaptive(0x183F29, 0x2F5E4D)
    val sage @Composable @ReadOnlyComposable get() = adaptive(0x7B8C76, 0x8C8476)
    val sageSoft @Composable @ReadOnlyComposable get() = adaptive(0xE1E5D5, 0x2A2620)
    val ivory @Composable @ReadOnlyComposable get() = panelToken(PanelColors.PAGE, 0xF5F0E8, 0x121110)
    val cream @Composable @ReadOnlyComposable get() = adaptive(0xFFFAF3, 0x1C1A17)
    val sand @Composable @ReadOnlyComposable get() = adaptive(0xD9C9AA, 0x8A7A5E)
    val ink @Composable @ReadOnlyComposable get() = panelToken(PanelColors.INK, 0x25372B, 0xEEE8DF)
    val muted @Composable @ReadOnlyComposable get() = adaptive(0x6B6459, 0xABA294)
}

/** `WaqarHorizonPalette`: the tokens of Home and the tabs (D48). */
object Horizon {
    // D243: page, ink, accent and gold can come from the panel.
    val page @Composable @ReadOnlyComposable get() = panelToken(PanelColors.PAGE, 0xF5F0E8, 0x121110)
    val card @Composable @ReadOnlyComposable get() = adaptive(0xFFFAF3, 0x1C1A17)
    val ink @Composable @ReadOnlyComposable get() = panelToken(PanelColors.INK, 0x25372B, 0xEEE8DF)
    val muted @Composable @ReadOnlyComposable get() = adaptive(0x6B6459, 0xABA294)
    val accent @Composable @ReadOnlyComposable get() = panelToken(PanelColors.ACCENT, 0x254D32, 0xD9B56E)
    val onAccent @Composable @ReadOnlyComposable get() = adaptive(0xFFF9EE, 0x1A1407)
    /** Decorative only; never carries text. */
    val gold @Composable @ReadOnlyComposable get() = panelToken(PanelColors.GOLD, 0xB5873F, 0xD9B56E)
    val soft @Composable @ReadOnlyComposable get() = adaptive(0xE1E5D5, 0x2A2620)
    val track @Composable @ReadOnlyComposable get() = adaptive(0xE7DFD1, 0x2B2722)
    val heroTop @Composable @ReadOnlyComposable get() = adaptive(0x2B5A3C, 0x3A3226)
    val heroBottom @Composable @ReadOnlyComposable get() = adaptive(0x183F29, 0x1E1B17)
    val goldSoft @Composable @ReadOnlyComposable get() = adaptive(0xF3EAD6, 0x3A3226)
    val goldInk @Composable @ReadOnlyComposable get() = adaptive(0x6E5530, 0xE3C995)
    val chip @Composable @ReadOnlyComposable get() = adaptive(0xEFE8DB, 0x24211D)
    /** Text on the always-dark hero surfaces. */
    val onHero = hex(0xFFF9EC)
    val shadow = hex(0x4B3620)
}

/** Faces read from the iPhone's own font files. Set once when the app starts. */
object WaqarFonts {
    private lateinit var assets: AssetManager
    fun install(manager: AssetManager) { assets = manager }

    /** A family from asset paths, e.g. `"ShareFonts/Amiri-Regular.ttf" to FontWeight.Normal`. */
    fun family(vararg files: Pair<String, FontWeight>) = FontFamily(files.map { (path, weight) -> Font(path, assets, weight) })

    /**
     * D281: interface text in the language on screen: Plex, or the phone's own face when Plex lacks some of its letters
     * (Turkish, Russian, Hindi, Bengali), so that no word is written in two faces.
     */
    val words: FontFamily get() = wordsOf(Words.language.code, "")
    /** The same for a [text] in the language [code], such as a meaning of the Quran: one face for all of it. */
    fun wordsOf(code: String, text: String): FontFamily = if (Language.fitsPlex(code) && Language.plexHas(text)) plex else FontFamily.Default
    /** Headings in Kufi, in the languages it can write. */
    val headings: FontFamily get() = if (Language.fitsKufi(Words.language.code)) kufi else words
    /** Arabic text and the languages Plex can write. */
    val plex by lazy { family("ShareFonts/IBMPlexSansArabic-Medium.ttf" to FontWeight.Medium) }
    /** The mushaf. Nothing but Quran text and surah names uses it. */
    val mushaf by lazy { family("Quran/kfgqpc_hafs_v30.ttf" to FontWeight.Normal) }
    /** The same file for the page that is drawn word by word. */
    fun mushafFace(): Typeface = Typeface.createFromAsset(assets, "Quran/kfgqpc_hafs_v30.ttf")
    /** Clock times and counters, with Western digits. */
    val rubik by lazy { family("Rubik/Rubik-Medium.ttf" to FontWeight.Medium, "Rubik/Rubik-Bold.ttf" to FontWeight.Bold) }
    val kufi by lazy {
        family("NotoKufiArabic/NotoKufiArabic-Regular.ttf" to FontWeight.Normal, "NotoKufiArabic/NotoKufiArabic-Medium.ttf" to FontWeight.Medium,
            "NotoKufiArabic/NotoKufiArabic-Bold.ttf" to FontWeight.Bold)
    }
}

/** The iOS text styles by name, at their default sizes; `sp` follows the phone's own text size. */
object Type {
    private fun style(size: Int, weight: FontWeight = FontWeight.Medium) =
        TextStyle(fontFamily = WaqarFonts.words, fontSize = size.sp, fontWeight = weight, textDirection = if (Words.language.isRtl) TextDirection.ContentOrRtl else TextDirection.ContentOrLtr)

    val largeTitle get() = style(34)
    val title get() = style(28)
    val title2 get() = style(22)
    val title3 get() = style(20)
    val headline get() = style(17, FontWeight.SemiBold)
    val body get() = style(17)
    val callout get() = style(16)
    val subheadline get() = style(15)
    val footnote get() = style(13)
    val caption get() = style(12)
    val caption2 get() = style(11)

    /** Clock digits, read left to right and all one width. */
    fun time(size: Int, weight: FontWeight = FontWeight.Medium) =
        TextStyle(fontFamily = WaqarFonts.rubik, fontSize = size.sp, fontWeight = weight, fontFeatureSettings = "tnum", textDirection = TextDirection.Ltr)

    fun mushaf(size: Int) = TextStyle(fontFamily = WaqarFonts.mushaf, fontSize = size.sp, textDirection = TextDirection.Rtl)

    /** A surah's name: in the mushaf's face in Arabic, which has no other letters. */
    fun surahName(size: Int) = if (Words.isArabic) mushaf(size) else style((size * 0.82f).roundToInt(), FontWeight.SemiBold)
}

/** Arabic words in any language's screen: the app's own face, from the right. */
fun TextStyle.inArabic() = copy(fontFamily = WaqarFonts.plex, textDirection = TextDirection.Rtl)
fun TextStyle.semibold() = copy(fontWeight = FontWeight.SemiBold)
fun TextStyle.bold() = copy(fontWeight = FontWeight.Bold)

/** In the app's own language and its direction, whatever the phone's language is (D215). */
@Composable
fun WaqarTheme(look: Look = if (isSystemInDarkTheme()) Look.CHARCOAL else Look.LIGHT, content: @Composable () -> Unit) {
    CompositionLocalProvider(LocalLook provides look, LocalLayoutDirection provides if (Words.language.isRtl) LayoutDirection.Rtl else LayoutDirection.Ltr) {
        val scheme = (if (look.isDark) darkColorScheme() else lightColorScheme()).copy(
            primary = Horizon.accent, onPrimary = Horizon.onAccent, secondary = WaqarPalette.forest, onSecondary = Color.White,
            background = Horizon.page, onBackground = Horizon.ink, surface = Horizon.page, onSurface = Horizon.ink,
            surfaceVariant = Horizon.card, onSurfaceVariant = Horizon.muted, outlineVariant = Horizon.track, outline = Horizon.muted,
            surfaceContainerLowest = Horizon.card, surfaceContainerLow = Horizon.card, surfaceContainer = Horizon.card,
            surfaceContainerHigh = Horizon.card, surfaceContainerHighest = Horizon.track,
            secondaryContainer = Horizon.soft, onSecondaryContainer = Horizon.ink, primaryContainer = Horizon.soft, onPrimaryContainer = Horizon.ink,
        )
        val type = Typography(
            displayLarge = Type.largeTitle, displayMedium = Type.largeTitle, displaySmall = Type.largeTitle,
            headlineLarge = Type.title, headlineMedium = Type.title, headlineSmall = Type.title2,
            titleLarge = Type.title2, titleMedium = Type.headline, titleSmall = Type.subheadline,
            bodyLarge = Type.body, bodyMedium = Type.subheadline, bodySmall = Type.caption,
            labelLarge = Type.subheadline, labelMedium = Type.caption, labelSmall = Type.caption2,
        )
        MaterialTheme(scheme, typography = type) {
            CompositionLocalProvider(LocalContentColor provides Horizon.ink, LocalTextStyle provides Type.body, content = content)
        }
    }
}
