package com.saudux.waqar.ui.more

import kotlinx.coroutines.withContext
import kotlinx.coroutines.Dispatchers
import com.saudux.waqar.core.Tafsir
import com.saudux.waqar.core.EncKind
import com.saudux.waqar.core.EncCredit
import com.saudux.waqar.core.Enc
import androidx.compose.runtime.produceState
import androidx.compose.material.icons.rounded.FormatQuote
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.automirrored.rounded.Article
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.AutoStories
import androidx.compose.material.icons.rounded.Code
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.NorthEast
import androidx.compose.material.icons.rounded.NorthWest
import androidx.compose.material.icons.rounded.TextFields
import androidx.compose.material.icons.rounded.Translate
import androidx.compose.material.icons.rounded.WatchLater
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPage
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.readingSide
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/** Every source the app credits. [licenses] are bundled files (name to asset), shown word for word. */
enum class Source(
    val id: String, private val arabic: String, private val about: String, val icon: ImageVector, val tint: Long,
    private val texts: List<String>, private val addresses: List<Pair<String, String>> = emptyList(), private val files: List<Pair<String, String>> = emptyList(),
) {
    QURAN(
        "quran", "القرآن الكريم", "مجمع الملك فهد لطباعة المصحف الشريف", Icons.AutoMirrored.Rounded.MenuBook, 0x294936,
        texts = listOf(
            "نص القرآن الكريم وخطه من مجمع الملك فهد لطباعة المصحف الشريف — المدينة المنورة.",
            "الخط الحاسوبي يونيكود (رواية حفص) — الإصدار 15.0، بلا أي تعديل على النص.",
        ),
        addresses = listOf("منصة مطوري برمجيات القرآن الكريم" to "https://qurancomplex.gov.sa/quran-dev/"),
    ),
    /** D234, D281: every translation on the phone is credited on the page; the Quran text stays the Complex's own. */
    MEANINGS(
        "meanings", "معاني القرآن", "مركز رواد الترجمة · QuranEnc.com", Icons.Rounded.Translate, 0x3E6B5A,
        texts = listOf(
            "ترجمات معاني القرآن الكريم كما ينشرها موقع QuranEnc.com، بلا أي تعديل أو إضافة أو حذف. هي ترجمة لمعانيه، وليست القرآن نفسه.",
            "ترجمة معاني القرآن الكريم إلى الإنجليزية من مركز رواد الترجمة، بالتعاون مع جمعية الربوة للدعوة وجمعية خدمة المحتوى الإسلامي باللغات وموقع IslamHouse.com، كما ينشرها موقع موسوعة القرآن الكريم QuranEnc.com، بلا أي تعديل أو إضافة أو حذف.",
            "الإصدار 1.0.22 (آخر تحديث في QuranEnc.com: 9 ديسمبر 2026، ونُزّلت للتطبيق في 21 ديسمبر 2026).",
            "تظهر معاني القرآن تحت الآية حين تفتح أدواتها، باللغة التي تختارها من «لغة معاني القرآن».",
            "ملاحظاتك على الترجمة تُرسل إلى QuranEnc.com من صفحة الآية هناك.",
        ),
        addresses = listOf("الترجمة في QuranEnc.com" to "https://quranenc.com/en/browse/english_rwwad", "شروط QuranEnc.com" to "https://quranenc.com/en/home/api/"),
    ),
    TAFSIR(
        "tafsir", "التفسير", "الميسر والسعدي وبيان المعاني", Icons.AutoMirrored.Rounded.Article, 0x6B5A3E,
        texts = listOf("نصوص التفسير كما نُشرت، بلا أي تعديل أو إضافة أو حذف."),
    ),
    RECITATIONS(
        "recitations", "التلاوات", "MP3Quran.net", Icons.Rounded.GraphicEq, 0xB98A3E,
        texts = listOf(
            "التلاوات تُبث وتُنزَّل من موقع MP3Quran.net، الذي ينصّ في صفحته على أن جميع الحقوق متاحة لكل زائر أو مطوّر. لا يتضمن التطبيق تسجيلات صوتية مضمّنة؛ السور المنزّلة تُحفظ على جهازك فقط.",
            "أوقات الآيات التي تُظهر الآيات مع التلاوة من MP3Quran.net أيضًا، لتسجيلات ياسر الدوسري وعبدالله البعيجان ومحمد صديق المنشاوي وعلي جابر.",
        ),
        addresses = listOf("MP3Quran.net" to "https://www.mp3quran.net/ar/privacy"),
    ),
    ADHKAR(
        "adhkar", "الأذكار", "حصن المسلم", Icons.Rounded.AutoAwesome, 0x7A6A9E,
        texts = listOf(
            "حصن المسلم من أذكار الكتاب والسنة — الشيخ سعيد بن علي بن وهف القحطاني، من موقع hisnmuslim.com، نصًّا وعددًا كما نُشرت. الآيات ضمن الأذكار تُعرض من نص مجمع الملك فهد.",
            "الرقية الشرعية: آيات من القرآن الكريم تُعرض من نص مجمع الملك فهد، والرقية النبوية من حصن المسلم، ورقيتان من رياض الصالحين (٩٠٢ و٩٠٨) كما في شرح الشيخ عبدالعزيز بن باز على موقعه binbaz.org.sa. وأدعية المرض: آيات من نص مجمع الملك فهد، وأدعية من حصن المسلم (الألم، والعافية، والكرب، والهم والحزن، وما استصعب من أمر، وحسبنا الله، والحوقلة، والمصيبة).",
            "أدعية الحج والعمرة: من حصن المسلم، ومعها أدعية للطواف وشرب ماء زمزم والسعي من صفحتين رسميتين كما نُشرتا: «أدعية الحاج والمعتمر» في بوابة القاصد (رئاسة الشؤون الدينية بالمسجد الحرام والمسجد النبوي)، و«أدعية ترافقك في رحلة العمرة» في منصة نسك (وزارة الحج والعمرة).",
        ),
    ),
    ADHKAR_MEANINGS(
        "adhkarMeanings", "معاني الأذكار", "IslamHouse.com", Icons.Rounded.Translate, 0x7A6A9E,
        texts = listOf("معاني الأذكار من كتب موقع IslamHouse.com كما نُشرت، بلا أي تعديل أو إضافة أو حذف."),
    ),
    NAMES(
        "names", "معاني أسماء الله الحسنى", "TerminologyEnc.com · IslamEnc.com", Icons.Rounded.Star, 0xB98A3E,
        texts = listOf("معاني أسماء الله الحسنى كما نشرتها مصادرها، بلا أي تعديل أو إضافة أو حذف."),
    ),
    HADITHS(
        "hadiths", "نصوص الأحاديث", "HadeethEnc.com", Icons.Rounded.FormatQuote, 0x3F80B0,
        texts = listOf("نصوص الأحاديث ودرجاتها من HadeethEnc.com كما نُشرت، بلا أي تعديل أو إضافة أو حذف."),
        addresses = listOf("HadeethEnc.com" to "https://hadeethenc.com/"),
    ),
    PRAYER_TIMES(
        "prayerTimes", "مواقيت الصلاة", "Adhan · MIT", Icons.Rounded.WatchLater, 0x3F80B0,
        texts = listOf(
            "تُحسب المواقيت على جهازك بمكتبة Adhan (رخصة MIT). طريقة أم القرى قورنت بجداول تقويم أم القرى الرسمي (مدينة الملك عبدالعزيز للعلوم والتقنية). وطريقة لجنة رؤية الهلال في المملكة المتحدة قورنت بجدول لندن الموحّد لأوقات الصلاة (مسجد شرق لندن والمسجد المركزي في لندن).",
        ),
        files = listOf(
            "Adhan" to "licenses/ADHAN_KOTLIN_MIT.txt",
        ),
    ),
    CITIES(
        "cities", "المدن", "GeoNames · CC BY 4.0", Icons.Rounded.LocationOn, 0x4E8A5E,
        texts = listOf(
            "بيانات المدن من GeoNames (geonames.org) بترخيص المشاع الإبداعي CC BY 4.0، وبعض الأسماء العربية من Wikidata (CC0).",
        ),
        addresses = listOf("ترخيص CC BY 4.0" to "https://creativecommons.org/licenses/by/4.0/", "GeoNames" to "https://www.geonames.org/"),
    ),
    MUSHAF_FONT(
        "mushafFont", "خط المصحف", "مجمع الملك فهد", Icons.Rounded.AutoStories, 0x294936,
        texts = listOf(
            "خط مجمع الملك فهد لطباعة المصحف الشريف، الخط الحاسوبي يونيكود (رواية حفص) — الإصدار 15.0، مستخدم كما هو بلا تعديل. نص ترخيصه الأصلي أدناه.",
            // D261: the reader's «مصحف المدينة»; its page fonts are downloaded, not bundled.
            "خط مصحف المدينة (طبعة 1421هـ) QPC V2 من مجمع الملك فهد لطباعة المصحف الشريف، ومخطط الصفحات من مكتبة QUL.",
        ),
        addresses = listOf(
            "منصة مطوري برمجيات القرآن الكريم" to "https://qurancomplex.gov.sa/quran-dev/",
            "شروط استخدام خطوط المجمع" to "https://dm.qurancomplex.gov.sa/en/copyright-2",
        ),
        files = listOf(
            "ترخيص خط المجمع (النص الأصلي)" to "Quran/KFGQPC_FONT_LICENSE.txt",
        ),
    ),
    APP_FONTS(
        "appFonts", "خطوط التطبيق والبطاقات", "10 خطوط · SIL Open Font License 1.1", Icons.Rounded.TextFields, 0x8A6A4A,
        texts = listOf(
            "أرقام الشاشة الرئيسية بخط Noto Kufi Arabic من مشروع Noto، بترخيص SIL Open Font License 1.1.",
            "عدّاد الشاشة الرئيسية وأوقاتها بخط Rubik من مشروع Rubik، بترخيص SIL Open Font License 1.1.",
            "الأدعية والأذكار في بطاقات المشاركة بالخط الذي يختاره المستخدم. كل الخطوط من مكتبة Google Fonts، بترخيص SIL Open Font License 1.1.",
        ),
        files = listOf(
            "Noto Kufi Arabic" to "NotoKufiArabic/NOTO_KUFI_ARABIC_OFL.txt",
            "Rubik" to "Rubik/RUBIK_OFL.txt",
            "Amiri" to "ShareFonts/AMIRI_OFL.txt",
            "Markazi Text" to "ShareFonts/MARKAZI_TEXT_OFL.txt",
            "El Messiri" to "ShareFonts/EL_MESSIRI_OFL.txt",
            "Reem Kufi" to "ShareFonts/REEM_KUFI_OFL.txt",
            "IBM Plex Sans Arabic" to "ShareFonts/IBM_PLEX_SANS_ARABIC_OFL.txt",
            "Readex Pro" to "ShareFonts/READEX_PRO_OFL.txt",
            "Tajawal" to "ShareFonts/TAJAWAL_OFL.txt",
            "Aref Ruqaa" to "ShareFonts/AREF_RUQAA_OFL.txt",
        ),
    ),
    /** What is in the release build, with the licences its own packages declare. */
    LIBRARIES(
        "libraries", "مكتبات التطبيق", "مفتوحة المصدر · Apache License 2.0", Icons.Rounded.Code, 0x5A6B7A,
        texts = listOf(
            "بُني التطبيق بمكتبات مفتوحة المصدر بترخيص Apache License 2.0: ‏AndroidX (ومنها Jetpack Compose وMaterial 3 وأيقونات Material وMedia3 وGlance) من Google، وKotlin وkotlinx (coroutines وserialization وdatetime) من JetBrains، وGuava من Google، وJSpecify.",
            "وتتضمن مكتبة Glance نسخة من Protocol Buffers بترخيص BSD 3-Clause.",
        ),
        files = listOf(
            "Apache License 2.0" to "licenses/ANDROIDX_APACHE_2.txt",
            "Protocol Buffers" to "licenses/PROTOBUF_BSD_3.txt",
            "kotlinx.coroutines" to "licenses/KOTLINX_COROUTINES_NOTICE.txt",
        ),
    );

    val title get() = tr(arabic)
    val subtitle get() = tr(about)
    val notes get() = texts.map { tr(it) }
    val links get() = addresses.map { (name, url) -> tr(name) to url }
    val licenses get() = files.map { (name, file) -> tr(name) to file }

    companion object {
        val sections get() = listOf(
            tr("المحتوى") to listOf(QURAN, MEANINGS, TAFSIR, RECITATIONS, ADHKAR, ADHKAR_MEANINGS, NAMES, HADITHS),
            tr("البيانات") to listOf(PRAYER_TIMES, CITIES),
            tr("الخطوط") to listOf(MUSHAF_FONT, APP_FONTS),
            tr("البرمجيات") to listOf(LIBRARIES),
        )
    }
}

