package com.saudux.waqar.ui.share

import android.content.Context
import android.graphics.Typeface
import android.os.Build
import com.saudux.waqar.core.tr

/** The faces a user can pick for duas and adhkar (D102). Ayat always keep the mushaf font. */
enum class ShareFont(val id: String, private val arabic: String, private val file: String?) {
    SYSTEM("system", "خط الجوال", null),
    AMIRI("amiri", "أميري", "Amiri-Regular"),
    MARKAZI("markazi", "مركزي", "MarkaziText-Variable"),
    EL_MESSIRI("elMessiri", "المسيري", "ElMessiri-Variable"),
    REEM_KUFI("reemKufi", "ريم كوفي", "ReemKufi-Variable"),
    IBM_PLEX("ibmPlex", "بلكس", "IBMPlexSansArabic-Medium"),
    READEX("readex", "ريدكس", "ReadexPro-Variable"),
    TAJAWAL("tajawal", "تجوال", "Tajawal-Medium"),
    AREF_RUQAA("arefRuqaa", "عارف رقعة", "ArefRuqaa-Bold");

    val title get() = tr(arabic)

    /** Android keeps the faces it has already read. */
    fun typeface(context: Context): Typeface = when {
        file != null -> Typeface.createFromAsset(context.assets, "ShareFonts/$file.ttf")
        Build.VERSION.SDK_INT >= 28 -> Typeface.create(Typeface.DEFAULT, 500, false)
        else -> Typeface.create("sans-serif-medium", Typeface.NORMAL)
    }

    companion object { fun of(id: String): ShareFont = entries.firstOrNull { it.id == id } ?: SYSTEM }
}
