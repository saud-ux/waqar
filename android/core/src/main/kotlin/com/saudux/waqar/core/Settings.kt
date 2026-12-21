package com.saudux.waqar.core

import kotlinx.serialization.Serializable

@Serializable
enum class CalcMethod(private val arabic: String) {
    UMM_AL_QURA("أم القرى (مكة المكرمة)"),
    MUSLIM_WORLD_LEAGUE("رابطة العالم الإسلامي"),
    EGYPTIAN("الهيئة المصرية العامة للمساحة"),
    KARACHI("جامعة العلوم الإسلامية بكراتشي"),
    DUBAI("الإمارات (دبي)"),
    KUWAIT("الكويت"),
    QATAR("قطر"),
    SINGAPORE("سنغافورة وماليزيا وإندونيسيا"),
    TURKEY("تركيا (تقريب لطريقة ديانت)"),
    TEHRAN("معهد الجيوفيزياء بجامعة طهران"),
    NORTH_AMERICA("أمريكا الشمالية (ISNA)"),
    MOONSIGHTING_COMMITTEE("لجنة رؤية الهلال"),
    MOROCCO("وزارة الأوقاف المغربية");

    val title get() = tr(arabic)
}

@Serializable
enum class AsrMethod(private val arabic: String) {
    STANDARD("الجمهور (ظل المثل)"), HANAFI("الحنفي (ظل المثلين)");

    val title get() = tr(arabic)
}

@Serializable
enum class HighLatitude(private val arabic: String) {
    AUTOMATIC("تلقائي (حسب خط العرض)"),
    MIDDLE_OF_THE_NIGHT("منتصف الليل"),
    SEVENTH_OF_THE_NIGHT("سُبع الليل"),
    TWILIGHT_ANGLE("زاوية الشفق");

    val title get() = tr(arabic)
}

/** `method == null` is "automatic", defined only for the countries in [MethodPolicy]. */
@Serializable
data class CalcSettings(
    val method: CalcMethod? = null,
    val asr: AsrMethod = AsrMethod.STANDARD,
    val highLatitude: HighLatitude = HighLatitude.AUTOMATIC,
)

sealed interface MethodResolution {
    enum class Source { USER_CHOICE, SAUDI_DEFAULT, MOROCCO_DEFAULT, UK_DEFAULT }
    data class Resolved(val method: CalcMethod, val source: Source) : MethodResolution

    /** No times are shown until the user picks; `suggested` is only highlighted in the picker. */
    data class NeedsUserChoice(val suggested: CalcMethod?) : MethodResolution
}

object MethodPolicy {
    fun resolve(countryCode: String?, settings: CalcSettings): MethodResolution {
        settings.method?.let { return MethodResolution.Resolved(it, MethodResolution.Source.USER_CHOICE) }
        return when (countryCode?.uppercase()) {
            "SA" -> MethodResolution.Resolved(CalcMethod.UMM_AL_QURA, MethodResolution.Source.SAUDI_DEFAULT)
            "MA" -> MethodResolution.Resolved(CalcMethod.MOROCCO, MethodResolution.Source.MOROCCO_DEFAULT)
            "GB" -> MethodResolution.Resolved(CalcMethod.MOONSIGHTING_COMMITTEE, MethodResolution.Source.UK_DEFAULT)
            else -> MethodResolution.NeedsUserChoice(suggested(countryCode))
        }
    }

    fun suggested(countryCode: String?): CalcMethod? = when (countryCode?.uppercase()) {
        null, "" -> null
        "SA" -> CalcMethod.UMM_AL_QURA
        "MA" -> CalcMethod.MOROCCO
        "AE" -> CalcMethod.DUBAI
        "KW" -> CalcMethod.KUWAIT
        "QA" -> CalcMethod.QATAR
        "EG" -> CalcMethod.EGYPTIAN
        "PK" -> CalcMethod.KARACHI
        "SG", "MY", "ID", "BN" -> CalcMethod.SINGAPORE
        "TR" -> CalcMethod.TURKEY
        "IR" -> CalcMethod.TEHRAN
        "US", "CA", "GB" -> CalcMethod.MOONSIGHTING_COMMITTEE
        else -> CalcMethod.MUSLIM_WORLD_LEAGUE
    }
}
