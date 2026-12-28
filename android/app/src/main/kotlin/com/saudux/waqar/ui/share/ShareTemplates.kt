package com.saudux.waqar.ui.share

import android.content.Context
import android.content.pm.ApplicationInfo
import com.saudux.waqar.core.PanelLists
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.RemoteBackground
import com.saudux.waqar.data.RemoteBackgrounds

/** «ثيمات وقار» are the owner's drawn designs in the app's colours; «ثيمات عامة» are photos (D103, D224). */
enum class TemplateGroup(private val arabic: String) {
    WAQAR("ثيمات وقار"), PHOTOS("ثيمات عامة");

    val title get() = tr(arabic)
}

/**
 * The colour of the Friday line «اقرأ سورة الكهف، وأكثر من الصلاة على النبي ﷺ.» on «سماء المدينة» (owner, 2026-12-26):
 * black, as D251 set it, or white with a soft dark shadow so it reads on the pale sky. Chosen on the share page beside
 * the D224 line switch and remembered; every other template keeps its own colour.
 */
enum class NoteInk(val id: String, val rgb: Int) {
    BLACK("black", 0x000000), WHITE("white", 0xFFFFFF);

    val title get() = if (this == BLACK) tr("أسود") else tr("أبيض")

    companion object {
        /** The only template whose Friday line takes the user's colour. */
        const val TEMPLATE = "11-madinah-sky"

        /** Anything not stored, or not known, is black: the look before the choice existed. */
        fun of(id: String) = entries.firstOrNull { it.id == id } ?: BLACK
        fun offeredOn(template: ShareTemplate) = template.id == TEMPLATE
    }
}

/**
 * One approved photo template (D96–D100). Sizes are percent of the card's width, so the text stays clear
 * of the story bar on top and the reply field at the bottom on Instagram, Snapchat and WhatsApp.
 */
data class ShareTemplate(
    val id: String,
    private val arabic: String,
    val box: TextBox,
    /** The text size before it is fitted to the text's length. */
    val base: Double,
    val ink: Int,
    val brandInk: Int,
    val group: TemplateGroup = TemplateGroup.PHOTOS,
    /** Where the photo sits when it is cropped sideways: 0 left, 1 right. */
    val coverX: Float = 0.5f,
    /** Set when the photo does not fill the card but sits at its top. */
    val top: TopPhoto? = null,
    val veil: List<Shade> = emptyList(),
    val glow: Glow? = null,
    val textShadow: Boolean = true,
    val brandShadow: Boolean = false,
    /** The Friday note's colour, only when it must differ from [brandInk]. */
    val noteInk: Int = brandInk,
    /** How far «وقار» is from the bottom. */
    val brandBottom: Float = 17f,
    /** Set for a photo the owner added (D186), kept in the cache folder. */
    val remote: RemoteBackground? = null,
) {
    val name get() = tr(arabic)

    /** [start] is the right side: cards are always right to left. */
    data class TextBox(val top: Float, val bottom: Float, val start: Float, val end: Float)

    /** [height] is a share of the card's height; [fill] is the plain colour around the photo. */
    data class TopPhoto(val height: Float, val fill: Int)

    /** One stop of the veil over the photo, [at] a share of the card's height. */
    data class Shade(val rgb: Int, val opacity: Float, val at: Float)

    /** A soft light patch behind the text, as shares of the card's width (x) and height (y). */
    data class Glow(val x: Float, val y: Float, val radiusX: Float, val radiusY: Float, val rgb: Int, val opacity: Float)
}

object ShareTemplates {
    private const val CREAM = 0xFFF9EC
    private const val GOLD = 0xE3C995
    private const val GREEN = 0x25372B
    private const val BROWN = 0x6B6459

    private fun box(top: Int, bottom: Int, start: Int, end: Int) =
        ShareTemplate.TextBox(top.toFloat(), bottom.toFloat(), start.toFloat(), end.toFloat())

    /** Stops written as opacity to place. */
    private fun veil(rgb: Int, vararg stops: Pair<Double, Double>) =
        stops.map { (opacity, at) -> ShareTemplate.Shade(rgb, opacity.toFloat(), at.toFloat()) }

