package com.saudux.waqar

import com.saudux.waqar.core.EncIndex
import com.saudux.waqar.core.EncItem
import com.saudux.waqar.core.EncKind
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.Words
import com.saudux.waqar.data.PublishedTexts
import java.io.ByteArrayOutputStream
import java.io.File
import java.net.ServerSocket
import java.security.MessageDigest
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.zip.GZIPOutputStream
import kotlin.concurrent.thread
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/** D281: made-up files on a server inside the test; the shapes are the contract's. */
internal object EncFixture {
    fun zip(text: String): ByteArray = ByteArrayOutputStream().also { GZIPOutputStream(it).use { z -> z.write(text.toByteArray()) } }.toByteArray()

    fun entry(id: String, language: String, native: String, english: String, dir: String, version: String, file: String, data: ByteArray, sha: String = sha(data), default: Boolean = true) =
        """{"id":"$id","language":"$language","native":"$native","english":"$english","dir":"$dir","title":"$native - test","version":"$version","lastUpdate":1,"publisher":"p","source":"QuranEnc.com",
            "url":"https://quranenc.com/$language/browse/$id","file":"$file","bytes":${data.size},"sha256":"$sha","default":$default}"""

    fun sha(data: ByteArray) = MessageDigest.getInstance("SHA-256").digest(data).joinToString("") { "%02x".format(it) }

    /** All 6236 verses, each with [word] and its place. */
    fun quran(app: WaqarApp, key: String, language: String, title: String, word: String, version: String = "1.0"): String {
        val suras = app.library.quran!!.surahs.joinToString(",") { s -> (1..s.ayahCount).joinToString(",", "[", "]") { """["$word ${s.number}:$it"]""" } }
        return """{"key":"$key","language":"$language","title":"$title","version":"$version","lastUpdate":1,"downloaded":"2026-12-29","publisher":"p","source":"QuranEnc.com","url":"https://quranenc.com/","note":"","suras":[$suras]}"""
    }
}

/** Serves [files] by their path; [cutAt] breaks a file off in the middle, and [hold] keeps its second half back. */
internal class TinyServer(val files: MutableMap<String, ByteArray>) : AutoCloseable {
    private val socket = ServerSocket(0, 50, java.net.InetAddress.getLoopbackAddress())
    val asked = CopyOnWriteArrayList<String>()
    val heads = CopyOnWriteArrayList<String>()
    @Volatile var cutAt: Int? = null
    @Volatile var hold: CountDownLatch? = null
    val base = "http://127.0.0.1:${socket.localPort}/"

    init {
        thread(isDaemon = true) {
            while (!socket.isClosed) runCatching {
                socket.accept().use { client ->
                    val lines = generateSequence(client.getInputStream().bufferedReader()::readLine).takeWhile { it.isNotEmpty() }.toList()
                    val path = lines.first().split(' ')[1].removePrefix("/")
                    asked += path
                    heads += lines
                    val data = files[path]
                    val out = client.getOutputStream()
                    if (data == null) { out.write("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".toByteArray()); return@use }
                    out.write("HTTP/1.1 200 OK\r\nContent-Length: ${data.size}\r\nConnection: close\r\n\r\n".toByteArray())
                    val cut = cutAt.takeIf { path != "index.json" }
                    out.write(data, 0, cut ?: (data.size / 2)); out.flush()
                    if (path != "index.json") hold?.await()
                    if (cut == null) { out.write(data, data.size / 2, data.size - data.size / 2); out.flush() }
                }
            }
        }
    }

    override fun close() = socket.close()
}

class EncStoreTest : Shots() {
    private lateinit var server: TinyServer
    private val store get() = app.enc
    private val turkish by lazy { EncFixture.zip(EncFixture.quran(app, "turkish_test", "tr", "Türkçe", "anlam")) }
    private val file = "meanings/turkish_test-1.0.json.gz"

    @Before fun start() {
        server = TinyServer(mutableMapOf())
        store.reset()
        store.base = server.base
        store.allowsNetwork = true
        server.files[file] = turkish
        list(EncFixture.entry("turkish_test", "tr", "Türkçe", "Turkish", "ltr", "1.0", file, turkish))
    }

    @After fun stop() { store.freeSpace = File::getUsableSpace; server.hold?.countDown(); server.close(); store.reset(); Words.use(Language.ARABIC) }

    private fun list(vararg meanings: String) { server.files["index.json"] = """{"format":1,"made":"2026-12-29","meanings":[${meanings.joinToString(",")}],"tafsirs":[],"adhkar":[],"names":[]}""".toByteArray() }
    private fun item(): EncItem = store.index!!.item(EncKind.MEANINGS, "turkish_test")!!
    private fun download() = await { store.refresh(force = true); store.download(EncKind.MEANINGS, item()).join() }
    private fun kept() = File(app.filesDir, "Enc").walk().filter { it.isFile }.map { it.name }.sorted().toList()

