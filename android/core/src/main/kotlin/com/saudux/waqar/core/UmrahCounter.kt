package com.saudux.waqar.core

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

/*
 * D228: the tawaf and the sa'i count their rounds by themselves, but only when the readings leave no
 * doubt; otherwise the phone asks «أنهيت الشوط؟». This is the engine of the owner-approved mockup
 * (app-designs/src/3-umrah-auto.html, between ENGINE-START and ENGINE-END), line for line, with three
 * additions: the rounds start at the real Black Stone line (not where «ابدأ العمرة» was pressed), a start
 * after that line is reported, and a phone without motion readings asks every round. The same engine is
 * in the iPhone app (WaqarUmrahCounter.swift); change both together.
 */

/** Where the Haram's places are, and the flat frames the counters work in. */
object Haram {
    /*
     * OpenStreetMap, read 2026-12-21 (© OpenStreetMap contributors, ODbL):
     *  - the Kaaba, way 103914569, whose corner nodes are the four corners named below;
     *  - the Black Stone corner, node 1199442721 «الحجر الأسود»;
     *  - the green light on the mataf wall that marks the start and end of a round, node 5868939385
     *    «الضوء الأخضر المقابل للحجر الأسود»;
     *  - As-Safa, node 4589923995, and Al-Marwa, node 4589923996 (the two hills, tagged natural=peak).
     * The two hills are 375 m apart in a straight line; the Mas'a floor is often quoted as about 395 m.
     */
    private val SHAMI = 21.4225371 to 39.8261095
    private val IRAQI = 21.4225861 to 39.8261922
    private val BLACK_STONE = 21.4224985 to 39.8262546
    private val YEMENI = 21.4224468 to 39.8261735
    private val GREEN_LIGHT = 21.4222904 to 39.8268401
    val SAFA = 21.4217996 to 39.8274307
    val MARWA = 21.4251754 to 39.8271276

    /** The middle of the Kaaba: the mean of its four corners. */
    val KAABA = listOf(SHAMI, IRAQI, BLACK_STONE, YEMENI).let { c -> c.sumOf { it.first } / 4 to c.sumOf { it.second } / 4 }

    // Local metres: a flat east/north plane is exact enough over a few hundred metres.
    private const val METRES_PER_DEGREE_LAT = 110_748.0
    private val metresPerDegreeLon = 111_320.0 * cos(Math.toRadians(KAABA.first))

    private fun east(lon: Double, from: Pair<Double, Double>) = (lon - from.second) * metresPerDegreeLon
    private fun north(lat: Double, from: Pair<Double, Double>) = (lat - from.first) * METRES_PER_DEGREE_LAT

    /** Metres east and north of the Kaaba's middle. */
    fun tawafPoint(lat: Double, lon: Double): Pair<Double, Double> = east(lon, KAABA) to north(lat, KAABA)

    /** D243: the app's own four points, by the panel's names; the panel may move each by 5 m at most. */
    val OWN_POINTS: Map<String, Pair<Double, Double>> = mapOf("black_stone" to BLACK_STONE, "green_light" to GREEN_LIGHT, "safa" to SAFA, "marwa" to MARWA)

    /** Everything worked out from the four points; made again only when the panel moves one. */
    private class Frame(points: Map<String, Pair<Double, Double>>) {
        val stone = points.getValue("black_stone").let { Haram.tawafPoint(it.first, it.second) }
        val light = points.getValue("green_light").let { Haram.tawafPoint(it.first, it.second) }
        val lineDirection = (light.first - stone.first to light.second - stone.second).let { (x, y) -> hypot(x, y).let { n -> x / n to y / n } }
        val stoneAngle = atan2(stone.second, stone.first)
        val stoneRadius = hypot(stone.first, stone.second)
        val safa = points.getValue("safa").let { Haram.tawafPoint(it.first, it.second) }
        val marwa = points.getValue("marwa").let { Haram.tawafPoint(it.first, it.second) }
        val saiAxis = (marwa.first - safa.first to marwa.second - safa.second)
        val saiLength = hypot(saiAxis.first, saiAxis.second)
    }

    @Volatile private var frame = Frame(OWN_POINTS)
    private var used: Map<String, Pair<Double, Double>> = OWN_POINTS

