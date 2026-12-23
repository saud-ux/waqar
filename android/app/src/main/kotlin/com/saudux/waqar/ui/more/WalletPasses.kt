package com.saudux.waqar.ui.more

import com.saudux.waqar.core.PanelWallet
import com.saudux.waqar.core.TimedAdhkar
import com.saudux.waqar.core.tr
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonElement

/** [whenSaid] is under the name on the card's square. */
data class WalletCard(val id: String, val name: String, val whenSaid: String, val color: Long)

/**
 * The seven adhkar cards (D187). Their pictures come from the cards page, so a corrected card needs no
 * app update, and the requests carry nothing about the person. Google Wallet passes will be added here
 * once there is an issuer account: until then the page says «قريبًا» where the iPhone has its button.
 */
object WalletPasses {
    private const val SITE = "https://waqarapp.com/cards/"

    val cards get() = listOf(
        WalletCard("kursi", tr("آية الكرسي"), tr("دبر كل صلاة وعند النوم"), 0x014558),
        WalletCard("morning", tr("أذكار الصباح"), tr("أول النهار"), 0xB13D14),
        WalletCard("evening", tr("أذكار المساء"), tr("آخر النهار"), 0x301935),
        WalletCard("travel", tr("دعاء السفر"), tr("إذا ركبت للسفر"), 0x0A5D4D),
        WalletCard("sleep", tr("دعاء النوم"), tr("قبل النوم وبعد الاستيقاظ"), 0x640032),
        WalletCard("home", tr("دعاء الخروج"), tr("إذا خرجت من البيت"), 0x555D8E),
        WalletCard("qadr", tr("دعاء ليلة القدر"), tr("في العشر الأواخر من رمضان"), 0xAF8A15),
    )

    /**
     * D243: the cards as the panel (`wallet_cards`) lists them now: its order, names, «متى» and colours, minus the
     * hidden; the app's own seven without the key.
     */
    fun shown(raw: Map<String, JsonElement>): List<WalletCard> {
        val own = cards
        val changes = PanelWallet.of(raw) ?: return own
        return changes.mapNotNull { change ->
            own.firstOrNull { it.id == change.id }?.let { card ->
                card.copy(name = change.name ?: card.name, whenSaid = change.whenSaid ?: card.whenSaid, color = change.color ?: card.color)
            }
        }.ifEmpty { own }
    }

    /** The card for this moment, by the same windows as the adhkar page (D185); D243: the first of [from] when that one is hidden. */
    fun suggestion(section: TimedAdhkar?, from: List<WalletCard> = cards): WalletCard {
        val id = when (section) {
            TimedAdhkar.MORNING -> "morning"
            TimedAdhkar.EVENING -> "evening"
            TimedAdhkar.SLEEP -> "sleep"
            TimedAdhkar.AFTER_PRAYER, null -> "kursi"
        }
        return from.firstOrNull { it.id == id } ?: from.first()
    }

    class Picture(val bytes: ByteArray, val etag: String?)

    /** A fresh picture, or null when it has not changed or cannot be fetched. Tests put a fake here. */
    var fetch: (url: String, etag: String?) -> Picture? = ::overHttp

    /** The copies on the phone first, then each one that has changed. */
    suspend fun pictures(cacheDir: File, onEach: (String, ByteArray) -> Unit) {
        val folder = File(cacheDir, "WalletPasses")
        fun file(card: WalletCard) = File(folder, "${card.id}.webp")
        fun tag(card: WalletCard) = File(folder, "${card.id}.etag")
        for (card in cards) withContext(Dispatchers.IO) { file(card).takeIf { it.exists() }?.readBytes() }?.let { onEach(card.id, it) }
        for (card in cards) {
            withContext(Dispatchers.IO) {
                val known = if (file(card).exists() && tag(card).exists()) tag(card).readText() else null
                runCatching { fetch("$SITE${card.id}.webp", known) }.getOrNull()?.also { new ->
                    folder.mkdirs()
                    // Without its tag, a half-written picture is fetched again next time.
                    tag(card).delete()
                    file(card).writeBytes(new.bytes)
                    new.etag?.let(tag(card)::writeText)
                }
            }?.let { onEach(card.id, it.bytes) }
        }
    }

    private fun overHttp(url: String, etag: String?): Picture? {
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 20_000
            connection.readTimeout = 20_000
            if (etag != null) connection.setRequestProperty("If-None-Match", etag)
            if (connection.responseCode != 200) return null
            return Picture(connection.inputStream.use { it.readBytes() }, connection.getHeaderField("ETag")).takeIf { it.bytes.isNotEmpty() }
        } finally {
            connection.disconnect()
        }
    }
}
