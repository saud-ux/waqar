package com.saudux.waqar.data

import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import com.saudux.waqar.core.AdhkarCatalog
import com.saudux.waqar.core.AudioCatalog
import com.saudux.waqar.core.AyahTimings
import com.saudux.waqar.core.DailyHadith
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.Meaning
import com.saudux.waqar.core.NamesOfAllah
import com.saudux.waqar.core.PrintFontManifest
import com.saudux.waqar.core.PrintedMushaf
import com.saudux.waqar.core.QuranDatabase
import com.saudux.waqar.core.QuranMeanings
import com.saudux.waqar.core.QuranRow
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.Words
import java.io.File

/** The bundled content, opened once and read only. Nothing here uses the network. */
class Library(private val context: Context) {
    /** Null when the file does not pass the store's checks; screens then show the honest gate. */
    val quran: QuranStore? by lazy { runCatching { QuranStore(AssetQuranDatabase(context, "waqar_hafs")) }.getOrNull() }
    /** D261: the 1421H print's lines and words; null when the file does not pass its checks, and the Hafs page is shown. */
    val printed: PrintedMushaf? by lazy { runCatching { PrintedMushaf(AssetQuranDatabase(context, "waqar_madinah_1421")) }.getOrNull() }
    /** D261: what each page's font must be once downloaded. */
    val printFonts: PrintFontManifest? by lazy { runCatching { PrintFontManifest.parse(text("Quran/waqar_madinah_1421_fonts.json")) }.getOrNull() }
    val adhkar: AdhkarCatalog by lazy { AdhkarCatalog.parse(text("waqar_adhkar_candidates_ar.json")) }
    val audio: AudioCatalog by lazy { AudioCatalog.parse(text("Audio/mp3quran_verified_tracks.json")) }
    val timings: AyahTimings by lazy { AyahTimings.parse(text("Audio/mp3quran_ayah_timings.json")) }

    /** D266: «أسماء الله الحسنى», or null while it must stay hidden. */
    val names: NamesOfAllah? get() = NamesStore.shown(context)
    /** D289: «حديث اليوم», or null while it must stay hidden. */
    val hadiths: DailyHadith? get() = HadithStore.shown(context)
    /** [link], or Home where it opens a page that is hidden now. */
    fun allowed(link: DeepLink): DeepLink =
        if ((link == DeepLink.NameOfDay && names == null) || (link == DeepLink.HadithOfDay && hadiths == null)) DeepLink.Tab(WaqarTab.HOME) else link

    private val meaningsByLanguage = mutableMapOf<Language, QuranMeanings?>()

    /** D234: the Quran's meanings in [language], or null when the app has none in it (Arabic among them). */
    fun meanings(language: Language = Words.language): QuranMeanings? = synchronized(meaningsByLanguage) {
        meaningsByLanguage.getOrPut(language) {
            if (language == Language.ARABIC) null
            else runCatching { QuranMeanings.parse(text(QuranMeanings.asset(language))) }.getOrNull()
        }
    }

    /** The verse's meaning in the language on screen; null in Arabic. */
    fun meaning(key: VerseKey): Meaning? = meanings()?.meaning(key)

    fun text(asset: String): String = context.assets.open(asset).bufferedReader().use { it.readText() }
}

/** SQLite needs a real file, so the asset `Quran/[name].sqlite` is copied once for each app version. */
private class AssetQuranDatabase(context: Context, name: String) : QuranDatabase {
    private val db: SQLiteDatabase

    init {
        val version = context.packageManager.getPackageInfo(context.packageName, 0).lastUpdateTime
        val file = File(context.noBackupFilesDir, "$name-$version.sqlite")
        if (!file.exists()) {
            file.parentFile?.listFiles { f -> f.name.startsWith("$name-") }?.forEach { it.delete() }
            val part = File(file.path + ".part")
            context.assets.open("Quran/$name.sqlite").use { input -> part.outputStream().use(input::copyTo) }
            check(part.renameTo(file)) { "could not place the Quran file" }
        }
        db = SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READONLY)
    }

    override fun <T> query(sql: String, argument: String?, read: (QuranRow) -> T): List<T> =
        db.rawQuery(sql, argument?.let { arrayOf(it) }).use { cursor ->
            val row = CursorRow(cursor)
            buildList { while (cursor.moveToNext()) add(read(row)) }
        }

    private class CursorRow(private val cursor: Cursor) : QuranRow {
        override fun int(column: Int) = cursor.getInt(column)
        override fun text(column: Int): String = cursor.getString(column)
    }
}