    /** D243: the points from [UmrahPoints.parse]; a run already counting keeps its own sa'i length. */
    @Synchronized fun use(points: Map<String, Pair<Double, Double>>) {
        val all = OWN_POINTS + points.filterKeys { it in OWN_POINTS }
        if (all == used) return
        used = all
        frame = Frame(all)
    }

    /** The Black Stone corner seen from the Kaaba's middle (about −15°, east-south-east). */
    val STONE_ANGLE: Double get() = frame.stoneAngle

    /**
     * The angle, seen from the Kaaba's middle, at which the Black Stone line crosses the circle of radius
     * [r]. The line runs from the Black Stone corner out to the green light, so it is a little off a
     * radius; a pilgrim far out crosses it a few degrees later than one at the wall.
     */
    fun lineAngle(r: Double): Double {
        val f = frame
        if (r <= f.stoneRadius) return f.stoneAngle
        // |stone + t·u| = r, t ≥ 0
        val b = f.stone.first * f.lineDirection.first + f.stone.second * f.lineDirection.second
        val t = -b + sqrt(b * b - (f.stoneRadius * f.stoneRadius - r * r))
        return atan2(f.stone.second + t * f.lineDirection.second, f.stone.first + t * f.lineDirection.first)
    }

    /** Safa to Marwa in a straight line, about 375 m. */
    val SAI_LENGTH: Double get() = frame.saiLength

    /** Metres from Safa towards Marwa along the Mas'a, and metres to the side of its line. */
    fun saiPoint(lat: Double, lon: Double): Pair<Double, Double> {
        val f = frame
        val (x, y) = tawafPoint(lat, lon).let { it.first - f.safa.first to it.second - f.safa.second }
        val ux = f.saiAxis.first / f.saiLength
        val uy = f.saiAxis.second / f.saiLength
        return x * ux + y * uy to -x * uy + y * ux
    }

    /** Within this of the Kaaba's middle a fix is in the mataf, its floors and roof included. */
    const val MATAF_RADIUS = 160.0

    /** A fix more than this to the side of the Mas'a or past its ends is not in the Mas'a. */
    const val MASAA_SLACK = 70.0
}

/** A location fix in a counter's frame, with the phone's own accuracy radius (68%). */
data class UmrahFix(val x: Double, val y: Double, val accuracy: Double)

/** What the phone felt during one tick: metres walked by steps, the body's turn (radians, anticlockwise positive), and the latest fix. */
data class UmrahReading(val step: Double, val turn: Double, val fix: UmrahFix? = null)

enum class CountMode(val id: Int) {
    /** «يعدّ تلقائيًا»: counts a round when it is certain, asks when not. */
    AUTO(0),

    /** «أكّد كل شوط بضغطة»: never counts alone; asks after every round. */
    CONFIRM(1),

    /** «أعدّ بنفسي»: as before D228, the user's taps only, no location. */
    MANUAL(2);

    companion object { fun of(id: Int?) = entries.firstOrNull { it.id == id } }
}

enum class RoundEvent { AUTO, ASK, YES, NO, PLUS, UNDO, LATE_START }

private const val TAU = 2 * PI
private const val DEG = PI / 180

private fun wrap(a: Double): Double {
    var x = (a + PI) % TAU
    if (x < 0) x += TAU
    return x - PI
}

private fun clamp(v: Double, lo: Double, hi: Double) = max(lo, min(hi, v))

/** The count, and the rounds waiting for the user's answer. */
sealed class RoundCounter {
    var count = 0
        protected set
    var pending = 0
        protected set
    var mode = CountMode.AUTO
    /** True after «لا»: the next round is asked about, never counted alone. */
    var refused = false
        protected set
    /** False when the phone gives no steps or turns: then every round is asked about. */
    var motion = true
    var autoCount = 0
        private set
    var askCount = 0
        private set
    var onEvent: ((RoundEvent) -> Unit)? = null

    val total get() = count + pending
    val done get() = count >= UmrahProgress.ROUNDS

    /** How far the round being walked is, 0…1, for the light box of the seven. */
    abstract val progress: Double

    /** The round looks complete and the counter is making sure («جارٍ التأكد من الشوط…»). */
    abstract val checking: Boolean

    abstract fun update(dt: Double, reading: UmrahReading)
    protected abstract fun next()
    protected abstract fun back()
    protected abstract fun confirmed()
    abstract fun plus()
    abstract fun undo()

