package com.saudux.waqar.core

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * D228: the counting engine walked by the mockup's own simulator (app-designs/src/3-umrah-auto.html):
 * a pilgrim who walks, stops and steps back, and a phone whose fixes drift and jump. The rule under test
 * is the owner's: a round is counted by itself only when it is certain, so the phone may ask too often,
 * but it may never count a round that was not walked.
 */
class UmrahCounterTest {
    private val tau = 2 * PI
    private val deg = PI / 180
    private fun wrap(a: Double): Double { var x = (a + PI) % tau; if (x < 0) x += tau; return x - PI }

    // The mockup's simulator

    private class Rng(seed: Int) {
        private var s = seed
        fun u(): Double {
            s += 0x6D2B79F5
            var t = (s xor (s ushr 15)) * (1 or s)
            t = (t + ((t xor (t ushr 7)) * (61 or t))) xor t
            return ((t xor (t ushr 14)).toLong() and 0xFFFFFFFFL) / 4294967296.0
        }
        fun n() = sqrt(-2 * ln(1 - u())) * cos(2 * PI * u())
    }

    /** acc: the radius the phone reports (68%); cor: an error that walks with you; wht: each fix's jitter; drop: fix gaps a second. */
    enum class Signal(val acc: Double, val cor: Double, val wht: Double, val drop: Double) {
        STRONG(5.0, 2.6, 2.0, 0.0), MEDIUM(12.0, 7.0, 4.0, 1 / 400.0), WEAK(35.0, 20.0, 11.0, 1 / 70.0)
    }

    private class Sensors(seed: Int, val level: Signal, val noMotion: Boolean = false) {
        val r = Rng(seed)
        var bx = 0.0; var by = 0.0; var t = 0.0; var lastFix = -9.0; var gap = 0.0
        val drift = r.n() * 1.5 * PI / 180 / 60
        val stride = 1 + r.n() * .07
        init { bx = r.n() * level.cor; by = r.n() * level.cor }

        fun read(dt: Double, x: Double, y: Double, moved: Double, turned: Double, nearWall: Boolean): UmrahReading {
            t += dt
            val k = exp(-dt / 25); val q = sqrt(1 - k * k) * level.cor
            bx = bx * k + q * r.n(); by = by * k + q * r.n()
            if (gap > 0) gap -= dt else if (level.drop > 0 && r.u() < level.drop * dt) gap = 8 + 30 * r.u()
            var fix: UmrahFix? = null
            if (gap <= 0 && t - lastFix >= 1) {
                lastFix = t
                val f = if (nearWall) 1.25 else 1.0
                fix = UmrahFix(x + (bx + r.n() * level.wht) * f, y + (by + r.n() * level.wht) * f, level.acc * f * exp(r.n() * .2))
            }
            var turn = turned + drift * dt
            if (moved > 0) turn += r.n() * 2 * PI / 180 * sqrt(dt)
            if (r.u() < dt / 200) turn += r.n() * 30 * PI / 180 // the phone taken out of the pocket
            return if (noMotion) UmrahReading(0.0, 0.0, fix) else UmrahReading(moved * stride, turn, fix)
        }
    }

    /** The walker: metres walked and how far the body turned (stepping back is not a turn). */
    private class Walker(var x: Double, var y: Double, var h: Double) {
        var rev = 0.0
        fun to(nx: Double, ny: Double, wrap: (Double) -> Double): Pair<Double, Double> {
            val dx = nx - x; val dy = ny - y; val m = hypot(dx, dy); x = nx; y = ny
            var turned = 0.0
            if (m > 1e-6) {
                val d = wrap(atan2(dy, dx) - h)
                if (abs(d) > 120 * PI / 180 && rev < 8) rev += m else { turned = d; h += d; rev = 0.0 }
            }
            return m to turned
        }
    }

    /** The nearest one can walk to the Kaaba's middle: its wall, and round the Hijr Ismail. */
    private fun rMin(a: Double) = 11 + 6.6 * exp(-Math.pow(wrap(a - 119 * deg) / .95, 4.0))

    data class Result(val counted: Int, val truth: Int, val auto: Int, val asked: Int, val wrong: Int, val late: Boolean, val firstCountAtTruth: Int?)

    private fun angleFromLine(x: Double, y: Double) = atan2(y, x) - Haram.lineAngle(hypot(x, y))