/** D165: a short list by kind; each row opens its own page. */
@Composable
fun SourcesScreen() = WaqarPage(tr("الحقوق والتراخيص")) {
    val router = LocalRouter.current
    Source.sections.forEach { (title, sources) ->
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(title, Modifier.padding(horizontal = 16.dp).semantics { heading() }, style = Type.footnote, color = WaqarPalette.muted)
            Column(Modifier.fillMaxWidth().clip(corners(20.dp)).background(WaqarPalette.cream)) {
                sources.forEachIndexed { index, source ->
                    if (index > 0) HorizontalDivider(Modifier.padding(start = 62.dp), color = WaqarPalette.sage.copy(alpha = 0.25f))
                    Row(
                        Modifier.fillMaxWidth().clickable { router.push(Screen.SourceDetail(source.id)) }.padding(horizontal = 16.dp, vertical = 12.dp),
                        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
                    ) {
                        SourceIcon(source, 34.dp)
                        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                            Text(source.title, style = Type.subheadline.semibold(), color = WaqarPalette.ink)
                            Text(source.subtitle, style = Type.caption, color = WaqarPalette.muted)
                        }
                        Chevron()
                    }
                }
            }
        }
    }
}

/** One source: its icon and name, the notes and links, then each licence word for word. */
@Composable
fun SourceDetailScreen(id: String) {
    val source = Source.entries.first { it.id == id }
    WaqarPage(source.title) {
        Panel(Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) {
            SourceIcon(source, 52.dp)
            Text(source.title, style = Type.title3.bold(), color = WaqarPalette.ink)
            Text(source.subtitle, style = Type.subheadline, color = WaqarPalette.muted, textAlign = TextAlign.Center)
        }
        Panel(Arrangement.spacedBy(10.dp), Alignment.Start) {
            source.notes.forEach { Text(it, style = Type.subheadline, color = WaqarPalette.ink) }
            source.links.forEach { (title, url) -> Link(title, url) }
            for (credit in rememberCredits(source)) {
                Text(credit.text, Modifier.fillMaxWidth(), style = Type.footnote.copy(fontFamily = FontFamily.Default, textDirection = TextDirection.Content), color = WaqarPalette.ink)
                credit.url?.let { Link(it.removePrefix("https://").substringBefore('/'), it) }
            }
        }
        if (source.licenses.size == 1) {
            Text(tr("النص الأصلي للترخيص"), Modifier.padding(horizontal = 4.dp), style = Type.footnote.semibold(), color = WaqarPalette.muted)
            LicenseText(source.licenses.single().second)
        } else source.licenses.forEach { (name, file) -> FoldedLicense(name, file) }
    }
}