    /** Back from «أعدّ بنفسي», or after the app was closed: the next round is asked about. */
    abstract fun resume()

    protected open fun sure(strong: Boolean) = strong

    protected fun emit(event: RoundEvent) = onEvent?.invoke(event)

    /** A round ended by the readings: counted alone only when [strong] and nothing else is in doubt. */
    protected fun settle(strong: Boolean) {
        if (total >= UmrahProgress.ROUNDS) return
        if (sure(strong) && motion && pending == 0 && !refused && mode == CountMode.AUTO) {
            count++; autoCount++; next(); emit(RoundEvent.AUTO)
        } else {
            pending++; askCount++; next(); emit(RoundEvent.ASK)
        }
    }

    /** «نعم، أنهيته» */
    fun yes() {
        if (pending == 0) return
        pending--; count++; refused = false; confirmed(); emit(RoundEvent.YES)
    }

    /** «لا» */
    fun no() {
        if (pending == 0) return
        pending = 0; back(); refused = true; emit(RoundEvent.NO)
    }
}

/**
 * The tawaf: the angle walked around the Kaaba's middle, from two sources that must agree. [a] follows the
 * location fixes; [f] follows the body's turns from the motion sensors and is pulled towards [a] when the
 * fixes are good. A round counts alone only when both have passed the Black Stone line by a margin, the
 * fixes were good and steady through the whole round, and the steps walked fit the arc.
 */
class TawafCounter : RoundCounter() {
    /** The location angle and the joined angle, in radians from the Black Stone line; one round is 2π. */
    var a = 0.0
        private set
    var f = 0.0
        private set
    private var base = 0
    private var px = 0.0
    private var py = 0.0
    private var hasPoint = false
    private var ratio = 3.0
    private var acc = 10.0
    private var still = 0.0
    private var snooze = -1e9
    private var odo = 0.0
    private var mark = 0.0
    private var prevMark = 0.0
    private val laps = mutableListOf<Double>()
    private var zx = 0.0
    private var zy = 0.0
    private var zt = 0
    private var r: Double? = null
    private var noAt: Double? = null
    private var redo = false

    /** Not yet placed against the Black Stone line by a good fix. */
    var aligned = false
        private set
    /** The start was too close to the line to tell its side: the first round is asked about. */
    private var firstAsk = false
    /** Where «ابدأ العمرة» was pressed, past the Black Stone line (radians); null until known. */
    var lateBy: Double? = null
        private set

    private var minRatio = 9.0
    private var gapMax = 0.0
    private var gap = 0.0
    private var dist = 0.0
    private var split = 0.0
    private var arc = 0.0
    private var seen = 0
    private var gapAF = 0.0

    private fun fresh() { minRatio = 9.0; gapMax = 0.0; gap = 0.0; dist = 0.0; split = 0.0; arc = 0.0; seen = 0; gapAF = 0.0 }

    override val progress get() = clamp((f - base * TAU) / TAU, 0.0, 1.0)

    /** Before the first Black Stone line: the walking so far is not a round. */
    val beforeFirstLine get() = aligned && count == 0 && pending == 0 && f < 0

    override val checking get() = pending == 0 && !done && f >= (base + 1) * TAU - .05

    override fun next() {
        laps += odo - mark; prevMark = mark; mark = odo; base++; firstAsk = false; fresh(); sync()
    }

    /** The middle length of the rounds walked so far, in step metres. */
    private val lap get() = laps.sorted().let { if (it.isEmpty()) 1e9 else it[it.size / 2] }

    override fun back() {
        base = count
        if (laps.isNotEmpty()) { laps.removeAt(laps.lastIndex); mark = prevMark }
        noAt = odo; f = min(f, (base + 1) * TAU - 15 * DEG); fresh(); minRatio = 0.0; sync()
    }

    override fun confirmed() { if (f < base * TAU) f = base * TAU; snooze = -1e9; sync() }

    private fun sync() { a = f + wrap(a - f) }

    private val clean
        get() = seen > 20 && minRatio >= 2 && gapMax <= clamp(.5 * (r ?: 10.0), 12.0, 30.0) && split < 75 * DEG && dist >= .6 * arc

    override fun sure(strong: Boolean) = strong && !firstAsk