    /**
     * Seven rounds of tawaf at [distance] metres from the middle (0: at the wall), starting [startOffset]
     * radians from the Black Stone line (negative: before it). The simulated pilgrim answers each question
     * truthfully, stops for a minute now and then and steps back a few metres.
     */
    private fun tawaf(seed: Int, signal: Signal, distance: Double = 28.0, startOffset: Double = -40 * deg, mode: CountMode = CountMode.AUTO,
                      noMotion: Boolean = false, interrupt: Boolean = true): Result {
        val r = Rng(seed * 7919 + 1)
        val sensors = Sensors(seed, signal, noMotion)
        val counter = TawafCounter().also { it.mode = mode; it.motion = !noMotion }
        var wob = 0.0
        fun radius(a: Double) = if (distance > 0) max(rMin(a) + 1, distance * (1 + .06 * sin(wob))) else rMin(a) + 1.2 + .6 * sin(wob)
        var r0 = radius(0.0)
        val a0 = Haram.lineAngle(r0) + startOffset
        r0 = radius(a0)
        val w = Walker(r0 * cos(a0), r0 * sin(a0), a0 + PI / 2)
        // The truth counts from the line: a start past it walks to the next one first.
        var th = wrap(angleFromLine(w.x, w.y)).let { if (it > 0) it - tau else it }
        var thMax = th
        var truth = 0
        var stand = 0.0; var back = 0.0; var hold = 0.0
        var auto = 0; var asked = 0; var wrong = 0; var late = false; var first: Int? = null
        counter.onEvent = { e ->
            when (e) {
                RoundEvent.AUTO -> { auto++; if (counter.count > truth) wrong++; if (first == null) first = truth }
                RoundEvent.ASK -> asked++
                RoundEvent.LATE_START -> late = true
                else -> Unit
            }
        }
        val dt = .5; val v = 1.1 * dt
        var ticks = 0
        while (!counter.done && hold < 200 && ticks++ < 40_000) {
            var moved = 0.0 to 0.0
            if (stand > 0) stand -= dt
            else {
                wob += .012
                val dir = if (back > 0) -1 else 1
                if (back > 0) back -= v
                if (dir > 0 && th > 7 * tau + 32 / hypot(w.x, w.y)) hold += dt
                else {
                    val ang = atan2(w.y, w.x); val rr = hypot(w.x, w.y)
                    val na = ang + dir * v / rr
                    val nr = rr + (radius(na) - rr).coerceIn(-.35, .35)
                    moved = w.to(nr * cos(na), nr * sin(na), ::wrap)
                    th += wrap(angleFromLine(w.x, w.y) - th); thMax = max(thMax, th)
                    truth = max(0, floor(thMax / tau + 1e-6).toInt()).coerceAtMost(7)
                }
            }
            if (interrupt && stand <= 0 && back <= 0) {
                if (r.u() < dt / 400) stand = 60.0
                else if (r.u() < dt / 300) back = 4.0
            }
            val reading = sensors.read(dt, w.x, w.y, moved.first, moved.second, hypot(w.x, w.y) < 16)
            counter.update(dt, reading)
            // The pilgrim answers what is true.
            while (counter.pending > 0) { if (truth >= counter.count + 1) counter.yes() else counter.no() }
        }
        return Result(counter.count, truth, auto, asked, wrong, late, first)
    }