/** D281: each published text the app shows now, in the words its source asks for, with the version in its file. */
@Composable
private fun rememberCredits(source: Source): List<EncCredit> {
    val app = LocalContext.current.waqar
    val texts = app.texts
    val installed = EncKind.entries.map { app.enc.installed(it) }
    val names = app.library.names
    val credits by produceState(emptyList<EncCredit>(), source, installed, names) {
        value = withContext(Dispatchers.IO) {
            when (source) {
                Source.MEANINGS -> app.enc.installed(EncKind.MEANINGS).map { EncCredit(Enc.credit(it.title.ifBlank { it.publisher }, it.version, it.source), it.url.takeIf { url -> url.startsWith("https://") }) }
                Source.TAFSIR -> Tafsir.entries.filter { texts.isReady(EncKind.TAFSIRS, it.key) }.map { tafsir ->
                    EncCredit(listOfNotNull(tafsir.credit, texts.version(EncKind.TAFSIRS, tafsir.key)?.let { "v$it" }).joinToString(" · "), null)
                }
                Source.ADHKAR_MEANINGS -> app.enc.installed(EncKind.ADHKAR).flatMap { texts.adhkar(it.id)?.books.orEmpty() }
                Source.NAMES -> listOfNotNull(names?.listSource?.let { EncCredit(tr("مصدر الأسماء") + ": " + it.text, it.page) }) +
                    names?.names.orEmpty().mapNotNull { it.source }.distinct().map { EncCredit(Enc.credit("", "", it), "https://${it.lowercase()}/") } +
                    app.enc.installed(EncKind.NAMES).map { EncCredit(Enc.credit(it.title, it.version, it.source), it.url.takeIf { url -> url.startsWith("https://") }) }
                else -> emptyList()
            }.distinct()
        }
    }
    return credits
}