    private fun angleOf(x: Double, y: Double) = atan2(y, x) - Haram.lineAngle(hypot(x, y))

    /** Where the button was pressed, from each good fix before the walk was placed: (angle, its doubt). */
    private val starts = mutableListOf<Pair<Double, Double>>()

    /**
     * Places the walk against the Black Stone line from the first three good fixes (accuracy 10 m or better,
     * three times nearer than the distance to the Kaaba's middle). The turn walked before each is taken off,
     * so the start is where the button was pressed. Before the line: the walk to it is not a round. Within
     * the fixes' error of the line: the first round is asked about. Up to 120° past it: this round is not
     * counted ([RoundEvent.LATE_START]) and the first round starts at the next line. With no good fixes
     * in the first quarter round, the place is taken from any fix and the first round is asked about.
     */
    private fun align(fix: UmrahFix) {
        val r0 = hypot(fix.x, fix.y)
        val here = wrap(angleOf(fix.x, fix.y))
        if (abs(f) >= 90 * DEG || total > 0) {
            // Too much walking without good fixes to know where the button was pressed.
            a = base * TAU + (if (here < -.3) here + TAU else here); f = a; firstAsk = true; aligned = true; place(fix)
            return
        }
        if (fix.accuracy > 10 || r0 < 3 * fix.accuracy) return
        starts += wrap(here - f) to 2.5 * fix.accuracy / r0 // the phone's radius is 68%; 2.5 of it is near certain
        if (starts.size < 3) return
        val mean = atan2(starts.sumOf { sin(it.first) }, starts.sumOf { cos(it.first) })
        val spread = starts.maxOf { abs(wrap(it.first - mean)) }
        val doubt = max(starts.maxOf { it.second }, 5 * DEG) + spread
        val placed = when {
            mean < -doubt -> mean
            mean <= doubt -> { firstAsk = true; mean }
            else -> mean - TAU
        }
        a = placed + f; f = a; aligned = true; place(fix)
        if (mean > doubt && mean <= 120 * DEG) { lateBy = mean; emit(RoundEvent.LATE_START) }
    }

    private fun place(fix: UmrahFix) { px = fix.x; py = fix.y; hasPoint = true }

    override fun update(dt: Double, reading: UmrahReading) {
        if (done || mode == CountMode.MANUAL) return
        val s = reading
        dist += s.step; odo += s.step; still = if (s.step > 0) 0.0 else still + dt
        if (s.step > 0) f += s.turn
        gap += dt; gapMax = max(gapMax, gap)
        val fix = s.fix?.takeIf { hypot(it.x, it.y) <= Haram.MATAF_RADIUS }
        if (fix != null) {
            if (!aligned) align(fix)
            val tau = clamp(fix.accuracy * .7, 3.0, 15.0)
            if (!hasPoint) { px = fix.x; py = fix.y; hasPoint = true }
            if (redo) { redo = false; val ang = wrap(angleOf(fix.x, fix.y)); a = base * TAU + (if (ang < -.3) ang + TAU else ang); f = a }
            val g = 1 - exp(-min(gap, 30.0) / tau)
            px += g * (fix.x - px); py += g * (fix.y - py); gap = 0.0; seen++
            val rr = hypot(px, py)
            acc += .2 * (fix.accuracy - acc); r = rr
            ratio += .2 * (rr / fix.accuracy - ratio); minRatio = min(minRatio, ratio)
            // Until the walk is placed against the line, [f] is only the turn since the button.
            if (aligned) trackAngles(fix, rr)
        }
        decide(dt)
    }

    private fun trackAngles(fix: UmrahFix, rr: Double) {
        val d = wrap(angleOf(px, py) - a)
        a += d; arc += rr * abs(d)
        if (!motion) f = a
        else if (ratio > 2) {
            val sg = 1 / ratio
            f += .1 / (1 + Math.pow(sg / .22, 4.0)) * wrap(a - f)
        } else if (still < 10) {
            // Weak fixes: turned back by the body's own turn and averaged, the error fades and the direction stays.
            val turnBack = -f - Haram.lineAngle(hypot(fix.x, fix.y))
            val c = cos(turnBack); val q = sin(turnBack)
            val u = fix.x * c - fix.y * q; val v = fix.x * q + fix.y * c
            zt = min(zt + 1, 150)
            zx += (u - zx) / zt; zy += (v - zy) / zt
            val m = hypot(zx, zy)
            val snr = m / (fix.accuracy / 1.5 * sqrt(40.0 / (40 + zt)))
            if (zt > 40 && snr > 1.2) {
                val e = atan2(zy, zx) * min(1.0, (snr / 3) * (snr / 3)) / 40
                f += e
                val ca = cos(-e); val sb = sin(-e); val ox = zx
                zx = ox * ca - zy * sb; zy = ox * sb + zy * ca
            }
        }
        gapAF += .12 * (abs(a - f) - gapAF); split = max(split, gapAF)
    }