    private fun sai(seed: Int, signal: Signal, mode: CountMode = CountMode.AUTO, noMotion: Boolean = false): Result {
        val length = Haram.SAI_LENGTH
        val r = Rng(seed * 104729 + 3)
        val sensors = Sensors(seed, signal, noMotion)
        val counter = SaiCounter().also { it.mode = mode; it.motion = !noMotion }
        val w = Walker(0.0, 0.0, 0.0)
        var truth = 0; var stand = 0.0; var back = 0.0; var hold = 0.0
        var auto = 0; var asked = 0; var wrong = 0
        counter.onEvent = { e ->
            when (e) {
                RoundEvent.AUTO -> { auto++; if (counter.count > truth) wrong++ }
                RoundEvent.ASK -> asked++
                else -> Unit
            }
        }
        val dt = .5; val v = 1.1 * dt
        var ticks = 0
        while (!counter.done && hold < 200 && ticks++ < 40_000) {
            var moved = 0.0 to 0.0
            if (stand > 0) stand -= dt
            else {
                val dir = if (back > 0) -1 else 1
                if (back > 0) back -= v
                if (truth >= 7 && w.x > length - .3) hold += dt
                else {
                    val end = if (truth % 2 == 0 || truth >= 7) length else 0.0
                    val s = if (end > 0) 1 else -1
                    val was = truth
                    moved = w.to((w.x + dir * s * v).coerceIn(0.0, length), 0.0, ::wrap)
                    if (truth < 7 && (if (truth % 2 == 0) w.x >= length - 2 else w.x <= 2)) truth++
                    if (truth > was) stand = 12.0
                }
            }
            if (stand <= 0 && back <= 0) {
                if (r.u() < dt / 400) stand = 60.0
                else if (r.u() < dt / 300) back = 4.0
            }
            counter.update(dt, sensors.read(dt, w.x, w.y, moved.first, moved.second, false))
            while (counter.pending > 0) { if (truth >= counter.count + 1) counter.yes() else counter.no() }
        }
        return Result(counter.count, truth, auto, asked, wrong, false, null)
    }

    private fun many(n: Int, run: (Int) -> Result) = (1..n).map(run)

    // The places

    @Test fun thePlacesAreWhereTheMapsSay() {
        assertEquals(21.42252, Haram.KAABA.first, 1e-5); assertEquals(39.82618, Haram.KAABA.second, 1e-5)
        // The Black Stone corner is east-south-east of the middle, and its line bends a little further south.
        assertEquals(-15.4, Math.toDegrees(Haram.STONE_ANGLE), 1.0)
        assertTrue(Haram.lineAngle(30.0) < Haram.STONE_ANGLE && Haram.lineAngle(30.0) > Haram.STONE_ANGLE - 8 * deg)
        assertEquals(Haram.STONE_ANGLE, Haram.lineAngle(5.0))
        assertEquals(375.0, Haram.SAI_LENGTH, 5.0)
        val (alongSafa, sideSafa) = Haram.saiPoint(Haram.SAFA.first, Haram.SAFA.second)
        val (alongMarwa, sideMarwa) = Haram.saiPoint(Haram.MARWA.first, Haram.MARWA.second)
        assertEquals(0.0, alongSafa, 1e-6); assertEquals(0.0, sideSafa, 1e-6)
        assertEquals(Haram.SAI_LENGTH, alongMarwa, 1e-6); assertEquals(0.0, sideMarwa, 1e-6)
        // The Mas'a is east of the Kaaba, about 100 m.
        val (east, north) = Haram.tawafPoint(Haram.SAFA.first, Haram.SAFA.second)
        assertTrue(east in 100.0..150.0 && north in -100.0..-50.0, "$east $north")
    }

    // The tawaf

    @Test fun cleanRoundsWithAStrongSignalCountByThemselves() {
        val runs = many(150) { tawaf(it, Signal.STRONG) }
        assertEquals(0, runs.sumOf { it.wrong })
        assertTrue(runs.all { it.counted == 7 && it.truth == 7 }, runs.filter { it.counted != 7 }.toString())
        assertTrue(runs.sumOf { it.auto } / runs.size.toDouble() >= 6.5, "auto ${runs.sumOf { it.auto } / runs.size.toDouble()}")
        assertFalse(runs.any { it.late })
    }

    @Test fun noisyRoundsAreAskedAboutAndNeverCountedWrong() {
        for ((signal, distance) in listOf(Signal.STRONG to 0.0, Signal.MEDIUM to 48.0, Signal.MEDIUM to 28.0, Signal.MEDIUM to 0.0, Signal.WEAK to 28.0, Signal.WEAK to 0.0)) {
            val runs = many(120) { tawaf(it, signal, distance) }
            assertEquals(0, runs.sumOf { it.wrong }, "$signal at $distance")
            assertTrue(runs.all { it.counted <= it.truth }, "$signal at $distance")
            assertTrue(runs.count { it.counted == 7 } >= runs.size * .97, "$signal at $distance: ${runs.filter { it.counted != 7 }}")
            assertTrue(runs.sumOf { it.asked } > 0, "$signal at $distance asks")
        }
    }

