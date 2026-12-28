package com.saudux.waqar.core

import kotlin.math.abs

enum class UmrahStep(private val short: String, private val full: String) {
    IHRAM("الإحرام", "الإحرام والنية"),
    TAWAF("الطواف", "الطواف"),
    PRAYER("الركعتان", "ركعتان خلف المقام"),
    SAI("السعي", "السعي"),
    TRIM("التقصير", "الحلق أو التقصير");

    val shortName get() = tr(short)
    val fullName get() = tr(full)
}

/**
 * Where the pilgrim is (D61, D228): the step, the counted rounds, how they are counted, and whether the
 * pilgrim is on the way to Safa after the two rak'ahs. Saved as `step,tawaf,sai,finished,mode,toSafa`;
 * the four-part form of D61 still reads.
 */
data class UmrahProgress(
    val step: UmrahStep = UmrahStep.IHRAM,
    val tawafRounds: Int = 0,
    val saiRounds: Int = 0,
    val finished: Boolean = false,
    val mode: CountMode = CountMode.AUTO,
    val toSafa: Boolean = false,
) {
    /** Confirmed rounds of the current step; null for steps that are not counted. */
    val completedRounds: Int?
        get() = when (step) {
            UmrahStep.TAWAF -> tawafRounds
            UmrahStep.SAI -> saiRounds
            else -> null
        }

    /** The round being walked now, 1…7. */
    val currentRound: Int? get() = completedRounds?.takeIf { !finished && it < ROUNDS }?.plus(1)
    val roundsComplete: Boolean get() = !finished && completedRounds == ROUNDS

    /** Sa'i starts at Safa, so odd rounds walk to Marwa and the seventh ends there. */
    val saiHeadsToMarwa: Boolean get() = saiRounds % 2 == 0
    val canUndo: Boolean get() = finished || step != UmrahStep.IHRAM

    /** The steps whose rounds are counted. */
    val isCounting: Boolean get() = !finished && (step == UmrahStep.TAWAF || step == UmrahStep.SAI)

    fun isDone(other: UmrahStep): Boolean = finished || other < step

    /** The manual big button of D61: one more round, the next step, or a new Umrah after the last one. */
    fun advance(): UmrahProgress = when {
        finished -> UmrahProgress(mode = mode)
        step == UmrahStep.TAWAF && tawafRounds < ROUNDS -> copy(tawafRounds = tawafRounds + 1)
        step == UmrahStep.SAI && saiRounds < ROUNDS -> copy(saiRounds = saiRounds + 1)
        step == UmrahStep.TRIM -> copy(finished = true)
        else -> copy(step = UmrahStep.entries[step.ordinal + 1], toSafa = false)
    }

    /** Takes back the last tap: a round first, then the step. */
    fun undo(): UmrahProgress = when {
        finished -> copy(finished = false)
        step == UmrahStep.TAWAF && tawafRounds > 0 -> copy(tawafRounds = tawafRounds - 1)
        step == UmrahStep.SAI && saiRounds > 0 -> copy(saiRounds = saiRounds - 1)
        step == UmrahStep.IHRAM -> this
        else -> copy(step = UmrahStep.entries[step.ordinal - 1], toSafa = false)
    }

    /** A tap on a step marker; the confirmed rounds stay. */
    fun jump(to: UmrahStep): UmrahProgress = copy(step = to, finished = false, toSafa = false)

    /** The rounds of the current counted step. */
    fun withRounds(rounds: Int): UmrahProgress = when (step) {
        UmrahStep.TAWAF -> copy(tawafRounds = rounds.coerceIn(0, ROUNDS))
        UmrahStep.SAI -> copy(saiRounds = rounds.coerceIn(0, ROUNDS))
        else -> this
    }

    fun stored(): String = "${step.ordinal},$tawafRounds,$saiRounds,${if (finished) 1 else 0},${mode.id},${if (toSafa) 1 else 0}"

    companion object {
        const val ROUNDS = 7

        fun parse(text: String?): UmrahProgress? {
            val parts = text?.split(',')?.map { it.toIntOrNull() ?: return null } ?: return null
            if (parts.size != 4 && parts.size != 6) return null
            if (parts[1] !in 0..ROUNDS || parts[2] !in 0..ROUNDS || parts[3] !in 0..1) return null
            val step = UmrahStep.entries.getOrNull(parts[0]) ?: return null
            val mode = if (parts.size == 6) CountMode.of(parts[4]) ?: return null else CountMode.AUTO
            if (parts.size == 6 && parts[5] !in 0..1) return null
            return UmrahProgress(step, parts[1], parts[2], parts[3] == 1, mode, parts.size == 6 && parts[5] == 1 && step == UmrahStep.PRAYER)
        }
    }
}

/** What the pilgrim should feel after a change: one buzz for a round, a question, the end of the seven. */
enum class UmrahCue { ROUND, ASK, SEVEN, LATE_START, AT_SAFA }

/**
 * The Umrah screen's logic without Android (D228): the saved progress, the round counter of the step
 * being walked, and every action of the approved mockup. The app feeds it [tick]s from the phone's
 * location and motion; the screen and the lock-screen notification read the same state. The iPhone has
 * the same class (WaqarUmrahRun.swift).
 */
class UmrahRun(saved: UmrahProgress, private val save: (UmrahProgress) -> Unit = {}) {
    var progress = saved
        private set

    /** The counter of the tawaf or the sa'i while it is being walked. */
    var counter: RoundCounter? = null
        private set

    /** «بدأت بعد خط الحجر الأسود»: shown until the pilgrim taps «تمام» or the round count moves. */
    var lateStart = false
        private set