    private fun decide(dt: Double) {
        val radius = r ?: 10.0
        val goal = (base + 1) * TAU
        val margin = clamp(4 * acc / radius, 15 / radius, 2.1)
        if (f < snooze) return
        if (clean && !refused) {
            if (a >= goal + margin && f >= goal - .3) return settle(true)
            if (max(a, f) >= goal + margin + 60 * DEG) return settle(false)
        } else if (f >= goal + 10 * DEG) return settle(false)
        // The safety valve: walked longer than a usual round and nothing showed, so it asks instead of keeping quiet.
        val walked = odo - mark
        val lastNo = noAt ?: -99.0
        if (walked > 1.3 * lap && odo > lastNo + 40) return settle(false)
        if (total == 6 && still > 20 && (odo > lastNo + 3 || still > 60 && still - dt <= 60) && odo - mark > 30 &&
            (f >= goal - (if (clean && !refused) .25 else 1.75) || !clean && walked > (if (still > 45) .5 else .85) * lap)
        ) return settle(false)
        if (!clean && still > 120 && still - dt <= 120 && walked > .5 * lap) settle(false) // a long stop: asks once
    }

    override fun resume() {
        base = count; fresh(); minRatio = 0.0; refused = true; mark = odo; hasPoint = false; zt = 0; zx = 0.0; zy = 0.0
        redo = true; aligned = true
    }

    override fun plus() {
        if (done) return
        if (pending > 0) return yes()
        count++
        if (f - base * TAU > PI) { next(); confirmed() }
        refused = false; snooze = -1e9; emit(RoundEvent.PLUS)
    }

    override fun undo() {
        if (pending > 0) return no()
        if (count == 0) return
        count--
        if (f - base * TAU < 120 * DEG && base > 0) { back(); refused = true }
        emit(RoundEvent.UNDO)
    }

    /** A count carried over from before (a closed app, or the user's taps): the next round is asked about. */
    fun carry(rounds: Int) {
        count = rounds.coerceIn(0, UmrahProgress.ROUNDS); base = count; f = base * TAU; a = f; resume()
    }
}

/**
 * The sa'i: a turn at the end, enough steps for the Mas'a, and the place near that end. A lap counts alone
 * only when good fixes reached within 9 m of the hill, the steps cover most of the Mas'a and the pilgrim
 * turned and walked back 8 m.
 */
class SaiCounter(private val length: Double = Haram.SAI_LENGTH) : RoundCounter() {
    private var s = 0.0
    private var has = false
    private var acc = 10.0
    private var odo = 0.0
    private var leg = 0.0
    private var prev = 0.0
    private var still = 0.0
    private val win = ArrayDeque<Pair<Double, Double>>()
    private var snooze = -99.0
    private var gap = 0.0
    private var peak = -1e9
    private var peakAcc = 99.0
    private var turnAt: Double? = null
    private var redo = false

    /** Odd laps walk to Marwa. */
    val toMarwa get() = total % 2 == 0
    private val dist get() = odo - leg
    override val progress get() = clamp(dist / length, 0.0, 1.0)
    override val checking get() = pending == 0 && !done && turnAt != null && dist > .6 * length

    private fun reset() { peak = -1e9; peakAcc = 99.0; turnAt = null }
    private fun along() = if (toMarwa) s else length - s

    override fun next() { prev = leg; leg = turnAt ?: odo; reset(); win.clear() }
    override fun back() { leg = prev; reset(); win.clear(); snooze = odo }
    override fun confirmed() { snooze = -99.0 }