    @Test fun aPoorSignalAlwaysAsks() {
        val runs = many(120) { tawaf(it, Signal.WEAK) }
        assertEquals(0, runs.sumOf { it.auto })
        assertTrue(runs.all { it.asked >= it.counted })
    }

    @Test fun aStartAfterTheLineIsReportedAndThatRoundIsNotCounted() {
        val runs = many(100) { tawaf(it, Signal.STRONG, startOffset = 65 * deg) }
        assertTrue(runs.all { it.late }, runs.filter { !it.late }.toString())
        assertEquals(0, runs.sumOf { it.wrong })
        assertTrue(runs.all { it.counted == 7 && it.truth == 7 })
        // The first round counted alone is the first full round from the next line, never the part before it.
        assertTrue(runs.mapNotNull { it.firstCountAtTruth }.all { it >= 1 })
        // Far past the line is simply the walk to the next one, not a late start.
        assertFalse(many(30) { tawaf(it, Signal.STRONG, startOffset = 160 * deg) }.any { it.late })
    }

    @Test fun aStartBeforeTheLineWaitsForTheLine() {
        // Ninety degrees before the line: a quarter of a round walked first, and it is not a round.
        val runs = many(60) { tawaf(it, Signal.STRONG, startOffset = -90 * deg) }
        assertEquals(0, runs.sumOf { it.wrong })
        assertTrue(runs.all { it.counted == 7 && !it.late })
    }

    @Test fun aStartTooCloseToTheLineToTellAsksAboutTheFirstRound() {
        for (offset in listOf(-10.0, 0.0, 10.0)) {
            val runs = many(60) { tawaf(it, Signal.STRONG, startOffset = offset * deg, interrupt = false) }
            assertEquals(0, runs.sumOf { it.wrong }, "$offset wrong")
            assertTrue(runs.none { it.late }, "$offset late")
            // Just before the line may be told apart; on it and just after it must be asked.
            if (offset >= 0) assertTrue(runs.all { it.asked >= 1 }, "$offset asked")
        }
    }

    @Test fun confirmModeAsksEveryRound() {
        val runs = many(40) { tawaf(it, Signal.STRONG, mode = CountMode.CONFIRM) }
        assertEquals(0, runs.sumOf { it.auto })
        assertTrue(runs.all { it.counted == 7 && it.asked >= 7 })
    }

    @Test fun withoutMotionReadingsEveryRoundIsAsked() {
        val runs = many(40) { tawaf(it, Signal.STRONG, noMotion = true) }
        assertEquals(0, runs.sumOf { it.auto })
        assertEquals(0, runs.sumOf { it.wrong })
        assertTrue(runs.count { it.counted == 7 } >= 38, runs.map { it.counted }.toString())
    }

    @Test fun manualModeCountsOnlyTaps() {
        val c = TawafCounter().apply { mode = CountMode.MANUAL }
        repeat(100) { c.update(.5, UmrahReading(.55, .02, UmrahFix(28.0, 0.0, 5.0))) }
        assertEquals(0, c.count)
        c.plus(); c.plus(); assertEquals(2, c.count)
        c.undo(); assertEquals(1, c.count)
    }

    @Test fun aNoTakesTheQuestionBackAndTheNextRoundIsAsked() {
        val c = TawafCounter()
        val events = mutableListOf<RoundEvent>()
        c.onEvent = { events += it }
        // Standing still after a full turn of the body with no fixes: the counter asks.
        repeat(800) { c.update(.5, UmrahReading(.55, 2 * PI * .55 / (2 * PI * 28))) }
        assertTrue(RoundEvent.ASK in events, events.toString())
        c.no()
        assertEquals(0, c.count); assertEquals(0, c.pending); assertTrue(c.refused)
    }

    // The sa'i

    @Test fun saiWithAStrongSignalCountsAndAsksAboutTheLast() {
        val runs = many(150) { sai(it, Signal.STRONG) }
        assertEquals(0, runs.sumOf { it.wrong })
        assertTrue(runs.count { it.counted == 7 } >= runs.size * .97)
        assertTrue(runs.sumOf { it.auto } / runs.size.toDouble() >= 5.0, "auto ${runs.sumOf { it.auto } / runs.size.toDouble()}")
    }