    @Test fun aFileIsDownloadedCheckedAndThenWorksWithoutTheNetwork() {
        assertFalse(app.texts.isReady(EncKind.MEANINGS, "turkish_test"))
        download()
        assertEquals("1.0", store.installed(EncKind.MEANINGS, "turkish_test")!!.version)
        assertEquals(listOf("index.json", "installed.json", "turkish_test-1.0.json"), kept())
        assertNull(store.progress(EncKind.MEANINGS, "turkish_test"))
        // Another start of the app, with no connection at all.
        store.allowsNetwork = false
        store.reset(files = true)
        assertEquals("anlam 2:255", app.texts.meanings("turkish_test")!!.meaning(VerseKey(2, 255))!!.text)
        assertEquals("Türkçe · v1.0 · Source: QuranEnc.com", app.texts.meanings("turkish_test")!!.credit)
        // Nothing about the person goes with the question.
        assertEquals(listOf("index.json", file), server.asked)
        val names = server.heads.filter { ':' in it }.map { it.substringBefore(':').lowercase() }.toSet()
        assertTrue("$names", names.all { it in setOf("user-agent", "host", "accept", "connection", "cache-control", "pragma") })
    }

    @Test fun aBrokenDownloadKeepsNothingAndCanBeTriedAgain() {
        server.cutAt = turkish.size / 3
        download()
        assertTrue(store.hasFailed(EncKind.MEANINGS, "turkish_test"))
        assertNull(store.installed(EncKind.MEANINGS, "turkish_test"))
        assertEquals(listOf("index.json"), kept())
        server.cutAt = null
        download()
        assertFalse(store.hasFailed(EncKind.MEANINGS, "turkish_test"))
        assertNotNull(store.installed(EncKind.MEANINGS, "turkish_test"))
    }

    @Test fun aFileWithAnotherShaOrAnotherShapeIsNeverUsed() {
        list(EncFixture.entry("turkish_test", "tr", "Türkçe", "Turkish", "ltr", "1.0", file, turkish, sha = "0".repeat(64)))
        download()
        assertTrue(store.hasFailed(EncKind.MEANINGS, "turkish_test"))
        // The right sha of a file that is not the Quran's meanings whole.
        val half = EncFixture.zip("""{"language":"tr","version":"1.0","publisher":"p","source":"s","url":"u","suras":[[["x"]]]}""")
        server.files[file] = half
        list(EncFixture.entry("turkish_test", "tr", "Türkçe", "Turkish", "ltr", "1.0", file, half))
        download()
        assertTrue(store.hasFailed(EncKind.MEANINGS, "turkish_test"))
        assertEquals(listOf("index.json"), kept())
    }

    @Test fun aNewerEditionIsOfferedAndABrokenOneLeavesTheOld() {
        download()
        assertNull(store.update(EncKind.MEANINGS, "turkish_test"))
        val newer = EncFixture.zip(EncFixture.quran(app, "turkish_test", "tr", "Türkçe", "yeni", "1.1"))
        val next = "meanings/turkish_test-1.1.json.gz"
        server.files[next] = newer
        list(EncFixture.entry("turkish_test", "tr", "Türkçe", "Turkish", "ltr", "1.1", next, newer))
        await { store.refresh(force = true) }
        assertEquals("1.1", store.update(EncKind.MEANINGS, "turkish_test")!!.version)
        server.cutAt = 50
        download()
        assertEquals("anlam 1:1", app.texts.meanings("turkish_test")!!.meaning(VerseKey(1, 1))!!.text)
        server.cutAt = null
        download()
        assertEquals("yeni 1:1", app.texts.meanings("turkish_test")!!.meaning(VerseKey(1, 1))!!.text)
        assertEquals(listOf("index.json", "installed.json", "turkish_test-1.1.json"), kept())
        assertNull(store.update(EncKind.MEANINGS, "turkish_test"))
        await { store.delete(EncKind.MEANINGS, "turkish_test").join() }
        assertEquals(listOf("index.json", "installed.json"), kept())
        assertNull(app.texts.meanings("turkish_test"))
    }

    @Test fun itShowsItsProgressAndStopsWhenAsked() {
        server.hold = CountDownLatch(1)
        await { store.refresh(force = true) }
        val job = store.download(EncKind.MEANINGS, item())
        await { while ((store.progress(EncKind.MEANINGS, "turkish_test") ?: 0f) < 0.3f) kotlinx.coroutines.delay(5) }
        store.cancel(EncKind.MEANINGS, "turkish_test")
        // The JDK's own connection waits for the read that is on; Android's ends it.
        server.hold!!.countDown()
        await { job.join() }
        assertNull(store.progress(EncKind.MEANINGS, "turkish_test"))
        assertFalse(store.hasFailed(EncKind.MEANINGS, "turkish_test"))
        assertEquals(listOf("index.json"), kept())
    }

