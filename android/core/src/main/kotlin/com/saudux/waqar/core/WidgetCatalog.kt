package com.saudux.waqar.core

/** D260: a part of a widget that «المحتوى» turns on and off; [needs] is the part it sits in. */
data class WidgetPart(
    val id: String,
    private val arabic: String,
    val on: Boolean = true,
    val needs: String? = null,
    /** False for a part with nothing of its own to tap («الشروق», «تمييز الصلاة القادمة», «الصلوات التي مضت تخفت»). */
    val tappable: Boolean = true,
) {
    val label: String get() = tr(arabic)
}

enum class WidgetSize(private val arabic: String) {
    SMALL("صغير"), MEDIUM("متوسط"), LARGE("كبير");

    val title: String get() = tr(arabic)
}

enum class WidgetCategory(private val arabic: String) {
    PRAYER("الصلاة"), QURAN("القرآن"), ADHKAR("الأذكار والدعاء"), LISTENING("الاستماع"), CALENDAR("التقويم والقبلة");

    val title: String get() = tr(arabic)
}

/** The editor's cards; [WidgetEntry.shows] says which ones change a widget. */
enum class WidgetControl { BG, PARTS, OP, SOLID, RADIUS, BW, ACC, CG, MK, MKS, TXT, TSH, FONT, SIZE, DIG, H24 }

/**
 * D260: one of the 23 widgets of «الويدجت» (SPEC-ALL §3), with Android's `WidgetKind` name in [kind]. [styled]: its
 * saved look draws it; all of them since phase 2. [optional] is the design's own table of the controls that change it,
 * worked out from its render (§4.8).
 */
class WidgetEntry internal constructor(
    val id: String,
    val kind: String,
    private val arabic: String,
    val category: WidgetCategory,
    val size: WidgetSize,
    val parts: List<WidgetPart>,
    private val optional: Set<WidgetControl>,
    val styled: Boolean,
    private val isWaqar: Boolean = false,
) {
    val name: String get() = tr(arabic)

    /** D270: this widget as WAQAR draws it, with the parts and controls that drawing has; null where [parts] are those (those on a photo). */
    val waqar: WidgetEntry? by lazy {
        WidgetCatalog.WAQAR[id]?.let { WidgetEntry(id, kind, arabic, category, size, it, optional, styled, isWaqar = true) }
    }

    /** The entry whose parts and controls [look] has. */
    fun of(look: WidgetLook): WidgetEntry = if (look.isWaqars) waqar ?: this else this

    fun part(id: String): WidgetPart? = parts.firstOrNull { it.id == id }

    /** Whether [control] changes this widget now, as the design decides it (relevance). */
    fun shows(control: WidgetControl, look: WidgetLook): Boolean {
        val s = look.style
        if (isWaqar) return when (control) {
            // A widget that is a picture of its own (a sky, an arch, a leaf of paper) keeps its ground.
            WidgetControl.BG -> id in WidgetCatalog.PLAIN_GROUND
            WidgetControl.SOLID -> id in WidgetCatalog.PLAIN_GROUND && s.bg == "solid"
            WidgetControl.BW, WidgetControl.RADIUS, WidgetControl.FONT, WidgetControl.SIZE -> true
            WidgetControl.DIG, WidgetControl.H24 -> WidgetControl.H24 in optional
            else -> false
        }
        fun table(c: WidgetControl) = c in optional
        val boxes = table(WidgetControl.PARTS)
        val marked = table(WidgetControl.MK) && (part("mark") == null || look.drawn(this, "mark"))
        // The photo is over the ground, so nothing of the ground can be seen.
        if (id in WidgetCatalog.ON_PHOTO && look.drawn(this, "photo") && control in setOf(WidgetControl.BG, WidgetControl.OP, WidgetControl.SOLID)) return false
        return when (control) {
            WidgetControl.BG, WidgetControl.TXT, WidgetControl.TSH, WidgetControl.FONT, WidgetControl.SIZE -> true
            WidgetControl.OP -> s.bg != "clear" && s.bg != "frame"
            WidgetControl.SOLID -> s.bg == "solid"
            WidgetControl.BW -> true
            WidgetControl.RADIUS -> s.bg != "clear" || s.bw > 0 || (boxes && s.parts != "none")
            WidgetControl.PARTS, WidgetControl.ACC, WidgetControl.DIG, WidgetControl.H24 -> table(control)
            WidgetControl.MK -> marked
            WidgetControl.MKS -> marked && s.parts != "none"
            WidgetControl.CG -> table(WidgetControl.CG) && s.parts == "fill"
        }
    }

    /** A tile of «المحتوى» shows only when turning it off would change the widget: the part it sits in is drawn. */
    fun showsTile(part: WidgetPart, look: WidgetLook): Boolean = part.needs?.let { look.drawn(this, it) } ?: true
}