    @Test fun saiWithAWeakSignalOnlyAsks() {
        for (signal in listOf(Signal.MEDIUM, Signal.WEAK)) {
            val runs = many(100) { sai(it, signal) }
            assertEquals(0, runs.sumOf { it.wrong }, "$signal")
            assertEquals(0, runs.sumOf { it.auto }, "$signal")
            assertTrue(runs.count { it.counted == 7 } >= runs.size * .95, "$signal ${runs.map { it.counted }}")
        }
    }

    @Test fun saiWithoutMotionAsks() {
        val runs = many(40) { sai(it, Signal.STRONG, noMotion = true) }
        assertEquals(0, runs.sumOf { it.auto }); assertEquals(0, runs.sumOf { it.wrong })
    }

    // Steps and turns into ticks

    @Test fun theMotionFeedSpreadsBurstsAndDropsTurnsWhileStanding() {
        val feed = MotionFeed()
        feed.turned(.3)
        assertEquals(0.0 to 0.0, feed.take(1.0, .5)) // standing: the turn is dropped
        feed.steps(2.5, 2.0, speed = 1.0)
        feed.turned(.1)
        val first = feed.take(2.5, .5)
        assertEquals(.625, first.first, 1e-9); assertEquals(.1, first.second, 1e-9)
        var walked = first.first
        var t = 3.0
        while (t < 6.0) { walked += feed.take(t, .5).first; t += .5 }
        assertTrue(walked >= 2.5 && walked < 2.6, "$walked")
        assertEquals(0.0, feed.take(9.0, .5).first)
    }

    // The flow of the screen

    @Test fun theRunGoesThroughTheStepsAndSavesEachChange() {
        val saved = mutableListOf<String>()
        val run = UmrahRun(UmrahProgress()) { saved += it.stored() }
        assertFalse(run.wantsSensors)
        run.start(CountMode.CONFIRM)
        assertEquals(UmrahStep.TAWAF, run.progress.step); assertTrue(run.wantsSensors)
        assertEquals("1,0,0,0,1,0", saved.last())
        repeat(7) { run.plus() }
        assertTrue(run.progress.roundsComplete); assertEquals(UmrahCue.SEVEN, run.cue); assertFalse(run.wantsSensors)
        run.undo(); assertEquals(6, run.progress.tawafRounds)
        run.plus(); run.completeStep()
        assertEquals(UmrahStep.PRAYER, run.progress.step); assertNull(run.counter); assertFalse(run.wantsSensors)
        run.walkToSafa(); assertTrue(run.progress.toSafa); assertTrue(run.wantsSensors); assertTrue(run.saiFrame)
        run.tick(.5, UmrahReading(0.0, 0.0, UmrahFix(5.0, 3.0, 8.0))); assertEquals(UmrahCue.AT_SAFA, run.cue)
        run.startSai(); assertEquals(UmrahStep.SAI, run.progress.step); assertTrue(run.counter is SaiCounter)
        repeat(7) { run.plus() }; run.completeStep()
        assertEquals(UmrahStep.TRIM, run.progress.step)
        run.trim(); assertTrue(run.progress.finished)
        run.newUmrah(); assertEquals(UmrahProgress(mode = CountMode.CONFIRM), run.progress)
    }

    @Test fun aLateStartIsShownUntilDismissed() {
        val run = UmrahRun(UmrahProgress())
        run.start()
        val r = 28.0; val a = Haram.lineAngle(r) + 30 * deg
        // Three good fixes place the start.
        repeat(3) { run.tick(.5, UmrahReading(0.0, 0.0, UmrahFix(r * cos(a), r * sin(a), 5.0))) }
        assertTrue(run.lateStart); assertEquals(UmrahCue.LATE_START, run.cue)
        assertTrue((run.counter as TawafCounter).beforeFirstLine)
        run.dismissLate(); assertFalse(run.lateStart)
    }

    @Test fun aSavedCountCarriesOnAndAsksAboutTheNextRound() {
        val run = UmrahRun(UmrahProgress(UmrahStep.TAWAF, 3))
        val c = assertNotNull(run.counter as? TawafCounter)
        assertEquals(3, c.count); assertTrue(c.refused)
        assertNull(UmrahRun(UmrahProgress(UmrahStep.TAWAF, 7)).counter)
        assertNull(UmrahRun(UmrahProgress(UmrahStep.PRAYER, 7)).counter)
    }

