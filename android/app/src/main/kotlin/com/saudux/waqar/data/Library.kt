package com.saudux.waqar.data

import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import com.saudux.waqar.core.AdhkarCatalog
import com.saudux.waqar.core.AudioCatalog
import com.saudux.waqar.core.AyahTimings
import com.saudux.waqar.core.QuranDatabase
import com.saudux.waqar.core.QuranRow
import com.saudux.waqar.core.QuranStore
import java.io.File

/** The bundled content, opened once and read only. Nothing here uses the network. */
class Library(private val context: Context) {
    /** Null when the file does not pass the store's checks; screens then show the honest gate. */
    val quran: QuranStore? by lazy { runCatching { QuranStore(AssetQuranDatabase(context)) }.getOrNull() }
    val adhkar: AdhkarCatalog by lazy { AdhkarCatalog.parse(text("waqar_adhkar_candidates_ar.json")) }
    val audio: AudioCatalog by lazy { AudioCatalog.parse(text("Audio/mp3quran_verified_tracks.json")) }
    val timings: AyahTimings by lazy { AyahTimings.parse(text("Audio/mp3quran_ayah_timings.json")) }

    fun text(asset: String): String = context.assets.open(asset).bufferedReader().use { it.readText() }
}

/** SQLite needs a real file, so the asset is copied once for each app version. */
private class AssetQuranDatabase(context: Context) : QuranDatabase {
    private val db: SQLiteDatabase

    init {
        val version = context.packageManager.getPackageInfo(context.packageName, 0).lastUpdateTime
        val file = File(context.noBackupFilesDir, "waqar_hafs-$version.sqlite")
        if (!file.exists()) {
            file.parentFile?.listFiles { f -> f.name.startsWith("waqar_hafs-") }?.forEach { it.delete() }
            val part = File(file.path + ".part")
            context.assets.open("Quran/waqar_hafs.sqlite").use { input -> part.outputStream().use(input::copyTo) }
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