object WidgetCatalog {
    /** «اسم اليوم»: listed only while the names of Allah are shown. */
    const val NAME = "name"
    /** «حديث اليوم» (D293): listed only while the hadiths are shown. */
    const val HADITH = "hadith"
    const val VERSE = "verse"
    /** D293 (owner: «الاساسي دائما الصور»): the widgets that WAQAR draws on a photo. */
    val ON_PHOTO = setOf(NAME, HADITH, VERSE)
    private fun p(id: String, arabic: String, on: Boolean = true, needs: String? = null, tappable: Boolean = true) = WidgetPart(id, arabic, on, needs, tappable)
    private val title = p("title", "عنوان الويدجت")
    private val city = p("city", "المدينة|ويدجت")
    private val hijri = p("hijri", "التاريخ الهجري", on = false)
    private val countdown = p("cd", "العد التنازلي")
    private val name = p("name", "اسم الصلاة القادمة")
    private val time = p("time", "وقتها")
    private val names = p("pnames", "أسماء الصلوات")
    private val times = p("ptimes", "أوقات الصلوات")
    private fun sun(needs: String? = null) = p("sun", "الشروق", needs = needs, tappable = false)
    private fun mark(needs: String? = null) = p("mark", "تمييز الصلاة القادمة", needs = needs, tappable = false)
    private fun fade(needs: String? = null) = p("fade", "الصلوات التي مضت تخفت", needs = needs, tappable = false)

    private val C = WidgetControl.entries.associateBy { it.name.lowercase() }
    private fun controls(vararg names: String) = names.map { C.getValue(it) }.toSet()
    private val numbers = controls("dig", "acc", "parts", "op", "radius")

    /** D270: the kinds whose own drawing follows light and dark on a plain ground, which can take another colour. */
    internal val PLAIN_GROUND = setOf("approved", "times", "list", "tidy", "count", "resume", "khatma", "wird", "acount", "acountm", "listen", "listens")

    /** D270: the parts of WAQAR's own drawing that can go, by widget. */
    internal val WAQAR: Map<String, List<WidgetPart>> by lazy {
        val left = p("left", "كلمة «متبقٍّ»")
        val bar = p("bar", "شريط الوقت")
        val icons = p("icons", "الأيقونات", tappable = false)
        mapOf(
            "next" to listOf(title, p("icon", "الأيقونة"), time, countdown, bar),
            "ring" to listOf(title, time, countdown),
            "approved" to listOf(title, time, left, countdown),
            "times" to listOf(title, city, icons, sun(), countdown),
            "list" to listOf(title, city, icons, sun(), countdown),
            "tidy" to listOf(title, city, icons, sun(), bar, left, countdown),
            "count" to listOf(title, city, icons, sun(), left, countdown),
            "summary" to listOf(title, city, countdown, bar, p("mini", "الصلوات الصغيرة"), sun("mini"), p("verse", "آخر آية وقفت عندها"), p("dhikr", "الأذكار")),
            "resume" to listOf(title, p("surah", "اسم السورة"), p("btn", "زر «تابع»")),
            "khatma" to listOf(title, p("pct", "النسبة"), p("surah", "اسم السورة"), p("page", "الصفحة والجزء"), p("juz", "الأجزاء الثلاثون"), p("left", "كم بقي")),
            "wird" to listOf(title, p("pct", "النسبة"), p("quran", "ورد القرآن"), p("adhkar", "ورد الأذكار")),
            "adhkar" to listOf(title, p("btn", "زر «ابدأ»")),
            "acount" to listOf(title, p("step", "رقم الذكر"), p("bar", "شريط التقدّم"), p("arrows", "الأسهم")),
            "acountm" to listOf(title, p("bar", "شريط التقدّم")),
            "dua" to listOf(title, p("src", "المصدر")),
            "listen" to listOf(p("status", "كلمة «يتلو الآن»"), p("reciter", "اسم القارئ"), p("bar", "تقدّم السورة"), p("reciters", "القرّاء"), p("fav", "سورك المفضلة")),
            "listens" to listOf(p("surah", "اسم السورة"), p("times", "الدقائق")),
            "hijri" to listOf(p("weekday", "اليوم"), p("greg", "التاريخ الميلادي"), p("occ", "أقرب مناسبة")),
            "qibla" to listOf(title, p("label", "السطر الثاني")),
            "panel" to emptyList(),
        )
    }