    /** Closing the connection ends the read with an error on Android; that is not a failed download. */
    @Test fun stoppingADownloadIsNotAFailure() {
        await { store.refresh(force = true) }
        val waits = CountDownLatch(1)
        store.connect = { url -> object : java.net.HttpURLConnection(url) {
            override fun connect() {}
            override fun usingProxy() = false
            override fun getResponseCode() = 200
            override fun disconnect() = waits.countDown()
            override fun getInputStream() = object : java.io.InputStream() { override fun read(): Int { waits.await(); throw java.net.SocketException("Socket closed") } }
        } }
        val job = store.download(EncKind.MEANINGS, item())
        await { kotlinx.coroutines.delay(100) }
        store.cancel(EncKind.MEANINGS, "turkish_test")
        await { job.join() }
        store.connect = { it.openConnection() as java.net.HttpURLConnection }
        assertFalse(store.hasFailed(EncKind.MEANINGS, "turkish_test"))
    }

    @Test fun aFullPhoneSaysSoAndCanStillMakeRoom() {
        download()
        store.freeSpace = { 0 }
        val newer = EncFixture.zip(EncFixture.quran(app, "turkish_test", "tr", "Türkçe", "yeni", "1.1"))
        val next = "meanings/turkish_test-1.1.json.gz"
        server.files[next] = newer
        list(EncFixture.entry("turkish_test", "tr", "Türkçe", "Turkish", "ltr", "1.1", next, newer))
        download()
        assertEquals("the list is there all the same", "1.1", item().version)
        assertEquals(com.saudux.waqar.data.EncStore.Failure.NO_SPACE, store.failure(EncKind.MEANINGS, "turkish_test"))
        assertEquals("anlam 1:1", app.texts.meanings("turkish_test")!!.meaning(VerseKey(1, 1))!!.text)
        await { store.delete(EncKind.MEANINGS, "turkish_test").join() }
        assertFalse(kept().any { it.startsWith("turkish") })
    }

    /** The list on the phone may be older than the files on the server. */
    @Test fun aFileReplacedOnTheServerBringsTheNewListAndTheNewFile() {
        await { store.refresh(force = true) }
        val old = item()
        val newer = EncFixture.zip(EncFixture.quran(app, "turkish_test", "tr", "Türkçe", "yeni", "1.1"))
        val next = "meanings/turkish_test-1.1.json.gz"
        server.files.remove(file); server.files[next] = newer
        list(EncFixture.entry("turkish_test", "tr", "Türkçe", "Turkish", "ltr", "1.1", next, newer))
        await { store.download(EncKind.MEANINGS, old).join() }
        assertEquals("1.1", store.installed(EncKind.MEANINGS, "turkish_test")!!.version)
        assertFalse(store.hasFailed(EncKind.MEANINGS, "turkish_test"))
    }

    @Test fun aKeptFileThatCannotBeReadIsOfferedAgain() {
        download()
        File(app.filesDir, "Enc/meanings/turkish_test-1.0.json").writeText("{ half")
        assertNull(app.texts.meanings("turkish_test"))
        await { while (store.installed(EncKind.MEANINGS, "turkish_test") != null) kotlinx.coroutines.delay(5) }
        assertFalse(app.texts.isReady(EncKind.MEANINGS, "turkish_test"))
    }

    @Test fun aTranslationTakenOffTheListGivesWayToTheDefault() {
        app.choose(Language.of("tr")!!)
        app.prefs.quranMeaning.value = "gone_test"
        assertEquals("the list is not known yet", "gone_test", app.texts.meaningId)
        await { store.refresh(force = true) }
        assertEquals("turkish_test", app.texts.meaningId)
    }

    @Test fun aBadOrMissingListKeepsTheLastOne() {
        server.files.remove("index.json")
        await { store.refresh(force = true) }
        assertTrue(store.indexFailed); assertNull(store.index)
        list(EncFixture.entry("turkish_test", "tr", "Türkçe", "Turkish", "ltr", "1.0", file, turkish))
        await { store.refresh(force = true) }
        assertFalse(store.indexFailed)
        server.files["index.json"] = "<html>".toByteArray()
        await { store.refresh(force = true) }
        assertNotNull(store.index)
        // Twice a day is enough.
        server.asked.clear()
        await { store.refresh() }
        assertTrue(server.asked.isEmpty())
    }

    @Test fun theMeaningFollowsTheAppUntilAnotherIsChosen() {
        assertNull(app.texts.meaningId)
        app.choose(Language.ENGLISH)
        assertEquals("english_rwwad", app.texts.meaningId)
        assertEquals("1.0.22", app.texts.version(EncKind.MEANINGS, "english_rwwad"))
        app.choose(Language.of("tr")!!)
        assertNull("nothing is known of it yet", app.texts.meaningId)
        await { store.refresh(force = true) }
        assertEquals("turkish_test", app.texts.meaningId)
        assertEquals(listOf("turkish_test"), app.texts.missing().map { it.second.id })
        assertTrue("only after a tap", store.installed(EncKind.MEANINGS).isEmpty())
        app.prefs.quranMeaning.value = PublishedTexts.NONE
        assertNull(app.texts.meaningId)
        app.prefs.quranMeaning.value = "english_rwwad"
        app.choose(Language.ARABIC)
        assertEquals("the choice stays apart from the app's language", "english_rwwad", app.texts.meaningId)
    }

    @Test fun theRealListOfTheContractIsRead() = assertNotNull(EncIndex.parse(server.files["index.json"]!!.decodeToString()))
}