    @Test fun theSavedFormReadsOldAndNew() {
        assertEquals(UmrahProgress(UmrahStep.TAWAF, 3), UmrahProgress.parse("1,3,0,0"))
        assertEquals(UmrahProgress(UmrahStep.PRAYER, 7, 0, false, CountMode.MANUAL, true), UmrahProgress.parse("2,7,0,0,2,1"))
        assertEquals("2,7,0,0,2,1", UmrahProgress(UmrahStep.PRAYER, 7, 0, false, CountMode.MANUAL, true).stored())
        assertNull(UmrahProgress.parse("2,7,0,0,5,1")); assertNull(UmrahProgress.parse("2,7,0,0,1")); assertNull(UmrahProgress.parse("1,8,0,0"))
        // «on the way to Safa» belongs to the two rak'ahs only.
        assertFalse(UmrahProgress.parse("1,3,0,0,0,1")!!.toSafa)
    }

    @Test fun theLineIsPassedByAMarginBeforeARoundCounts() {
        // A clean, noiseless walk: the count changes past the line, never on it.
        val c = TawafCounter()
        var counted: Double? = null
        c.onEvent = { if (it == RoundEvent.AUTO && counted == null) counted = c.a }
        val r = 28.0; var ang = Haram.lineAngle(r) - 60 * deg
        var t = 0
        while (c.count == 0 && t++ < 8000) {
            val step = .55; val dA = step / r; ang += dA
            c.update(.5, UmrahReading(step, dA, if (t % 2 == 0) UmrahFix(r * cos(ang), r * sin(ang), 5.0) else null))
        }
        val past = assertNotNull(counted) - tau
        assertTrue(past * r >= 15, "counted ${past * r} m past the line")
        assertTrue(min(past, 1.0) > 0)
    }

    // The iPhone's own checks (AppTests/UmrahCounterTests.swift) on clean and poor walks, run here on the same engine.

    private fun cleanWalk(c: TawafCounter, rounds: Double, start: Double? = null, accuracy: Double = 5.0, motion: Boolean = true): List<RoundEvent> {
        val r = 28.0
        if (start != null) walkAngle = Haram.lineAngle(r) + start
        val events = mutableListOf<RoundEvent>()
        val before = c.onEvent
        c.onEvent = { events += it; before?.invoke(it) }
        val step = .55; val turn = step / r
        repeat((rounds * tau / turn).toInt()) { t ->
            walkAngle += turn
            val fix = if (t % 2 == 0) UmrahFix(r * cos(walkAngle), r * sin(walkAngle), accuracy) else null
            c.update(.5, UmrahReading(step, if (motion) turn else 0.0, fix))
            while (c.pending > 0) c.yes()
        }
        c.onEvent = before
        return events
    }
    private var walkAngle = 0.0

    @Test fun theIphoneChecksHoldOnTheSameEngine() {
        TawafCounter().let { c ->
            val e = cleanWalk(c, 7.4, -60 * deg)
            assertEquals(7, c.count); assertEquals(7, e.count { it == RoundEvent.AUTO }); assertFalse(RoundEvent.ASK in e); assertFalse(RoundEvent.LATE_START in e)
        }
        TawafCounter().let { c ->
            cleanWalk(c, .1, -60 * deg); assertTrue(c.beforeFirstLine)
            cleanWalk(c, .92); assertEquals(0, c.count)
        }
        TawafCounter().let { c ->
            assertTrue(RoundEvent.LATE_START in cleanWalk(c, .02, 60 * deg)); assertNotNull(c.lateBy)
            cleanWalk(c, 300.0 / 360 + 1.2); assertEquals(1, c.count)
        }
        TawafCounter().let { c ->
            val e = cleanWalk(c, 3.2, -60 * deg, accuracy = 30.0)
            assertFalse(RoundEvent.AUTO in e); assertTrue(RoundEvent.ASK in e)
        }
        TawafCounter().apply { mode = CountMode.CONFIRM }.let { c ->
            assertFalse(RoundEvent.AUTO in cleanWalk(c, 2.4, -60 * deg)); assertEquals(2, c.count)
        }
        TawafCounter().apply { motion = false }.let { c ->
            assertFalse(RoundEvent.AUTO in cleanWalk(c, 2.4, -60 * deg, motion = false))
        }
    }
}