@Composable
private fun Panel(arrangement: Arrangement.Vertical, alignment: Alignment.Horizontal, content: @Composable () -> Unit) =
    Column(Modifier.fillMaxWidth().background(WaqarPalette.cream, corners(20.dp)).padding(16.dp), arrangement, alignment) { content() }

@Composable
private fun SourceIcon(source: Source, size: Dp) =
    Box(Modifier.size(size).background(hex(source.tint), RoundedCornerShape(size * 0.28f)), Alignment.Center) {
        Icon(source.icon, null, Modifier.size(size * 0.55f), tint = Color.White)
    }

@Composable
private fun Link(title: String, url: String) {
    val browser = LocalUriHandler.current
    Row(
        // A phone without a browser must not crash here.
        Modifier.clip(CircleShape).background(WaqarPalette.sageSoft).clickable(role = Role.Button) { try { browser.openUri(url) } catch (_: IllegalArgumentException) {} }
            .padding(horizontal = 12.dp, vertical = 6.dp),
        Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
    ) {
        Icon(if (Words.language.isRtl) Icons.Rounded.NorthWest else Icons.Rounded.NorthEast, null, Modifier.size(14.dp), tint = WaqarPalette.forest)
        Text(title, style = Type.footnote.semibold(), color = WaqarPalette.forest)
    }
}

