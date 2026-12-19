package com.saudux.waqar.core

import java.io.File
import java.sql.Connection
import java.sql.DriverManager

/** The real bundled files, read from the iPhone package. */
object Bundled {
    private val ios = File(System.getProperty("waqar.ios"))
    val adhkar by lazy { AdhkarCatalog.parse(File(ios, "phase-04/Sources/WaqarAdhkarCore/Resources/waqar_adhkar_candidates_ar.json").readText()) }
    val quranDatabase by lazy {
        val file = File(ios, "phase-08/WaqarXcodeStarter/App/Resources/Quran/waqar_hafs.sqlite")
        JdbcQuran(DriverManager.getConnection("jdbc:sqlite:file:${file.absolutePath.replace('\\', '/')}?mode=ro&immutable=1"))
    }
    val quran by lazy { QuranStore(quranDatabase) }
    fun audio(name: String) = File(ios, "phase-08/WaqarXcodeStarter/App/Resources/Audio/$name").readText()
}

class JdbcQuran(val connection: Connection) : QuranDatabase {
    override fun <T> query(sql: String, argument: String?, read: (QuranRow) -> T): List<T> =
        connection.prepareStatement(sql).use { statement ->
            argument?.let { statement.setString(1, it) }
            val rows = statement.executeQuery()
            val row = object : QuranRow {
                override fun int(column: Int) = rows.getInt(column + 1)
                override fun text(column: Int): String = rows.getString(column + 1)
            }
            buildList { while (rows.next()) add(read(row)) }
        }
}