    /** The last thing worth a buzz, and a number that changes with each one. */
    var cue: UmrahCue? = null
        private set
    var cueSerial = 0
        private set

    /** Changes with every change of state, so a screen knows to draw again. */
    var version = 0
        private set

    /** False when the phone gives no steps or turns: then the counter only asks. */
    var motion = true
        set(value) { field = value; counter?.motion = value }

    private var atSafaSaid = false

    init { restore() }

    /** A counter for the step in the saved progress; a count carried over asks about its next round. */
    private fun restore() {
        counter = when {
            !progress.isCounting || progress.roundsComplete -> null
            progress.step == UmrahStep.TAWAF -> TawafCounter().apply { carry(this@UmrahRun.progress.tawafRounds) }
            else -> SaiCounter().apply { carry(this@UmrahRun.progress.saiRounds) }
        }?.also(::attach)
    }

    private fun attach(c: RoundCounter) {
        c.mode = progress.mode
        c.motion = motion
        c.onEvent = { event -> onEvent(c, event) }
    }

    private fun onEvent(c: RoundCounter, event: RoundEvent) {
        when (event) {
            RoundEvent.AUTO, RoundEvent.YES, RoundEvent.PLUS -> { lateStart = false; say(if (c.done) UmrahCue.SEVEN else UmrahCue.ROUND) }
            RoundEvent.ASK -> { lateStart = false; say(UmrahCue.ASK) }
            RoundEvent.LATE_START -> { lateStart = true; say(UmrahCue.LATE_START) }
            RoundEvent.NO, RoundEvent.UNDO -> Unit
        }
        set(progress.withRounds(c.count))
    }

    private fun say(what: UmrahCue) { cue = what; cueSerial++ }

    private fun set(next: UmrahProgress) {
        if (next.step != progress.step || next.finished != progress.finished) lateStart = false
        if (next != progress) { progress = next; save(next) }
        version++
    }

    /** The location and motion are wanted: a counted step that is not complete, or the walk to Safa. */
    val wantsSensors: Boolean
        get() = progress.mode != CountMode.MANUAL && (counter?.done == false || progress.step == UmrahStep.PRAYER && progress.toSafa)

    /** The fixes go in the sa'i's frame (metres from Safa) rather than the tawaf's (metres from the Kaaba). */
    val saiFrame get() = progress.step != UmrahStep.TAWAF

    /** The rounds are counted by the phone; false in «أعدّ بنفسي». */
    val automatic get() = progress.mode != CountMode.MANUAL

    // The mockup's buttons

    /** «ابدأ العمرة» */
    fun start(mode: CountMode = progress.mode) {
        counter = null
        set(progress.copy(step = UmrahStep.TAWAF, tawafRounds = 0, finished = false, mode = mode, toSafa = false))
        counter = TawafCounter().also(::attach)
    }

    fun tick(dt: Double, reading: UmrahReading) {
        val c = counter
        if (c != null && automatic && !c.done) c.update(dt, reading)
        if (progress.step == UmrahStep.PRAYER && progress.toSafa && !atSafaSaid) {
            // Near Safa with a good fix: one buzz, so the question already on the screen is seen.
            val fix = reading.fix
            if (fix != null && fix.accuracy <= 25 && fix.x in -40.0..30.0 && abs(fix.y) <= 40) {
                atSafaSaid = true; say(UmrahCue.AT_SAFA); version++
            }
        }
    }

    /** «نعم، أنهيته» */
    fun yes() { counter?.yes() }

    /** «لا» */
    fun no() { counter?.no() }

    /** «+1», or the big card in «أعدّ بنفسي». */
    fun plus() { counter?.plus() }

    /** «تراجع»: a question first, then a round. */
    fun undo() {
        val c = counter
        if (c != null) { c.undo(); return }
        if (progress.roundsComplete) { set(progress.withRounds(UmrahProgress.ROUNDS - 1)); restore() }
    }

    /** «طريقة العدّ» */
    fun choose(mode: CountMode) {
        val was = progress.mode
        if (mode == was) return
        set(progress.copy(mode = mode))
        counter?.let { c -> c.mode = mode; if (was == CountMode.MANUAL && !c.done) c.resume() }
    }

    /** «تمام» under the late-start warning. */
    fun dismissLate() { lateStart = false; version++ }

    /** The seven are done and their moment has passed: on to the two rak'ahs, or to the trimming. */
    fun completeStep() {
        if (!progress.roundsComplete) return
        counter = null
        set(progress.copy(step = if (progress.step == UmrahStep.TAWAF) UmrahStep.PRAYER else UmrahStep.TRIM, toSafa = false))
    }

    /** «امشِ إلى الصفا» */
    fun walkToSafa() { atSafaSaid = false; set(progress.copy(toSafa = true)) }

    /** «نعم، ابدأ» at Safa. */
    fun startSai() {
        counter = null
        set(progress.copy(step = UmrahStep.SAI, saiRounds = 0, toSafa = false, finished = false))
        counter = SaiCounter().also(::attach)
    }

    /** The trimming done: the Umrah is complete. */
    fun trim() { counter = null; set(progress.copy(step = UmrahStep.TRIM, finished = true)) }

    /** «عمرة جديدة», or «ابدأ من جديد» after the question. */
    fun newUmrah() { counter = null; set(UmrahProgress(mode = progress.mode)) }

    /** A tap on a step marker: the rounds stay, and a counted step asks about its next round. */
    fun jump(to: UmrahStep) {
        counter = null
        set(progress.jump(to))
        restore()
    }
}