@Composable
private fun FoldedLicense(name: String, file: String) {
    var open by rememberSaveable { mutableStateOf(false) }
    val turn by animateFloatAsState(if (open) 180f else 0f, label = "arrow")
    Column(Modifier.fillMaxWidth().clip(corners(16.dp)).background(WaqarPalette.cream)) {
        Row(
            Modifier.fillMaxWidth().clickable(role = Role.Button) { open = !open }.semantics { stateDescription = if (open) tr("مفتوح") else tr("مطوي") }
                .heightIn(min = 48.dp).padding(14.dp),
            Arrangement.SpaceBetween, Alignment.CenterVertically,
        ) {
            Text(name, Modifier.weight(1f), style = Type.subheadline.semibold(), color = WaqarPalette.ink, textAlign = readingSide)
            Icon(Icons.Rounded.KeyboardArrowDown, null, Modifier.size(20.dp).rotate(turn), tint = WaqarPalette.forest)
        }
        AnimatedVisibility(open) { Box(Modifier.padding(start = 14.dp, end = 14.dp, bottom = 14.dp)) { LicenseText(file) } }
    }
}

/** A bundled licence, word for word, left to right in a quiet reading box. */
@Composable
private fun LicenseText(file: String) {
    val library = LocalContext.current.waqar.library
    val text = remember(file) { library.text(file) }
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        SelectionContainer {
            Text(text, Modifier.fillMaxWidth().background(WaqarPalette.sageSoft.copy(alpha = 0.55f), corners(14.dp)).padding(12.dp),
                style = Type.caption2.copy(fontFamily = FontFamily.Monospace, textDirection = TextDirection.Content, textAlign = TextAlign.Left),
                color = WaqarPalette.ink.copy(alpha = 0.85f))
        }
    }
}