    override fun update(dt: Double, reading: UmrahReading) {
        if (done || mode == CountMode.MANUAL) return
        val q = reading
        odo += q.step; still = if (q.step > 0) 0.0 else still + dt; gap += dt
        if (q.step > 0 && motion) {
            win.addLast(q.step to q.turn)
            var sum = 0.0; var tot = 0.0
            for (i in win.indices.reversed()) {
                sum += win[i].first; tot += win[i].second
                if (sum > 15) { repeat(i) { win.removeFirst() }; break }
            }
            if (abs(tot) > 130 * DEG && turnAt == null) turnAt = odo
        }
        val fix = q.fix?.takeIf { abs(it.y) <= Haram.MASAA_SLACK && it.x >= -Haram.MASAA_SLACK && it.x <= length + Haram.MASAA_SLACK }
        if (fix != null) {
            val tau = clamp(fix.accuracy * .6, 2.5, 15.0)
            val g = 1 - exp(-min(gap, 30.0) / tau)
            gap = 0.0
            s = if (has) s + g * (fix.x - s) else fix.x
            if (redo) { redo = false; leg = odo - clamp(along(), 0.0, length) }
            has = true; acc += .2 * (fix.accuracy - acc)
            val at = along()
            if (at > peak) { peak = at; peakAcc = acc }
            // Without motion readings the turn is seen in the fixes: past the end and 10 m back.
            if (!motion && turnAt == null && peak >= length - 20 && at <= peak - 10) turnAt = odo
        }
        val since0 = odo - snooze
        if (total >= UmrahProgress.ROUNDS || since0 < 25 && !(still > 20 && (since0 > 3 || still > 60 && still - dt <= 60))) return
        val good = acc <= 9 && gap < 10
        val short = good && peak < length - 22 // good fixes say the end was not reached yet
        turnAt?.let { turned ->
            val since = odo - turned
            if (dist < .6 * length || short) {
                if (since > 8) { turnAt = null; win.clear() }
            } else if (good && peakAcc <= 9 && peak >= length - 9 && dist >= .82 * length && !refused) {
                if (along() <= peak - 8) return settle(true)
            } else if (since > 8) return settle(false)
        }
        if (dist >= (if (short) 1.5 else if (good) 1.35 else 1.14) * length) return settle(false)
        if (total == 6 && still > 20 && dist >= (if (still > 45) .5 else .8) * length && !short) settle(false)
    }

    override fun resume() { reset(); win.clear(); refused = true; has = false; redo = true }

    override fun plus() {
        if (done) return
        if (pending > 0) return yes()
        count++
        if (dist > .5 * length) next()
        refused = false; emit(RoundEvent.PLUS)
    }

    override fun undo() {
        if (pending > 0) return no()
        if (count == 0) return
        count--
        if (dist < .35 * length) { back(); refused = true }
        emit(RoundEvent.UNDO)
    }

    /** A count carried over from before: the next lap is placed by the first fix and asked about. */
    fun carry(rounds: Int) { count = rounds.coerceIn(0, UmrahProgress.ROUNDS); leg = odo; resume() }
}

/**
 * Turns the phone's step and turn events into the engine's ticks. Steps come in bursts (a pedometer
 * reports every few seconds), so the walked metres are spread over the ticks while the person is walking,
 * and the body's turn is kept only while walking, as in the mockup: a phone turned in the hand while
 * standing is not a turn around the Kaaba.
 */
class MotionFeed(private val walkingFor: Double = 2.5) {
    private var metres = 0.0
    private var turn = 0.0
    private var walkingUntil = -1.0
    private var pace = 1.0

    /** [walked] metres reported at [now] seconds; [speed] in m/s when the phone knows it. */
    fun steps(walked: Double, now: Double, speed: Double? = null) {
        if (walked <= 0) return
        metres += walked; walkingUntil = now + walkingFor
        speed?.takeIf { it in .2..3.0 }?.let { pace = it }
    }

    fun turned(radians: Double) { turn += radians }

    /** The step metres and the turn for the tick that ends at [now]. */
    fun take(now: Double, dt: Double): Pair<Double, Double> {
        val walking = now <= walkingUntil || metres > 0
        val step = if (walking) max(min(metres, max(pace * dt, metres / 4)), .01) else 0.0
        metres = max(0.0, metres - step)
        val t = if (walking) turn else 0.0
        turn = 0.0
        return step to t
    }
}