    val ALL: List<WidgetEntry> = listOf(
        // «الصلاة»: the eight of phase 1; the other thirteen came in phase 2.
        // D293 (owner: «هذي الاشكال الرئيسيه لوقار»): the main three first.
        WidgetEntry("summary", "DAILY_SUMMARY", "يومك كاملًا", WidgetCategory.PRAYER, WidgetSize.LARGE,
            listOf(title, city, hijri, p("label", "كلمة «الصلاة القادمة»"), name, time, countdown, p("bar", "شريط الوقت"),
                p("mini", "الصلوات الصغيرة"), sun("mini"), mark("mini"), fade("mini"), p("verse", "آخر آية وقفت عندها"),
                p("dhikr", "الأذكار"), p("btn", "زر «ابدأ»", needs = "dhikr")),
            controls("dig", "h24", "acc", "parts", "op", "radius", "mk", "mks"), styled = true),
        WidgetEntry("list", "PRAYER_LIST", "المواقيت: قائمة", WidgetCategory.PRAYER, WidgetSize.LARGE,
            listOf(title, city, hijri, names, times, sun(), countdown, mark(), fade()),
            controls("dig", "h24", "parts", "op", "radius", "mk", "mks"), styled = true),
        WidgetEntry("ring", "PRAYER_RING", "الصلاة القادمة: حلقة", WidgetCategory.PRAYER, WidgetSize.SMALL,
            listOf(p("ring", "الحلقة"), p("label", "كلمة «القادمة»"), name, countdown),
            controls("acc", "op", "radius"), styled = true),
        WidgetEntry("next", "NEXT_PRAYER", "الصلاة القادمة", WidgetCategory.PRAYER, WidgetSize.SMALL,
            listOf(title, city, p("icon", "الأيقونة"), name, time, countdown, p("left", "كلمة «متبقٍّ»", needs = "cd", tappable = false)),
            controls("dig", "h24", "parts", "op", "radius"), styled = true),
        WidgetEntry("approved", "APPROVED_PRAYER", "الصلاة القادمة: كلاسيكي", WidgetCategory.PRAYER, WidgetSize.SMALL,
            listOf(p("title", "كلمة «القادمة»"), city, name, time, countdown, p("rest", "بقية الصلوات")),
            controls("dig", "h24", "parts", "op", "radius"), styled = true),
        WidgetEntry("times", "PRAYER_TIMES", "المواقيت: شريط", WidgetCategory.PRAYER, WidgetSize.MEDIUM,
            listOf(title, city, hijri, p("icons", "الأيقونات"), names, times, sun(), countdown, mark(), fade()),
            controls("dig", "h24", "parts", "op", "radius", "mk", "mks", "cg"), styled = true),
        WidgetEntry("tidy", "PRAYER_TIDY", "المواقيت: بطاقة", WidgetCategory.PRAYER, WidgetSize.LARGE,
            listOf(title, city, hijri, p("box", "مربع الصلاة القادمة", tappable = false), p("label", "كلمة «القادمة»"), name, time, countdown,
                p("bar", "شريط الوقت"), p("others", "بقية المواقيت"), p("icons", "الأيقونات", needs = "others"),
                names.copy(needs = "others"), times.copy(needs = "others"), sun("others"), fade("others")),
            controls("dig", "h24", "acc", "parts", "op", "radius", "cg"), styled = true),
        WidgetEntry("count", "PRAYER_COUNT", "المواقيت: عدّ تنازلي", WidgetCategory.PRAYER, WidgetSize.LARGE,
            listOf(title, city, hijri, p("label", "كلمة «بقي على»"), name, countdown, p("table", "المواقيت الست"),
                names.copy(needs = "table"), times.copy(needs = "table"), sun("table"), mark("table"), fade("table")),
            controls("dig", "h24", "parts", "op", "radius", "mk", "mks"), styled = true),
        // «القرآن»
        WidgetEntry("resume", "RESUME_QURAN", "تابع القراءة", WidgetCategory.QURAN, WidgetSize.SMALL,
            listOf(title, p("surah", "اسم السورة"), p("page", "الصفحة والجزء"), p("bar", "شريط الختمة"), p("btn", "زر «تابع»")), numbers, styled = true),
        WidgetEntry("khatma", "KHATMA", "الختمة", WidgetCategory.QURAN, WidgetSize.SMALL,
            listOf(title, p("pct", "النسبة"), p("juz", "الأجزاء الثلاثون"), p("left", "كم بقي")), numbers, styled = true),
        // D293: small, medium and large share its look.
        WidgetEntry(VERSE, "DAILY_VERSE", "آية اليوم", WidgetCategory.QURAN, WidgetSize.MEDIUM,
            listOf(title, p("photo", "صورة الويدجت", tappable = false), p("ref", "اسم السورة ورقم الآية"), p("text", "نص الآية"), p("share", "زر المشاركة", on = false)),
            controls("dig", "op", "radius"), styled = true),
        WidgetEntry("wird", "DAILY_WIRD", "ورد اليوم", WidgetCategory.QURAN, WidgetSize.MEDIUM,
            listOf(title, p("date", "التاريخ"), p("quran", "ورد القرآن"), p("adhkar", "ورد الأذكار"), p("check", "علامة «تم»", needs = "quran"),
                p("btn", "زر «ابدأ»", needs = "adhkar")), numbers, styled = true),
        // «الأذكار والدعاء»
        WidgetEntry("adhkar", "ADHKAR", "الأذكار", WidgetCategory.ADHKAR, WidgetSize.SMALL,
            listOf(title, p("name", "اسم الأذكار"), p("time", "وقتها"), p("btn", "زر «ابدأ»")), controls("acc", "parts", "op", "radius"), styled = true),
        WidgetEntry("acount", "ADHKAR_COUNT", "عدّاد الأذكار", WidgetCategory.ADHKAR, WidgetSize.LARGE,
            listOf(title, p("step", "رقم الذكر"), p("text", "نص الذكر"), p("arrows", "الأسهم"), p("count", "دائرة العدّ"), p("goal", "العدد المطلوب", needs = "count")),
            numbers, styled = true),
        WidgetEntry("acountm", "ADHKAR_COUNT_MEDIUM", "عدّاد الأذكار: متوسط", WidgetCategory.ADHKAR, WidgetSize.MEDIUM,
            listOf(title, p("step", "رقم الذكر"), p("text", "نص الذكر"), p("count", "دائرة العدّ"), p("goal", "العدد المطلوب", needs = "count")),
            numbers, styled = true),
        WidgetEntry("dua", "DAILY_DUA", "دعاء اليوم", WidgetCategory.ADHKAR, WidgetSize.SMALL,
            listOf(title, p("text", "نص الدعاء"), p("src", "المصدر")), controls("op", "radius"), styled = true),
        // D268: small, medium and large share this look; the page shows it medium, where the verse is.
        WidgetEntry(NAME, "NAME_DAY", "اسم اليوم", WidgetCategory.ADHKAR, WidgetSize.MEDIUM,
            listOf(title, p("photo", "صورة الاسم"), p("verse", "الآية"), p("place", "مكان الآية", needs = "verse")), controls("op", "radius"), styled = true),
        WidgetEntry(HADITH, "HADITH_DAY", "حديث اليوم", WidgetCategory.ADHKAR, WidgetSize.MEDIUM,
            listOf(title, p("photo", "صورة الويدجت", tappable = false)), controls("op", "radius"), styled = true),
        // «الاستماع»
        WidgetEntry("listen", "LISTENING", "قرّاؤك", WidgetCategory.LISTENING, WidgetSize.LARGE,
            listOf(title, p("status", "كلمة «يتلو الآن»"), p("photo", "صورة القارئ"), p("surah", "اسم السورة"), p("reciter", "اسم القارئ"),
                p("bar", "تقدّم السورة"), p("times", "الدقائق"), p("controls", "أزرار التشغيل"), p("fav", "سورك المفضلة")), numbers, styled = true),
        WidgetEntry("listens", "LISTENING_SMALL", "قرّاؤك: صغير", WidgetCategory.LISTENING, WidgetSize.SMALL,
            listOf(p("photo", "صورة القارئ"), p("play", "زر التشغيل"), p("surah", "اسم السورة"), p("reciter", "اسم القارئ"), p("bar", "تقدّم السورة")),
            controls("acc", "parts", "op", "radius"), styled = true),
        // «التقويم والقبلة»
        WidgetEntry("hijri", "HIJRI_DATE", "التقويم الهجري", WidgetCategory.CALENDAR, WidgetSize.SMALL,
            listOf(p("band", "الشهر والسنة"), p("day", "رقم اليوم"), p("weekday", "اليوم"), p("greg", "التاريخ الميلادي"), p("occ", "أقرب مناسبة")),
            numbers, styled = true),
        WidgetEntry("qibla", "QIBLA", "القبلة", WidgetCategory.CALENDAR, WidgetSize.SMALL,
            listOf(title, city, p("compass", "البوصلة"), p("label", "كلمة «اتجاه مكة»")), controls("acc", "parts", "op", "radius"), styled = true),
        WidgetEntry("panel", "PANEL", "من وقار", WidgetCategory.CALENDAR, WidgetSize.SMALL,
            listOf(title, p("logo", "شعار وقار"), p("text", "الرسالة"), p("btn", "زر «افتح»")), controls("acc", "parts", "op", "radius"), styled = true),
    )

    fun of(id: String): WidgetEntry? = ALL.firstOrNull { it.id == id }
    fun ofKind(kind: String): WidgetEntry? = ALL.firstOrNull { it.kind == kind }
}
