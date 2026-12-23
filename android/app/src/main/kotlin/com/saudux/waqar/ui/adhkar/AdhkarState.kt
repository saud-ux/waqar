package com.saudux.waqar.ui.adhkar

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.setValue
import com.saudux.waqar.WaqarApp
import com.saudux.waqar.core.AdhkarItem
import com.saudux.waqar.core.AdhkarPanel
import com.saudux.waqar.core.AdhkarPeriod
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.DhikrPresentation
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.TimedAdhkar
import java.time.Instant

/**
 * The open section, the place in each one and the counts. Morning and evening counts are stored by the
 * session; the others live here while the app is open. A new local day starts everything again.
 */
class AdhkarState(app: WaqarApp) {
    private val session = app.session
    private val prefs = app.prefs
    private val library = app.library

    /** D243: worked out again only when the panel's `adhkar` changes; reading it here makes the page follow it. */
    private var releasedFor: Pair<AdhkarPanel, Map<AdhkarSection, List<AdhkarItem>>>? = null
    private val released: Map<AdhkarSection, List<AdhkarItem>>
        get() {
            val panel = AdhkarPanel.now()
            releasedFor?.takeIf { it.first === panel }?.let { return it.second }
            return AdhkarSection.entries.associateWith { library.adhkar.released(it, library.quran != null) }.also { releasedFor = panel to it }
        }

    /** D243: the panel's first section, the morning without the panel. */
    var section by mutableStateOf(AdhkarSection.shown.first()); private set
    /** The prayer the after-prayer list is for; null while the times are unknown and none was chosen. */
    var prayer by mutableStateOf<Prayer?>(null); private set
    /** The last prayer whose time came in. It never says the user prayed it. */
    var suggested by mutableStateOf<Pair<Prayer, Instant>?>(null); private set
    var chosenByHand by mutableStateOf(false); private set
    var day by mutableStateOf(session.todayKey); private set
    /** The last dhikr reached in each section (or [END]), to resume there. */
    private val places = mutableStateMapOf<String, String>()
    private val localCounts = mutableStateMapOf<String, Int>()

    // Section and prayer

    fun select(new: AdhkarSection) {
        if (new == section) return
        section = new
        if (new == AdhkarSection.AFTER_PRAYER) { places -= new.id; suggestPrayer(force = true) }
    }

    /** D185: a widget or a link opened a section; the after-prayer list picks the prayer that just came in. */
    fun open(request: TimedAdhkar) {
        val target = request.section
        if (target == section && target == AdhkarSection.AFTER_PRAYER) suggestPrayer(force = true)
        select(target)
    }

    fun choosePrayer(new: Prayer) { chosenByHand = true; switchPrayer(new) }

    /** D230: the dhikr a shared link opened; its page says «وصلك هذا الذكر» until the user moves on. */
    var received by mutableStateOf<String?>(null)
    /** Bumped when a link asks the open list to move to [received]. */
    var jump by mutableIntStateOf(0); private set

    /** D230: opens a link's dhikr in its own list. False when this phone has no such dhikr to show. */
    fun openDhikr(id: String): Boolean {
        val target = AdhkarSection.entries.firstOrNull { s -> released.getValue(s).any { it.id == id } } ?: return false
        val entry = released.getValue(target).first { it.id == id }
        select(target)
        if (target == AdhkarSection.AFTER_PRAYER && prayer?.let { DhikrPresentation.isSuitableAfter(entry, it) } != true) {
            Prayer.entries.firstOrNull { DhikrPresentation.isSuitableAfter(entry, it) }?.let(::choosePrayer)
        }
        places[target.id] = id
        received = id
        jump++
        return true
    }

    private fun switchPrayer(new: Prayer?) {
        if (new == prayer) return
        prayer = new
        places -= AdhkarSection.AFTER_PRAYER.id
    }

    /** A choice made by hand stays until a new prayer comes in or the section is opened again. */
    fun suggestPrayer(force: Boolean = false) {
        val automatic = enteredPrayer()
        val changed = automatic != suggested
        suggested = automatic
        if (force || changed || !chosenByHand) { chosenByHand = false; switchPrayer(automatic?.first) }
    }

    /** From the chosen place's own times, with yesterday's Isha before today's Fajr. */
    private fun enteredPrayer(now: Instant = Instant.now()): Pair<Prayer, Instant>? {
        val today = now.atZone(session.place?.zone ?: return null).toLocalDate()
        val days = listOf(session.prayerDay(today) ?: return null, session.prayerDay(today.minusDays(1)))
        return DhikrPresentation.lastEnteredPrayer(now, days.filterNotNull().flatMap { it.times.toList() })
    }

    /** The page opened, or the clock passed a prayer or midnight. */
    fun refresh(opened: Boolean = false) {
        if (day != session.todayKey) {
            day = session.todayKey
            localCounts.clear(); places.clear()
            chosenByHand = false; suggested = null
        }
        if (section == AdhkarSection.AFTER_PRAYER) suggestPrayer(force = opened)
    }

    // Items and places

