package com.saudux.waqar.core

enum class UmrahStep(val shortName: String, val fullName: String) {
    IHRAM("الإحرام", "الإحرام والنية"),
    TAWAF("الطواف", "الطواف"),
    PRAYER("الركعتان", "ركعتان خلف المقام"),
    SAI("السعي", "السعي"),
    TRIM("التقصير", "الحلق أو التقصير"),
}

/** Where the pilgrim is (D61). Every change is the user's own tap; nothing is counted from location or motion. */
data class UmrahProgress(
    val step: UmrahStep = UmrahStep.IHRAM,
    val tawafRounds: Int = 0,
    val saiRounds: Int = 0,
    val finished: Boolean = false,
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

    fun isDone(other: UmrahStep): Boolean = finished || other < step

    /** The large button: one more round, the next step, or a new Umrah after the last one. */
    fun advance(): UmrahProgress = when {
        finished -> UmrahProgress()
        step == UmrahStep.TAWAF && tawafRounds < ROUNDS -> copy(tawafRounds = tawafRounds + 1)
        step == UmrahStep.SAI && saiRounds < ROUNDS -> copy(saiRounds = saiRounds + 1)
        step == UmrahStep.TRIM -> copy(finished = true)
        else -> copy(step = UmrahStep.entries[step.ordinal + 1])
    }

    /** Takes back the last tap: a round first, then the step. */
    fun undo(): UmrahProgress = when {
        finished -> copy(finished = false)
        step == UmrahStep.TAWAF && tawafRounds > 0 -> copy(tawafRounds = tawafRounds - 1)
        step == UmrahStep.SAI && saiRounds > 0 -> copy(saiRounds = saiRounds - 1)
        step == UmrahStep.IHRAM -> this
        else -> copy(step = UmrahStep.entries[step.ordinal - 1])
    }

    /** A tap on a step marker; the confirmed rounds stay. */
    fun jump(to: UmrahStep): UmrahProgress = copy(step = to, finished = false)

    fun stored(): String = "${step.ordinal},$tawafRounds,$saiRounds,${if (finished) 1 else 0}"

    companion object {
        const val ROUNDS = 7

        fun parse(text: String?): UmrahProgress? {
            val parts = text?.split(',')?.map { it.toIntOrNull() ?: return null } ?: return null
            if (parts.size != 4 || parts[1] !in 0..ROUNDS || parts[2] !in 0..ROUNDS || parts[3] !in 0..1) return null
            return UmrahProgress(UmrahStep.entries.getOrNull(parts[0]) ?: return null, parts[1], parts[2], parts[3] == 1)
        }
    }
}