    /** In the order the owner approved them. */
    val all: List<ShareTemplate> = listOf(
        ShareTemplate("20-wall-shadow", "الجدار والظل", box(50, 70, 18, 14), 5.0, GREEN, BROWN, TemplateGroup.WAQAR,
            glow = ShareTemplate.Glow(0.47f, 0.44f, 0.44f, 0.2f, 0xFAF0E0, 0.62f), textShadow = false),
        ShareTemplate("21-arch-mosque", "القوس والمسجد", box(56, 54, 14, 14), 5.2, GREEN, BROWN, TemplateGroup.WAQAR,
            textShadow = false, brandBottom = 40f),
        ShareTemplate("22-gold-arch", "القوس الذهبي", box(50, 52, 14, 14), 5.2, GREEN, 0x8A6A3C, TemplateGroup.WAQAR, textShadow = false),
        ShareTemplate("04-palm-wall", "الجدار والنخلة", box(44, 52, 13, 13), 5.4, GREEN, BROWN, TemplateGroup.WAQAR, textShadow = false),
        ShareTemplate("01-mosque-interior", "المسجد من الداخل", box(112, 24, 8, 8), 5.0, CREAM, GOLD,
            veil = veil(0x0A1214, 0.0 to 0.5, 0.5 to 0.63, 0.66 to 1.0)),
        ShareTemplate("02-clock-tower", "برج الساعة", box(20, 104, 8, 8), 5.4, CREAM, CREAM,
            veil = veil(0x141E2D, 0.35 to 0.0, 0.0 to 0.45)),
        ShareTemplate("03-moon-sea", "القمر والبحر", box(56, 74, 9, 9), 5.6, 0xEAF0F2, 0xA9C2CC, textShadow = false),
        ShareTemplate("05-flowers-moon", "الورد والقمر", box(20, 110, 9, 9), 5.4, CREAM, CREAM,
            veil = veil(0x0A0C10, 0.45 to 0.0, 0.0 to 0.4)),
        ShareTemplate("06-prayer-room-window", "مصلى ونافذة", box(112, 24, 8, 8), 5.0, CREAM, GOLD,
            veil = veil(0x140C08, 0.0 to 0.44, 0.8 to 0.56, 0.92 to 1.0)),
        ShareTemplate("07-river-trees", "النهر والشجر", box(20, 100, 9, 9), 5.2, CREAM, CREAM,
            veil = veil(0x080E0A, 0.55 to 0.0, 0.35 to 0.45, 0.0 to 0.6)),
        ShareTemplate("08-kaaba-arch", "الكعبة من القوس", box(126, 24, 8, 8), 4.4, CREAM, GOLD,
            top = ShareTemplate.TopPhoto(0.92f, 0x050505),
            veil = veil(0x060606, 0.0 to 0.68, 0.8 to 0.76) + veil(0x050505, 1.0 to 0.92)),
        ShareTemplate("09-prophets-mosque-light", "الحرم النبوي والضوء", box(20, 118, 8, 8), 4.2, CREAM, GOLD,
            veil = veil(0x080A0A, 0.86 to 0.0, 0.72 to 0.3, 0.0 to 0.46)),
        ShareTemplate("10-haram-aerial", "الحرم من الأعلى", box(20, 116, 9, 9), 5.4, CREAM, CREAM,
            veil = veil(0x0F141C, 0.4 to 0.0, 0.0 to 0.38)),
        ShareTemplate("11-madinah-sky", "سماء المدينة", box(20, 110, 36, 6), 4.8, 0x1B2A3A, CREAM, textShadow = false, brandShadow = true, noteInk = 0x000000),
        ShareTemplate("12-prophets-mosque-arcades", "أروقة الحرم النبوي", box(20, 118, 8, 8), 4.6, CREAM, GOLD,
            veil = veil(0x0A0A0A, 0.86 to 0.0, 0.7 to 0.3, 0.0 to 0.46)),
        ShareTemplate("14-prophets-mosque-cat", "قطة في الحرم النبوي", box(20, 118, 8, 8), 4.6, CREAM, GOLD, coverX = 0.06f,
            veil = veil(0x0A0A0A, 0.85 to 0.0, 0.7 to 0.28, 0.0 to 0.44)),
        ShareTemplate("15-prophets-mosque-plaza", "ساحة الحرم النبوي", box(126, 24, 8, 8), 4.8, GREEN, BROWN,
            veil = veil(0xF8F5EE, 0.0 to 0.62, 0.5 to 0.72, 0.62 to 1.0), textShadow = false),
        ShareTemplate("16-clock-tower-night", "برج الساعة ليلًا", box(20, 118, 6, 36), 4.8, CREAM, CREAM),
        ShareTemplate("17-desert-moon", "الصحراء والقمر", box(80, 74, 8, 8), 5.0, CREAM, GOLD,
            veil = veil(0x080A10, 0.0 to 0.34, 0.45 to 0.46, 0.45 to 0.56, 0.0 to 0.64)),
        ShareTemplate("18-dunes-stars", "الكثبان تحت النجوم", box(44, 84, 9, 9), 5.4, CREAM, GOLD),
        ShareTemplate("19-mountains-stars", "الجبال تحت النجوم", box(48, 66, 9, 9), 5.6, CREAM, GOLD),
    )

    /** The app's own, then the owner's (D186). A photo whose rights are not confirmed shows in debug builds only. */
    fun available(context: Context): List<ShareTemplate> {
        val debug = context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        return PanelLists.arranged(PanelLists.Order.SHARE_TEMPLATES, all + RemoteBackgrounds.cached(context).filter { it.rightsConfirmed || debug }.map(::template)) { it.id }
    }

    /** The owner only adds the photo: light text in the middle, on a soft dark veil that keeps it readable. */
    internal fun template(background: RemoteBackground) = ShareTemplate(
        "remote-" + background.id, background.name, box(56, 74, 9, 9), 5.4, CREAM, CREAM,
        if (background.kind == "waqar") TemplateGroup.WAQAR else TemplateGroup.PHOTOS,
        veil = veil(0x0A0C10, 0.3 to 0.0, 0.42 to 0.5, 0.3 to 1.0), brandShadow = true, remote = background,
    )
}