    fun items(of: AdhkarSection = section): List<AdhkarItem> {
        val all = released.getValue(of)
        if (of != AdhkarSection.AFTER_PRAYER) return all
        return prayer?.let { p -> all.filter { DhikrPresentation.isSuitableAfter(it, p) } }.orEmpty()
    }

    fun startPage(items: List<AdhkarItem>): Int {
        val place = places[section.id] ?: return 0
        return if (place == END) items.size else items.indexOfFirst { it.id == place }.coerceAtLeast(0)
    }

    fun reached(of: AdhkarSection, item: AdhkarItem?) {
        places[of.id] = item?.id ?: END
        // Only a move in the open list counts: the list being left may still report its first page.
        if (received != null && of == section && item?.id != received) received = null
    }

    // Counts

    private fun period(of: AdhkarSection) = when (of) {
        AdhkarSection.MORNING -> AdhkarPeriod.MORNING
        AdhkarSection.EVENING -> AdhkarPeriod.EVENING
        else -> null
    }

    /** Each of the five prayers has its own counts. */
    private fun localKey(item: AdhkarItem, of: AdhkarSection) =
        if (of == AdhkarSection.AFTER_PRAYER) "afterPrayer.${prayer?.id ?: "unspecified"}.${item.id}" else item.id

    fun count(item: AdhkarItem, of: AdhkarSection = section): Int {
        if (DhikrPresentation.isSharedDailyIstighfar(item.id)) return DhikrPresentation.sharedDailyIstighfar(
            session.adhkarCount("MORNING_H96", AdhkarPeriod.MORNING), session.adhkarCount("EVENING_H96", AdhkarPeriod.EVENING))
        return period(of)?.let { session.adhkarCount(item.id, it) } ?: localCounts[localKey(item, of)] ?: 0
    }

    fun target(item: AdhkarItem): Int = when (item.id) {
        ISTIGHFAR -> DhikrPresentation.ISTIGHFAR_TARGET
        "AFTER_PRAYER_H70" -> prayer?.let { DhikrPresentation.afterPrayerTarget(item, it) } ?: item.repeatCount
        else -> if (usesOneWhenTired(item)) 1 else item.repeatCount
    }

    fun isDone(item: AdhkarItem, of: AdhkarSection = section) = count(item, of) >= target(item)

    /** One tap, one count, never past the approved number. */
    fun tap(item: AdhkarItem) {
        if (isDone(item)) return
        val period = period(section)
        if (period != null) session.incrementAdhkar(item.id, period, item.repeatCount)
        else localCounts[localKey(item, section)] = count(item) + 1
    }

    // «الاكتفاء بمرة عند الكسل» (H92), for this local day only: "2026-12-19|MORNING_H92"

    private val tiredToday: Set<String>
        get() = prefs.oneWhenTired.value.split("|", limit = 2).takeIf { it.size == 2 && it[0] == session.todayKey }
            ?.get(1)?.split(',')?.filter { it.isNotEmpty() }?.toSet().orEmpty()

    fun usesOneWhenTired(item: AdhkarItem) = DhikrPresentation.permitsOneWhenTired(item.id) && item.id in tiredToday

    fun chooseOneWhenTired(item: AdhkarItem) {
        if (!DhikrPresentation.permitsOneWhenTired(item.id) || count(item) > 1) return
        prefs.oneWhenTired.value = "${session.todayKey}|${(tiredToday + item.id).sorted().joinToString(",")}"
    }

    // «أذكارك اليوم»

    fun progress(of: AdhkarSection): Pair<Int, Int> = items(of).let { items -> items.count { isDone(it, of) } to items.size }

    /** D243: in the panel's order, without the sections it hides. */
    val board: List<AdhkarSection> get() = AdhkarSection.shown.filter { items(it).isNotEmpty() }

    /** The next list that is not complete: after this one, then from the start. */
    val nextIncomplete: AdhkarSection?
        get() = board.let { all ->
            fun open(s: AdhkarSection) = progress(s).let { (done, total) -> done < total }
            // D243: «after» in the panel's order.
            val order = AdhkarSection.shown
            val at = order.indexOf(section)
            all.filter { order.indexOf(it) > at }.firstOrNull(::open) ?: all.firstOrNull { it != section && open(it) }
        }

    companion object {
        const val END = "adhkar.end"
        const val ISTIGHFAR = "AFTER_PRAYER_H66"

        /** Kept while another tab is open. */
        fun saver(app: WaqarApp) = Saver<AdhkarState, List<Any?>>(
            save = { listOf(it.section.name, it.prayer?.name, it.chosenByHand, it.day, HashMap(it.places), HashMap(it.localCounts)) },
            restore = { saved ->
                AdhkarState(app).apply {
                    section = AdhkarSection.valueOf(saved[0] as String)
                    prayer = (saved[1] as String?)?.let(Prayer::valueOf)
                    chosenByHand = saved[2] as Boolean
                    day = saved[3] as String
                    @Suppress("UNCHECKED_CAST") places.putAll(saved[4] as Map<String, String>)
                    @Suppress("UNCHECKED_CAST") localCounts.putAll(saved[5] as Map<String, Int>)
                }
            },
        )
    }
}
